# What is proved for an agent occurrence

The model in [Agent.lean](Agent.lean) has two projections. [Ledger.lean](Ledger.lean) separately addresses the monetary pool, authority changes and closeout. These statements apply to mathematical models. Each compiled Omega path is exercised separately.

| Projection | Rules | Correspondence to source |
| --- | --- | --- |
| Single occurrence | One winning proposal sets a persistent flag. A successful exclusive marker sets a second flag. Reads and unrelated operations stutter. | `ag_trace` and `ag_new` prevent a second proposal. `ag_fence` precedes a synthetic service dispatch. `j_publish` chooses a local winner. |
| Notification count | A first offer under an exception rule creates one request. A blocked rule cannot offer. A normal rule creates no request. | `p_eligible`, `p_request` and `ag_decide`. The mathematical count refers to decision records. Repeated reads and external message delivery are distinct. |
| Reviewed occurrence | A waiting request may close or receive a matching, live owner answer. Only a reviewed state can advance. Closed states cannot issue again. | `p_consent`, `p_hold`, the bound request in `ai_ticket`, the review flag in `ag_drive`, `p_service` and the simulated reply in `tests/agent/reply.om`. |
| Identity and response | Agent actions cannot decide. A wake cannot decide. Only the exact owner predicate can be true. With neither service answer, an unresolved cost remains held. | The closed decoder, fixed role channels and `p_observation`. Sender classification, precise term equality and trustworthy service evidence are inputs to the model. |

The first projection allows dispatch after any proposal. It is deliberately conservative about dispatch counts. The reviewed projection adds the condition for a reviewed send. The known-reply lemma checks the no-answer case of the release rule. It does not prove that an answer exists or that a remote service reports the truth. The model uses one fixed rule and occurrence. After invalidation, work on a new occurrence must establish its own authority.

The proofs assume linearized publication, intact persistent flags and a correctly classified owner. They do not establish authorization from a file name or a model. A proved counterexample shows why clearing a dispatch marker after a first attempt breaks the bound. Full rollback, power-loss durability, compromised hosts, arbitrary delivery retries and remote idempotency need separate controls. A missing or repeated wake does not guarantee progress.

`make check-agent-proof` checks the 15 theorem reports and requires each of the three false claims in [AgentReject.lean](AgentReject.lean) to be refuted for the expected reason. [The local and service records](../evidence/agent/proofs/) are preserved.

```text
sorry_count: 0
native_decide_count: 0
axioms: [propext, Quot.sound]
broken_model_controls: dropped marker, forgotten refusal and an answer accepted on details alone were all refuted
```
