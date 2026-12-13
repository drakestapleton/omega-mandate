-- Omega Mandate Gate D: Deliberately broken negative controls.
-- Every proposition below MUST be rejected by Lean 4 as false.

namespace HaloMandateReject

-- Control 1: Ignoring realm pin admits cross-realm 99999 into closed realm 42001.
def unsafeIgnoreRealm (_grantRealm _expectedRealm : Nat) : Bool := true
theorem brokenWrongRealmRejected : unsafeIgnoreRealm 99999 42001 = false := by decide

-- Control 2: Volatile in-memory nonce table wiped on issuer restart allows exact replay.
def unsafeRestartWipesNonces (_consumedBeforeRestart : Bool) : Bool := false
theorem brokenRestartBlocksReplay : unsafeRestartWipesNonces true = true := by decide

-- Control 3: Trusting client-declared delta_ub=1e12 escalates lane to Express (2 != 1).
def unsafeClientEscalatedLane (clientDeltaUb : Nat) : Nat :=
  if clientDeltaUb ≥ 1000000 then 2 else 1
theorem brokenSelfEscalationStaysBase : unsafeClientEscalatedLane 1000000000000 = 1 := by decide

-- Control 4: Retrying lost SUBMIT_RESP without broker hold mints 2 leases (> 1).
theorem brokenLostReplyAtMostOne : (1 + 1 : Nat) ≤ 1 := by decide

-- Control 5: Ignoring issuer row count reconciles an extra rogue lease (rowCount=2).
def unsafeIgnoreRowCount (_rowCount : Nat) : Bool := true
theorem brokenExtraLeaseRejected : unsafeIgnoreRowCount 2 = false := by decide

-- Control 6: Ignoring broker vs issuer OMCR01 equality accepts 1-byte tampered receipt.
def unsafeIgnoreOmcrDiff (_brokerBytes _issuerBytes : Nat) : Bool := true
theorem brokenTamperedOmcrRejected : unsafeIgnoreOmcrDiff 3661 3662 = false := by decide

end HaloMandateReject
