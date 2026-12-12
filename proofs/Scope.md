# What the proof covers

[Ledger.lean](Ledger.lean) models one exercise with a single serialized state. The proof applies to its mathematics. The build runs the Omega program independently. Neither the compiler nor the OS is proved by Lean.

| Mathematical object | Omega connection | What must also be true |
| --- | --- | --- |
| Pool, Move and History | `p_total`, `p_room`, `p_hold`, `p_observation` and the final check in `p_step` | Totals are nonnegative cents. Confirming or refusing refers to an existing hold. Every admission sees current shared state. |
| Displayed exposure | `p_exposure` caps the two per-job amounts at available room | Both jobs use one currency. Nonfinancial permissions appear separately. |
| Job, JobStep and Jobs | `p_request`, `p_consent`, `p_service`, `p_observation` | Each slot has one identity. Only the designated service can create the recorded answer. The service outcome is immutable. |
| Approved | `p_match` compares the 32 normalized words. `p_consent` also checks the saved review number and `p_eligible` checks the live generation. | The phase fields have been normalized and the displayed owner request came from those terms. A release requires separate verification of the human interface. |
| Access, suspend and resume | `p_suspend`, `p_restrict`, `p_wide` | This projection covers version and grant state. The order of device recovery steps is tested in the executable. |
| Revision and identity arithmetic | `p_transition` checks the prior revision. `p_permit` increments an actor by 1,000 on replacement. | Single-winner publication of a record is an external assumption. Two local processes exercise it. |
| Closeout | `p_closeout` reserves the last 40 positions after 216 general transitions | The bound assumes at most four steps per slot, four settlement steps per monetary slot, three prior recovery steps, four new recovery steps and two pauses. Lean checks the sum. The executable tests the transition rules. |

The abstractions deliberately allow more transitions than the executable in some cases. The job model allows arbitrary preparation from an idle or reviewed phase. It does not establish whether a particular service should have issued a receipt. The service state tracks acceptance only. A later refund never expands the original grant. The funds model charges the full accepted amount conservatively.

## Check the claims

Run `make check-proof` in a fresh output directory. It checks the positive theorems, obtains an axiom report for every statement and expects both claims in [Reject.lean](Reject.lean) to be false. The positive file also proves counterexamples to forgetting a hold and to checking two spending limits independently. The executable tests exercise both failure modes in the actual compiled rules.

The local compiler and the Lean MCP checked the same source. The two checks share a proof system and do not constitute independent human review.

```text
sorry_count: 0
native_decide_count: 0
axioms: [propext, Classical.choice, Quot.sound]
broken_model_controls: two false claims refuted and two budget counterexamples proved
```
