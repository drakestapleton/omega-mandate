import Std

/- These deliberately weakened rules must fail their stated safety claims. -/
def nextCount (sent : Nat) (marker : Bool) : Nat :=
  if marker then sent else sent + 1

theorem discardingAMarkerIsSafe : nextCount 1 false ≤ 1 := by decide

def requestAgain (prior : Nat) (pending : Bool) : Nat :=
  if pending then prior else prior + 1

theorem forgettingADeclineIsSafe : requestAgain 1 false ≤ 1 := by decide

def unsafeAnswer (isOwner : Bool) (same : Bool) := isOwner || same

theorem matchingDetailsAloneProtectTheOwner :
    unsafeAnswer false true = false := by decide
