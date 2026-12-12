import Std

/- Standalone abstract model of one Mandate occurrence.
   Equality of the complete projection models md_gate, md_review and actbind.
   Authentication of the owner, service and droid, and serial execution, are
   assumptions. A receipt observation cannot mint a new occurrence. -/
namespace Mandate

structure Request where
  terms : List Nat
  total : Nat
  deriving DecidableEq

structure Rule where
  terms : List Nat
  live : Bool
  boundedRoute : Bool
  paused : Bool
  recovering : Bool
  ceiling : Nat
  reviewNumber : Nat
  deriving DecidableEq

inductive Decision where
  | reject
  | review
  | submit
  deriving DecidableEq

-- The projection includes the operation, audience, droid, payee, resource,
-- facts, additions, currency, generation and normalized provider quote.
def check (r : Rule) (x : Request) (approval : Option (Nat × Request)) : Decision :=
  if r.live = true ∧ r.paused = false ∧ r.recovering = false ∧ r.boundedRoute = true ∧
     x.terms = r.terms ∧ 0 < x.total ∧ x.total ≤ 4000 then
    if (x.total ≤ r.ceiling ∧ approval = none) ∨
       (r.ceiling < x.total ∧ approval = some (r.reviewNumber, x)) then
      .submit
    else .review
  else .reject

theorem submit_bound (r : Rule) (x : Request) (a : Option (Nat × Request))
    (h : check r x a = .submit) :
    r.live = true ∧ r.paused = false ∧ r.recovering = false ∧ r.boundedRoute = true ∧
    x.terms = r.terms ∧ 0 < x.total ∧ x.total ≤ 4000 := by
  unfold check at h
  split at h
  · assumption
  · contradiction

theorem exact_above_limit (r : Rule) (x : Request) (a : Option (Nat × Request))
    (over : r.ceiling < x.total) (h : check r x a = .submit) :
    a = some (r.reviewNumber, x) := by
  unfold check at h
  split at h
  · split at h
    · rename_i choice
      exact (choice.resolve_left (fun under => Nat.not_le.mpr over under.1)).2
    · contradiction
  · contradiction

theorem altered_review_rejected (r : Rule) (x displayed : Request) (n : Nat)
    (altered : n ≠ r.reviewNumber ∨ displayed ≠ x) :
    check r x (some (n, displayed)) ≠ .submit := by
  intro h
  have eq : (n, displayed) = (r.reviewNumber, x) := by
    unfold check at h
    split at h
    · split at h
      · rename_i choice
        exact Option.some.inj (choice.resolve_left (fun under => by cases under.2)).2
      · contradiction
    · contradiction
  cases altered with
  | inl hn => exact hn (congrArg Prod.fst eq)
  | inr hx => exact hx (congrArg Prod.snd eq)

theorem no_session (r : Rule) (x : Request) (a : Option (Nat × Request))
    (full : r.boundedRoute = false) : check r x a ≠ .submit := by
  intro h
  have grant := (submit_bound r x a h).2.2.2.1
  simp [full] at grant

theorem paused_refuses (r : Rule) (x : Request) (a : Option (Nat × Request))
    (stop : r.paused = true ∨ r.recovering = true) : check r x a ≠ .submit := by
  intro h
  have bound := submit_bound r x a h
  cases stop with
  | inl hp => simp [hp] at bound
  | inr hr => simp [hr] at bound

-- The membership adapter projects the entire set of facts, never a substring.
inductive Fact where
  | active | name | address
  deriving DecidableEq

def permitClaim (actor audience fee : Nat) (data : List Fact) : Bool :=
  decide (actor = 302 ∧ audience = 502 ∧ fee = 0 ∧ data = [.active])

theorem only_membership (actor audience fee : Nat) (data : List Fact)
    (h : permitClaim actor audience fee data = true) :
    actor = 302 ∧ audience = 502 ∧ fee = 0 ∧
      Fact.name ∉ data ∧ Fact.address ∉ data := by
  simp only [permitClaim, decide_eq_true_eq] at h
  rcases h with ⟨ha, hb, hf, rfl⟩
  simp [ha, hb, hf]

-- No UI reset event exists inside one occurrence. Resolve, stop, and restore
-- can change its reported result but can never clear the attempt count.
inductive Event where
  | send
  | report (verifiedMatch : Bool)
  | stop
  | restore
  | regrant
  | loseReply
  deriving DecidableEq

structure Life where
  count : Nat
  allowed : Bool
  unresolved : Bool
  deriving DecidableEq

def step (s : Life) (e : Event) : Life :=
  match e with
  | .send => if s.count = 0 ∧ s.allowed = true then
      {s with count := s.count + 1, unresolved := true} else s
  | .report yes => if yes then {s with unresolved := false} else s
  | .stop | .restore => {s with allowed := false}
  | .regrant => {s with allowed := true}
  | .loseReply => s

theorem count_sticky (s : Life) (events : List Event) (used : s.count = 1) :
    (events.foldl step s).count = 1 := by
  induction events generalizing s with
  | nil => exact used
  | cons e more ih =>
    apply ih
    cases e with
    | report b => cases b <;> simp [step, used]
    | _ => simp [step, used]

theorem at_most_one (s : Life) (events : List Event) (initial : s.count ≤ 1) :
    (events.foldl step s).count ≤ 1 := by
  induction events generalizing s with
  | nil => exact initial
  | cons e more ih =>
    apply ih
    cases e with
    | send => simp only [step]; split <;> simp_all
    | report b => cases b <;> simpa [step]
    | _ => simpa [step]

theorem wrong_receipt (s : Life) : step s (.report false) = s := by
  rfl

theorem owner_only_restore (s : Life) :
    (step s .restore).allowed = false ∧ (step s .restore).count = s.count := by
  exact ⟨rfl, rfl⟩

-- This is the one-stock projection of rv_room plus rv_reserve.
-- A hold is counted until a trusted terminal result resolves the exposure.
def reserve (budget used pending request : Nat) : Bool :=
  decide (request ≤ budget - (used + pending))

theorem no_double_spend (budget used pending request : Nat)
    (valid : used + pending ≤ budget)
    (admit : reserve budget used pending request = true) :
    used + pending + request ≤ budget := by
  simp [reserve] at admit
  omega

theorem either_order_safe (budget a b : Nat)
    (accept : (a ≤ budget ∧ reserve budget 0 a b = true) ∨
              (b ≤ budget ∧ reserve budget 0 b a = true)) :
    a + b ≤ budget := by
  simp [reserve] at accept
  omega

-- Non-vacuity. Each weakened design admits an explicit bad example.
def weakReview (saved proposed : Request) : Bool :=
  decide (saved.terms = proposed.terms)

theorem price_swap_control :
    weakReview ⟨[1,7], 3500⟩ ⟨[1,7], 3600⟩ = true ∧
    (⟨[1,7], 3500⟩ : Request) ≠ ⟨[1,7], 3600⟩ := by decide

def weakReserve (budget used request : Nat) : Bool := decide (used + request ≤ budget)

theorem lost_reply_control :
    weakReserve 4000 0 2400 = true ∧ reserve 4000 0 2400 2400 = false ∧
    4000 < (2400 : Nat) + 2400 := by decide

theorem within_is_usable :
    check ⟨[1,7], true, true, false, false, 3000, 1⟩ ⟨[1,7], 2400⟩ none = .submit := by decide

theorem exception_is_usable :
    check ⟨[1,7], true, true, false, false, 3000, 1⟩ ⟨[1,7], 3500⟩
      (some (1, ⟨[1,7], 3500⟩)) = .submit := by decide

#print axioms submit_bound
#print axioms exact_above_limit
#print axioms altered_review_rejected
#print axioms no_session
#print axioms paused_refuses
#print axioms only_membership
#print axioms count_sticky
#print axioms at_most_one
#print axioms wrong_receipt
#print axioms owner_only_restore
#print axioms no_double_spend
#print axioms either_order_safe
#print axioms price_swap_control
#print axioms lost_reply_control
#print axioms within_is_usable
#print axioms exception_is_usable
end Mandate
