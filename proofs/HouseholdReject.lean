-- Omega Mandate Gate F & Gate G: Deliberately broken negative controls.
-- Every proposition below MUST be rejected by Lean 4 as false.

namespace HouseholdReject

-- Control 1: Accepting extra attributes (attrCount = 2) violates single-fact disclosure.
theorem extraAttrIsSingleFact : (2 : Nat) = 1 := by decide

-- Control 2: Treating ACCEPTED (2) as SETTLED (3) violates acceptance/settlement separation.
theorem acceptedEqualsSettled : (2 : Nat) = 3 := by decide

-- Control 3: Allowing subtotal + tax + fee != total (2000 + 250 + 150 = 2400 vs 2399) is FALSE.
theorem reducedTotalMatchesComponents : (2000 + 250 + 150 : Nat) = 2399 := by decide

-- Control 4: Allowing the same signer twice (id 0 == id 0) to satisfy 2-of-n quorum is FALSE.
def unsafeDupQuorum (id1 id2 : Nat) : Bool := id1 == id2
theorem sameSignerIsDistinct : unsafeDupQuorum 0 0 = false := by decide

-- Control 5: Allowing a removed member (active = false) to approve is FALSE.
theorem inactiveMemberCanApprove : false = true := by decide

-- Control 6: Allowing a 3rd recurring charge under window cap 2 (3 <= 2) is FALSE.
theorem thirdRenewalFitsCap2 : (3 : Nat) ≤ 2 := by decide

end HouseholdReject
