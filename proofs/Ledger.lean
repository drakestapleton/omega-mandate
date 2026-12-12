import Std

/- A mathematical specification for the private exercise. Natural numbers model
   nonnegative cents and valid revisions. An authoritative serialized winner
   per revision, correctly classified actors and verified evidence are assumptions.
   This proof does not model machine code, storage media or cryptography. -/
namespace Pilot

structure Pool where
  cap : Nat
  committed : Nat
  held : Nat

def Safe (p : Pool) := p.committed + p.held ≤ p.cap

def room (p : Pool) := p.cap - p.committed - p.held

inductive Move : Pool → Pool → Prop where
  | reserve (p : Pool) (a : Nat) (fits : a ≤ room p) :
    Move p {p with held := p.held + a}
  | confirm (p : Pool) (a : Nat) (existsHold : a ≤ p.held) :
    Move p {p with committed := p.committed + a, held := p.held - a}
  | refused (p : Pool) (a : Nat) (existsHold : a ≤ p.held) :
    Move p {p with held := p.held - a}
  | unchanged (p : Pool) : Move p p

theorem moveSafe {p q : Pool} (h : Safe p) (m : Move p q) : Safe q := by
  cases m <;> simp only [Safe, room] at * <;> omega

inductive History : Pool → Pool → Prop where
  | empty (p : Pool) : History p p
  | extend {p q r : Pool} (prior : History p q) (step : Move q r) : History p r

theorem everyPrefixSafe {p q : Pool} (h : History p q) (start : Safe p) : Safe q := by
  induction h with
  | empty => exact start
  | extend _ m ih => exact moveSafe ih m

theorem confirmedConserves (p : Pool) (a : Nat) (h : a ≤ p.held) :
    p.committed + a + (p.held - a) = p.committed + p.held := by omega

theorem twoSerialRequests (p : Pool) (a b : Nat) (h : Safe p)
    (h₁ : a ≤ room p) (h₂ : b ≤ room {p with held := p.held + a}) :
    p.committed + p.held + a + b ≤ p.cap := by
  simp only [Safe, room] at *
  omega

theorem displayedExposure (p : Pool) (a b : Nat) (h : Safe p) :
    p.committed + p.held + min (a + b) (room p) ≤ p.cap := by
  have hmin := Nat.min_le_right (a + b) (room p)
  unfold Safe at h
  unfold room at *
  omega

theorem withdrawnFundsAreNotFree {p : Pool} (a : Nat)
    (hold : a ≤ p.held) (h : Safe p) :
    room {p with committed := p.committed + a, held := p.held - a} = room p := by
  simp only [Safe, room] at *
  omega

/- One slot represents one occurrence. Exit from a terminal state, changes to
   an already final service decision and new sends from Unknown are omitted
   on purpose. They have no successful transition in the implementation. -/
inductive Phase where
  | idle | review | held | unknown | confirmed | refused
  deriving DecidableEq

inductive Outcome where
  | none | accepted | rejected
  deriving DecidableEq

structure Job where
  phase : Phase
  effect : Outcome
  count : Nat
  deriving DecidableEq

def Open (j : Job) := j.phase = .held ∨ j.phase = .unknown
def Final (j : Job) := j.phase = .confirmed ∨ j.phase = .refused

def Well (j : Job) :=
  (j.effect = .accepted → j.count = 1) ∧
  (j.effect ≠ .accepted → j.count = 0)

inductive JobStep : Job → Job → Prop where
  | prepare (j : Job) (h : j.phase = .idle ∨ j.phase = .review)
      (toPhase : Phase) (t : toPhase = .idle ∨ toPhase = .review ∨ toPhase = .held) :
    JobStep j {j with phase := toPhase}
  | accept (j : Job) (h : j.phase = .held) (fresh : j.effect = .none) :
    JobStep j {j with effect := .accepted, count := j.count + 1}
  | reject (j : Job) (h : Open j) (fresh : j.effect = .none) :
    JobStep j {j with effect := .rejected}
  | lost (j : Job) (h : j.phase = .held) : JobStep j {j with phase := .unknown}
  | observeYes (j : Job) (h : Open j) (v : j.effect = .accepted) :
    JobStep j {j with phase := .confirmed}
  | observeNo (j : Job) (h : Open j) (v : j.effect = .rejected) :
    JobStep j {j with phase := .refused}
  | unchanged (j : Job) : JobStep j j

theorem jobSafe {j k : Job} (w : Well j) (m : JobStep j k) : Well k := by
  cases m with
  | accept _ f => simpa [Well, f] using w
  | reject _ f => simpa [Well, f] using w
  | _ => exact w

inductive Jobs : Job → Job → Prop where
  | empty (p : Job) : Jobs p p
  | add {p q r : Job} (prior : Jobs p q) (step : JobStep q r) : Jobs p r

theorem traceSafe {j k : Job} (w : Well j) (t : Jobs j k) : Well k := by
  induction t with
  | empty => exact w
  | add _ m ih => exact jobSafe ih m

theorem atMostOnce {j k : Job} (w : Well j) (t : Jobs j k) : k.count ≤ 1 := by
  have z := traceSafe w t
  by_cases h : k.effect = .accepted
  · exact Nat.le_of_eq (z.1 h)
  · rw [z.2 h]
    omega

theorem unknownCannotAccept {j k : Job} (m : JobStep j k) (h : j.phase = .unknown) :
    k.count = j.count ∧ k.phase ≠ .held := by
  cases m <;> simp_all

theorem noEvidenceKeepsHold {j k : Job} (m : JobStep j k)
    (h : j.phase = .unknown) (noAnswer : j.effect = .none) : k.phase = .unknown := by
  cases m <;> simp_all

theorem closedStaysClosed {j k : Job} (m : JobStep j k) (h : Final j) : k = j := by
  cases m <;> simp_all [Final, Open] <;> grind

theorem confirmedRequiresService {j k : Job} (m : JobStep j k)
    (openBefore : Open j) (confirmed : k.phase = .confirmed) :
    j.effect = .accepted := by
  cases m <;> simp_all [Open] <;> grind

theorem releasedRequiresService {j k : Job} (m : JobStep j k)
    (openBefore : Open j) (released : k.phase = .refused) :
    j.effect = .rejected := by
  cases m <;> simp_all [Open] <;> grind

/- Authority checks on the canonical 32-word terms, after the status prefix
   has been normalized. Reference and live generation are independent checks. -/
structure Review where
  words : Fin 32 → Nat
  number : Nat
  generation : Nat

def Approved (saved candidate : Review) (generation : Nat) :=
  saved.words = candidate.words ∧ saved.number = candidate.number ∧
  saved.generation = candidate.generation ∧ saved.generation = generation

theorem changedWordDenied (r s : Review) (g : Nat) (i : Fin 32)
    (change : r.words i ≠ s.words i) : ¬ Approved r s g := by
  intro h
  exact change (congrFun h.1 i)

theorem staleReviewDenied (r s : Review) (g : Nat) (changed : r.number ≠ s.number) :
    ¬ Approved r s g := fun h => changed h.2.1

theorem withdrawnDenied (r s : Review) (g : Nat) (changed : r.generation ≠ g) :
    ¬ Approved r s g := fun h => changed h.2.2.2

/-- Abstract authority after the mandated recovery sequence.
    The old generation is retired for every slot, even an idle one. -/
structure Access where
  generation : Nat
  granted : Bool
  paused : Bool

def suspend (a : Access) (loss : Bool) : Access :=
  ⟨a.generation + 1, if loss then false else a.granted, true⟩
def resume (a : Access) : Access := {a with paused := false}
def live (a : Access) (g : Nat) := a.generation = g ∧ a.granted = true ∧ a.paused = false

theorem pauseStopsAcceptance (a : Access) (lost : Bool) (g : Nat) :
    ¬ live (suspend a lost) g := by simp [live, suspend]

theorem resumeNeverReplays (a : Access) (lost : Bool) :
    ¬ live (resume (suspend a lost)) a.generation := by simp [live, resume, suspend]

theorem restoredHasNoGrants (a : Access) (g : Nat) :
    ¬ live (resume (suspend a true)) g := by simp [live, resume, suspend]

theorem noSecondWriter (head proposed : Nat) (h : proposed = head) :
    proposed ≠ head + 1 := by omega

theorem replacementUnique (i j n m : Nat) (hi : i < 4) (hj : j < 4)
    (same : 301 + i + 1000*n = 301 + j + 1000*m) : i = j ∧ n = m := by omega

theorem actorIsNotService (i j n : Nat) (hi : i < 4) (hj : j < 4) :
    301 + i + 1000*n ≠ 601 + j := by omega

theorem closeoutFits (jobs payments prior newRecovery pauses : Nat)
    (a : jobs ≤ 4 * 4) (b : payments ≤ 2 * 4)
    (c : prior ≤ 3) (d : newRecovery ≤ 4) (e : pauses ≤ 2) :
    216 + jobs + payments + prior + newRecovery + pauses ≤ 256 := by omega

/- Deliberately weakened models have concrete counterexamples. -/
theorem brokenIndependentBudgets :
    (3000 : Nat) ≤ 5000 ∧ (3000 : Nat) ≤ 5000 ∧ (3000 : Nat) + 3000 > 5000 := by omega

theorem brokenForgottenHold :
    (2400 : Nat) ≤ 5000 ∧ (3500 : Nat) + 2400 > 5000 := by omega

#print axioms moveSafe
#print axioms everyPrefixSafe
#print axioms confirmedConserves
#print axioms twoSerialRequests
#print axioms displayedExposure
#print axioms withdrawnFundsAreNotFree
#print axioms jobSafe
#print axioms traceSafe
#print axioms atMostOnce
#print axioms unknownCannotAccept
#print axioms noEvidenceKeepsHold
#print axioms closedStaysClosed
#print axioms changedWordDenied
#print axioms staleReviewDenied
#print axioms withdrawnDenied
#print axioms confirmedRequiresService
#print axioms releasedRequiresService
#print axioms pauseStopsAcceptance
#print axioms resumeNeverReplays
#print axioms restoredHasNoGrants
#print axioms noSecondWriter
#print axioms replacementUnique
#print axioms actorIsNotService
#print axioms closeoutFits
#print axioms brokenIndependentBudgets
#print axioms brokenForgottenHold
end Pilot
