# Omega Mandate Gate E Owner-Authorized Vault Pilot Criteria (M16)

## Status: `BLOCKED_ON_OWNER_CONSENT` (Synthetic Canary & Rollback VERIFIED; Zero Personal Vault Imported)

## What This Unlocks
You have a repeatable, audited gate record separating what is technically proven today (encrypted custody, dual-host recovery, revocation, full owner feature parity, zero-disk-plaintext two-provider migration, and lossless incumbent rollback on synthetic data) from the human custody decision required before any real credential ever touches Omega Mandate.

---

## 1. Synthetic Noncritical Canary & Rollback Evidence (EXERCISED)

Executed on both Spark Linux AArch64 and Mac ARM64 via `tests/gate_e/run_gate_e.sh` (all droids OFF, zero personal data, zero disk plaintext):

| Step | Action | Expected & Observed Result |
|---|---|---|
| 1. Pre-canary incumbent snapshot | In-memory import of synthetic 10-item 1PUX corpus + canonical SHA-256 baseline digest | PASS (`7` valid, `1` dup, `2` unsupported quarantined; `0` disk files) |
| 2. Synthetic canary mutation | Mutate synthetic secret byte in memory -> recompute canonical digest | PASS (digest diverges immediately; mutation detected) |
| 3. Full incumbent rollback | Re-import pre-canary incumbent export -> recompute canonical digest | PASS (canonical SHA-256 matches pre-canary baseline bit-for-bit on Spark and Mac) |
| 4. Dual-host recovery & hold preservation | Mac Device 1 loss -> Spark Device 2 2-of-3 `OMSS01` restore -> signed `OMDR02` revokes Mac Device 1 | PASS (`tests/gate_c/run_gate_c.sh`: `active_holds_cents = 2400` preserved, droid recovery refused `rc=20`, revoked Mac refused `rc=21`) |

---

## 2. Hard Gate Criteria Before Any Real Owner Vault Item (M16 Exit Checklist)

No real 1Password export, real credential, real TOTP seed, or real passkey may enter Omega Mandate until **every** item below is satisfied and signed off:

| Gate Requirement | Current State | Evidence / Blocker |
|---|---|---|
| 1. All Gate C (`M10`, `M11`) technical drills pass on Mac + Spark with droids OFF | **SATISFIED** | `tests/gate_c/run_gate_c.sh` PASS (100%) |
| 2. All Gate E (`M14`, `M15`) feature parity & 2-provider lossless migration drills pass with zero disk plaintext | **SATISFIED** | `tests/gate_e/run_gate_e.sh` PASS (100%), `docs/Vault-parity-and-migration.md` |
| 3. Formal Lean 4 recovery/custody/WebAuthn/Argon2id floor proofs pass with broken-model negative controls | **SATISFIED** | `proofs/Recovery.lean` (`22/22`, `sorry_count: 0`, `native_decide_count: 0`, `#print axioms` `axioms: [propext, Quot.sound]` / `[]`) + `proofs/RecoveryReject.lean` (`broken_model_controls: 6/6` refuted) |
| 4. Tested incumbent rollback drill on synthetic canary | **SATISFIED** | `tests/gate_e/run_gate_e.sh` Step 5 PASS on Spark and Mac |
| 5. Interactive macOS Secure Enclave / Keychain custody binding verified on console | **OPEN (CONSOLE)** | Requires interactive macOS Keychain unlock (cannot be bypassed over non-interactive SSH) |
| 6. Independent custody security review of `src/crypto/` and `src/vault/` | **BLOCKED_ON_EXTERNAL_REVIEW** | Internal verifier pass complete on `src/crypto/`; external custody review pending before real items |
| 7. Explicit same-session owner consent from Drake Stapleton for a noncritical live canary subset | **BLOCKED_ON_OWNER_CONSENT** | Zero live vault items imported until Drake explicitly approves |

---

## 3. Non-Negotiable Safety Rules for Future M16 Canary
1. **Incumbent remains primary** until the noncritical canary completes an agreed burn-in window with zero silent loss, zero lockouts, and verified second-device recovery.
2. **Zero plaintext disk staging**: migration continues strictly via encrypted pipe / in-memory buffers (`src/vault/migrate.om`, verified zero `fopen`/`unlink` calls).
3. **Droids remain strictly isolated**: zero droid binary or MCP endpoint holds access to `OMVT01`, `OMDK01`, `OMSS01` recovery shares, or vault unlock passphrases (`DR_RC_DROID_FORBIDDEN = 20`).
4. **Immediate rollback**: if any mismatch, unlock failure, or unexpected behavior occurs, keep incumbent active and export canonical reconciliation digest without overwriting incumbent records.
