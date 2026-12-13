-- Omega Mandate Gate B: Deliberately broken negative controls.
-- Every proposition below MUST be rejected by Lean 4 as false.

namespace DistributedReject

-- Control 1: Ignoring external witness rollback is NOT safe (seq 1 < stored seq 2 must fail).
def unsafeWitnessAllowsRollback (stored submitted : Nat) : Bool := submitted ≤ stored
theorem rollbackAllowedIsSafe : unsafeWitnessAllowsRollback 2 1 = false := by decide

-- Control 2: Allowing two $30 holds against a $50 limit without shared check is FALSE.
theorem independentBudgetsFit : 3000 + 3000 ≤ 5000 := by decide

-- Control 3: Ignoring host binding allows copied Mac cert (host 2) on Spark (host 1).
def unsafeAcceptWrongHost (certHost _expectedHost : Nat) : Bool := certHost == certHost
theorem wrongHostRefusedByBrokenCheck : unsafeAcceptWrongHost 2 1 = false := by decide

-- Control 4: Dropping an unresolved $24 hold across epoch compaction violates conservation.
theorem droppedHoldConserves : (0 : Nat) = 2400 := by decide

-- Control 5: Accepting a reduced price ($23.99 vs reviewed $24.00) violates exact-terms match.
theorem reducedPriceMatchesExact : (2399 : Nat) = 2400 := by decide

-- Control 6: Ignoring weights_sha256 allows a 1-bit tampered weight file with a valid droid key.
def unsafeAcceptTamperedWeights (certWeights _attestedWeights : Nat) : Bool := certWeights == certWeights
theorem tamperedWeightsRefusedByBrokenCheck : unsafeAcceptTamperedWeights 100 999 = false := by decide

-- Control 7: Checking weights_sha256 alone without live droid Ed25519 challenge-response allows stolen unmodified weights.
def unsafeAcceptStolenWeightsWithoutKey (certWeights attestedWeights : Nat) (_droidSigValid : Bool) : Bool :=
  certWeights == attestedWeights
theorem stolenWeightsWithoutKeyRefusedByBrokenCheck : unsafeAcceptStolenWeightsWithoutKey 100 100 false = false := by decide

-- Control 8: Skipping owner Ed25519 signature allows forged weights_sha256 inside OMDI01.
def unsafeAcceptUnsignedWeightCert (_ownerSigValid : Bool) (certWeights attestedWeights : Nat) : Bool :=
  certWeights == attestedWeights
theorem unsignedWeightCertRefusedByBrokenCheck : unsafeAcceptUnsignedWeightCert false 100 100 = false := by decide

end DistributedReject
