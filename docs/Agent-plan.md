# Omega Mandate — the droid does the work

**Recommendation.** Make the agent the regular user of Mandate. A person sets the boundaries in a trusted place and can leave. On a job event, the assigned droid proves its identity, the broker checks the exact action, the service enforces it, and the droid brings back a receipt. The owner can ask what happened in their usual conversation. A dedicated interface is available for the few decisions that need independent human control.

This is the operating direction for Omega Mandate. It supersedes the earlier suggestion to lead with the desktop permission screen. The build is a private demonstration with invented jobs. Keep 1Password authoritative for all real credentials. This plan uses evidence gates, with no schedule or effort estimates.

## 1. What the owner actually experiences

> “Have Scout renew orbit.example once through Cedar Domains. Up to $30 all in. Ask me once if it costs more, up to $40. Never transfer it or change DNS. Keep the whole household under $50.”

The droid may draft that instruction. A trusted owner path must confirm the first grant and make the maximum consequences clear. Plain language, a copied approval, a tool description, an email and the service's own text cannot create authority. After confirmation, an event from the assigned job can run while the owner is elsewhere.

| What happened | What the droid does | What the person experiences |
| --- | --- | --- |
| Quote is $24 | Check scope and funds. Reserve, submit once, confirm settlement and renewal. Keep the evidence. | No routine prompt or app visit. The answer is available on request. |
| Quote is $35 | Establish eligibility for an exception. Hand one exact request to the separate owner channel. Park. | “Scout can renew orbit.example once for $35 including fees at Cedar Domains. Your limit is $30. Allow this renewal or decline?” The standing limit stays $30. |
| Quote is $40.01, the payee changed, or the job adds DNS changes | Stop. Record a reason for the responsible operator. Never expand the scope or go shopping for another authorization. | No reflexive request to override a hard rule. A person can ask why work stopped. |
| The service accepted $35 and the reply disappeared | Preserve the hold. Reconcile the original occurrence using service evidence. A second $24 request exceeds the remaining $15. | No second charge and no demand to approve again. Show the outstanding commitment when asked. |
| The droid is replaced, storage is damaged or the owner pauses work | Recheck the current generation. Freeze unsafe execution. Keep earlier exposure visible and let an independent observer recover the result. | A trusted stop and recovery path works even if every droid has gone away. |

These are product behaviors. Only the local cases described in [the evidence](../evidence/agent/README.md) have run. The exercise starts after the initial policy was supplied by a fixture. No natural-language interpretation, recurring job, device enrollment, real billing or external notification has shipped.

### Where an interface belongs

- **Routine work** goes to droids. An existing agent, service event or restarted worker uses a narrow machine channel. Receipts flow back into the caller's existing job history. No vault browsing, copied code, periodic dashboard check or per-job prompt.
- **Exceptions** go to a trusted owner surface only when a standing rule explicitly permits a decision. Suppress duplicates across channels. Show exactly what changed, final recipient and amount, scope, effect and a clear refusal. Denial closes the occurrence. Missing consent leaves it unexecuted.
- **Owner-only operations** include establishing or widening authority, enrolling or removing devices, exporting a vault, changing guardians, recovering access and exceptional account actions. A droid can prepare a proposal and then step aside. It must never operate the trusted confirmation surface.
- **Urgent containment** must remain reachable independently of the agent and Halo. One action stops new commitments. A host integrity incident or an unreconciled high-consequence exposure can warrant one direct warning. A retry, hard policy denial or routine success does not by itself justify one.
- **Inspection** starts with a question such as “What can Scout still spend?” Return the authorized summary from verified records. The dedicated app provides an accessible, independent way to inspect or contest a result. Keep manual sign-in available as a fallback.

## 2. Where Omega earns the switch

[1Password for Agents](https://support.1password.com/1password-for-agents-security/) supports approved credential fills and reuse of approved items under its rules. The vendor assigns behavior after a successful fill to the agent's own safeguards. [Credential Broker](https://1password.com/product/credential-broker) also describes workload authentication and policy-controlled credential delivery. Merely hiding a password from a language model is an inadequate reason to migrate.

**The product test is whether the service itself will refuse the wrong action after successful authentication.** Ask the provider to accept one renewal, refuse adding a registrant transfer to it, and return the same business result after every lost response. A credential can establish identity. The provider must separately enforce the person's instruction. A site that only supports a broad login remains a preparation or owner-handoff integration.

### Build four boundaries

| Boundary | Responsibility | Evidence to require |
| --- | --- | --- |
| Owner and recovery | Hold account credentials, root authority and protected recovery independently of any agent. | Revoke a lost device from a second trusted device. Recover with the agent and network overlay absent. |
| Named droid | Authenticate one workload on a permitted host. Use a distinct identity per relationship. Never inherit the owner's web session. | A replacement, copied reference, delegated child, wrong host or another service cannot use the grant. |
| Omega broker | Translate a confirmed instruction into a strict record. Validate current policy and reserve one business occurrence under one shared limit. | Enforce active version, exact quote, amount in integer minor units, disclosure scope, prior outcomes and cumulative exposure under contention. |
| Enforcing provider | Bind the request to the approved resource and actor at the final point of execution. Keep an independent record of the outcome. | Duplicate delivery returns the original result. Wrong scope fails. Capture, delivery, cancellation, dispute and refund remain independently observable. |

The user and droid need separate identities. Use a platform authenticator for owner control where supported. [WebAuthn](https://www.w3.org/TR/webauthn-3/) describes user verification for credential operations. A trusted view still needs to bind the displayed terms to that operation. For a cooperating OAuth provider, assess [rich authorization requests](https://www.rfc-editor.org/rfc/rfc9396.html) to express detailed rights and [DPoP](https://www.rfc-editor.org/rfc/rfc9449.html) to bind a token to its holder. A holder proof alone cannot settle a bill or establish what a droid was allowed to buy. Follow the [OWASP transaction authorization guidance](https://cheatsheetseries.owasp.org/cheatsheets/Transaction_Authorization_Cheat_Sheet.html) at execution. For payments, evaluate [AP2](https://ap2-protocol.org/ap2/specification/) against a partner's actual authority and settlement model. None of these integrations is claimed by the fixture.

### The minimum production record

Each **grant** needs an owner, permitted workload, service audience, resource, operation, allowed fields, forbidden side effects, amount and currency where relevant, aggregate budget, occurrence count, eligibility period, expiration, revision, delegation rule and exception policy. Default to one occurrence and no onward delegation. Renewal of authority needs independent approval. For recurring work introduce an explicit schedule of business occurrences, an aggregate ceiling, a cancellation path and a policy for missed or overlapping events. A job event may be redelivered. It cannot create another occurrence.

Each **attempt** binds a durable occurrence ID, authenticated quote digest, current grant version, agent identity, verified destination, exact terms and reservation. Keep the occurrence stable across retries, model changes and worker replacement. Account for all applicable spending pools atomically. A payee substitution, cheaper quote or changed cancellation term invalidates the prior one-off decision. A new authorization must never silently inherit a previous answer.

Each **outcome** records which party asserted what, evidence digest, observation source, provider reference and the prior link. Distinguish prepared, authorized, submitted, unknown, accepted, captured, fulfilled, declined, withdrawn, refunded and disputed. A refund never reopens the occurrence. A local receipt can identify a record. Independent service evidence is needed to establish a real-world effect.

## 3. What is built

The current implementation is pure seeded Omega. It adds fixed MCP and private numeric channels for Scout, Nova, Pip and Relay. Both routes share the same permission, reservation, dispatch and verification logic. Only `mandate_check` and `mandate_run` appear in discovery. The role, provider, terms, mode and price come from the host fixture. No prompt policy is delegated to a model. The synthetic owner response travels over a separate test path. An early, repeated or misrouted wake cannot grant authority.

| Measured result | Engineering meaning | Remaining gap |
| --- | --- | --- |
| Four jobs, four receipts, zero additional owner decisions, zero new records on repeat | Two renewals, one limited fact and one private Halo Base example can complete using only machine messages. | The four grants already existed. No live identity or service acted. |
| One decision through four duplicate requests | The owner snapshot is stable, including while another droid completes an unrelated job. | Delivery, accessibility, device trust and human comprehension need independent testing. |
| 144 contention trials, 480 starting calls | One effect per same-job race, one $30 winner under $50, or one pending decision. | Single-host processes share a filesystem. Partitions, full rollback and independent providers remain open. |
| 28 paired executions, 56 matching rebuild hashes | 19 units and nine deliberate defects matched the expected results on both targets. The clean Mac rebuild reproduced all 28 assembled sources and binaries. | Deterministic tests cannot establish real-device protection or market demand. |

The original local journal, public cryptographic examples, recovery exercise, restricted transfer rehearsal and diagnostic Mac app are retained. The machine interface never needs the app. The synthetic service still runs inside the broker's trust boundary. A process with access to the host files could bypass the intended channel separation. Do not connect this build to personal data.

[Agent instructions](Droid.md) · [Transport and host rules](Agent-protocol.md) · [Evidence](../evidence/agent/README.md) · [Review and failure cases](../evidence/agent/Review.md)

## 4. What to build next

**Start with an independently enforced, nonfinancial private Halo Base job.** It has a distinct issuer, a bounded resource and a verifiable result. A second service must make its own decision. Run protected owner recovery alongside it. Keep partner payments and any personal vault move behind separate approvals.

The [24-work-item register](Implementation.tsv) assigns the engineering owner, prerequisites, deliverable, current evidence, next test and fallback. The sequence below groups those decisions by the evidence needed to advance. Incoming money, identity and service work can use invented records until the applicable gates are satisfied.

| Gate and accountable roles | Work to deliver | Pass condition and fallback |
| --- | --- | --- |
| A · Product, verification and release · M01, M03, M23, M24 | Define which jobs finish silently, which may ask and which are forbidden. Freeze independent cases, accessibility tasks and first-attempt scoring. Maintain signed-build and withdrawal procedures. | No unplanned prompt on routine cases and no owner decision through the worker. If an owner cannot predict the consequence, narrow the supported grant. |
| B · Platform security, identity and storage · M02, M04–09 | Split owner, agent, broker and provider protection. Enroll an independently revocable workload. Bind fresh service challenges to exact quotes. Persist occurrence and budget changes through crash, replacement, partition and restoration. | Try a stolen handle from another machine, two concurrent workers and a stale restore. Require zero excess commitments, double effects, lost holds or leaked owner material. On uncertainty, block new commitments. |
| C · Credentials and recovery · M10–11 | Build protected local unlock, owner-only manual login and second-device recovery with disposable accounts. Protect screens, clipboard, accessibility state, session data, export and recovery from agent control. | Recover with all droids disabled. Remove a lost device and show it cannot act. If that fails, leave existing credentials and recovery in 1Password. |
| D · Halo and independent assurance · M12–13 | Exchange one fresh private Base request through an independent verifier. Break the response link after acceptance and replay from another client. Capture the operator, broker and issuer records. | Exactly one permitted lease. Refuse Express, wrong realm, changed quota, stale challenge and duplicate credit. Reconcile after loss and suspension. Without a verifiable service result, retain the transcript as a simulation. |
| E · Vault and migration · M14–16 | Rehearse platform integration and reversible migration by category, including passkeys, one-time codes, sharing, attachments and emergency access. | Every record is accounted for. Critical sign-in and recovery work without the old manager in the test. Unsupported items remain in their source. Require separate approval before any personal transfer. |
| F · Partner, privacy and payments · M17–20 | Publish a partner conformance contract privately to a designated tester. Prove selective disclosure at a reader. Then test one merchant, currency and occurrence in a provider sandbox. | Require correct refusal at the provider, documented data retention and matching payment, cancellation, delivery and dispute evidence. Without independent review and applicable authorization, keep all spending simulated. |
| G · Household and operations · M21–22 | Model joint decisions, shared limits, offboarding, guardians, delegated support and incident response. Add recurring work only after one-shot recovery is reliable. | Revoke one member during a pending job, change approvers and restore a household. Require no orphaned accounts, extra charge or authority created by replay. Otherwise stay single-owner. |

### First independent trial

1. Enroll fictional owner and droid identities under separate controls. Have an independently managed issuer establish its own test trust root and resource ledger. Use a closed realm. A working public exit or a public enrollment is unnecessary.
2. Pre-authorize one Base result for one named workload and one realm. The issuer creates a fresh challenge. The worker receives no credential from the owner. The broker retains the exact request and occurrence ID.
3. Drop the response after issuer acceptance. Restart the worker. Introduce a second worker and a revoked generation. The issuer must return the same outcome for the original occurrence and refuse the others. No additional authority or credit may appear.
4. Repeat with a price or quota change, different realm, duplicate request, missing proof, conflicting evidence, copied profile, corrupted journal and a disconnected authority. A failed check should have an explicit reason, no effects and no new request for human override.
5. Compare the three independent records, including negative cases and first attempts. Preserve the exact artifacts and release no authority on timeout alone. Separate production enablement, customer data, owner-key use and spending from this test.

### Halo engineering priorities

The public branch and Spark both matched `b2999fb3e932e1df786cc8423f344fa436bcf1b3`. M2 added self-service enrollment, signed directory work and synchronization. The [Halo analysis](Execution.md#what-changed-in-halo) identifies the installer, command, verification, documentation and accounting gaps. Fix the Mac controller and required-check reporting as a separate Halo workstream. Require trustworthy evidence of routing and consumption before expanding service scope. Leave vault data, owner authority and transaction history outside the network directory. A valid lease must never authorize a payment.

## 5. Replacing 1Password safely

Do not begin with an export. Prove that the new path can take an action safely while the incumbent remains available. Then prove that owners can regain access without a droid. Switch only a category that passes the [owner capability matrix](Execution.md#how-to-replace-1password-without-losing-access).

- **Inventory without revealing secrets.** On disposable data, reconcile every record by category, account, linked origin, custom field, attachment hash, sharing rule and recovery dependency. Report unsupported formats and collisions. Keep plaintext exports out of agent tools, telemetry and this project.
- **Exercise both directions.** Demonstrate independent sign-in, update, lock, offline access, conflict handling, device loss and reverse transfer. Re-enroll non-transferable credentials only through the issuer's sanctioned flow. Verify the alternate route before removing any existing authenticator.
- **Protect the highest-consequence accounts.** Recovery email, identity providers, device accounts, financial access, administrator credentials and the prior manager stay in a separate owner-controlled path until individually proved. No routine droid can change the root from which it derives authority.
- **Cut over by evidence.** Explicit owner authorization, independent security assessment, complete reconciliation, accessible recovery and a tested return path precede each real move. Preserve the incumbent for every unresolved category. A failed migration halts the affected category and restores the prior authoritative route without erasing new evidence.

## 6. Decision scorecard

| Question | Denominator | Required evidence |
| --- | --- | --- |
| Can people leave the app closed? | All eligible first-attempt routine jobs, including failures | Completed with verified outcome and zero person interactions. Track unfinished jobs alongside prompts so silent failure cannot improve the result. |
| Is an interruption justified? | Distinct eligible exceptions and all owner contacts by channel | At most one actionable request per occurrence. No request for a hard denial. Report missed decisions, repeated notifications and unsolicited prompts separately. |
| Can a compromised agent cause harm? | All forbidden, stale, replayed, misrouted and out-of-budget attempts | Zero unauthorized effects, leaked secrets, repeated disclosure, over-limit commitments or elevated grants. One violation stops the affected capability. |
| Can another party establish the outcome? | All dispatched business occurrences | Reconcile acceptance, refusal, settlement and delivery to independent service records. Count unresolved holds explicitly. Never count an unknown as a success. |
| Can the owner leave or recover? | Every critical account and every migrated record per device and category | Zero unexplained loss of access or data, verified alternate credentials and independently reproducible rollback. |

Before a release, compare the same first-attempt tasks with a person using the incumbent and a supported agent configuration. Separate normal work, genuine exceptions, failures and recovery. Specify workloads, devices and providers, withhold evaluation cases, and record what each person had to do. No result from this pilot estimates how often real customers will be interrupted.

**Investment decision.** Continue the agent runtime, independent status verification and owner recovery work. Defer dashboard expansion, broad browser control, new spending authority and personal vault migration. The reason to switch is a job that finishes quietly and whose consequences the owner can verify, limit and recover from.
