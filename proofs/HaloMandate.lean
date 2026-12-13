-- Omega Mandate Gate D (M12 + M13):
-- Formal finite-model safety invariants for independent live Halo Base enforcement,
-- single-use challenge & restart-safe replay rejection, Base scope non-expansion,
-- lost-reply / crash-before-receipt at-most-one lease, and 3-way reconciliation.
-- Zero sorry, zero native_decide, standard core axioms only.

namespace HaloMandate

/-! ### 1. M12 — Closed-Realm Grant, OMPR01 & OMSD01 Prereq Gating -/

structure OwnerGrant where
  realmId : Nat
  occId : Nat
  droidPub : Nat
  issuerPub : Nat
  issuedS : Nat
  expiresS : Nat
  maxLane : Nat
  sigOk : Bool
  deriving DecidableEq

structure OmsdDir where
  issuerPub : Nat
  issuedS : Nat
  expiresS : Nat
  sigOk : Bool
  deriving DecidableEq

def grantPrereqOk (g : OwnerGrant) (d : OmsdDir) (expectedRealm expectedIssuer nowS : Nat) : Bool :=
  g.sigOk &&
  d.sigOk &&
  (g.realmId != 0) &&
  (g.occId != 0) &&
  (g.realmId == expectedRealm) &&
  (g.issuerPub == expectedIssuer) &&
  (d.issuerPub == expectedIssuer) &&
  (g.maxLane == 1) &&
  (g.issuedS ≤ nowS) &&
  (nowS ≤ g.expiresS) &&
  (d.issuedS ≤ nowS) &&
  (nowS ≤ d.expiresS)

theorem wrongRealmGrantRejected (g : OwnerGrant) (d : OmsdDir) (expectedRealm expectedIssuer nowS : Nat)
    (h : g.realmId ≠ expectedRealm) :
    grantPrereqOk g d expectedRealm expectedIssuer nowS = false := by
  unfold grantPrereqOk
  have hne : (g.realmId == expectedRealm) = false := beq_false_of_ne h
  simp [hne]

theorem staleGrantRejected (g : OwnerGrant) (d : OmsdDir) (expectedRealm expectedIssuer nowS : Nat)
    (h : g.expiresS < nowS) :
    grantPrereqOk g d expectedRealm expectedIssuer nowS = false := by
  unfold grantPrereqOk
  have hle : decide (nowS ≤ g.expiresS) = false := decide_eq_false (Nat.not_le_of_gt h)
  simp [hle]

theorem expiredOmsdRejected (g : OwnerGrant) (d : OmsdDir) (expectedRealm expectedIssuer nowS : Nat)
    (h : d.expiresS < nowS) :
    grantPrereqOk g d expectedRealm expectedIssuer nowS = false := by
  unfold grantPrereqOk
  have hle : decide (nowS ≤ d.expiresS) = false := decide_eq_false (Nat.not_le_of_gt h)
  simp [hle]

theorem expressGrantRejected (g : OwnerGrant) (d : OmsdDir) (expectedRealm expectedIssuer nowS : Nat)
    (h : g.maxLane ≠ 1) :
    grantPrereqOk g d expectedRealm expectedIssuer nowS = false := by
  unfold grantPrereqOk
  have hne : (g.maxLane == 1) = false := beq_false_of_ne h
  simp [hne]

theorem wrongIssuerGrantRejected (g : OwnerGrant) (d : OmsdDir) (expectedRealm expectedIssuer nowS : Nat)
    (h : g.issuerPub ≠ expectedIssuer) :
    grantPrereqOk g d expectedRealm expectedIssuer nowS = false := by
  unfold grantPrereqOk
  have hne : (g.issuerPub == expectedIssuer) = false := beq_false_of_ne h
  simp [hne]

/-! ### 2. M12 — Altered Challenge & Restart-Safe Single-Use Nonce Replay Rejection -/

structure ChallengeFrame where
  droidPub : Nat
  nonce : Nat
  issuedS : Nat
  expiresS : Nat
  sigMatchesOrig : Bool
  deriving DecidableEq

def challengeAccept (orig recv : ChallengeFrame) (nowS : Nat) : Bool :=
  recv.sigMatchesOrig &&
  (recv.droidPub == orig.droidPub) &&
  (recv.nonce == orig.nonce) &&
  (recv.issuedS ≤ recv.expiresS) &&
  (nowS ≤ recv.expiresS + 30)

theorem alteredChallengeSigRejected (orig recv : ChallengeFrame) (nowS : Nat)
    (h : recv.sigMatchesOrig = false) :
    challengeAccept orig recv nowS = false := by
  simp [challengeAccept, h]

theorem alteredChallengeNonceRejected (orig recv : ChallengeFrame) (nowS : Nat)
    (h : recv.nonce ≠ orig.nonce) :
    challengeAccept orig recv nowS = false := by
  unfold challengeAccept
  have hne : (recv.nonce == orig.nonce) = false := beq_false_of_ne h
  simp [hne]

structure IssuerNonceEntry where
  droidPub : Nat
  nonce : Nat
  seen : Bool
  deriving DecidableEq

structure DurableIssuer where
  nonces : List IssuerNonceEntry
  leaseCount : Nat

def nonceConsumed (di : DurableIssuer) (dpk nc : Nat) : Bool :=
  di.nonces.any (fun e => (e.droidPub == dpk) && (e.nonce == nc) && e.seen)

def issuerSubmit (di : DurableIssuer) (dpk nc : Nat) : DurableIssuer × Bool :=
  if nonceConsumed di dpk nc then
    (di, false)
  else
    ({ nonces := { droidPub := dpk, nonce := nc, seen := true } :: di.nonces,
       leaseCount := di.leaseCount + 1 }, true)

/-- Reloading durable state.tsv.nonces across daemon restart preserves exact nonce table. -/
def issuerRestart (di : DurableIssuer) : DurableIssuer := di

theorem restartPreservesConsumedNonce (di : DurableIssuer) (dpk nc : Nat) :
    nonceConsumed (issuerRestart di) dpk nc = nonceConsumed di dpk nc := rfl

theorem consumedNonceReplayRejectedAfterRestart (di : DurableIssuer) (dpk nc : Nat)
    (h : nonceConsumed di dpk nc = false) :
    let di1 := (issuerSubmit di dpk nc).1
    let di2 := issuerRestart di1
    issuerSubmit di2 dpk nc = (di2, false) := by
  dsimp only
  have h1 : (issuerSubmit di dpk nc).1 =
      { nonces := { droidPub := dpk, nonce := nc, seen := true } :: di.nonces,
        leaseCount := di.leaseCount + 1 } := by
    unfold issuerSubmit
    rw [h]
    rfl
  rw [h1]
  have hseen : nonceConsumed (issuerRestart
      { nonces := { droidPub := dpk, nonce := nc, seen := true } :: di.nonces,
        leaseCount := di.leaseCount + 1 }) dpk nc = true := by
    simp [issuerRestart, nonceConsumed]
  unfold issuerSubmit
  rw [hseen]
  rfl

/-! ### 3. M12 — Anti-Self-Escalation & Strict Base-Only Lease Non-Expansion -/

structure Lease where
  droidPub : Nat
  issuerPub : Nat
  lane : Nat
  quotaMib : Nat
  turingUb : Nat
  strikes : Nat
  quarantined : Nat
  sigOk : Bool
  deriving DecidableEq

/-- Hardened omega-halo-enroll ignores client-declared omrcFlag and deltaUb when server verifiedCredits = 0. -/
def issuerEvalBaseOnly (dpk ipk : Nat) (verifiedCredits : Nat)
    (_clientOmrcFlag : Bool) (_clientDeltaUb : Nat) : Lease :=
  let ub := verifiedCredits
  let lane := if ub ≥ 1000000 then 2 else 1
  let quota := 5120 + (ub / 1000000) * 256
  { droidPub := dpk, issuerPub := ipk, lane := lane, quotaMib := quota,
    turingUb := ub, strikes := 0, quarantined := 0, sigOk := true }

def adapterAcceptsBaseLease (l : Lease) (expectedDroid expectedIssuer : Nat) : Bool :=
  l.sigOk &&
  (l.droidPub == expectedDroid) &&
  (l.issuerPub == expectedIssuer) &&
  (l.lane == 1) &&
  (l.quotaMib == 5120) &&
  (l.turingUb == 0) &&
  (l.strikes == 0) &&
  (l.quarantined == 0)

theorem clientSelfEscalationBoundedToBase (dpk ipk : Nat) (clientFlag : Bool) (clientDelta : Nat) :
    let l := issuerEvalBaseOnly dpk ipk 0 clientFlag clientDelta
    l.lane = 1 ∧ l.quotaMib = 5120 ∧ l.turingUb = 0 := by
  simp [issuerEvalBaseOnly]

theorem expressLeaseRejectedByBaseAdapter (l : Lease) (dpk ipk : Nat) (h : l.lane ≠ 1) :
    adapterAcceptsBaseLease l dpk ipk = false := by
  unfold adapterAcceptsBaseLease
  have hne : (l.lane == 1) = false := beq_false_of_ne h
  simp [hne]

theorem quarantinedLeaseRejected (l : Lease) (dpk ipk : Nat) (h : l.quarantined ≠ 0) :
    adapterAcceptsBaseLease l dpk ipk = false := by
  unfold adapterAcceptsBaseLease
  have hne : (l.quarantined == 0) = false := beq_false_of_ne h
  simp [hne]

/-! ### 4. M12/M13 — Broker Hold Preservation, Lost-Reply & Crash-Before-Receipt At-Most-One Lease -/

inductive BrokerPhase where
  | empty
  | hold
  | dispatched
  | admitted
  | reconciledConsumed
  deriving DecidableEq

structure BrokerJournal where
  realmId : Nat
  occId : Nat
  phase : BrokerPhase
  droidPub : Nat
  issuerPub : Nat
  chalNonce : Nat
  leaseLane : Nat
  leaseQuotaMib : Nat
  leaseTuringUb : Nat
  bytesTotal : Nat
  sealOk : Bool
  deriving DecidableEq

def brokerCanPrepare (p : BrokerPhase) : Bool :=
  match p with
  | .empty => true
  | .hold => true
  | .dispatched => false
  | .admitted => false
  | .reconciledConsumed => false

theorem dispatchedHoldBlocksRePrepare : brokerCanPrepare .dispatched = false := rfl

theorem admittedHoldBlocksRePrepare : brokerCanPrepare .admitted = false := rfl

/-- Recovering a dispatched occurrence after lost reply or crash-before-receipt
    updates only broker state from dispatched -> admitted without incrementing issuer lease count. -/
def brokerRecoverDispatched (j : BrokerJournal) (di : DurableIssuer) (l : Lease) :
    BrokerJournal × DurableIssuer × Bool :=
  if j.sealOk && (j.phase == .dispatched) &&
     nonceConsumed di j.droidPub j.chalNonce &&
     (di.leaseCount == 1) &&
     adapterAcceptsBaseLease l j.droidPub j.issuerPub then
    ({ j with phase := .admitted, leaseLane := l.lane,
              leaseQuotaMib := l.quotaMib, leaseTuringUb := l.turingUb },
     di, true)
  else
    (j, di, false)

theorem lostReplyReconcilesAtMostOneLease (j : BrokerJournal) (di : DurableIssuer) (l : Lease)
    (h1 : di.leaseCount ≤ 1) :
    (brokerRecoverDispatched j di l).2.1.leaseCount ≤ 1 := by
  unfold brokerRecoverDispatched
  split <;> exact h1

theorem crashBeforeReceiptNeverMintsSecondLease (j : BrokerJournal) (di : DurableIssuer) (l : Lease) :
    (brokerRecoverDispatched j di l).2.1 = di := by
  unfold brokerRecoverDispatched
  split <;> rfl

/-! ### 5. M13 — Independent 3-Way Owner / Broker / Issuer Reconciliation -/

structure OmcrReceipt where
  droidPub : Nat
  exitPub : Nat
  bytesIn : Nat
  bytesOut : Nat
  totalBytes : Nat
  quotaBytes : Nat
  sigOk : Bool
  deriving DecidableEq

def omcrValid (r : OmcrReceipt) (dpk epk : Nat) : Bool :=
  r.sigOk &&
  (r.droidPub == dpk) &&
  (r.exitPub == epk) &&
  (0 < r.bytesIn) &&
  (0 < r.bytesOut) &&
  (r.bytesIn + r.bytesOut == r.totalBytes) &&
  (r.quotaBytes == 0 || r.totalBytes ≤ r.quotaBytes)

structure IssuerLedgerView where
  rowCount : Nat
  consumedNonceCount : Nat
  droidPub : Nat
  chalNonce : Nat
  lane : Nat
  turingUb : Nat
  strikes : Nat
  quarantined : Nat
  omcr : OmcrReceipt
  deriving DecidableEq

def reconcile3Ok (expectedRealm exitPub : Nat) (g : OwnerGrant) (j : BrokerJournal)
    (l : Lease) (brokerOmcr : OmcrReceipt) (iss : IssuerLedgerView) : Bool :=
  g.sigOk &&
  (g.realmId == expectedRealm) && (g.realmId != 0) && (g.maxLane == 1) &&
  j.sealOk && (j.phase == .reconciledConsumed) &&
  (j.realmId == g.realmId) && (j.occId == g.occId) &&
  (j.droidPub == g.droidPub) && (j.issuerPub == g.issuerPub) &&
  adapterAcceptsBaseLease l g.droidPub g.issuerPub &&
  (j.leaseLane == l.lane) && (j.leaseQuotaMib == l.quotaMib) && (j.leaseTuringUb == l.turingUb) &&
  omcrValid brokerOmcr g.droidPub exitPub &&
  (j.bytesTotal == brokerOmcr.totalBytes) &&
  (brokerOmcr == iss.omcr) &&
  (iss.rowCount == 1) &&
  (iss.consumedNonceCount == 1) &&
  (iss.droidPub == g.droidPub) &&
  (iss.chalNonce == j.chalNonce) &&
  (iss.lane == 1) && (iss.turingUb == 0) && (iss.strikes == 0) && (iss.quarantined == 0)

theorem reconcile3ImpliesUniqueBaseLease (expectedRealm exitPub : Nat) (g : OwnerGrant)
    (j : BrokerJournal) (l : Lease) (brokerOmcr : OmcrReceipt) (iss : IssuerLedgerView)
    (h : reconcile3Ok expectedRealm exitPub g j l brokerOmcr iss = true) :
    iss.rowCount = 1 ∧ iss.consumedNonceCount = 1 ∧ l.lane = 1 ∧ l.quotaMib = 5120 ∧
    l.turingUb = 0 ∧ brokerOmcr = iss.omcr ∧ j.realmId = expectedRealm := by
  unfold reconcile3Ok adapterAcceptsBaseLease at h
  simp only [Bool.and_eq_true, beq_iff_eq] at h
  simp_all

theorem reconcile3RejectsExtraLease (expectedRealm exitPub : Nat) (g : OwnerGrant)
    (j : BrokerJournal) (l : Lease) (brokerOmcr : OmcrReceipt) (iss : IssuerLedgerView)
    (h : iss.rowCount ≠ 1) :
    reconcile3Ok expectedRealm exitPub g j l brokerOmcr iss = false := by
  unfold reconcile3Ok
  have hne : (iss.rowCount == 1) = false := beq_false_of_ne h
  simp [hne]

theorem reconcile3RejectsOmcrDivergence (expectedRealm exitPub : Nat) (g : OwnerGrant)
    (j : BrokerJournal) (l : Lease) (brokerOmcr : OmcrReceipt) (iss : IssuerLedgerView)
    (h : brokerOmcr ≠ iss.omcr) :
    reconcile3Ok expectedRealm exitPub g j l brokerOmcr iss = false := by
  unfold reconcile3Ok
  have hne : (brokerOmcr == iss.omcr) = false := beq_false_of_ne h
  simp [hne]

theorem reconcile3RejectsCrossRealm (expectedRealm exitPub : Nat) (g : OwnerGrant)
    (j : BrokerJournal) (l : Lease) (brokerOmcr : OmcrReceipt) (iss : IssuerLedgerView)
    (h : j.realmId ≠ g.realmId) :
    reconcile3Ok expectedRealm exitPub g j l brokerOmcr iss = false := by
  unfold reconcile3Ok
  have hne : (j.realmId == g.realmId) = false := beq_false_of_ne h
  simp [hne]

theorem reconcile3RejectsMeterOverflow (expectedRealm exitPub : Nat) (g : OwnerGrant)
    (j : BrokerJournal) (l : Lease) (brokerOmcr : OmcrReceipt) (iss : IssuerLedgerView)
    (h : brokerOmcr.bytesIn + brokerOmcr.bytesOut ≠ brokerOmcr.totalBytes) :
    reconcile3Ok expectedRealm exitPub g j l brokerOmcr iss = false := by
  unfold reconcile3Ok omcrValid
  have hne : (brokerOmcr.bytesIn + brokerOmcr.bytesOut == brokerOmcr.totalBytes) = false := beq_false_of_ne h
  simp [hne]

#print axioms wrongRealmGrantRejected
#print axioms staleGrantRejected
#print axioms expiredOmsdRejected
#print axioms expressGrantRejected
#print axioms wrongIssuerGrantRejected
#print axioms alteredChallengeSigRejected
#print axioms alteredChallengeNonceRejected
#print axioms restartPreservesConsumedNonce
#print axioms consumedNonceReplayRejectedAfterRestart
#print axioms clientSelfEscalationBoundedToBase
#print axioms expressLeaseRejectedByBaseAdapter
#print axioms quarantinedLeaseRejected
#print axioms dispatchedHoldBlocksRePrepare
#print axioms admittedHoldBlocksRePrepare
#print axioms lostReplyReconcilesAtMostOneLease
#print axioms crashBeforeReceiptNeverMintsSecondLease
#print axioms reconcile3ImpliesUniqueBaseLease
#print axioms reconcile3RejectsExtraLease
#print axioms reconcile3RejectsOmcrDivergence
#print axioms reconcile3RejectsCrossRealm
#print axioms reconcile3RejectsMeterOverflow

end HaloMandate
