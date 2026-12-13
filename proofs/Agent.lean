import Std

/- Projection of one fixed occurrence with a serialized winning journal
   revision and persistent exclusive marker. Unrelated activity and ordinary
   reads stutter. A full rollback or a direct privileged writer is outside it.
   Count the initial dispatch attempt, including a stop just after the marker,
   conservatively. A count of one does not mean the remote effect succeeded. -/
namespace Agent

inductive Rule where
  | normal
  | exception
  | blocked
  deriving DecidableEq

structure Book where
  proposed : Bool
  marked : Bool
  asks : Nat
  attempts : Nat

def start : Book := ⟨false, false, 0, 0⟩

inductive Move (r : Rule) : Book → Book → Prop where
  | readOnly (s : Book) : Move r s s
  | propose (s : Book) (first : s.proposed = false) (ok : r ≠ .blocked) :
    Move r s {s with proposed := true, asks := s.asks + (if r = .exception then 1 else 0)}
  | reserveSend (s : Book) (offered : s.proposed = true) (first : s.marked = false) :
    Move r s {s with marked := true, attempts := s.attempts + 1}

inductive History (r : Rule) : Book → Book → Prop where
  | empty (s : Book) : History r s s
  | next {s t u : Book} (prev : History r s t) (event : Move r t u) : History r s u

def Consistent (r : Rule) (s : Book) : Prop :=
  s.asks = (if s.proposed = true ∧ r = .exception then 1 else 0) ∧
  s.attempts = (if s.marked = true then 1 else 0) ∧
  (s.marked = true → s.proposed = true) ∧ (r = .blocked → s.proposed = false)

theorem preserve {r : Rule} {s t : Book} (ok : Consistent r s) (m : Move r s t) :
    Consistent r t := by
  obtain ⟨a,b,c,d⟩ := ok
  cases m with
  | readOnly => exact ⟨a,b,c,d⟩
  | propose h p =>
    simp [h] at a
    simp [Consistent, a, b, p]
  | reserveSend hp h =>
    simp [h] at b
    exact ⟨a, by simp [b], fun _ => hp, d⟩

theorem invariant {r : Rule} {s : Book} (h : History r start s) : Consistent r s := by
  induction h with
  | empty => simp [Consistent, start]
  | next _ m ih => exact preserve ih m

theorem onceEach {r : Rule} {s : Book} (h : History r start s) :
    s.asks ≤ 1 ∧ s.attempts ≤ 1 := by
  obtain ⟨a,b,_,_⟩ := invariant h
  rw [a,b]
  split <;> split <;> decide

theorem quietRoutine {s : Book} (h : History .normal start s) : s.asks = 0 := by
  simpa using (invariant h).1

theorem refusedQuietly {s : Book} (h : History .blocked start s) :
    s.asks = 0 ∧ s.attempts = 0 := by
  obtain ⟨a,b,c,d⟩ := invariant h
  have p := d rfl
  have m : s.marked ≠ true := fun yes => Bool.false_ne_true (p.symm.trans (c yes))
  simp [a,b,m]

theorem noRepeatAfterMarker {r : Rule} {s t : Book} (h : History r s t)
    (marked : s.marked = true) : t.attempts = s.attempts ∧ t.marked = true := by
  induction h with
  | empty => exact ⟨rfl,marked⟩
  | next _ m ih =>
    obtain ⟨a,b⟩ := ih
    cases m with
    | readOnly => exact ⟨a,b⟩
    | propose => exact ⟨a,b⟩
    | reserveSend _ first => simp [first] at b

theorem noReask {r : Rule} {s t : Book} (h : History r s t)
    (offered : s.proposed = true) : t.asks = s.asks ∧ t.proposed = true := by
  induction h with
  | empty => exact ⟨rfl,offered⟩
  | next _ m ih =>
    obtain ⟨a,b⟩ := ih
    cases m with
    | readOnly => exact ⟨a,b⟩
    | propose first _ => simp [first] at b
    | reserveSend => exact ⟨a,b⟩

/- Separate projection of the two agent operations. Authentication and the
   equality of actual byte-level terms are external assumptions. -/
inductive Sender where
  | agent
  | owner
  deriving DecidableEq
inductive Op where
  | inspect
  | run
  | wake
  | answer
  deriving DecidableEq

def decision (byWhom : Sender) (op : Op) (live exact : Bool) : Bool :=
  decide (byWhom = .owner ∧ op = .answer ∧ live = true ∧ exact = true)

theorem agentCannotDecide (op : Op) (live exact : Bool) :
    decision .agent op live exact = false := by simp [decision]

theorem exactOwnerOnly {who : Sender} {op : Op} {live exact : Bool}
    (h : decision who op live exact = true) :
    who = .owner ∧ op = .answer ∧ live = true ∧ exact = true := by
  simpa [decision] using h

theorem knownReplyOnly (accepted refused : Bool) (cents : Nat)
    (n : accepted = false) (m : refused = false) :
    (if accepted || refused then 0 else cents) = cents := by simp [n,m]

theorem discardedMarkerCounterexample :
    let before : Book := ⟨true,true,1,1⟩
    let damaged := {before with marked := false}
    ∃ after, Move .exception damaged after ∧ after.attempts > 1 := by
  exact ⟨_, .reserveSend _ rfl rfl, by decide⟩

/- A signal can only wake a previously reviewed reservation. A read or a
   wake before the independent answer cannot create one. Bind the answer
   to this occurrence. A change to the binding is a different occurrence. -/
inductive Stage where
  | absent
  | waiting
  | reviewed
  | closed
  | sent
  deriving DecidableEq

structure Flow where
  stage : Stage
  answers : Nat
  sends : Nat

inductive Event : Flow → Flow → Prop where
  | ignore (s : Flow) : Event s s
  | ask (s : Flow) (h : s.stage = .absent) :
    Event s {s with stage := .waiting}
  | close (s : Flow) (h : s.stage = .waiting ∨ s.stage = .reviewed) :
    Event s {s with stage := .closed}
  | approve (s : Flow) (h : s.stage = .waiting) (who : Sender)
    (op : Op) (live exact : Bool) (ok : decision who op live exact = true) :
    Event s {s with stage := .reviewed, answers := s.answers + 1}
  | advance (s : Flow) (h : s.stage = .reviewed) :
    Event s {s with stage := .sent, sends := s.sends + 1}

def Valid (s : Flow) :=
  (s.stage = .absent ∨ s.stage = .waiting → s.answers = 0) ∧
  (s.stage = .reviewed → s.answers = 1) ∧
  (s.stage = .sent → s.sends = 1 ∧ s.answers = 1) ∧
  (s.stage ≠ .sent → s.sends = 0) ∧ s.answers ≤ 1

theorem approvalPreserved {s t : Flow} (prior : Valid s) (event : Event s t) :
    Valid t := by
  obtain ⟨a,b,c,d,e⟩ := prior
  cases event with
  | ignore => exact ⟨a,b,c,d,e⟩
  | ask h => simp [Valid, a (.inl h), d (by simp [h])]
  | close h =>
    have hs : s.stage ≠ .sent := by rcases h with q | q <;> simp [q]
    simp [Valid, d hs, e]
  | approve h _ _ _ _ _ => simp [Valid, a (.inr h), d (by simp [h])]
  | advance h => simp [Valid, b h, d (by simp [h])]

inductive Trail : Flow → Prop where
  | start : Trail ⟨.absent,0,0⟩
  | step {s t : Flow} (before : Trail s) (ev : Event s t) : Trail t

theorem reviewedSend {s : Flow} (trace : Trail s) :
    s.sends ≤ s.answers ∧ s.answers ≤ 1 := by
  have valid : Valid s := by
    induction trace with
    | start => simp [Valid]
    | step _ ev ih => exact approvalPreserved ih ev
  obtain ⟨_,_,c,d,e⟩ := valid
  by_cases h : s.stage = .sent
  · obtain ⟨u,v⟩ := c h
    simp [u,v]
  · simp [d h,e]

theorem closedStaysClosed {s t : Flow} (h : s.stage = .closed) (ev : Event s t) :
    t = s := by
  cases ev <;> simp_all

theorem wakeCannotApprove (who : Sender) (live exact : Bool) :
    decision who .wake live exact = false := by simp [decision]

#print axioms approvalPreserved
#print axioms reviewedSend
#print axioms closedStaysClosed
#print axioms wakeCannotApprove
#print axioms preserve
#print axioms invariant
#print axioms onceEach
#print axioms quietRoutine
#print axioms refusedQuietly
#print axioms noRepeatAfterMarker
#print axioms noReask
#print axioms agentCannotDecide
#print axioms exactOwnerOnly
#print axioms knownReplyOnly
#print axioms discardedMarkerCounterexample
end Agent
