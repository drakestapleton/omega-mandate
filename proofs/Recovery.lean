import Std

/- Formal safety invariants for Omega Mandate Pure-OM-2 Custody, Threshold Recovery,
   Argon2id Vault KDF Floors, and WebAuthn/FIDO2 Passkey Verification.
   Pure constructive and decidable proofs over Nat, Bool, and List. -/

namespace Recovery

/-! ## 1. Shamir k-of-n Threshold Recovery & Revocation Epoch Invariants -/

structure Share where
  x : Nat
  k : Nat
  n : Nat
  epoch : Nat
  rootCommit : Nat
  commitValid : Bool
  deriving DecidableEq

def shareWellFormed (k n minEpoch rootCommit : Nat) (s : Share) : Prop :=
  s.commitValid = true ∧
  1 ≤ s.x ∧ s.x ≤ n ∧
  s.k = k ∧ s.n = n ∧
  minEpoch ≤ s.epoch ∧
  s.rootCommit = rootCommit

def allDistinctX : List Share → Prop
  | [] => True
  | s :: rest => (∀ r ∈ rest, r.x ≠ s.x) ∧ allDistinctX rest

def recoveryAdmitted (k n minEpoch rootCommit : Nat) (shares : List Share) : Prop :=
  2 ≤ k ∧ k ≤ n ∧
  k ≤ shares.length ∧
  allDistinctX shares ∧
  ∀ s ∈ shares, shareWellFormed k n minEpoch rootCommit s

/-- Fewer than k shares can never satisfy the recovery/authorization predicate. -/
theorem belowThresholdRejected {k n minEpoch rc : Nat} {shares : List Share}
    (hlt : shares.length < k) :
    ¬ recoveryAdmitted k n minEpoch rc shares := by
  intro h
  have hge : k ≤ shares.length := h.2.2.1
  omega

/-- Threshold recovery strictly requires k >= 2 and at least 2 shares. -/
theorem thresholdAtLeastTwo {k n minEpoch rc : Nat} {shares : List Share}
    (h : recoveryAdmitted k n minEpoch rc shares) :
    2 ≤ k ∧ 2 ≤ shares.length := by
  have hk := h.1
  have hlen := h.2.2.1
  exact ⟨hk, by omega⟩

/-- Any share with a failed SHA-256 share commitment prevents recovery admission. -/
theorem tamperedShareRejected {k n minEpoch rc : Nat} {shares : List Share}
    {bad : Share} (hmem : bad ∈ shares) (htamp : bad.commitValid = false) :
    ¬ recoveryAdmitted k n minEpoch rc shares := by
  intro h
  have hwf := h.2.2.2.2 bad hmem
  have hv : bad.commitValid = true := hwf.1
  rw [htamp] at hv
  cases hv

/-- Any share from a revoked epoch (epoch < minEpoch) is strictly rejected. -/
theorem revokedEpochShareRejected {k n minEpoch rc : Nat} {shares : List Share}
    {stale : Share} (hmem : stale ∈ shares) (hrev : stale.epoch < minEpoch) :
    ¬ recoveryAdmitted k n minEpoch rc shares := by
  intro h
  have hwf := h.2.2.2.2 stale hmem
  have hep : minEpoch ≤ stale.epoch := hwf.2.2.2.2.2.1
  omega

/-- Advancing minEpoch above a revoked device's epoch permanently rejects its share. -/
theorem epochAdvanceMonotonic {k n e1 e2 rc : Nat} {shares : List Share}
    (hle : e1 ≤ e2) (h : recoveryAdmitted k n e2 rc shares) :
    recoveryAdmitted k n e1 rc shares := by
  refine ⟨h.1, h.2.1, h.2.2.1, h.2.2.2.1, ?_⟩
  intro s hs
  have hwf := h.2.2.2.2 s hs
  exact ⟨hwf.1, hwf.2.1, hwf.2.2.1, hwf.2.2.2.1, hwf.2.2.2.2.1,
         Nat.le_trans hle hwf.2.2.2.2.2.1, hwf.2.2.2.2.2.2⟩

/-- Cross-set share mixing (mismatched rootCommit) is strictly rejected. -/
theorem mismatchedRootCommitRejected {k n minEpoch rc : Nat} {shares : List Share}
    {foreign : Share} (hmem : foreign ∈ shares) (hne : foreign.rootCommit ≠ rc) :
    ¬ recoveryAdmitted k n minEpoch rc shares := by
  intro h
  have hwf := h.2.2.2.2 foreign hmem
  exact hne hwf.2.2.2.2.2.2

/-- Duplicate x-coordinates in the share list are strictly rejected. -/
theorem duplicateXRejected {k n minEpoch rc : Nat} {s1 s2 : Share} {rest : List Share}
    (heq : s1.x = s2.x) :
    ¬ recoveryAdmitted k n minEpoch rc (s1 :: s2 :: rest) := by
  intro h
  have hdist := h.2.2.2.1
  have hne : s2.x ≠ s1.x := hdist.1 s2 (by simp)
  exact hne heq.symm

/-- Share x-coordinate zero (which would expose f(0) = secret directly) is strictly rejected. -/
theorem zeroCoordinateRejected {k n minEpoch rc : Nat} {shares : List Share}
    {z : Share} (hmem : z ∈ shares) (hz : z.x = 0) :
    ¬ recoveryAdmitted k n minEpoch rc shares := by
  intro h
  have hwf := h.2.2.2.2 z hmem
  have hge : 1 ≤ z.x := hwf.2.1
  omega

/-- Adding a fresh valid share with distinct x preserves recovery admission. -/
theorem addValidDistinctSharePreserves {k n minEpoch rc : Nat} {s : Share} {shares : List Share}
    (h : recoveryAdmitted k n minEpoch rc shares)
    (hwf : shareWellFormed k n minEpoch rc s)
    (hfresh : ∀ r ∈ shares, r.x ≠ s.x) :
    recoveryAdmitted k n minEpoch rc (s :: shares) := by
  refine ⟨h.1, h.2.1, ?_, ⟨hfresh, h.2.2.2.1⟩, ?_⟩
  · have hlen := h.2.2.1
    simp
    omega
  · intro x hx
    simp at hx
    cases hx with
    | inl heq => rw [heq]; exact hwf
    | inr hmem => exact h.2.2.2.2 x hmem

/-! ## 2. Argon2id Vault KDF Floor Invariants -/

structure Argon2Params where
  algType : Nat     -- 0=Argon2d, 1=Argon2i, 2=Argon2id
  memKiB : Nat
  passes : Nat
  lanes : Nat
  saltBytes : Nat
  tagBytes : Nat
  deriving DecidableEq

def vaultMinMemKiB : Nat := 65536  -- 64 MiB
def vaultMinPasses : Nat := 3
def vaultMinSalt : Nat := 16

def argon2VaultOk (p : Argon2Params) : Prop :=
  p.algType = 2 ∧
  vaultMinMemKiB ≤ p.memKiB ∧
  vaultMinPasses ≤ p.passes ∧
  1 ≤ p.lanes ∧
  vaultMinSalt ≤ p.saltBytes ∧
  p.tagBytes = 32

/-- Any Argon2 memory below 64 MiB (65536 KiB) is rejected for vault derivation. -/
theorem argon2Below64MiBRejected {p : Argon2Params} (hlt : p.memKiB < 65536) :
    ¬ argon2VaultOk p := by
  intro h
  have hm : 65536 ≤ p.memKiB := h.2.1
  omega

/-- Any Argon2 iteration count below 3 passes is rejected for vault derivation. -/
theorem argon2BelowMinPassesRejected {p : Argon2Params} (hlt : p.passes < 3) :
    ¬ argon2VaultOk p := by
  intro h
  have ht : 3 ≤ p.passes := h.2.2.1
  omega

/-- Non-Argon2id types (e.g. Argon2d=0, Argon2i=1) are rejected by the vault policy. -/
theorem argon2NonIdTypeRejected {p : Argon2Params} (hne : p.algType ≠ 2) :
    ¬ argon2VaultOk p := by
  intro h
  exact hne h.1

/-- Short salts (< 16 bytes) are rejected by the vault policy. -/
theorem argon2ShortSaltRejected {p : Argon2Params} (hlt : p.saltBytes < 16) :
    ¬ argon2VaultOk p := by
  intro h
  have hs : 16 ≤ p.saltBytes := h.2.2.2.2.1
  omega

/-- Strengthening memory or passes preserves vault policy compliance. -/
theorem argon2StrengtheningPreserves {p : Argon2Params} {dm dt : Nat}
    (h : argon2VaultOk p) :
    argon2VaultOk { p with memKiB := p.memKiB + dm, passes := p.passes + dt } := by
  refine ⟨h.1, ?_, ?_, h.2.2.2.1, h.2.2.2.2.1, h.2.2.2.2.2⟩
  · dsimp; have hm := h.2.1; omega
  · dsimp; have ht := h.2.2.1; omega

/-! ## 3. WebAuthn / FIDO2 Passkey Exact-Origin & Monotonic signCount Invariants -/

structure CredentialState where
  rpIdHash : Nat
  expectedOrigin : Nat
  requireUV : Bool
  storedSignCount : Nat
  deriving DecidableEq

structure Assertion where
  rpIdHash : Nat
  origin : Nat
  challenge : Nat
  flagUP : Bool
  flagUV : Bool
  signCount : Nat
  sigValid : Bool
  deriving DecidableEq

def assertionAccepted (st : CredentialState) (expectedChallenge : Nat) (a : Assertion) : Prop :=
  a.rpIdHash = st.rpIdHash ∧
  a.origin = st.expectedOrigin ∧
  a.challenge = expectedChallenge ∧
  a.flagUP = true ∧
  (st.requireUV = true → a.flagUV = true) ∧
  st.storedSignCount < a.signCount ∧
  a.sigValid = true

def advanceCredential (st : CredentialState) (a : Assertion) : CredentialState :=
  { st with storedSignCount := a.signCount }

/-- Any origin mismatch (subdomain hijack or scheme downgrade) is strictly rejected. -/
theorem wrongOriginRejected {st : CredentialState} {ch : Nat} {a : Assertion}
    (hne : a.origin ≠ st.expectedOrigin) :
    ¬ assertionAccepted st ch a := by
  intro h
  exact hne h.2.1

/-- Any RP ID hash mismatch is strictly rejected. -/
theorem wrongRpIdRejected {st : CredentialState} {ch : Nat} {a : Assertion}
    (hne : a.rpIdHash ≠ st.rpIdHash) :
    ¬ assertionAccepted st ch a := by
  intro h
  exact hne h.1

/-- Any tampered or mismatched challenge is strictly rejected. -/
theorem wrongChallengeRejected {st : CredentialState} {ch : Nat} {a : Assertion}
    (hne : a.challenge ≠ ch) :
    ¬ assertionAccepted st ch a := by
  intro h
  exact hne h.2.2.1

/-- Equal or rolled-back signCount (<= storedSignCount) is strictly rejected. -/
theorem staleSignCountRejected {st : CredentialState} {ch : Nat} {a : Assertion}
    (hle : a.signCount ≤ st.storedSignCount) :
    ¬ assertionAccepted st ch a := by
  intro h
  have hlt : st.storedSignCount < a.signCount := h.2.2.2.2.2.1
  omega

/-- Replaying an already-accepted assertion after state advance is unconditionally rejected. -/
theorem replayedAssertionRejected {st : CredentialState} {ch : Nat} {a : Assertion}
    (_hacc : assertionAccepted st ch a) :
    ¬ assertionAccepted (advanceCredential st a) ch a := by
  intro h2
  have hlt : a.signCount < a.signCount := h2.2.2.2.2.2.1
  omega

/-- Missing UV flag when UV is required is strictly rejected. -/
theorem missingUVRejected {st : CredentialState} {ch : Nat} {a : Assertion}
    (hreq : st.requireUV = true) (huv : a.flagUV = false) :
    ¬ assertionAccepted st ch a := by
  intro h
  have h1 : a.flagUV = true := h.2.2.2.2.1 hreq
  rw [huv] at h1
  cases h1

/-- An invalid cryptographic signature is strictly rejected. -/
theorem forgedSignatureRejected {st : CredentialState} {ch : Nat} {a : Assertion}
    (hbad : a.sigValid = false) :
    ¬ assertionAccepted st ch a := by
  intro h
  have hv : a.sigValid = true := h.2.2.2.2.2.2
  rw [hbad] at hv
  cases hv

/-- Accepted assertion strictly increases the credential's stored signCount. -/
theorem acceptedAdvancesSignCount {st : CredentialState} {ch : Nat} {a : Assertion}
    (hacc : assertionAccepted st ch a) :
    st.storedSignCount < (advanceCredential st a).storedSignCount := by
  exact hacc.2.2.2.2.2.1

#print axioms belowThresholdRejected
#print axioms thresholdAtLeastTwo
#print axioms tamperedShareRejected
#print axioms revokedEpochShareRejected
#print axioms epochAdvanceMonotonic
#print axioms mismatchedRootCommitRejected
#print axioms duplicateXRejected
#print axioms zeroCoordinateRejected
#print axioms addValidDistinctSharePreserves
#print axioms argon2Below64MiBRejected
#print axioms argon2BelowMinPassesRejected
#print axioms argon2NonIdTypeRejected
#print axioms argon2ShortSaltRejected
#print axioms argon2StrengtheningPreserves
#print axioms wrongOriginRejected
#print axioms wrongRpIdRejected
#print axioms wrongChallengeRejected
#print axioms staleSignCountRejected
#print axioms replayedAssertionRejected
#print axioms missingUVRejected
#print axioms forgedSignatureRejected
#print axioms acceptedAdvancesSignCount

end Recovery
