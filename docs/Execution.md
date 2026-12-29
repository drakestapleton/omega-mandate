# Halo analysis, owner recovery and replacement criteria

**Use [the agent-first project plan](Agent-plan.md) for the recommended product sequence.** This companion records the Halo findings, trust boundaries and migration requirements. Routine work should start with a droid event and return a verified outcome without an owner visit. The owner must retain access and recovery if every agent is unavailable. Keep 1Password authoritative.

The [24-item register](Implementation.tsv) retains the approved work, dependencies, responsible roles, acceptance conditions and fallback for every item. It adds the observed state and the next test. The [approved plan](approved-plan.tsv) stays unchanged. This is a sequence of decisions based on evidence. The pilot results do not show market demand, migration rates, security certification or production readiness.

## Where Omega can earn a switch

The baseline has moved. [1Password for Agents](https://support.1password.com/1password-for-agents/) already lets someone approve a login fill for a supported agent. Its [security explanation](https://support.1password.com/1password-for-agents-security/) assigns subsequent website actions to the agent's safeguards once signed in. [Credential Broker](https://1password.com/product/credential-broker) separately describes workload identity, policy and credential delivery. These are vendor descriptions of specific products. No competitor account was tested.

A switch needs a benefit people can observe. Give two agents overlapping permissions. Lose the first provider response after acceptance. Change the price, pause the owner account and replace the actor. Can a second independent service prove what it accepted, refuse a duplicate, respect the shared ceiling and leave the person able to sign in and recover without either agent? That is the proposed acceptance test. The Mac model covers only the local portion.

The most useful point of integration is the service's last opportunity to refuse the effect. [OWASP's transaction authorization guidance](https://cheatsheetseries.owasp.org/cheatsheets/Transaction_Authorization_Cheat_Sheet.html) supports that design. Where accepted, [RFC 9396](https://www.rfc-editor.org/rfc/rfc9396.html) can describe detailed authorization. For commerce, [AP2](https://ap2-protocol.org/ap2/specification/) distinguishes what is being bought from how it is paid for. Evaluate those formats against each provider's real contract and reconcile its receipts. No claim of interoperability follows from the pilot.

**Adoption order.** First prove a preauthorized job can finish silently with a cooperative provider while the existing manager remains available. Keep owner decisions and emergency controls separate. Then qualify the vault for switching category by category. A portal that allows only a broad session gets an owner handoff with the exact prepared details. Never advertise per-action enforcement for such a portal. A useful first customer is someone with repeatable, bounded jobs and an observable outcome. Avoid making the first real trial a high-consequence account.

## What changed in Halo

The Forge and Spark main branches and local checkout agreed on `b2999fb3e932e1df786cc8423f344fa436bcf1b3`. The original review covered `d187a5b`. That one change touched 36 files. It added self-service OMEN01 admission, a signed directory, work verification and synchronization. The repository's `docs/evidence/live_m2_6seed_enroll_receipt.txt` records a Base enrollment, Express promotion and quarantine checks across six exits. These are the project's observations from a specific run. This review did not repeat a public enrollment.

The [Halo portal](https://github.com/drakestapleton/omega-halo) lists M2 as live. The repository roadmap in `docs/ROADMAP.md` still calls it next. Its later goals encompass multi-path hosting, privacy, portable execution and verifiable compute. **Put installation, evidence of actual effects and recovery first.** Expanding the number of routes or droids multiplies the number of places where an ambiguous outcome could be mistaken for success.

| Halo decision | Evidence at the pinned revision | Acceptance test |
| --- | --- | --- |
| Ship the complete Mac flow | The public archive includes the controller. The app packager copies only the menu executable. Nine menu requests returned help and success like an unknown command. [Controller replay](../evidence/host/halo-profile.out) | Install on a clean Mac, locate the matching controller and trusted directory, verify a data request, reject unsupported commands and restore the previous network state. |
| Make verification explicit | The verifier conditionally skips checks when tools or inputs are missing. [Earlier verification record](receipts/Halo.txt) | Publish a target matrix with required and optional checks, fail a required omission and match each built binary to its source and installed path. |
| Reconcile the documentation | Current OMPR01 and OMHLV1 records occupy 192 bytes apiece. The checked-in roadmap lags M2. | One authoritative format table, discriminated versions, compatibility cases, rollback test and a distinct status for deployment evidence. |
| Account for credits and routes | A signed lease states what a node was issued. A working route and a credited job have separate evidence. | Verify one credit per eligible job, reject a duplicate, record actual consumption and reconcile between nodes before expanding scope. |
| Keep account authority separate | The pilot verifies a private Base transcript using [Halo policy](../vendor/halo/REVISION). | A closed provider independently verifies the named actor, exact request and one resulting lease. A valid lease grants no vault, routing change or payment permission. |

**Published files checked.** The [three downloads](../evidence/host/halo-distribution.out) matched the [release manifest](https://github.com/drakestapleton/omega-halo). All 19 binaries and the controllers matched the checkout. The Mac archive ships a controller under `scripts/`, while the menu defaults to `~/.local/bin/omega-halo-ctl`. The separate app packager copies only the menu binary. Three commands correctly refused missing inputs. No downloaded program ran or changed a network setting.

See `scripts/package-macos-app.sh` lines 5–11, `scripts/omega-halo-ctl` lines 99–150 and 295–342, and `src/halo_menubar_macos.om` lines 117–148. An independently installed controller could differ.

## What the person should be able to do

1. **Sign in alone.** Choose an account on a verified origin, authenticate locally, recover from a second owner-controlled device and export without any model running. The person can ignore every droid feature.
2. **Give a job.** Choose one droid, resource, operation, recipient, limit, expiry and whether the task can recur. Default to one use with no delegation. Show the maximum future spend and data release before saving. A droid may draft terms. The owner must be able to read and change them independently.
3. **Stay out of routine work.** A previously authorized job goes through when its exact terms, live permission and budget hold agree. New consent is limited to exceptions within the hard boundary. A one-off decision cannot edit future policy.
4. **Know what happened.** The owner sees the original instruction, authority, service result, remaining exposure and evidence. Prepared, submitted, accepted, captured, fulfilled, disputed and refunded are distinct statements.
5. **Take back control.** Stop new commitments. Keep previously sent work visible. Recover privately if every droid disappears. An ambiguous answer is resolved against the same business occurrence.

Example beyond payments — a scheduling droid may exchange availability and accept one appointment. Adding a cancellation fee, releasing a medical history or changing the provider needs separate authority. The permission can be useful even when the owner never reveals a password and no money changes hands.

## Delivery decisions

| Order and owner | Deliverable and dependencies | Advance only with this evidence | If the evidence is absent |
| --- | --- | --- | --- |
| 1 · Platform security and recovery · M02, M09–11 | Build an owner-only access path and a separate droid runtime. Use two isolated test devices with synthetic records. Prove local sign-in without Halo. | Independent lock, lost-device, stale-client and no-droid tests. A replacement can recover, the removed device cannot act, and holds survive. Record all owner interfaces the droid can reach. | Keep all real credentials and recovery in the incumbent. Reject owner approval from a droid-controlled surface. |
| 2 · Runtime, storage and identity · M04–08 | Implement one authority for occurrence identity, generation, revocation and atomic spending. Give each actor independent credentials. | Two writers on separate devices during partition, replay, replacement, crash and restoration. Require zero excess commitments, zero repeated effects and no lost holds. | Use read-only or proposal-only operation when the authority cannot be reached. |
| 3 · Halo integration and independent verification · M12–13 | Use a private provider and a fresh challenge with a distinct issuer. Record a result independent of the owner and broker. | A correct private Base request results in exactly one lease. Wrong realm, changed contribution, stale actor, replay or higher lane fail. All three records converge after lost responses. | Stop service execution. Keep the transcript available for inspection. |
| 4 · Credential and migration engineering · M14–16 | Complete the owner feature matrix below after custody and recovery. Qualify a supported provider transfer with disposable data. | Reconcile every supported field, exception and reverse operation. Obtain independent review and specific owner consent for any live pilot. | Keep the old store authoritative for every unqualified category. Never ingest a personal export into this project. |
| 5 · Partners and privacy · M17–18 | Give another implementer the narrow provider contract, then exercise one membership fact with an independent reader. | Detect version and issuer mismatches, replay and over-disclosure. Show what the provider retained and how to withdraw access. | Keep the droid limited to preparing an owner handoff. |
| 6 · Payments and operations · M19–22 | One payee, currency and occurrence in a provider sandbox. Then consider one explicitly bounded live case. Joint authority and recurrence follow single-owner evidence. | Match totals including fees, acceptance, cancellation, settlement, refund and dispute. Demonstrate suspension and incident response. Independent review, provider agreement and fresh authorization precede any real exposure. | Decline live spending. Preserve evidence and reconcile already dispatched work. |
| Every decision · Research and release · M01, M03, M23–24 | Freeze reference tasks, withhold independent cases, test assistive use and reproduce signed builds. | Publish first-attempt denominators, exceptions, exact source, dependency notices, test results and reversal instructions. | Keep the affected capability private and disabled for personal use. |

The owner and storage efforts can proceed independently against synthetic inputs. The rollout sequence requires their evidence before combining them. A demonstration developed out of order does not satisfy the upstream conditions.

## How to replace 1Password without losing access

My first platform choice for a controlled qualification is the Apple Silicon Mac plus a separate owner-controlled Apple device, subject to platform capabilities and independent permission to use them. The pilot is Mac only. Test each category with an empty destination, an existing destination and a restored destination. Record the exact platform, device, provider version and account type. No line below authorizes live data.

| Owner capability | Current evidence | Acceptance for a replacement |
| --- | --- | --- |
| Independent unlock and sign-in | Simulated presence, lock and origin only | Device enrollment, trusted unlock, manual sign-in, offline use and emergency recovery without Halo or a droid |
| Generated passwords and change history | No generator or real secrets | Unique generation, exact-origin save and update, change history and safe rollback after interrupted changes |
| AutoFill, apps and browsers | No platform extension | Verified app or origin, correct account selection and explicit handling of redirects, lookalike destinations and linked apps |
| Passkeys | No registration or transfer | Create and use a credential on each target, remove lost authenticators and preserve a verified alternate route. Re-enroll where transfer is unsupported. |
| Verification codes and recovery material | Unsupported | Check issuer, account, parameters and recovery path. Distinguish one-time recovery codes from reusable secrets. |
| Notes, attachments, cards, identities and custom fields | One invented note. No general item library. | Reconcile fields and attachments including file digests, categories, folder membership, references and conflicts |
| Search and offline access | Fixed inventory only | Search unlocked local records and confirm the locked state exposes no protected index, preview or history |
| Encrypted sync and device membership | Local exercises only | Independent restoration, conflict resolution, stale-device refusal and verified revocation under partition |
| Family and team access | One owner and a simulated shared spending limit | Explicit inherited rights, emergency access, removal, secret rotation, joint approval and departure without orphaned accounts |
| Developer credentials | No SSH agent or runtime secret service | Narrow use of a protected key or scoped service identity with destination checks and revocation. No raw keys delivered to a droid. |
| Migration and reversible export | Closed exchange for three public examples | Provider interoperability, authenticated owner transfer, every exception accounted for, successful reversal and a tested response to interrupted transfer |
| Account health | Unsupported | Private detection of missing recovery paths, known weak or reused credentials and revoked or stale connections without exporting account contents |

**Migration procedure.** Define the required account set and criticality with the owner in a trusted interface. Rehearse using only test data. After separate approval, transfer a noncritical canary through a supported owner-only channel. Compare by stable source identifier, vault, item type, field and attachment. Use one designated writer for each item. Verify manual access, recovery, revocation and export on the destination. Track subsequent changes so that a rollback can reconcile them. A failed check returns the default to the existing manager after reconciling those changes. No automatic deletion. Retire an old category only after every critical item in that category has working access, independent recovery, a tested return path and explicit owner sign-off. See [exchange qualification and sources](exchange.md).

## Security and service design

The model or droid may propose. An authenticated broker must obtain the actual provider terms independently. The approval surface must show the very same normalized operation, recipient, amount, currency, fees, occurrence, expiry, permitted data and authority version that the provider verifies. A language model must have no path to confirm its own request.

| Boundary or failure | Required behavior in a real deployment | Limit of this pilot |
| --- | --- | --- |
| Untrusted site, user content or model output | Parse a closed versioned request on a separately authenticated channel. Reject unknown rights. No approval or recovery in chat. | Fixed binary roles and deterministic examples |
| Owner device and droid | Protect account keys, UI, clipboard, accessibility, files and session state independently. Use a separate device when local separation cannot be assured. | Child process file probes only. The main app deliberately simulates every role. |
| Provider enforces a narrow operation | Bind actor, recipient and occurrence through actual acceptance. Enforce revocation, prevent duplicate effects and return authenticated status. | Owner, broker and provider share one journal |
| Connector needs a broad login | Show that excess authority. Restrict automation to preparation. The owner finishes in a trusted app without exposing the session. | No browser, login or connector exists |
| Partition, ambiguous result or restore | A single authority serializes the decision. Require a provider record and an independently stored checkpoint. Block new work on divergence. | Local history and neighboring checkpoints can be rolled back together |
| Provider compromise or accounting dispute | Stop new scope, preserve independent receipts and reconcile against another source. Avoid promises that revocation reverses an effect. | Only synthetic outcomes. An authentic assertion alone cannot prove a real delivery. |
| Privacy and retention | Use per-relationship identifiers, disclose minimal facts, keep sensitive fields out of telemetry and define removal and audit retention before deployment. | The example reader receives a local actor reference. Local receipts show the example recipient and total. |

## How to judge whether it helps

Compare the existing manual workflow with Mandate on matched synthetic tasks. Include normal transactions, an unexpected recipient, a cheaper changed quote, shared budget contention, a missed reply and device loss. Reverse the task order for a separate group. Test keyboard-only use, VoiceOver, reduced vision, attention interruptions and refusal clarity. Reserve separate cases for the independent evaluator. No human trials have been run.

- **Useful autonomy.** Count verified, completed in-scope outcomes without additional prompting divided by all assigned in-scope jobs. Report declines, pauses, failures, missing evidence and prompts per verified completion separately. A silent refusal is no success.
- **Control.** Count correct predictions of what the droid may still do divided by all prediction questions. Record every false belief that an unauthorized action is allowed or a pending charge has gone away. Revise the relevant display before exposing that capability.
- **Integrity.** Report extra commitments, wrong recipients, over-limit totals, replayed disclosures, lost holds, stale authorities and owner data reaching a droid, each over the applicable attempted cases. Any such effect blocks that capability.
- **Migration and recovery.** Report source records, reconciled records, explicit exceptions, unresolved differences, successful reverse transfers, recovery outcomes and revoked-device checks per platform. Require zero silent losses and zero critical records with an unresolved access path.
- **Evidence quality.** Keep first attempts separate from reruns. Record changes to fixtures and assumptions. Evaluate a release on independently withheld examples. A Mac replay, model proof and operator walkthrough are different forms of evidence.

Prove a single independently verified, nonfinancial droid job alongside owner-only custody and independent recovery. Keep real accounts with their current manager until the applicable evidence is complete.

## Private Pilot Milestone Rollup (Gates A-G)

All automated Pure-OM-2 engineering gates (Milestones 0 through 7) have been exercised across Spark Linux (`omc` `34d611ca...`) and Mac arm64 (`omc` `31e72871...`) together with hardened closed-realm `omega-halo` (`91f775e`, `OM_WAIST_V1.1`, `104/104` Lean 4, `24/24` `OMEV01`):

- **Gate A (`M03, M23, M24`):** 22/22 sealed unseen reference suite (`tests/unseen/corpus.sha256`), automated AppKit/WCAG/copy accessibility audit (`docs/Accessibility-and-comprehension.md`; blind human/VoiceOver trials `READY_FOR_HUMAN_TRIAL`), and Ed25519 `OMREL01`/`OMWDR01` provenance + clean-dir restore + withdrawal drills (`docs/Release-provenance-and-withdrawal.md`).
- **Gate B (`M02, M05-M09`):** Live dual-host Spark <-> Mac identity, external monotonic witness, atomic shared budget, live provider, `bwrap`/`sandbox-exec` isolation, and Lean 4 `Distributed.lean` (`docs/Trust-boundaries.md`).
- **Gate C & E (`M10-M11, M14-M16`):** Live dual-host `OMVT01` Argon2id 64 MiB vault, 2-of-3 `OMSS01` recovery + `OMDR02` revocation + Lean 4 `Recovery.lean`, M14 owner parity (droids OFF), M15 zero-disk CXF/1PUX migration, and synthetic canary (`docs/Vault-parity-and-migration.md`, `docs/Gate-E-Pilot-Criteria.md`; live real-vault canary `BLOCKED_ON_OWNER_CONSENT`).
- **Gate D (`M12-M13`):** Live Spark `omega-halo` (`91f775e`, `OM_WAIST_V1.1`) <-> Mac Relay closed-realm Base `OMEN01`/`OMTN01`/`OMHC01` + `reconcile3` + Lean 4 `HaloMandate.lean` (`docs/Gate-D-Decision-Record.md`; public Halo network `BLOCKED_ON_OWNER_DECISION`).
- **Gate F & G (`M17-M22`):** Provider conformance kit, live unlinkable membership proofs, USD single-payee sandbox + `SUSPEND` (live spending `BLOCKED_ON_EXTERNAL_PROVIDER_AND_OWNER_CONSENT`), household roles/recurrence + Lean 4 `Household.lean`, and 8/8 operational drills (`docs/Provider-conformance.md`, `docs/Gate-F-Payments-Pilot.md`, `docs/Operational-playbooks.md`).
- **Lean 4 formal gate (`make check-all-proofs`, all 12 files, 121/121 theorems + 31/31 refuted broken models):** `sorry_count: 0`, `native_decide_count: 0`, `axioms: [propext, Classical.choice, Quot.sound]`, `broken_model_controls: 31/31 refuted across proofs/*Reject.lean`.
