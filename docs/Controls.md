# How to use and check the private pilot

This guide is for the optional desktop diagnostics on a separate example ledger. Routine work uses the [agent interface](Agent-protocol.md). The agent release does not require an app visit, an owner click for each step or a new grant on each run.

## One decision, one job

Start in **Permissions**. Every new exercise begins with all four permissions off. The owner, droids and services in the Mac interface are simulated by one application. The buttons let you play each part. Nothing leaves the example. The account holder could use a future vault without delegating anything.

| Droid | Exact job | What the permission leaves out |
| --- | --- | --- |
| Scout · 301 | One renewal of orbit.example at Cedar Domains | A second renewal, different recipient, subscription or session |
| Nova · 302 | One renewal of meadow.example at the same provider | Spending funds held by Scout or using Scout's approval |
| Pip · 303 | One membership answer to reader.example for entry | Extra facts, a name, a different reader or a session |
| Relay · 304 | One prepared private OMEN01 Base admission | Express, other realms, networking changes or public enrollment |

Relay has its own identity for the Halo example. The original [acceptance table](acceptance.md) used Scout twice. Splitting those roles makes attempts to use the wrong droid visible. The membership reader sees an actor reference as well as the answer. The Halo and membership fixtures only cover their prepared generations.

## Reproduce the illustrated receipt

Choose **Exercises → Start a new exercise** if the current one already has history. Each new exercise is a fictional household with an independent budget.

| Action | Expected observation |
| --- | --- |
| Open Scout. Choose a limit. Set the automatic limit at $30 and try 1¢ over the limit. | The preview asks for review. No entry or hold exists. Saving the rule alone creates revision 1. The $30 preset has the same effect. |
| Request **$35 total**. | Decision 2 shows a $5 exception, the $40 ceiling and the provider. The job has no hold yet. |
| Select **Approve $35 once**, **Accept at service**, then **Lose reply**. | The approval reserves $35. The private provider records its decision. The owner still sees $35 held and $0 committed at revision 5. A second submission remains blocked. |
| Return to Permissions. Allow Nova up to $30 and try **$24 total**. Then allow Pip one proof. | Nova's request is refused. At revision 7, the $50 household has $15 available for an automatic purchase. Pip may share only the membership fact. |
| **Pause all jobs**. Resolve Scout, **Withdraw** and then **Check result**. | The earlier acceptance survives withdrawal. Revision 10 records $35 committed, $0 held and $0 automatic while paused. |
| Open **Activity** and the details for record 10. | The original rule is version 2, limit $30. The exact quote was $35 and the reservation was record 3. Later permission changes do not rewrite the decision. |

The same steps were replayed in fresh command processes. See [the inputs](../evidence/host/receipt.case) and [their outputs](../evidence/host/receipt.out). Each of the eleven record files and eleven matching digests, including genesis, matched the view exercise byte for byte. The digest in this specific example is reproducible. A different event sequence produces different history.

```text
OM1 010 5dca6532b3f96f5d69537d6d1f2b3ec67b4b92a7cccd1f8ce37e684b6eb20cdb
```

The SHA-256 covers the first 400 bytes of the 432-byte record. Those bytes include the prior digest, decision, event and resulting state digest. To check a separate reproduction using the compiled `audit` binary, pass the line above with its final newline from the exercise directory. Empty input returns the current checkpoint. A hash verifies correspondence to an independently retained value. Anyone controlling both local histories can roll them back together.

## Other exercises

- Try **Lower price by 1¢** during review. The owner approved no such variation. Reopen the decision on the new terms. A quote above $40 is refused even if the owner is present.
- Pause or withdraw **before** service acceptance. The service cannot use old authority. Obtain a definitive refusal and then check the result before treating that money as free. Closing or reopening the app cannot clear a hold.
- In **Accounts**, create examples, check the exchange and inspect all 13 items. Compare the correct origin with a different site, a droid request and a locked device. These flags are examples. No authenticator is consulted.
- In **Recovery**, simulate loss, try as a droid, use the test backup, confirm removal and restore control. Old grants stay off. Resolve any prior obligation from the original job. The backup and directory are separate roles in this exercise, with no actual device challenge.
- Try adding a name to Pip's request or changing Relay's request to Express. The corresponding one-use request is still available after the refusal. See the [signed test profile](verification-profile.md) for the exact protection and its limits.

## Failure handling

| Observation | Safe response | Evidence that permits progress |
| --- | --- | --- |
| Missing reply or provider unavailable | Keep the original reservation. Do not resubmit the occurrence. | Matching final acceptance or refusal from the scoped service |
| Another writer or an old screen won | Refresh, review the current rule and inspect the recorded job. | Full replay from the current exercise and a current revision |
| Missing file, broken history or mismatched checkpoint | Preserve the entire exercise and its parent checkpoints. Stop writes. A new exercise cannot settle an old one. | An independently trusted history and a reconciled service record. The pilot has no automatic repair. |
| Disputed outcome | Preserve quote, original rule and evidence. Capture, fulfillment, dispute and refund remain distinct. | Verified service reports. A refund does not reopen authority or increase this exercise's envelope. |
| Suspected owner loss | Stop new work. Recover using a separately controlled owner path. Leave old access off. | Successful recovery and removal checks. Only the steps are simulated here. |
| Transfer exception | Keep the source manager and original item. | Every field and attachment reconciled and the reverse operation verified |

On ordinary launch the app stores fictional exercises in `~/Library/Application Support/Omega Mandate Pilot/run-NNN`. The sibling `rNNN-NNN.wit` files remember locally observed revisions. The newest exercise opens on launch. **Exercises** can reopen an older one. Records and checkpoints on the same device can be lost together. A missing or incomplete pair should never be repaired by deleting its other half. Quit the app to stop the rehearsal. It installs no service or account integration.

## Engineering interface

Use a new, empty temporary working directory for each CLI scenario. Run the built executable for the named role with a single newline-terminated command. The process input sets the request, never the actor. Examples are in [restarts](../tests/process/restarts.case) and [signed jobs](../tests/process/signed-jobs.case).

```text
owner       OM1 setup
owner       OM1 allow 0 0 3000 0
ask-scout   ASK1 1 3500
scout       OM1 propose 1 0 3500 0
owner       OM1 approve 2 0 3500 2
owner       OM1 status
```

The first column identifies the executable. The other column is its input. `ask-scout` emits a proposal only. The `scout` role consumes it and applies the rule. `OM1` mutations carry verb, expected revision, slot (0–3), amount or argument, and review reference. Use integer cents. A zero reference is required outside review. The new version of the state must publish before any mutation counts. A droid receives only a generic recorded or refused result. Role-specific programs are fixtures accessible to the host operator. Their names are no substitute for authenticated transport or protection between principals.

**Success and refusal.** Exit 0 means a command was recorded or a query completed. Check the recorded event and subsequent state to establish the outcome. Droid channels return 20 on refusal. Owner, broker and service test channels distinguish malformed input, stale state, changed terms, missing evidence, exhausted capacity, file errors and replay. See [the code table](../src/schema.om) and [decoder](../src/protocol.om). Tests use 81 for deliberate assertion failures and 86 for refusing an already occupied app test directory.

**Capacity.** The general log ends at 216 transitions. The last 40 of 256 positions are reserved for existing work, evidence, limited pauses and recovery. The model accounts for up to 33 closing transitions under the documented four-job assumptions. A single Mac exercise is finite. These limits are unrelated to elapsed time, vault sizing or a production retention policy.
