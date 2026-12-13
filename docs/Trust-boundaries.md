# Omega Mandate — Trust Boundaries & Residual Risk (M02 & M09)

**Scope:** Gate B multi-host enforcement model (`Spark` Linux AArch64 + `Mac` Apple Silicon ARM64). All exercises remain private and use synthetic accounts/keys until independent custody, human trials, and provider agreements clear Gates C–F.

## 1. Privileged Inputs & Outputs Map

| Principal / Component | Host / Isolation Domain | Privileged Inputs | Privileged Outputs | Strictly Forbidden Access |
| --- | --- | --- | --- | --- |
| **Owner Authority** | Trusted Owner Host (Mac, separate owner dir & key) | Owner Ed25519 root key, explicit policy/exception approvals, revocation commands | Signed `OMDI01` droid certificates, `REVOKE <epoch>`, `OM1 pause/stop` | Never shares raw owner signing key with droid, broker, witness, or provider |
| **Droid Workload** (`mandate-scout`, `mandate-nova`, `mandate-pip`, `mandate-relay`) | Restricted OS sandbox (`bwrap --unshare-all --die-with-parent --clearenv --cap-drop ALL` on Linux; `sandbox-exec` on macOS) or separate host | Bound `OMDI01` cert, droid-specific key, single assigned channel (`mandate_check`, `mandate_run`) | Signed `OMDC01` challenge response, bounded MCP/wire job requests | Zero access to owner keys, owner UI, clipboard, accessibility tree, host files, logs, sessions, or approval endpoints |
| **External Monotonic Witness** (`mandate-witness`) | Independent Host (`Spark`, separate filesystem & Ed25519 key) | Journal `(realm, epoch, seq, tip_hash, prev_tip_hash)` over TCP | Signed `OMWT01` (184 B) monotonic high-water attestations (`OK_ADVANCE`, `OK_MATCH`, `ERR_ROLLBACK=30`, `ERR_FORK=31`) | Never holds owner keys, vault records, or budget approval rights; monotonic state cannot regress on rollback |
| **Atomic Budget Coordinator** (`mandate-budget`) | Independent Host (`Spark`, `flock`+`fsync` durable store & Ed25519 key) | Cross-host `RESERVE`, `COMMIT`, `RELEASE`, `STATUS` requests | Signed `OMMB01` (`OMMB01-HOLD-V1`, 160 B) attestations enforcing `spent + unresolved + proposed <= limit` | Never overrides hard limit, never double-holds on idempotent replay, rejects stale restored sequences (`ERR_STALE=23`) |
| **Independent Enforcing Provider** (`mandate-provider`) | Independent Host (`Spark`, independent Ed25519 key & append-only ledger) | Fresh `CHALLENGE`, signed `COMMIT` (`OMDI01` + `OMDC01` + exact 7-field quote), `STATUS`, `REVOKE` | Signed `OMMC01` (`OMMC01-CHAL-V1`, 144 B) challenges and outcome-specific `OMRCPT01` receipts (160 B) | Never accepts owner secrets, never commits twice for one occurrence, refuses ANY substituted field including reduced price |

## 2. Independent Control Matrix (M02 / M09)

1. **No approval route through a droid:** `mandate_check` and `mandate_run` expose zero approval, setup, recovery, or policy-edit tools. Owner decisions are written exclusively via owner-authenticated channels.
2. **No secret or file bleed:** Under Linux `bwrap` (`--unshare-all --die-with-parent --clearenv --cap-drop ALL --ro-bind <bin> /app --tmpfs /empty --remount-ro /empty --chdir /empty`) and macOS `sandbox-exec` (`tests/request.sb`), a droid process cannot read owner canary files, journal `.txn`/`.tip` files, vault `.vlt` capsules, environment variables, clipboard/UI sockets, or create files in the host workspace.
3. **Cross-host identity binding (M05):** Every `OMDI01` certificate cryptographically binds `(droid_pub, role_id, host_id, generation, issued_s, expires_s, revoked_epoch, owner_grant_id)` under the owner's Ed25519 signature, and every `OMDC01` response binds the provider's fresh CSPRNG challenge + canonical `terms_hash` + `host_id` + `role_id` under the droid's Ed25519 signature. Copying a Mac-bound reference to Spark (`host_id` mismatch), substituting a rogue key, reusing a revoked epoch, or applying Scout's cert to Nova all fail closed.
4. **External rollback protection (M06):** Rolling back BOTH a host's local `.txn` journal AND its local sibling `.wit` checkpoint together defeats single-host checks, but is caught immediately (`ERR_ROLLBACK=30`) by the independent `mandate-witness` daemon on the second host.
5. **Exact-terms enforcement at execution (M08):** The independent provider hashes `(occ_id, payee, action, currency, amount_cents, nonce, role)` and requires an exact match against its pending challenge. Changing payee, currency, action, nonce, increasing price, OR reducing price (`2400 -> 2399`) is rejected before commitment.

## 3. Residual Risk per Provider Tier

| Provider Tier | Enforcement Mechanism | What Mandate Guarantees | Residual Risk & Required Mitigation |
| --- | --- | --- | --- |
| **Tier 0 — Local Fictional Simulation** (v0.3.0 baseline) | Single-host fixtures & replayable journal | Deterministic rule evaluation, local race/damage checks, Lean 4 finite-model invariants | Same-OS-user process can bypass file isolation; simulated service proves no external delivery. Restricted strictly to fictional tests. |
| **Tier 1 — Narrow Enforcing Provider** (Gate B `mandate-provider` / Gate D Halo Base) | Independent host/key, fresh `OMMC01` challenge, `OMDI01`+`OMDC01` verification, exact-terms hash, at-most-once ledger, signed `OMRCPT01` | Duplicate delivery returns original receipt; altered scope/payee/price fails closed; independent status query reconciles lost replies | Compromised provider could lie about physical/off-chain fulfillment; transport confidentiality requires `OMTN01`/TLS 1.3 wrapper; hardware-backed owner key custody belongs to Gate C (M10/M11). |
| **Tier 2 — Cooperating OAuth Provider (RAR RFC 9396 + DPoP RFC 9449)** | Holder-bound scoped tokens with rich authorization details | Reduces bearer-token replay and scopes API permissions | Token holder proof alone does not guarantee atomic idempotency or dispute settlement; requires per-provider conformance testing (M17). |
| **Tier 3 — Broad-Session Web Portal (Non-Cooperating)** | Legacy username/password or broad web session | Droid restricted to preparation & owner handoff only — **never** granted live session | Never advertise per-action enforcement for Tier 3 portals; human completes action in trusted surface; incumbent manager stays authoritative. |

## 4. Gate B Formal Verification Scope (`proofs/Distributed.lean`)

The finite-model distributed invariants for M05, M06, M07, and M08 are proved in `proofs/Distributed.lean` (17 theorems) with 5 deliberately broken negative controls refuted in `proofs/DistributedReject.lean` under Lean 4 (`-DwarningAsError=true`).

```text
sorry_count: 0
native_decide_count: 0
axioms: [propext, Classical.choice, Quot.sound]
broken_model_controls: 5/5 deliberately broken distributed claims refuted in proofs/DistributedReject.lean
```
