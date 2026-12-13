# Omega Mandate — Operational Recovery & Dispute Playbooks (M22)

**Executable Pure-OM-2 Drill Suite:** `src/gate_fg/ops_drills.om` (verified on both Spark Linux AArch64 and macOS ARM64 with `omega-inspector scan --strict --json` `CLEAN`).

## All 8 Rehearsed Operator Playbooks

| # | Incident / Scenario | Required Operator Action | Automated Proof in `ops_drills.om` |
| --- | --- | --- | --- |
| **1** | **Provider outage** | Keep active hold (`2400`) reserved; queue reconciliation; never retry as a fresh occurrence | Verified hold preserved (`2400`), `settled=0`, zero duplicate send |
| **2** | **Emergency droid revocation** | Owner signs `REVOKE <epoch+1>` (`OMREV01-V1`); verify provider/broker reject old epoch | Verified `droid_epoch=1 < rev_epoch=2` rejected immediately |
| **3** | **Device loss** | Switch active device on clean second device; record lost-device mask; reject stale device | Verified `active_dev=2`, `lost_mask` blocks device 1 |
| **4** | **Staff/member removal & secret rotation** | Remove member from household; bump epoch; rotate shared secret (`OMHH01-ROT-V1`) | Verified rotated 32 B secret differs from prior secret; removed member refused in `household.om` |
| **5** | **Court/bank-grade evidence export** | Export canonical 64 B event summary + Ed25519 signature (`OMOPS-EVID-V1`) for third-party verification | Verified Ed25519 signature passes & 1-byte tamper fails closed |
| **6** | **Transaction dispute package** | Bind `SHA-256(evidence \|\| sig)` + reason code + disputed amount under `OMOPS-DISP-V1` | Verified valid dispute signature & rejected altered reason code |
| **7** | **Owner departure / inheritance recovery** | Require `k-of-n` (`2-of-3`) distinct guardian Ed25519 signatures (`OMOPS-GUARD-V1`) | Verified 2-of-3 passes; 1-of-3 alone fails quorum (`1 < 2`) |
| **8** | **Full incumbent rollback** | Reconcile 100% of records back to prior password manager with zero silent loss & intact audit log | Verified `reconciled == source_count` with `silent_loss == 0` |

## Formal Verification Scope

```text
sorry_count: 0
native_decide_count: 0
axioms: [propext, Quot.sound]
broken_model_controls: 6/6 deliberately broken household/payment/privacy claims refuted in proofs/HouseholdReject.lean
```
