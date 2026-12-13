# Omega Mandate — Gate F Single-Payee Payments Sandbox & Live-Pilot Decision (M19 & M20)

**M20 Live-Pilot Status:** `BLOCKED_ON_EXTERNAL_PROVIDER_AND_OWNER_CONSENT` — **ZERO real money, ZERO real payment credentials, ZERO live spending authority.** All M19 exercises run strictly against our independent Pure-OM-2 synthetic USD sandbox (`src/gate_fg/pay_sandbox.om`).

## 1. M19 Single-Payee Sandbox Controls Verified (Spark <-> Mac Dual-Host)

- **Single currency:** Enforces USD (`840`) only; non-USD quotes (`978`) fail closed (`PS_ERR_CURR=21`).
- **Exact integer minor-unit math:** Overflow-safe `subtotal + tax + fee == total` (`total > 0`); mismatches and `u64` wraparound fail closed (`PS_ERR_MATH=22`).
- **Exact owner review match:** `AUTH` requires exact `reviewed_total == quote_total` AND exact `quote_hash`; even a **reduced price (`2400 -> 2399`)** fails closed (`PS_ERR_REVIEW=23`).
- **Strict `ACCEPTED` vs `SETTLED` separation:**
  - `QUOTE` (`1`) -> `AUTH` (`2 = ACCEPTED_HELD`) -> `CAPTURE` (`3 = SETTLED`) | `VOID` (`4 = VOIDED`).
  - `REFUND` (`5`) and `DISPUTE` (`6`) are allowed **only** from `SETTLED` (`3`); attempting `REFUND`/`DISPUTE` from `ACCEPTED` (`2`) or `VOID` from `SETTLED` (`3`) fails closed (`PS_ERR_STATE=30`).
- **Idempotency & dropped-reply reconciliation:** Replaying `QUOTE`, `AUTH`, or `CAPTURE` returns `PS_OK_REPLAY` (`1`) without double charging; `STATUS <occ>` reconciles lost replies and survives daemon restart via durable `OMPS01` (`flock`+`fsync` before RAM mutation).
- **Emergency suspension (`M20` readiness):** `SUSPEND <epoch> <owner_sig128>` requires valid Ed25519 signature from `owner_pub` over `"OMPY01-SUSP-V1\0" || epoch_le64` (unsigned & rogue-signed suspend commands fail closed). Once suspended (persisted across restart!), all new `QUOTE`/`AUTH` requests fail closed (`PS_ERR_SUSP=24`), while `STATUS` and `DISPUTE` remain available for prior commitments.

## 2. External Sandbox Plug-In Seam & M20 Blockers

To graduate from the local Pure-OM-2 sandbox (`src/gate_fg/pay_sandbox.om`) to an external merchant sandbox (e.g., Stripe/Adyen/registrar sandbox):
1. Map external quote API responses into canonical `(occ, subtotal, tax, fee, total, currency=840)` and hash via `"OMPY01-QUOTE-V1\0"`.
2. Bind external idempotency keys 1-to-1 to `occ_id` and store signed local + external receipts.
3. Clear **all** M20 prerequisites before any real exposure: independent security & payments compliance review, executed provider agreement, explicit owner authorization for smallest bounded amount, and rehearsed live suspension.

## 3. Formal Verification Scope (`proofs/Household.lean`)

```text
sorry_count: 0
native_decide_count: 0
axioms: [propext, Quot.sound]
broken_model_controls: 6/6 deliberately broken Gate F/G claims refuted in proofs/HouseholdReject.lean
```
