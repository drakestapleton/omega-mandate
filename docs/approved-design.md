# Omega Mandate | Engineering decisions

Private proposal for an Omega identity product. This document describes the production design. For what the Mac application actually does, see [Evidence](Evidence.md). All examples use fictional accounts.

## 1. First product decision

Create an owner-controlled place to manage **accounts and what other actors are allowed to do with them**. One person can use the vault without ever delegating. One provider can adopt the action verifier without adopting a vault. A droid can change model, runtime or vendor without inheriting another instance’s rights.

Use a separate private project. Keep the secret store and the owner’s control plane off the Halo mesh. Let Halo provide an initial test service. Put no compulsory VPN, public identity, wallet address, proof-of-work requirement, public transaction log or universal subscription in front of account recovery.

### Day-to-day experience

- **Accounts.** Search and use a passkey, password, code, note or document. Show the authoritative origin, current sign-in method, known devices and recovery status. For each provider, report the exact operations it can enforce and any broader sessions still held by a connector.
- **Permissions.** Ask “What could this droid do if I never respond again?” Show maximum additional cost per currency and recipient, unresolved prior commitments, data it can disclose, authority it can pass along, the reason access ends and the services it cannot use. Tapping a permission shows its source and revocation route.
- **Requests.** Show the smallest decision, such as “Pay Cedar Domains $5 more for this one renewal?” Let owners refuse, approve exactly once or open the rule editor in a separate step. Do not promote a one-off yes into a standing rule. Do not put approve buttons in chat, lock-screen notifications, web content or remote droid screens.
- **Activity.** Group the original instruction, decision, submission, provider observation and dispute by occurrence. Let the user ask “Why was this allowed?” and see the recorded rule version, actor, terms and remaining permission. A generated explanation may summarize the record. It cannot be the record.
- **Emergency controls.** Pause one droid, a service, all new commitments or a subset such as outgoing payments. Show requests already sent. Make loss reporting reachable from a previously enrolled device without approval from the missing one.

Default to no grant, no onward delegation and private owner sign-in. Offer the most useful narrowly scoped permission first. An unusable or unavailable provider gets an owner handoff. Leave existing credentials available for manual use.

### Two examples beyond the demo

**Arrange a visit.** A person asks their scheduling droid to arrange a visit with an existing provider. It may exchange availability through a narrow booking endpoint and use one invitation. Releasing a full calendar, submitting new personal history, accepting a cancellation fee or agreeing to new terms is outside the job. If a provider only supports an interactive portal, prepare the details privately for the person. The droid gets the accepted appointment reference where authorized.

**Run a household purchase.** A person allows a droid to reorder approved supplies at approved sellers under a shared ceiling. The droid may obtain quotes and propose substitutions. Each seller sees its own requested order and a service-specific identity. Payment, shipping address disclosure and substitution are separate decisions. A household co-owner can require joint approval above a threshold. Two droids cannot each spend the full pool. Replacing a failed droid does not create a new order.

## 2. Separate authentication, authority and evidence

| Question | Authority in the proposed system | What it cannot establish alone |
| --- | --- | --- |
| Who controls the account? | A verified owner, supported authenticator and enrollment record | Agreement to a specific charge or export |
| Which actor is asking? | A named droid instance with its own device-bound or workload-bound credential, owner and lifecycle | Permission to inherit the owner’s web session |
| What did the owner allow? | A specific grant or an exact one-off approval in trusted UI | An obligation the provider never accepted |
| Can a request be sent now? | Live authorization state, reservation and final action check | A completed outcome |
| Did the service accept it? | A verified, bound event from the expected provider | Fulfillment, final settlement or absence of a dispute |

The droid authenticates as itself. Prefer a different service identifier for each relationship. A service can still learn the underlying account when necessary and permitted. Pairwise identifiers reduce correlation. They do not make a merchant blind to a known customer, delivery address or connection metadata.

### Proposed boundaries

1. **Owner authenticator and wallet.** Hold personal recovery authority and sign-ins on approved platforms. Only this surface may grant, re-enroll devices, approve exceptional terms or change the hard policy. Trusted prompts display independently retrieved provider terms.
2. **Droid runtime.** Can propose, request a permitted status and receive a minimal result. Treat model outputs, partner text, browsing data and unverified tool responses as untrusted. A model with shell access to the owner process or the ability to drive the approval UI violates the design. Isolate it under a separate protection boundary. Ensure it cannot read screen contents, clipboard, accessibility state, browser profiles or files belonging to the owner.
3. **Omega rule evaluator.** Deterministic seeded Omega parses closed, versioned fields. It returns a typed refusal, owner review or a narrowly bounded authorization decision. Any language model may draft a candidate rule. Only the policy editor can activate it. Suggestions based on history show an exact before-and-after comparison.
4. **Local authority and reservation service.** Own the authoritative generation of each grant, outstanding commitments, revocations, budgets and unresolved attempts. Use serialized, crash-safe writes. Defer if a current shared limit cannot be checked. Display “unknown” for a maximum that cannot actually be calculated.
5. **AEGIS and effect adapter.** Check the selected operation, scope, evidence requirements and the final representation. A protocol-specific adapter can execute only its defined operation against a pinned service identity. The adapter cannot grant itself access. Long-lived secret material stays outside the droid, config, environment, diagnostics, memory retrieval, analytics and receipts.
6. **Provider.** Enforce the checked terms at the service and tie a unique occurrence to its outcome. The provider or an authorized payment participant should return evidence to an owner-controlled endpoint independently of the droid. For dispute handling, preserve each actor’s attribution.
7. **Owner evidence store.** Keep the narrow record needed for support and reconciliation. Give the droid an opaque reference and permitted status only. No public record of purchases or account relationships. Export selectively for disputes, subject to a deliberate owner action.

When truly unattended work is required, the person authorizes a narrowly defined, expiring delegated operation in advance. A separate worker can hold the ability to prove its own identity. It never gets the owner’s passkey, reusable session or recovery credential. If the provider requires a live human authentication ceremony, pause for it. A simulated click, remote confirmation generated by a droid or reusable code is no substitute.

## 3. Service interface to specify before implementation

The table describes semantic fields, not a new public wire standard or deployed endpoints. Use the provider’s existing protocol and typed extension points where supported. Select an unambiguous versioned encoding and independent test vectors before implementing real signatures. Keep authorization and settlement records separate.

| Record | Required meaning | Who may create or attest it |
| --- | --- | --- |
| Owner grant | Version, service-scoped subject, allowed actor, operation, exact resources, provider and payee identifiers, purpose, permitted outputs, maximum units, monetary bounds, recurrence, audience, expiry, revocation epoch, approval class, delegation depth and parent | Owner authority after verified, informed consent |
| Proposal | Grant reference, intended action, requested outcome, constrained preferences, correlation reference | Authorized droid, still treated as untrusted |
| Quote | Validated service identity, actual account and payee, normalized item and quantity, price, currency, tax, fees, renewal conditions, cancellation obligations, receiver of each data field, material terms version, validity and unique offer | Trusted provider channel, independently resolved by the adapter |
| Decision | Exact input commitments, policy version, outcome, reason, effective limit, consulted grant chain, actor and outstanding exposure | Local decision process |
| One-time approval | Exact normalized decision and quote, actor, owner, approval challenge, freshness, one occurrence and explicit permission to commit | Trusted owner UI plus verified authenticator |
| Reservation | Authoritative account or household, amount and currency, unique occurrence, attempt, actor, grant version, pending exposures and durable state | Single logical writer for that limit |
| Submission | Only the permitted operation, expected service, required credential proof, exact terms, one occurrence and effect-specific replay protection | Authorized isolated adapter or provider-native client |
| Observation | Original request, attempt, actor, account reference, service, resource, terms, acknowledged outcome and any settlement or follow-up state | Verified provider or payment participant, labeled by source |
| Receipt | Grant and decision references, committed terms, result, exposure changes, evidence level, dispute path, retention class and superseding observations | Owner’s evidence service after independent checks |

Represent cost in checked integer minor units under a fixed currency and explicit rounding rules. Avoid floating-point amounts and hidden currency conversions. Distinguish a merchant name displayed to the person from verified merchant, account and payee identifiers. Reject unknown operations, missing fees, ambiguous quantities, unrecognized critical extensions and unsupported versions. Display all material changes using a fixed trustworthy rendering. A dollar amount and a friendly merchant label alone are inadequate.

### Decision sequence

1. Resolve the owner, purpose, actor instance and proposed grant. Verify the grant chain to a trusted owner, the recipient, any delegation depth, the current revocation epoch and device state. For the first release, forbid onward delegation.
2. Resolve the exact provider terms independently. Match the provider identity, account, subject, operation, resource, audience, allowed fields, payee, freshness and terms version. A changed quote goes through a fresh review. Unknown fields or an unbounded session end the automated path.
3. Apply every applicable condition. A global rule, service rule and grant are intersected. A deny overrides a more permissive child. Apply hard bounds before showing an exception. Only a change explicitly marked eligible for review can reach that screen.
4. Collect the owner’s exact decision where required. Bind it to the normalized request, version and unique review. A stale, consumed, canceled or altered review cannot execute. Duplicated prompts reuse the same pending review or wait. Never let a new proposal replace the contents of an open owner prompt.
5. At commitment, revalidate the actual outbound request. In one serialized operation check the occurrence, available balance, outstanding reservations and authority generation. Reserve the permitted maximum, consume the approval and durably record the pending attempt before any external effect.
6. Send to the approved service. The service checks the actor, terms, unique occurrence and authority it can independently verify. It must not accept a second commitment under a different retry or replacement grant. If its response is lost or ambiguous, preserve the hold and query only.
7. Verify provider evidence against the original stored request and attempt, even after a pause, recovery or revocation. A confirmed result closes the occurrence. A verified definitive refusal closes this one-use example. A missing record, timeout or partial result leaves the request unresolved. New work needs a separate evaluation.
8. For spending, carry distinct states for authorization, capture, fulfillment, adjustment, cancellation, refund and dispute. Do not add available budget from an anticipated refund or unpaid cancellation until authoritative evidence justifies it. An owner can raise a dispute without authorizing another purchase.

### Across multiple droids and devices

- One occurrence is defined by the owner-approved business event. It survives droid replacement, quote changes, retries, provider reconnects, device restoration and changes to the local grant identifier. One renewal of a particular domain for a specified period is one occurrence.
- Apply household limits, per-provider limits, overlapping parent permissions, co-approval and per-occurrence rules in the same admission decision. Account for reservations and outstanding authorizations. Do not add independent maxima when their resources overlap.
- For a valid one-currency state, admission requires the requested maximum to fit in the budget left after committed spend and held exposure. Check operands before subtraction and reject overflow. Charge every relevant dimension. A shared reservation wins or loses atomically.
- Replicate encrypted facts and evidence separately from the authority to spend. An eventually consistent merge cannot enforce a shared hard ceiling by itself. Begin with a single authoritative writer or committed consensus. Disable offline spending. Consider separately issued non-overlapping allowances only after a conservation proof and lost-device tests.
- A local pause prevents new local requests. Provider revocation needs confirmation. An offline device, old connector or provider lacking enforceable revocation must be marked uncertain. If a request already crossed the commitment boundary, continue read-only reconciliation. Never promise a universal instant undo.

## 4. Custody, sign-in and migration

### Owner access independent of a droid

Recommend hardware-bound device credentials, an independently reviewed encrypted object store and an authenticated encrypted backup and synchronization protocol. Use supported platform facilities for sensitive operations. Keep the owner’s authority distinct from droid credentials, grant signing, service authentication, device enrollment and recovery. Do not design a new cipher or turn an exportable seed into the sole root of every relationship.

Prove the controls on each target. Platform access groups, lock state, backup and restore behavior, high-risk reauthentication and user-presence policies differ. A hardware-protected key does not protect every plaintext value an authorized process can read. Explicitly bound what happens on unlock, while a trusted component is compromised and after device removal. Keep secrets out of searchable plaintext, crash reports, cloud logs, browser profiles and clipboard history.

Start with owner-controlled Mac and phone flows. Qualify the actual credential provider capabilities, operating-system approvals, signing, device entitlements, native AutoFill and passkey interoperability before claiming support. Run browser and mobile acceptance separately. Offer accessible approval and recovery routes for owners who cannot use biometrics or their primary device. Manual sign-in remains available without connecting a droid.

An account that only offers passwords and second factors can still be useful to the human. The owner-only credential provider can fill a verified origin in a private, isolated surface. No droid gets the resulting session, screen, raw code, autofill value or control of that browser. A full browser handoff back to the droid would break this boundary. Limit clipboard workflows and clearly explain any unavoidable exposure.

### Recovery and sharing

- Pre-enroll a separate device. Test a protected offline recovery kit before trusting it. Explain what is recoverable by whom and what may be permanently lost. Resolve the tension between device-only keys and backup by treating recovery as a separately authorized ceremony and re-enrolling nontransferable service credentials.
- Recovery may restore access to encrypted records. Individual providers can require separate recovery. Rebuild a trusted device roster, rotate affected material, reconcile old sessions and keep every old grant disabled. Verify current authority before importing any synchronized or restored state.
- For a household, separate personal, joint and emergency scopes. A co-owner may authorize shared spending without viewing the other person’s passwords. A droid cannot add a signer or appoint a recovery contact. A copied family password remains known after access is revoked and must be rotated at the source.
- For organizations, distinguish membership from asset ownership, use separately governed join and leave flows, and retain an auditable, tested break-glass route. A departing employee loses organizational access without surrendering their personal vault. Travel mode, emergency delegates and incapacity policies need explicit consent and their own review before release.

### Migration acceptance

Use a synthetic vault corpus with duplicates, incorrect links, multiple accounts per origin, custom fields, files, passkeys, second-factor enrollments, identities, permissions and unsupported categories. Reconcile every record to a unique destination or a documented exception. A matching count alone can hide one duplicate and one omission.

Give priority to root email, device accounts, domain administration, financial accounts, identity providers, developer access and recovery contacts. Verify per-account ownership, primary login, independent recovery, shared access and return to the previous manager. Mark each unknown explicitly. Leave unsupported accounts with the incumbent. Defer all live import, export or deletion until the owner authorizes the reviewed mechanism.

The [1Password export guide](https://support.1password.com/export/) distinguishes direct mobile transfers from desktop exports. A desktop [1PUX file](https://support.1password.com/1pux-format/) contains unencrypted material. Do not route such a file through a droid or the workspace. Prefer compatible direct exchange or re-enrollment. If a required path cannot meet the no-plaintext-disk rule, leave it unsupported. Build a portable, encrypted exit and verify restore before any cutover.

## 5. External contracts and ecosystem fit

- Use [WebAuthn](https://www.w3.org/TR/webauthn-3/) for human authentication where supported. A relying-party login does not by itself show the person reviewed a merchant, amount or recurring obligation. Bind the actual approval challenge to the owner-visible action. Consult [OWASP’s transaction authorization guidance](https://cheatsheetseries.owasp.org/cheatsheets/Transaction_Authorization_Cheat_Sheet.html).
- Map compatible service authorizations to [RFC 9396](https://www.rfc-editor.org/rfc/rfc9396.html), acting relationships to [RFC 8693](https://www.rfc-editor.org/rfc/rfc8693.html) and audience restriction to [RFC 8707](https://www.rfc-editor.org/rfc/rfc8707.html). Require the resource server to enforce those details. Use the [OAuth security BCP](https://www.rfc-editor.org/rfc/rfc9700.html) and provider-supported revocation, including [RFC 7009](https://www.rfc-editor.org/rfc/rfc7009.html) where available. Keep previous sessions visible until independently closed.
- [DPoP request integrity limits](https://www.rfc-editor.org/rfc/rfc9449.html#section-11.7) leave body binding to the application. Choose supported transaction protections and an explicit coverage profile, for example [HTTP Message Signatures](https://www.rfc-editor.org/rfc/rfc9421.html) with a verified content digest and covered semantics. A valid signature without acceptable terms is still a denial.
- For supported commerce providers, map exact checkout and payment evidence to the partner’s [AP2 profile](https://ap2-protocol.org/ap2/specification/). Validate consent, authorization and settlement separately. Never claim AP2 support because a local structure is called a mandate.
- For membership, require an acceptable issuer, audience, purpose, freshness, holder binding and replay protection. Use a selective or derived proof supported by both parties. If only a full record is accepted, stop. [W3C Verifiable Credentials](https://www.w3.org/TR/vc-data-model-2.0/) and [OpenID4VP](https://openid.net/specs/openid-4-verifiable-presentations-1_0.html) inform the design. Neither label alone establishes unlinkability.
- Align device protection with platform guarantees such as [Apple Keychain protection](https://support.apple.com/guide/security/keychain-data-protection-secb0694df1a/web). Use [NIST authenticator lifecycle guidance](https://pages.nist.gov/800-63-4/sp800-63b/events/) to review recovery notifications and binding changes. These are design references, with no certification claim.

## 6. Omega integration record

Interplane sources were read at the revisions listed in [versions.txt](receipts/versions.txt). Use the indicated paths to verify the following decisions.

| Project | Evidence | Recommendation |
| --- | --- | --- |
| omega-halo | b2999fb, docs/WAIST_V1.md sections 3 and 4, halo.waist.tsv, proofs/HaloPolicyLaw.lean, docs/ROADMAP.md, docs/evidence/live_m2_6seed_enroll_receipt.txt | Keep OMPR01 realm membership, OMHLV1 lease entitlement and OMEN01 enrollment distinct from permission to act. Test one prepared enrollment without issuing household or payment authority. |
| omega-mv | ecb9ee4, seed/authority/README.md and action.om, delegate.om, reserve.om, store.om, dispatch.om | Reuse reviewed transition functions. Existing file and dispatch examples are useful test inputs. They do not qualify a provider, crash-safe multi-item transaction or custody implementation. |
| aien-architecture-mv | 27d505a, docs/adr/0005-effect-broker.md, 0006-vault-only.md, 0007-jspace-effect-boundary.md, 0047-open-humanity-constitutional-layer.md | A proposal passes through Omega, PHYSICS and AEGIS before the specific broker acts. Preserve evidence. No writes from alternative plans. Keep configuration reference-only. |
| open-humanity | 035e3ab, CONSTITUTION.md, personal data firewall and identity quarantine | Separate private records, trusted identity and external proposals. Do not allow prompts to silently change owner identity or permissions. |
| hop | 3d84889, Sources/Vault.swift | The Mac Keychain precedent helps define owner custody. Never expose its raw secret retrieval interface to a droid. |
| omega-browser | e2c5f3e, mac/om/omega_browser.om | Reuse the native AppKit calling pattern. Design the owner-only browser and credential provider behind a separate isolation boundary. |
| omega-droids | 1e8238c, README.md and docs/FORMATS.md | Attach the actor and proposal contract to the droid boundary. No implicit account authority, delegated sign-in or personal telemetry. |

### What changed in Halo

The earlier Halo review covers d187a5b. The checkout now fast-forwards to b2999fb, which adds enrollment source, a signed directory, policy artifacts and a six-seed enrollment record. The current roadmap still calls M2 next and refers to the historical 160-byte personal certificate. The 192-byte definition in the wire specification and the disjoint-layout proof supersede that size. Reconcile the roadmap before a pilot. See [Halo.txt](receipts/Halo.txt) for the source and checked-in manifest checks. They do not re-run an external enrollment or prove a working tunnel.

The first pilot should use a separate, closed test instance. Keep public admission unchanged. Require the same droid challenge and contribution rules as the target service. The test additionally verifies exact actor, one action, target, quote or prepared evidence, owner intent and occurrence. Separate the service’s test credential from any owner or production key. Retain an explicit no-effect control and block alternate routes to the test handler. An admission confirmation must never be presented as a merchant or identity credential.

## 7. Product choices still open

Choose the first real platform pair after the device-custody and accessibility tests. Evaluate supported credential transfer, service-side revocation, receipt semantics and operator support first. Keep the owner’s authority portable. Prefer open verification fixtures and a replacement path for every provider over a mandatory hosted identity intermediary. Start with individuals who operate their own droids, then extend shared household and organization controls behind separate tests.

The proposed architecture assumes an isolated owner path, a non-bypassable actor boundary, current authorization state and honest or verifiable service evidence. If one assumption fails, reduce the available autonomy. A provider that will only sell access to an unrestricted session cannot support this promise, regardless of how reliable the droid appears.

### Scope of the proof record

The following concerns only the standalone Mandate model in this package. Halo source references are repository observations. No live service or deployed system is covered. The per-declaration output and the rejected false statement are linked from [Evidence](Evidence.md).

```text
Lean 4.32.2
sorry_count: 0
native_decide_count: 0
#print axioms: [propext, Quot.sound]
broken_model_controls: price_swap_control refuted, lost_reply_control refuted, RejectControl.lean rejected
```
