# Omega Mandate — Provider Conformance Kit (M17)

**Status:** Standalone Pure-OM-2 conformance verifier (`src/gate_fg/conformance.om`) verified on Spark Linux AArch64 and macOS ARM64 against a conformant v1 provider and 6 deliberately non-conformant provider mocks. Share privately with designated testers only after Gate D (`M13`) sign-off.

## 1. Conformance Requirements Checked

| Check | Requirement | Pass Condition | Broken Mock Control |
| --- | --- | --- | --- |
| **1. Version negotiation** | Accept `v1`; reject unknown major versions (`v2`) | Provider returns signed `CF_ERR_VER` (`51`) for `v2` | Mock 1 accepts `v2` -> caught |
| **2. Exact quote binding** | Bind `(occ, payee, action, currency, amount, nonce)` hash | Reduced or altered quote fails closed (`CF_ERR_TERMS=52`) | Mock 2 accepts altered quote -> caught |
| **3. Signed `OMRCPT01` evidence** | 144 B receipt signed under `"OMRCPT01-CONF-V1\0"` | Valid Ed25519 signature over exact `terms_hash` & `occ` | Mock 4 flips 1 sig bit -> caught |
| **4. Duplicate idempotency** | Repeated delivery of committed `occ` | Returns byte-for-byte identical `OMRCPT01`, zero `seq` bump | Mock 3 bumps `seq=2` -> caught |
| **5. Owner-signed revocation** | Reject certs with `cert_epoch < rev_epoch` | Returns signed `CF_ERR_REV` (`55`) | Mock 5 accepts revoked cert -> caught |
| **6. Dispute fixture binding** | Dispute digest commits to `SHA-256("OMCONF-DISP-V1\0" \|\| OMRCPT01)` | Exact 32-byte digest match | Mock 6 alters dispute digest -> caught |

## 2. Reproduction & Formal Scope

Run `timeout 120 ./tests/gate_fg/run_gate_fg.sh` (compiles `src/gate_fg/conformance.om` with pinned `omc` `34d611ca...` and verifies `omega-inspector scan --strict --json` `CLEAN`).

```text
sorry_count: 0
native_decide_count: 0
axioms: [propext, Quot.sound]
broken_model_controls: 6/6 broken provider mocks caught in src/gate_fg/conformance.om + 6/6 Lean 4 negative controls refuted in proofs/HouseholdReject.lean
```
