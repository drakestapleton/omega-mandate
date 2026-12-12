import Std

/- Both claims are deliberately false. The verification harness must reject both. -/
theorem forgettingAPendingChargeIsSafe :
    (3500 : Nat) + 2400 ≤ 5000 := by decide

theorem acceptingTwiceIsOne :
    (1 : Nat) + 1 ≤ 1 := by decide
