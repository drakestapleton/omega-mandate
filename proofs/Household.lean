-- Omega Mandate Gate F & Gate G (M17, M18, M19, M21, M22):
-- Formal finite-model safety invariants for privacy-preserving membership,
-- single-payee payment lifecycle, shared household threshold decisions,
-- member removal + epoch rotation, and bounded overlapping recurrence.

namespace Household

/-! ### 1. M18 — Unlinkable Single-Fact Membership Verifier Isolation -/

structure MemberAttest where
  rpId : Nat
  pseudo : Nat
  chal : Nat
  factVal : Nat
  attrCount : Nat
  epoch : Nat
  sigValid : Bool

structure VerifierRecord where
  rpId : Nat
  pseudo : Nat
  hasGlobalActorId : Bool

def verifyMembership (a : MemberAttest) (expRp expChal minEpoch : Nat) : Bool :=
  a.sigValid &&
  (a.rpId == expRp) &&
  (a.chal == expChal) &&
  (a.factVal == 1) &&
  (a.attrCount == 1) &&
  (a.epoch ≥ minEpoch)

def persistVerifierRecord (a : MemberAttest) : VerifierRecord :=
  { rpId := a.rpId, pseudo := a.pseudo, hasGlobalActorId := false }

theorem membershipZeroGlobalIdLeak (a : MemberAttest) :
    (persistVerifierRecord a).hasGlobalActorId = false := rfl

theorem membershipWrongRpRefused (a : MemberAttest) (expRp expChal minEpoch : Nat)
    (h : a.rpId ≠ expRp) :
    verifyMembership a expRp expChal minEpoch = false := by
  unfold verifyMembership
  have hf : (a.rpId == expRp) = false := beq_false_of_ne h
  simp [hf]

theorem membershipExtraAttrRefused (a : MemberAttest) (expRp expChal minEpoch : Nat)
    (h : a.attrCount ≠ 1) :
    verifyMembership a expRp expChal minEpoch = false := by
  unfold verifyMembership
  have hf : (a.attrCount == 1) = false := beq_false_of_ne h
  simp [hf]

theorem membershipStaleChallengeRefused (a : MemberAttest) (expRp expChal minEpoch : Nat)
    (h : a.chal ≠ expChal) :
    verifyMembership a expRp expChal minEpoch = false := by
  unfold verifyMembership
  have hf : (a.chal == expChal) = false := beq_false_of_ne h
  simp [hf]

theorem membershipStaleEpochRefused (a : MemberAttest) (expRp expChal minEpoch : Nat)
    (h : a.epoch < minEpoch) :
    verifyMembership a expRp expChal minEpoch = false := by
  unfold verifyMembership
  have hf : decide (a.epoch ≥ minEpoch) = false := decide_eq_false (Nat.not_le_of_lt h)
  simp [hf]

/-! ### 2. M19 — Single-Payee USD Math & Acceptance vs Settlement Separation -/

inductive PayStage where
  | none
  | quoted
  | accepted
  | settled
  | voided
  | refunded
  | disputed
  deriving DecidableEq

structure PayQuote where
  subtotal : Nat
  tax : Nat
  fee : Nat
  total : Nat
  currency : Nat

def quoteValid (q : PayQuote) : Prop :=
  q.currency = 840 ∧ q.total > 0 ∧ q.subtotal + q.tax + q.fee = q.total

def payTransition (s : PayStage) (target : PayStage) : Bool :=
  match s, target with
  | .none, .quoted => true
  | .quoted, .accepted => true
  | .accepted, .settled => true
  | .accepted, .voided => true
  | .settled, .refunded => true
  | .settled, .disputed => true
  | _, _ => false

theorem acceptedIsNotSettled : PayStage.accepted ≠ PayStage.settled := by
  intro h; cases h

theorem refundRequiresSettled (s : PayStage) (h : payTransition s .refunded = true) :
    s = .settled := by
  cases s <;> simp [payTransition] at h ⊢

theorem disputeRequiresSettled (s : PayStage) (h : payTransition s .disputed = true) :
    s = .settled := by
  cases s <;> simp [payTransition] at h ⊢

theorem settledCannotVoid : payTransition .settled .voided = false := rfl

theorem reducedQuoteFailsExactTotal (q : PayQuote) (lower : Nat)
    (hv : quoteValid q) (hlt : lower < q.total) :
    q.subtotal + q.tax + q.fee ≠ lower := by
  have heq := hv.2.2
  omega

/-! ### 3. M21 — Household Roles, k-of-n Threshold Approval & Member Removal Rotation -/

inductive Role where
  | owner
  | coOwner
  | member
  | auditor
  deriving DecidableEq

structure HouseholdMember where
  id : Nat
  role : Role
  active : Bool

def canApprove (m : HouseholdMember) : Bool :=
  m.active && (m.role == .owner || m.role == .coOwner)

def jointApprovalValid (m1 m2 : HouseholdMember) (ep1 ep2 curEp : Nat) (sig1 sig2 : Bool) : Bool :=
  (m1.id != m2.id) &&
  canApprove m1 &&
  canApprove m2 &&
  (ep1 == curEp) &&
  (ep2 == curEp) &&
  sig1 &&
  sig2

def removeMember (m : HouseholdMember) : HouseholdMember :=
  { m with active := false }

theorem duplicateSignerDenied (m : HouseholdMember) (ep1 ep2 curEp : Nat) (s1 s2 : Bool) :
    jointApprovalValid m m ep1 ep2 curEp s1 s2 = false := by
  simp [jointApprovalValid]

theorem auditorCannotApprove (m : HouseholdMember) (h : m.role = .auditor) :
    canApprove m = false := by
  simp [canApprove, h]

theorem removedMemberCannotApprove (m : HouseholdMember) :
    canApprove (removeMember m) = false := by
  simp [canApprove, removeMember]

theorem staleEpochApprovalDenied (m1 m2 : HouseholdMember) (ep1 ep2 curEp : Nat) (s1 s2 : Bool)
    (h : ep1 < curEp) :
    jointApprovalValid m1 m2 ep1 ep2 curEp s1 s2 = false := by
  unfold jointApprovalValid
  have hf : (ep1 == curEp) = false := beq_false_of_ne (Nat.ne_of_lt h)
  simp [hf]

theorem rotationRejectsPriorEpoch (m1 m2 : HouseholdMember) (ep curEp : Nat) (s1 s2 : Bool)
    (h : ep ≤ curEp) :
    jointApprovalValid m1 m2 ep ep (curEp + 1) s1 s2 = false :=
  staleEpochApprovalDenied m1 m2 ep ep (curEp + 1) s1 s2 (Nat.lt_succ_of_le h)

/-! ### 4. M21 — Bounded Overlapping Recurrence & Shared Budget Conservation -/

structure RecurState where
  sharedCap : Nat
  sharedUsed : Nat
  winMaxCnt : Nat
  winMaxAmt : Nat
  winCnt : Nat
  winAmt : Nat

def RecurSafe (r : RecurState) : Prop :=
  r.sharedUsed ≤ r.sharedCap ∧ r.winCnt ≤ r.winMaxCnt ∧ r.winAmt ≤ r.winMaxAmt

def recurStep (r : RecurState) (amt : Nat) : RecurState × Bool :=
  if amt = 0 ∨ r.winCnt ≥ r.winMaxCnt ∨ r.winAmt + amt > r.winMaxAmt ∨ r.sharedUsed + amt > r.sharedCap then
    (r, false)
  else
    ({ r with sharedUsed := r.sharedUsed + amt, winCnt := r.winCnt + 1, winAmt := r.winAmt + amt }, true)

theorem recurStepPreservesSafe (r : RecurState) (amt : Nat) (hs : RecurSafe r) :
    RecurSafe (recurStep r amt).1 := by
  unfold RecurSafe at *
  dsimp only [recurStep]
  split
  · exact hs
  · rename_i hnot
    dsimp only
    omega

theorem recurOverWindowCountDenied (r : RecurState) (amt : Nat) (h : r.winCnt ≥ r.winMaxCnt) :
    (recurStep r amt).2 = false := by
  dsimp only [recurStep]
  have hc : amt = 0 ∨ r.winCnt ≥ r.winMaxCnt ∨ r.winAmt + amt > r.winMaxAmt ∨ r.sharedUsed + amt > r.sharedCap :=
    Or.inr (Or.inl h)
  simp [hc]

#print axioms membershipZeroGlobalIdLeak
#print axioms membershipWrongRpRefused
#print axioms membershipExtraAttrRefused
#print axioms membershipStaleChallengeRefused
#print axioms membershipStaleEpochRefused
#print axioms acceptedIsNotSettled
#print axioms refundRequiresSettled
#print axioms disputeRequiresSettled
#print axioms settledCannotVoid
#print axioms reducedQuoteFailsExactTotal
#print axioms duplicateSignerDenied
#print axioms auditorCannotApprove
#print axioms removedMemberCannotApprove
#print axioms staleEpochApprovalDenied
#print axioms rotationRejectsPriorEpoch
#print axioms recurStepPreservesSafe
#print axioms recurOverWindowCountDenied

end Household
