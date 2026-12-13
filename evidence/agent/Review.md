# Critical source review

**Verdict** · Accept the local, explicitly invoked fictional exercise. Block personal data, account access, external execution, network publication, real approvals, unattended billing and distribution as a credential manager.

Codex performed this self-review on `2859467d032bf351911ffedc7d0bcf507b92262f` against the [acceptance contract](../../docs/Agent-acceptance.md) from `71c3d9d`. The SDKs, independent host digest, toolchains and proof system provide additional checks. This was a single-author engineering review. It carries no outside security assessment or provider attestation.

## Findings that changed the implementation

| Observation | Consequence | Disposition and regression |
| --- | --- | --- |
| A normalized journal gave the same outcome hash for two separate, identical exercises. | An agent could confuse receipts from different exercises. | Bind the public receipt to the exercise digest, job slot and outcome tip. Check a second plan, sibling role and byte-for-byte repeat with [independent inputs](host/receipts.tsv). |
| Clearing a pending request on withdrawal looked like an explicit decline. | The worker could misreport a person's intent. | Distinguish explicit refusal from invalidated or withdrawn work. A previous offer suppresses all new prompts for that occurrence. See [cases](../../tests/agent/cases.om). |
| A reconciliation pass could also begin settlement. | A caller could interpret the result as observation alone. | When a pass begins with observation, return the acceptance first. Require a further advancement under live authority to settle. One job reference covers its whole authorized lifecycle. A later call always acts on the current job, so a transport retry must check status. |
| An early race check allowed only a final success or stale response. A concurrent reader saw the marker before service publication. | The test failed on a legitimate interim unknown. | The corrected test permits bounded interim states, then requires all readers to converge. Independently examine recorded operations for one offer, one acceptance, one observation, one capture and one fulfillment. All [144 qualification trials](host/races.tsv) passed. Earlier failed development runs are excluded from this denominator. |
| The owner decision needed to survive another job without depending on the latest revision. | A stale copy of an unbound decision could be misapplied or repeated. | Bind the ticket to the immutable proposal tip and exercise. Require the current, exact pending proposal. Routing a wake early or to the wrong agent cannot grant authority. Missing signals can be recovered on a later assignment read. |
| The inspector tracks only the first 256 function declarations per scan. | A clean ordinary scan could leave handlers outside its coverage. | Strict whole-unit pass plus overlapping slices. Compare declaration sets. Also compile and run every full unit on both targets. |

## Counterexamples and remaining risks

- The Mac's same user can open the profile or start a different binary. A client with shell, accessibility or file access could circumvent a tool-only arrangement. The restricted peer test exercises one specific process boundary. Provisioning, simulated owner replies and provider truth must move under genuinely independent controls.
- The six damage cases fail closed. A writable copy can still lose an entire trailing history or evidence of the marker before the service record. Hash links and local `fsync` are insufficient to establish durable global uniqueness. A separately controlled witness and provider-side deduplication must agree on an occurrence. Treat missing evidence as unresolved.
- A separate reader can see a partially published pair or an in-flight marker. `unavailable` or `outcome_unknown` is safe only if the caller parks the work. This release does not guarantee automatic recovery from a genuine crash. The crash fixture stops at a constructed boundary. It does not cut power.
- The public Halo and fact transcripts are prepared examples. The broker simulates the issuer, service, accounting and settlement. A local receipt proves no external acceptance, payment or credit. The public Halo network was neither enrolled nor changed.
- The model is small enough to check and omits storage media, compilation, parsing, actual authority assignment, future multi-device behavior, alert delivery and service execution. No independent blind evaluation, live-person comprehension or recovery exercise, or privacy assessment took place.

[Qualification record and rebuild commands](README.md). The two protocol tool schemas are identical across four fixed hosts. Each full paired target has the expected exit and stdout. Intentional defects reached failing assertions in both compilers. No owner key, payment credential, secret-bearing export or public release was used.
