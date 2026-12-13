import Std

/- Deliberately broken models for Recovery & Custody negative controls.
   Every single claim below MUST be rejected by Lean 4 with `is false`. -/

/-- Broken Model 1: Allowing k-1 (2 of 3) shares to recover a 3-of-5 vault. -/
theorem brokenBelowThresholdRecoveryIsSafe :
    (2 : Nat) ≥ 3 := by decide

/-- Broken Model 2: Accepting a stale share from revoked epoch 41 when minEpoch is 42. -/
theorem brokenRevokedEpochShareIsValid :
    (42 : Nat) ≤ 41 := by decide

/-- Broken Model 3: Allowing duplicate share x-coordinates (x=1, x=1) to count as distinct. -/
theorem brokenDuplicateShareIsDistinct :
    ((1 : Nat) ≠ 1) := by decide

/-- Broken Model 4: Weakening Argon2id vault memory below 64 MiB (16 MiB = 16384 KiB). -/
theorem brokenWeakArgon2MemoryMeetsFloor :
    (65536 : Nat) ≤ 16384 := by decide

/-- Broken Model 5: Accepting a replayed WebAuthn signCount (2 <= 2) as strictly monotonic. -/
theorem brokenReplayedSignCountIsStrict :
    (2 : Nat) < 2 := by decide

/-- Broken Model 6: Treating a forged subdomain origin as exact-equal to the expected origin. -/
theorem brokenWrongOriginMatchesExact :
    ("https://mandate.example.evil" = "https://mandate.example") := by decide
