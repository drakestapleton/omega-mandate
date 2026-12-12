import Std

-- Negative compile control. An omitted hold admits the second request erroneously.
def withoutHold (budget used asked : Nat) : Bool := decide (used + asked ≤ budget)
example : withoutHold 4000 0 2400 = false := by decide
