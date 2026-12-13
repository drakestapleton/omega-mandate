# The agent interface

The private build exposes one named job per process. A separate controller starts the correct executable with an absolute directory argument. No command from an agent can set that directory. With no argument, the host uses the current directory. Use an empty, private, local directory for provisioning. A missing or invalid plan never enables automatic setup. The server reads standard input and writes replies on standard output. There is no listening socket, background process or polling loop.

## What a host exposes

| Job | MCP process | Omega process | Fictional authorization |
| --- | --- | --- | --- |
| `orbit.renew` | `mandate-scout` | `droid-scout` | Cedar Domains, orbit.example, one renewal |
| `meadow.renew` | `mandate-nova` | `droid-nova` | Cedar Domains, meadow.example, one renewal |
| `membership.entry` | `mandate-pip` | `droid-pip` | One prepared membership assertion to reader.example for entry |
| `halo.base` | `mandate-relay` | `droid-relay` | One prepared private Base admission transcript |

The desktop UI and the earlier command consoles belong to other exercises. A model should see the two tools from one host process. It should never receive the host directory, the owner program, a general execution tool, the exception reader, the setup program or privileged role controls. The test Mac uses fixed compiled roles and one OS user. The role labels and client metadata are unauthenticated. Filesystem access defeats this separation. Keep the executable and its configuration under a host's control in a future deployment.

### MCP

See the [machine contract](agent-contract.json), [schemas](agent-tools.json) and [copyable agent instructions](Droid.md). The only tools are `mandate_check({})` and `mandate_run({"reference":"…"})`. The latter may append records. The droid cannot set a quote, account, policy, actor, provider result, recovery instruction or approval value. A successful request does not by itself mean a successful job. Both forms of content give the same result. Check the returned state, even for a client that marks a tool error.

The two tested paths are the [2025-11-25 lifecycle](https://modelcontextprotocol.io/specification/2025-11-25/basic/lifecycle) with `initialize` and `notifications/initialized`, and [2026-07-28](https://modelcontextprotocol.io/specification/2026-07-28/basic) with per-request metadata. The latter supports `server/discover` and returns the version error for an unsupported declared version. Both support `ping`, `tools/list` and `tools/call`. There are no model prompts, arbitrary resource readers, HTTP transport or unsolicited server requests. The tool listing is fixed for this build.

This is a bounded subset. One JSON object per LF, at most 8,192 bytes before LF, maximum nesting 16, 2,044 tape tokens, 32 keys per object, 128 decoded bytes per key, 258 source bytes for a string or integer ID and 128 source bytes for an offered modern protocol version. Duplicate keys are compared after decoding. Malformed JSON, invalid parameters and unknown methods give protocol errors. Missing-ID tool notifications do not execute. An unfinished final frame or oversized line ends the process with exit 21 before that frame can run. Host setup failures use 39. Closing a connection cannot cancel an already accepted request.

### Native droid messages

Use the private numeric frames below. The host passes one frame with LF and EOF to the fixed channel and receives one reply. The small `next-job` peer accepts a reply and emits a run frame only for a permitted next step. A valid wait, stop or hold yields no bytes. A malformed request or an inconsistent advance fails with exit 21. These frames are local to this exercise. They carry no Omegese codebook signatures, Halo network rights or T-002 semantics.

| Operation | Layout | Bytes |
| --- | --- | --- |
| Read | `OMDJ01 1\n` | 9 |
| Advance | `OMDJ01 2 <reference>\n` | 74 |
| Wake after a decision | `OMDW01 1 <reference>\n` | 74 |
| Result | `OMDR01 <ss> <n> <reference> <receipt>\n` | 142 |

Reference and receipt are each 64 lowercase hex characters. For an absent value the native channel emits 64 zeros. The MCP channel omits it. The two-digit state and one-digit action use the array indices in [the contract](agent-contract.json). Exit zero means the frame was understood. Read the response for the business outcome.

| State | Interpretation | Action for the worker |
| --- | --- | --- |
| 01 ready | In scope at this snapshot | Pass the same reference once. |
| 02 exception available | One quote is eligible for a decision | Queue once. No decision can be submitted through the agent channel. |
| 03 awaiting decision | A single owner record is outstanding | Park. A later event can resume it. |
| 04 reserved | A hold exists | Follow `execute` only if still permitted. Otherwise park. |
| 05 outcome unknown | A hold exists and no settled answer is known to the broker | Observe the original result only if available. Otherwise keep the hold. |
| 06 accepted | The broker observed acceptance | Settlement is a separate step requiring current authority. |
| 07 completed | The local required effects are recorded | Persist the receipt and finish. |
| 08 blocked | Outside the rule, hard ceiling, current budget or active authority | Stop. No prompt. |
| 09 declined | The owner fixture refused this occurrence | Stop. Do not re-ask. |
| 10 refused | The provider fixture proved no effect | Stop. The matching hold was released. |
| 11 reference mismatch | The job, profile or generation does not match | Read at most once. Never resubmit as a different job. |
| 12 unavailable | The plan, ledger or service state cannot be established | Park. Have the host verify the state independently. |
| 13 closed | The opportunity was invalidated or a later event closed it | Stop. Avoid claiming owner refusal. |
| 14 changed | Another writer or an append failure prevented a step | Read at most once. Preserve the original occurrence. |

## Owner events

`exceptions` is a separate read-only snapshot. Its normal output is empty. A pending row has a stable request identifier, the named droid, operation, destination, payee, final amount, automatic limit, review number and one-use scope. A delivery system must deduplicate by that request, including across restarts. Reading a snapshot multiple times can return the same row. This build sends zero notifications and makes no guarantee about an external notification service.

A separate **test-only** actor in `tests/agent/reply.om` simulates a decision on that exact request. It does not authenticate a human. On a recorded answer it emits the original channel reference as a wake signal. A wake rechecks the ledger and cannot originate an offer, authorize a decision or resume an unreviewed reservation. A wrong-channel signal fails. A declined job stays declined. The original assigned agent can inspect the result after a lost signal. Client retry is never proof of an outcome. This interface has no authenticated delivery or persistent event subscriber.

## Reproducing a fresh exercise

Only in an isolated host directory, the separate `prepare` fixture program reads a single digit followed by LF and EOF. It refuses reuse. An ordinary run creates four prior grants. The shared cap is $50. A regular renewal can cost at most $30 automatically and $40 by exact review, including fees. The third fixture changes Scout's automatic limit to $35 to test a lost response. Dollar values are synthetic. No real provider is contacted.

| Input | Meaning |
| --- | --- |
| 1 | Ordinary $24 and $15 jobs, one fact and one private Base case |
| 2 | Scout requests $35 against a $30 rule |
| 3 | An allowed $35 acceptance loses its response. Nova's $24 would exceed the pool. |
| 4 | Service refusal |
| 5 | $40.01 is over the ceiling |
| 6 | No prior grants |
| 7 | No answer can be established after dispatch |
| 8 | Two $30 jobs compete for $50 |

## What an identifier proves

All comparisons here use SHA-256 over the listed concatenation. Integer words are unsigned little endian. These values support correlation and integrity checks within an intact exercise. They do not authenticate a party.

- The 96-byte plan includes `OMPLAN01`, mode, a 16-byte public exercise identifier, a 32-byte grant-prefix tip and the digest of those first 64 bytes.
- The job reference binds `OMJOB001`, the binary plan digest, the slot and the grant generation. The service dispatch marker stores the binary job reference and the exact 32-byte reservation tip. Exclusive file creation elects one local claimant.
- The owner ticket binds `OMASK001`, the binary plan digest and the 32-byte proposal tip. The proposal commits to the exact quote. Unrelated work can change the latest revision without creating another decision.
- The outcome handle binds `OMRCPT01`, the binary plan digest, the slot and the 64 ASCII hex characters of the most recent relevant outcome tip. Receipts can change after a new settlement event. A completed unchanged job returns the same handle after restart.
- Numbered journal records and paired tips are replayed in order. Missing halves, gaps, wrong links and mismatched markers stop the job. Removing all copies of a tail, losing a marker before an answer, or rolling back the whole directory may escape detection. A separate authoritative service, monotonic evidence and tested crash recovery are required for real use.

The fixed-capacity local ledger has 256 event positions. Appendix checks and simulation live in the [agent evidence](../evidence/agent/README.md). The client controls its own host approval policy. No general unattended tool permission is implied by the program.
