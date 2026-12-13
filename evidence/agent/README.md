# Agent release evidence

**Scope** · Local exercise build 0.3.0 · source `2859467d032bf351911ffedc7d0bcf507b92262f` · tree `0cd6ffbabf24cd55218db1997571edc828a3df92`. All jobs, approvals and example providers are fictional. The earlier [Mac pilot evidence](../README.md) remains separate. Read the [critical review](Review.md) before interpreting any result.

## Start with the behavior

| Evidence | Check | What passed |
| --- | --- | --- |
| [Numeric messages](host/ordinary.out), [ledger totals](host/owner-status.out), [four receipt inputs](host/receipts.tsv) | After four setup grants, the host routed each check through a separate Omega peer under the disposable test sandbox. | Four jobs, four distinct receipts, zero pending owner rows and zero new records on repeat. The two renewals total 3,900 cents with 1,100 available. The other jobs replayed prepared fact and Halo records. |
| [One pending request](host/exception.json), [decision and wake](host/decision.out) | $35 including fees against $30 automatic, then $15 of unrelated work. | The ticket stayed identical through repeated requests and unrelated work. The independent test actor answered once. An early signal could not open a request. A different channel could not use it. Decline, stop and replay all had distinct results. |
| [Ambiguous and blocked cases](host/outcomes.out) | Lost response, hard limit, closed profile, terminal refusal, no answer and six damaged histories. | The observed acceptance preceded settlement. A $35 hold blocked the $24 sibling. Missing evidence kept a $24 hold. A damaged plan, marker or journal returned unavailable. |
| [Parallel attempts](host/races.tsv) and [six run summaries](host/races.out) | Six runs of eight repetitions of three scenarios. Each repetition used four same-job workers, two competing jobs and four exception workers. | 144 trials and 480 initial worker calls. All 48 ordinary trials converged on one receipt. All 48 competing trials committed one $30 job. All 48 exception trials yielded one pending decision. |
| [Protocol exchange](clients/loop.jsonl), [negative inputs](../../tests/agent/data/negative.in) and [expected errors](../../tests/agent/data/errors.tsv) | Current and legacy framing, wrong price, unknown tool, wrong channel, malformed input, duplicate keys including escapes and missing IDs. | All 43 negative frames made zero new records. 41 returned errors and two notifications had no reply. Separate incomplete and oversized streams ended with exit 21. A valid job then finished and survived restart. |
| [Legacy first](clients/sdk-0.jsonl) and [modern first](clients/sdk-1.jsonl) | Independent TypeScript SDK clients on Node v22.18.0. The older SDK 1.32.2 negotiated 2025-11-25. The newer client and core 2.5.0 pinned 2026-07-28. Each client started a native stdio subprocess with a private host path. | Two distinct exercises. Each client listed exactly two tools, compared text to structured output and repeated the call. A new process with the opposite protocol rechecked all four finished jobs. All eight receipt handles matched an independent host digest. Zero new owner decisions. These are interoperability probes with deterministic callers. |
| [Seven additional SDK profiles](clients/outcomes.jsonl) | Start a fresh modern client process for every call on profiles 2 through 8. Use a separate test actor for the exception. | Resumed after the answer, kept observation separate from settlement, blocked the competing renewal and closed the hard-limit, missing-grant, refusal and no-answer cases without new prompts. |
| [Targets](targets.tsv) and [raw pairs](paired/) | Pinned seeded Linux compiler from [PIN](../../PIN) and the Mac compiler from [Makefile](../../Makefile), target `a64macos`. | 19 units plus nine deliberate defects. All 28 output and exit pairs matched. The two exit-36 probes were the exception reader and simulated responder without a profile. The nine broken variants reached failed assertions with exit 81. |
| [Clean rebuild](host/rebuild.out), [expected hashes](host/rebuild.sha256), [comparison](host/byte-check.out) | Fresh `git archive` of the source revision and `make -j2 OUT=build/qualification verify`. Compare assembled Omega and executable hashes against the first build. | 56 of 56 files matched on this Mac. This includes deliberate negative variants. The earlier 15 controls, prior proofs, desktop and isolated proposal tests ran again. |
| [Model results](proofs/Agent.out), [rejections](proofs/AgentReject.out), [Lean MCP](proofs/Agent-mcp.json), [negative MCP](proofs/AgentReject-mcp.json) and [Wolfram](proofs/agent-release-math.json) | Local Lean and the Lean service checked the same model. Wolfram checked the arithmetic independently. | Fifteen theorems and three deliberately false statements. See the [scope](../../proofs/Agent-scope.md). No proof of the compiler, OS, backend or a real provider is implied. |
| [Halo recheck](host/halo.out) | Fast-forward-only public pull, Spark main and local branch. | All remained at `b2999fb3e932e1df786cc8423f344fa436bcf1b3`. No change to Halo. |

The race table lists **initial responses**. The ledger and subsequent read assertions determine the outcome. Of the 480 initial calls, two returned unknown while a peer had the dispatch marker and two returned unavailable during competing writes. Neither interim code proves success or refusal. Losing writers may also return changed. Later successful checks are reported separately from these initial observations. The development failure that prompted these checks appears in the review.

## Verify a receipt

For each line of [the receipt table](host/receipts.tsv), hash the ASCII tag `OMRCPT01`, the 32 decoded plan-digest bytes, the little-endian 8-byte slot (Scout 0, Nova 1, Pip 2, Relay 3) and the 64 ASCII characters of the lowercase event tip. The result must match the last column. Event numbers are given for lookup. This is a reproducible correlation check only. The tag and all inputs are public in the exercise.

From the project root the following checks the first row with an independent hash program.

```sh
row=$(sed -n '2p' evidence/agent/host/receipts.tsv)
{ printf OMRCPT01
  printf '%s\n' "$row" | cut -f2 | xxd -r -p
  printf 0000000000000000 | xxd -r -p
  printf '%s\n' "$row" | cut -f5 | tr -d '\n'
} | shasum -a 256
printf '%s\n' "$row" | cut -f6
```

## Reproduce

Use a private working copy with the pinned tools listed in the [project instructions](../../README.md). For the new tests use `make -j2 OUT=build/reproduction check-agents`. For the combined suite use `make -j2 OUT=build/qualification verify`. From the latter output directory use `shasum -a 256 -c ../../evidence/agent/host/rebuild.sha256`. The legacy app checks use an isolated directory. The headless test target does not need the app.

The service compile and run responses are `paired/<unit>.json`. `.paired` is raw Mac stdout. An absent `.in` means EOF. `.scan` is the full strict inspector pass. Longer units also have overlapping leading and trailing passes because this inspector tracks 256 functions. The build checks their union against the assembled source. That checks declaration coverage, without claiming whole-program reasoning across the split. Each defect is under [test patches](../../tests/agent/defects/). Mac binaries used local ad hoc signing. The [host build log](host/rebuild.out) has its temporary checkout path normalized for privacy.

The SDK probes were independent of Make. To reproduce, launch one profile per role with the official [TypeScript SDK client](https://github.com/modelcontextprotocol/typescript-sdk) and stdio transport. Use an empty environment. In the newer client set `versionNegotiation.mode.pin` to `2026-07-28`. Run list, check, run and repeat in role order Scout, Nova, Pip, Relay. Close each process. Reopen with the other SDK and repeat. Verify event tips 9, 14, 17, 20. Reverse the SDK order on a fresh plan. No SDK runs in the broker or is required by a native droid.

```text
sorry_count: 0
native_decide_count: 0
axioms: [propext, Quot.sound]
broken_model_controls: three deliberately false propositions rejected locally and through the Lean service
```
