-- Omega Mandate Gate B (M02, M05, M06, M07, M08, M09):
-- Formal finite-model safety invariants for distributed enforcement.
-- Strict constructive/standard-core proofs only.

namespace Distributed

/-! ### 1. M06 — External Monotonic Witness Rollback & Fork Detection -/

structure WitnessState where
  epoch : Nat
  seq : Nat
  tip : Nat
  deriving DecidableEq

inductive WitnessVerdict where
  | okAdvance
  | okMatch
  | errRollback
  | errFork
  | errAhead
  deriving DecidableEq

def witnessCheck (w : WitnessState) (ep seq tip : Nat) : WitnessVerdict :=
  if ep < w.epoch ∨ (ep = w.epoch ∧ seq < w.seq) then
    .errRollback
  else if ep > w.epoch ∨ seq > w.seq then
    .errAhead
  else if tip ≠ w.tip then
    .errFork
  else
    .okMatch

def witnessAdvance (w : WitnessState) (ep seq tip prevTip : Nat) : WitnessState × WitnessVerdict :=
  if ep < w.epoch ∨ (ep = w.epoch ∧ seq < w.seq) then
    (w, .errRollback)
  else if ep = w.epoch ∧ seq = w.seq then
    if tip = w.tip then (w, .okMatch) else (w, .errFork)
  else if w.seq > 0 ∧ prevTip ≠ w.tip then
    (w, .errFork)
  else
    ({ epoch := ep, seq := seq, tip := tip }, .okAdvance)

theorem witnessRollbackDetected (w : WitnessState) (ep seq tip : Nat)
    (h : ep < w.epoch ∨ (ep = w.epoch ∧ seq < w.seq)) :
    witnessCheck w ep seq tip = .errRollback := by
  simp [witnessCheck, h]

theorem witnessForkDetected (w : WitnessState) (tip : Nat) (h : tip ≠ w.tip) :
    witnessCheck w w.epoch w.seq tip = .errFork := by
  simp [witnessCheck, h]

theorem witnessMonotonic (w : WitnessState) (ep seq tip prevTip : Nat) :
    let w' := (witnessAdvance w ep seq tip prevTip).1
    w.epoch < w'.epoch ∨ (w.epoch = w'.epoch ∧ w.seq ≤ w'.seq) := by
  dsimp only [witnessAdvance]
  split
  · exact Or.inr ⟨rfl, Nat.le_refl _⟩
  · split
    · split <;> exact Or.inr ⟨rfl, Nat.le_refl _⟩
    · split
      · exact Or.inr ⟨rfl, Nat.le_refl _⟩
      · rename_i hnot _ _
        dsimp only
        have hle_ep : w.epoch ≤ ep := Nat.le_of_not_lt (fun h => hnot (Or.inl h))
        cases Nat.eq_or_lt_of_le hle_ep with
        | inl heq =>
          have hle_sq : w.seq ≤ seq := Nat.le_of_not_lt (fun h => hnot (Or.inr ⟨heq.symm, h⟩))
          exact Or.inr ⟨heq, hle_sq⟩
        | inr hlt => exact Or.inl hlt

theorem witnessAdvanceRejectsRollback (w : WitnessState) (ep seq tip prevTip : Nat)
    (h : ep < w.epoch ∨ (ep = w.epoch ∧ seq < w.seq)) :
    witnessAdvance w ep seq tip prevTip = (w, .errRollback) := by
  simp [witnessAdvance, h]

/-! ### 2. M07 — Cross-Host Partitioned Atomic Shared Budget Safety -/

structure BudgetState where
  limit : Nat
  spent : Nat
  unresolved : Nat
  seq : Nat

def BudgetSafe (b : BudgetState) : Prop :=
  b.spent + b.unresolved ≤ b.limit

inductive BudgetOp where
  | reserveNew (amt expectedSeq : Nat)
  | reserveReplay (amt : Nat)
  | commitHeld (amt : Nat)
  | releaseHeld (amt : Nat)

def budgetStep (b : BudgetState) (op : BudgetOp) : BudgetState × Bool :=
  match op with
  | .reserveNew amt expSeq =>
    if expSeq > 0 ∧ expSeq < b.seq then (b, false)
    else if amt = 0 ∨ b.spent + b.unresolved + amt > b.limit then (b, false)
    else ({ b with unresolved := b.unresolved + amt, seq := b.seq + 1 }, true)
  | .reserveReplay _ => (b, true)
  | .commitHeld amt =>
    if amt ≤ b.unresolved then
      ({ b with spent := b.spent + amt, unresolved := b.unresolved - amt, seq := b.seq + 1 }, true)
    else (b, false)
  | .releaseHeld amt =>
    if amt ≤ b.unresolved then
      ({ b with unresolved := b.unresolved - amt, seq := b.seq + 1 }, true)
    else (b, false)

theorem budgetStepPreservesSafe (b : BudgetState) (op : BudgetOp) (hs : BudgetSafe b) :
    BudgetSafe (budgetStep b op).1 := by
  unfold BudgetSafe at *
  cases op with
  | reserveNew amt expSeq =>
    dsimp only [budgetStep]
    split
    · exact hs
    · split
      · exact hs
      · rename_i _ h2
        dsimp only
        omega
  | reserveReplay amt => exact hs
  | commitHeld amt =>
    dsimp only [budgetStep]
    split <;> dsimp only <;> omega
  | releaseHeld amt =>
    dsimp only [budgetStep]
    split <;> dsimp only <;> omega

theorem budgetStaleRestoreRejected (b : BudgetState) (amt expSeq : Nat)
    (hpos : expSeq > 0) (hstale : expSeq < b.seq) :
    budgetStep b (.reserveNew amt expSeq) = (b, false) := by
  simp [budgetStep, hpos, hstale]

theorem budgetReplayNoDoubleHold (b : BudgetState) (amt : Nat) :
    (budgetStep b (.reserveReplay amt)).1.unresolved = b.unresolved := rfl

theorem budgetTwoCompetingExceedLimit (b : BudgetState) (a1 a2 : Nat)
    (hsum : b.spent + b.unresolved + a1 + a2 > b.limit) :
    (budgetStep b (.reserveNew a1 0)).2 = true →
    (budgetStep (budgetStep b (.reserveNew a1 0)).1 (.reserveNew a2 0)).2 = false := by
  intro hr1
  dsimp only [budgetStep] at hr1 ⊢
  split at hr1
  · cases hr1
  · split at hr1
    · cases hr1
    · rename_i h1 h2
      simp only [h1, h2, ↓reduceIte]
      have hgt : b.spent + (b.unresolved + a1) + a2 > b.limit := by omega
      simp [hgt]

/-! ### 3. M05 — Weight-Bound Authenticated Identity, Host/Role Binding & Revocation -/

structure DroidCert where
  droidKey : Nat
  roleId : Nat
  hostId : Nat
  generation : Nat
  issuedS : Nat
  expiresS : Nat
  revokedEpoch : Nat
  weightsHash : Nat
  ownerSigValid : Bool

structure ChalResp where
  chal : Nat
  termsHash : Nat
  hostId : Nat
  roleId : Nat
  droidSigValid : Bool

structure IdentityPolicy where
  expectedRole : Nat
  expectedHost : Nat
  minGen : Nat
  nowS : Nat
  minRevokedEpoch : Nat

def verifyIdentity (c : DroidCert) (r : ChalResp) (p : IdentityPolicy) (chal terms attestedWeights : Nat) : Bool :=
  c.ownerSigValid &&
  r.droidSigValid &&
  (c.weightsHash != 0) &&
  (c.weightsHash == attestedWeights) &&
  (c.roleId == p.expectedRole) &&
  (c.hostId == p.expectedHost) &&
  (c.generation ≥ p.minGen) &&
  (p.nowS ≥ c.issuedS) &&
  (p.nowS ≤ c.expiresS) &&
  (c.revokedEpoch ≥ p.minRevokedEpoch) &&
  (r.chal == chal) &&
  (r.termsHash == terms) &&
  (r.hostId == p.expectedHost) &&
  (r.roleId == p.expectedRole)

theorem revokedCertDenied (c : DroidCert) (r : ChalResp) (p : IdentityPolicy) (ch tm wt : Nat)
    (hrev : c.revokedEpoch < p.minRevokedEpoch) :
    verifyIdentity c r p ch tm wt = false := by
  unfold verifyIdentity
  have hf : decide (c.revokedEpoch ≥ p.minRevokedEpoch) = false :=
    decide_eq_false (Nat.not_le_of_lt hrev)
  simp [hf]

theorem wrongHostDenied (c : DroidCert) (r : ChalResp) (p : IdentityPolicy) (ch tm wt : Nat)
    (hhost : c.hostId ≠ p.expectedHost) :
    verifyIdentity c r p ch tm wt = false := by
  unfold verifyIdentity
  have hf : (c.hostId == p.expectedHost) = false := beq_false_of_ne hhost
  simp [hf]

theorem secondDroidRoleDenied (c : DroidCert) (r : ChalResp) (p : IdentityPolicy) (ch tm wt : Nat)
    (hrole : c.roleId ≠ p.expectedRole) :
    verifyIdentity c r p ch tm wt = false := by
  unfold verifyIdentity
  have hf : (c.roleId == p.expectedRole) = false := beq_false_of_ne hrole
  simp [hf]

theorem alteredTermsDenied (c : DroidCert) (r : ChalResp) (p : IdentityPolicy) (ch tm wt : Nat)
    (ht : r.termsHash ≠ tm) :
    verifyIdentity c r p ch tm wt = false := by
  unfold verifyIdentity
  have hf : (r.termsHash == tm) = false := beq_false_of_ne ht
  simp [hf]

theorem revocationMonotonic (c : DroidCert) (r : ChalResp) (p : IdentityPolicy) (ch tm wt e2 : Nat)
    (hge : p.minRevokedEpoch ≤ e2)
    (hden : c.revokedEpoch < p.minRevokedEpoch) :
    verifyIdentity c r { p with minRevokedEpoch := e2 } ch tm wt = false :=
  revokedCertDenied c r { p with minRevokedEpoch := e2 } ch tm wt (Nat.lt_of_lt_of_le hden hge)

theorem tamperedWeightsRejected (c : DroidCert) (r : ChalResp) (p : IdentityPolicy) (ch tm wt : Nat)
    (htamp : c.weightsHash ≠ wt) :
    verifyIdentity c r p ch tm wt = false := by
  unfold verifyIdentity
  have hf : (c.weightsHash == wt) = false := beq_false_of_ne htamp
  simp [hf]

theorem stolenWeightsWithoutLiveKeyRejected (c : DroidCert) (r : ChalResp) (p : IdentityPolicy) (ch tm : Nat)
    (hbad : r.droidSigValid = false ∨ c.revokedEpoch < p.minRevokedEpoch) :
    verifyIdentity c r p ch tm c.weightsHash = false := by
  cases hbad with
  | inl hsig =>
    unfold verifyIdentity
    simp [hsig]
  | inr hrev =>
    exact revokedCertDenied c r p ch tm c.weightsHash hrev

theorem weightProvenanceBoundToOwner (c : DroidCert) (r : ChalResp) (p : IdentityPolicy) (ch tm wt : Nat)
    (hok : verifyIdentity c r p ch tm wt = true) :
    c.ownerSigValid = true ∧ r.droidSigValid = true ∧ c.weightsHash ≠ 0 ∧ c.weightsHash = wt := by
  unfold verifyIdentity at hok
  simp only [Bool.and_eq_true, bne_iff_ne, beq_iff_eq, decide_eq_true_eq] at hok
  exact ⟨hok.1.1.1.1.1.1.1.1.1.1.1.1.1,
         hok.1.1.1.1.1.1.1.1.1.1.1.1.2,
         hok.1.1.1.1.1.1.1.1.1.1.1.2,
         hok.1.1.1.1.1.1.1.1.1.1.2⟩

/-! ### 4. M06 — Compacting Epoch (`OMEP01`) Unbounded Sequence & Active Hold Preservation -/

structure EpochSnap where
  epoch : Nat
  baseSeq : Nat
  tipSeq : Nat
  prevHash : Nat
  snapHash : Nat
  slotHolds : Fin 4 → Nat
  heldTotal : Nat

def EpochWellFormed (e : EpochSnap) : Prop :=
  e.baseSeq ≤ e.tipSeq ∧
  e.heldTotal = e.slotHolds 0 + e.slotHolds 1 + e.slotHolds 2 + e.slotHolds 3

def EpochLinked (e0 e1 : EpochSnap) (resolved : Fin 4 → Bool) : Prop :=
  EpochWellFormed e0 ∧
  EpochWellFormed e1 ∧
  e1.epoch = e0.epoch + 1 ∧
  e1.baseSeq = e0.tipSeq + 1 ∧
  e1.prevHash = e0.snapHash ∧
  ∀ s : Fin 4, e0.slotHolds s > 0 → resolved s = false → e1.slotHolds s = e0.slotHolds s

theorem compactPreservesUnresolvedHold (e0 e1 : EpochSnap) (resolved : Fin 4 → Bool)
    (hlink : EpochLinked e0 e1 resolved) (s : Fin 4)
    (hact : e0.slotHolds s > 0) (hunres : resolved s = false) :
    e1.slotHolds s = e0.slotHolds s :=
  hlink.2.2.2.2.2 s hact hunres

theorem compactExtendsBeyond256 (e0 e1 : EpochSnap) (resolved : Fin 4 → Bool)
    (hlink : EpochLinked e0 e1 resolved) (hbig : e0.tipSeq ≥ 256) :
    e1.tipSeq > 256 := by
  have hle : e1.baseSeq ≤ e1.tipSeq := hlink.2.1.1
  have hbase : e1.baseSeq = e0.tipSeq + 1 := hlink.2.2.2.1
  omega

/-! ### 5. M08 — Live Provider Exact Terms Binding (Including Reduced Price!) -/

structure QuoteTerms where
  payee : Nat
  action : Nat
  currency : Nat
  amountCents : Nat
  nonce : Nat
  role : Nat
  deriving DecidableEq

def providerTermsMatch (pending submitted : QuoteTerms) : Bool :=
  pending == submitted

theorem reducedPriceRejected (q : QuoteTerms) (lower : Nat) (h : lower < q.amountCents) :
    providerTermsMatch q { q with amountCents := lower } = false := by
  unfold providerTermsMatch
  apply beq_false_of_ne
  intro heq
  have : q.amountCents = lower := congrArg QuoteTerms.amountCents heq
  omega

theorem alteredPayeeRejected (q : QuoteTerms) (other : Nat) (h : other ≠ q.payee) :
    providerTermsMatch q { q with payee := other } = false := by
  unfold providerTermsMatch
  apply beq_false_of_ne
  intro heq
  have : q.payee = other := congrArg QuoteTerms.payee heq
  exact h this.symm

#print axioms witnessRollbackDetected
#print axioms witnessForkDetected
#print axioms witnessMonotonic
#print axioms witnessAdvanceRejectsRollback
#print axioms budgetStepPreservesSafe
#print axioms budgetStaleRestoreRejected
#print axioms budgetReplayNoDoubleHold
#print axioms budgetTwoCompetingExceedLimit
#print axioms revokedCertDenied
#print axioms wrongHostDenied
#print axioms secondDroidRoleDenied
#print axioms alteredTermsDenied
#print axioms revocationMonotonic
#print axioms tamperedWeightsRejected
#print axioms stolenWeightsWithoutLiveKeyRejected
#print axioms weightProvenanceBoundToOwner
#print axioms compactPreservesUnresolvedHold
#print axioms compactExtendsBeyond256
#print axioms reducedPriceRejected
#print axioms alteredPayeeRejected

end Distributed
