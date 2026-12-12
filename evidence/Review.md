# Critical review of the private pilot

**Decision** · Accept for local fictional exercises. Block real credentials, real provider actions, live network enrollment and public release.

One consolidated Codex self-review of `1dfa0e26c954ff7fa6d07a5e04789e2351f1c313` against the private starting point `2a72e12`. No separate security assessment, closed-provider deployment, real-device recovery or independent user evaluation was conducted. The code review covered the rule engine, role adapter, local record publication, view-to-event mapping, transfer fixture, notices, tests and build. The original baseline is unchanged.

## Findings and dispositions

| Finding | Reproduction and disposition |
| --- | --- |
| The first local journal could forget a complete event and its tip when both were removed. | [Earlier counterexample](host/before-rollback.out) shows a $24 hold vanishing, restoring $30 of apparent authority. Commit `7cc5b3a` added sibling checkpoints to the native app. Six individual loss or inconsistency cases now refuse to proceed. The CLI requires a retained witness to detect a missing complete suffix. |
| Both same-host histories can still be restored to an older state. | Reproduced in `check-restart`. The app cannot tell when the witness is also rolled back. The check retained a third reference separately and `audit` returned 30. Only a separately protected, current authority can close this gap. New external actions remain disabled. |
| A late receipt could describe a newer permission. | [Prior failure](host/prior-rule-control.txt) at assertion 95. Commit `e62b784` tied the view back to the original rule and amount. [Receipt 10](host/receipt.out) independently reconstructs the same history after pause and withdrawal. |
| The last general slot could create a grant or prompt with no space to use it. | [Prior failure](host/last-prompt-control.txt) at assertion 266. Commit `1dfa0e2` rejects issuing those entries when no general follow-up fits. The capacity test now checks 278 assertions. Closeout still accepts the designated resolution steps. |
| A successful command can be mistaken for a completed service effect. | [Halo's empty-profile test](host/halo-profile.out) returned the same help for nine menu requests and an unknown command. The pilot requires a matching recorded provider answer before reporting commitment. The Halo checkout is unchanged. |
| Several Mac units exceed the scanner's declaration window. | Compared the count in every scan against the assembled source. Only three Mac units exceeded 256. Rechecked both source slices and their union. Remaining gap is cross-slice analysis. |
| A local actor name is insufficient evidence of identity. | Restricted proposal program emitted only the expected command. Host file probes were refused under the disposable test profile. The native app can simulate all roles. No live credential, approval channel or vault is entrusted to this mechanism. |
| Sample encryption and signed fixtures are reproducible by anyone. | Public values are intentional. Changed input and envelope cases were rejected. The installed app excludes the test signer. Independent custody, production key lifecycle and receipt authenticity remain unproved. |

## Follow-through

- Rechecked the field comparisons at approval and service commitment, pause and withdrawal, immutable provider result, one hold per slot, new generation on replacement and the non-expanding refund rule. Compared both forced acceptance orders and eight concurrent schedules.
- Verified refusal after deliberate changes to threshold, ceiling, budget accounting, lost-answer handling, recovery actor, role separation, approval identity, checked fields, capacity, record tip, service quota, proof scope, record folder, site and proposal channel.
- Checked [both builds](host/rebuild.out), all 47 cross-target rows against compiler, binary, output and exit records, and the four explicit Mac-only target refusals. Compared the axiom output on both proof runs and the two expected failures. Application contents matched the clean build.
- Read the prior proposal against the current implementation. Kept the approved design and work register as historical inputs. The [delivery decision](../docs/Execution.md) and [current register](../docs/Implementation.tsv) distinguish exercised examples from missing production capabilities.

This decision permits a private local demonstration. Real owner material, public publication, licensing decisions and service credentials fall outside it.
