# Release Provenance, Clean Restore, Withdrawal, and License Readiness (Gate A, M24)

This document specifies the Pure Seeded Omega (OM-2) release provenance format (`OMREL01`), signed withdrawal format (`OMWDR01`), clean-directory restore verification, emergency withdrawal drill, and clean-room `Apache-2.0 WITH LLVM-exception` license inventory for Omega Mandate.

> **Public pilot release notice:** M. Drake Stapleton explicitly authorized public release of Omega Mandate on 2026-12-13 under `Apache-2.0 WITH LLVM-exception` + `NOTICE` (Interplane + public GitHub mirror). All included fixtures and drills use synthetic test seeds only (`tests/gate_a/run_gate_a.sh`); an offline owner Mac root signing key is still required before any non-pilot production deployment.

## 1. Signed Release Manifest (`OMREL01`) and Withdrawal (`OMWDR01`)

Implemented in `src/gate_a/release_prov.om` (linking `vendor/halo/{sha256,sha512,ed25519,ed_sign}.om`; compiled with pinned `omc`; `omega-inspector scan --strict --json` verdict `CLEAN`, 108/108 functions).

### `OMREL01` Manifest Binding

Each release manifest binds all provenance inputs in canonical ASCII key-value lines signed with Ed25519 over domain-separated digest `SHA-256(payload)` with domain prefix `OMREL01-MANIFEST-V1\0`:

| Field | Purpose |
| --- | --- |
| `MAGIC=OMREL01` | Fixed format version marker. |
| `RELEASE_ID=<id>` | Unique private pilot or release identifier. |
| `GIT_COMMIT=<40-hex>` | Exact git commit SHA of the source tree. |
| `COMPILER_PIN_LINUX=<64-hex>` | Pinned Linux AArch64 `omc` SHA-256 (`6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`). |
| `COMPILER_PIN_MAC=<64-hex>` | Pinned macOS ARM64 `omc` SHA-256 (`31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72`). |
| `PROOF_INVENTORY_SHA256=<64-hex>` | SHA-256 digest over the pinned Lean 4 proof inventory (`proofs/Ledger.lean`, `proofs/Reject.lean`, `proofs/Distributed.lean`, `proofs/Recovery.lean`). |
| `LICENSE_MANIFEST_SHA256=<64-hex>` | SHA-256 digest over root `LICENSE`, `NOTICE`, `NOTICE.md`, and vendor license files (`vendor/halo/LICENSE`, `vendor/halo/NOTICE`). |
| `TARGET=<relpath>:<64-hex>` | One line per target binary or sealed artifact; path traversal (`..`) is rejected. |
| `SIGNER_PK=<64-hex>` | Release signer Ed25519 public key (must equal externally pinned trusted key). |
| `SIG_ED25519=<128-hex>` | Ed25519 signature over `OMREL01-MANIFEST-V1\0 \|\| SHA-256(payload)`. |

### `OMWDR01` Withdrawal / Revocation Certificate

Emergency withdrawal binds `WITHDRAW_RELEASE_ID`, `WITHDRAW_MANIFEST_SHA256` (exact payload digest of the targeted `OMREL01`), `REASON`, and monotonic `EPOCH`, signed with Ed25519 over `OMWDR01-WITHDRAW-V1\0 || SHA-256(wdr_payload)`:

- `release-prov check-status <trusted_pk> <manifest> NONE` returns `0` (`RELEASE_STATUS ACTIVE`) only if the manifest verifies cleanly under `<trusted_pk>`.
- `release-prov check-status <trusted_pk> <manifest> <withdraw_cert>` returns `41` (`RELEASE_STATUS WITHDRAWN`, fail-closed) when a valid trusted-signer `OMWDR01` matches the manifest.
- Any unsigned, tampered, rogue-signed, or mismatched withdrawal certificate fails closed (`rc = 42`, `RELEASE_STATUS FAIL INVALID_WITHDRAWAL_CERT`).

## 2. Verification Drills and Negative Controls (`tests/gate_a/run_gate_a.sh`)

All drills execute with synthetic test-only Ed25519 seeds on **both** Spark Linux AArch64 and Mac ARM64 (`target a64macos`, ad-hoc `codesign --verify --strict`):

| Drill / Control | Expected Result | Spark Linux | Mac arm64 |
| --- | --- | --- | --- |
| Canonical `LICENSE` SHA-256 (`c4cdd93a...`) + zero `baseline/` tree check | Exact hash match & `baseline/` absent | `PASS` | `PASS` |
| Sign & verify `OMREL01` manifest | `VERIFY_MANIFEST PASS` (`rc=0`) | `PASS` | `PASS` |
| Isolated clean-directory restore (`5/5` targets: 3 binaries + `corpus.tsv` + `NOTICE.md`) | `VERIFY_RESTORE PASS 5/5 targets bit-exact` (`rc=0`) | `PASS` | `PASS` |
| Active status check prior to withdrawal (`NONE`) | `RELEASE_STATUS ACTIVE` (`rc=0`) | `PASS` | `PASS` |
| Signed withdrawal drill (`OMWDR01`) | `VERIFY_WITHDRAW PASS` (`rc=0`), `check-status` fails closed (`rc=41`) | `PASS` | `PASS` |
| Negative control 1: 1-byte tampered manifest | `VERIFY_MANIFEST FAIL BAD_SIGNATURE` (`rc=12`) | `PASS` | `PASS` |
| Negative control 2: rogue signer manifest | `VERIFY_MANIFEST FAIL ROGUE_SIGNER` (`rc=11`) | `PASS` | `PASS` |
| Negative control 3: unsigned withdrawal cert | `VERIFY_WITHDRAW FAIL` (`rc=42`) | `PASS` | `PASS` |
| Negative control 4: rogue-signed withdrawal cert | `VERIFY_WITHDRAW FAIL` (`rc=42`) | `PASS` | `PASS` |
| Negative control 5: 1-byte tampered restored file in clean dir | `VERIFY_RESTORE FAIL TARGET_MISMATCH` (`rc=21`) | `PASS` | `PASS` |

## 3. Formal Proof Inventory Bound into `OMREL01`

Every `OMREL01` manifest hashes the Lean 4 proof inventory into `PROOF_INVENTORY_SHA256`. All Lean 4 proof units in this repository enforce the strict formal gate:

- `sorry_count: 0`
- `native_decide_count: 0`
- `axioms: [propext, Classical.choice, Quot.sound]` (strictly standard core Lean 4 axioms or empty `[]`)
- `broken_model_controls: proofs/Reject.lean, proofs/AgentReject.lean, proofs/DistributedReject.lean, proofs/RecoveryReject.lean, proofs/HaloMandateReject.lean, proofs/HouseholdReject.lean` (all negative-control suites fail compilation on intentionally weakened invariants).

## 4. Clean-Room AGPL-3.0 Removal & 100% `Apache-2.0 WITH LLVM-exception` Readiness

The former `baseline/` directory (which contained `AGPL-3.0-only` authority code in `baseline/src/action.om`, `baseline/src/delegate.om`, and `baseline/licenses/AGPL-3.0.txt`) has been completely deleted and replaced by fresh clean-room Pure-OM-2 modules under canonical `Apache-2.0 WITH LLVM-exception`:

| Former `baseline/` Asset | Clean-Room Replacement | License | Status |
| --- | --- | --- | --- |
| `baseline/src/action.om` (`AGPL-3.0-only`) | `src/action_clean.om` | `Apache-2.0 WITH LLVM-exception` | `REPLACED_CLEAN_ROOM` |
| `baseline/src/assert.om`, `baseline/src/check-text.om` | `src/assert_clean.om`, `src/check_text_clean.om` | `Apache-2.0 WITH LLVM-exception` | `REPLACED_CLEAN_ROOM` |
| `baseline/src/cocoa-names.om`, `baseline/src/cocoa.om`, `baseline/src/appkit.om` | `mac/cocoa_names_clean.om`, `mac/cocoa_clean.om`, `mac/appkit_clean.om` (with VoiceOver + `setNextKeyView:` tab-order) | `Apache-2.0 WITH LLVM-exception` | `REPLACED_CLEAN_ROOM` |
| `baseline/src/icon.om`, `baseline/ng.units` | `mac/icon_clean.om`, `mac/ng.units` | `Apache-2.0 WITH LLVM-exception` | `REPLACED_CLEAN_ROOM` |
| `baseline/licenses/AGPL-3.0.txt`, `baseline/ORIGINS.md`, unused `baseline/src/*`, `baseline/proof/*` | Removed completely (`tests/frozen/baseline.sha256` replaced by `tests/frozen/vendor-halo.sha256`) | N/A (deleted) | `REMOVED` |

### Complete Active Dependency License Inventory

| Path / Tree | Provenance & Pinned Source | License Terms | Boundary & Distribution Constraint |
| --- | --- | --- | --- |
| Root `LICENSE`, `NOTICE`, `NOTICE.md`, `src/`, `mac/`, `agent/`, `tests/`, `proofs/`, `docs/` | First-party Pure-OM-2 & Lean 4 work by M. Drake Stapleton | **Apache-2.0 WITH LLVM-exception** (`LICENSE` SHA-256 `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2` + `NOTICE` reserving 9 marks) | **Zero AGPL-3.0 dependencies.** Publicly released 2026-12-13 per explicit owner authorization (synthetic pilot fixtures only; offline owner Mac root key required for non-pilot production signing). |
| `vendor/halo/*.om` (`sha256`, `sha512`, `ed25519`, `ed_sign`, `chacha`, `halo_enroll_policy`, `halo_science_shard`) | Pinned `vendor/halo/REVISION` (`tests/frozen/vendor-halo.sha256`) | **Apache-2.0 WITH LLVM-exception** (`vendor/halo/LICENSE`, `vendor/halo/NOTICE`) | Permissive; retain `LICENSE` and `NOTICE`. `ed_sign.om` is linked only into offline test/provenance tools. |
| `vendor/omega/chacha.om`, `vendor/omega/json.om`, `vendor/omega/driver.om`, `mac/ng.units`, `PIN` | `vendor/omega/*` & `mac/ng.units` from `omega-mv` `6c562dd1` (`tests/frozen/omega-libraries.sha256`); `PIN` synced to `67a26bb1b` (Linux `omc` `6ac2b1e7...`, Mac `31e72871...`) | **Apache-2.0 WITH LLVM-exception** | Permissive; retain compiler manifest pins and SHA-256 verification. |
| `vendor/omega/vectors/*` | RFC 8439 & Project Wycheproof test vectors | `vendor/omega/vectors/RFC8439.NOTICE`, `vendor/omega/vectors/WYCHEPROOF.LICENSE` (Apache-2.0) | Test vectors only; retain RFC and Wycheproof notices. |

### Owner Publication Status and Non-Pilot Deployment Requirements

1. **Public pilot release authorized (2026-12-13):** M. Drake Stapleton explicitly authorized public publication of this pilot repository under `Apache-2.0 WITH LLVM-exception` + `NOTICE`. All test seeds in `tests/gate_a/run_gate_a.sh` remain synthetic test-only values.
2. **Non-pilot production signing:** Cut production release signing keys strictly on Drake's offline owner hardware key (Mac root key); never reuse the synthetic drill seeds from `tests/gate_a/run_gate_a.sh`.
3. **Non-pilot release archival:** Archive the owner-signed `OMREL01` manifest, `SHA256SUMS.txt`, and offline-verifiable restore bundle before authorizing any non-pilot production deployment.

## 5. Reproduction Commands

```bash
# Verify canonical Apache-2.0 WITH LLVM-exception LICENSE SHA-256 & zero baseline/
sha256sum LICENSE
test ! -e baseline

# Run full Gate A suite (M03 + M23 + M24) across Spark Linux and Mac arm64
bash tests/gate_a/run_gate_a.sh build/gate-a

# Lint Gate A documentation receipts
node "$HOME/workspace/omega-harness/cli/dist/receipt-lint-cli.js" \
  docs/Accessibility-and-comprehension.md docs/Release-provenance-and-withdrawal.md
```
