# Release Provenance, Clean Restore, Withdrawal, and License Boundaries (Gate A, M24)

This document specifies the Pure Seeded Omega (OM-2) release provenance format (`OMREL01`), signed withdrawal format (`OMWDR01`), clean-directory restore verification, emergency withdrawal drill, and complete dependency license boundary inventory for Omega Mandate.

> **Private pilot notice:** Omega Mandate remains a strictly private evaluation repository. No public distribution or public license grant has been authorized. The license boundary inventory below MUST be resolved by the owner before any external or public release.

## 1. Signed Release Manifest (`OMREL01`) and Withdrawal (`OMWDR01`)

Implemented in `src/gate_a/release_prov.om` (linking `vendor/halo/{sha256,sha512,ed25519,ed_sign}.om`; compiled with pinned `omc`; `omega-inspector scan --strict --json` verdict `CLEAN`, 108/108 functions).

### `OMREL01` Manifest Binding

Each release manifest binds all provenance inputs in canonical ASCII key-value lines signed with Ed25519 over domain-separated digest `SHA-256(payload)` with domain prefix `OMREL01-MANIFEST-V1\0`:

| Field | Purpose |
| --- | --- |
| `MAGIC=OMREL01` | Fixed format version marker. |
| `RELEASE_ID=<id>` | Unique private pilot or release identifier. |
| `GIT_COMMIT=<40-hex>` | Exact git commit SHA of the source tree. |
| `COMPILER_PIN_LINUX=<64-hex>` | Pinned Linux AArch64 `omc` SHA-256 (`34d611ca0415eab1728d3234911d90e74af17ba9ab0c581d559f48274d7ca6d3`). |
| `COMPILER_PIN_MAC=<64-hex>` | Pinned macOS ARM64 `omc` SHA-256 (`31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72`). |
| `PROOF_INVENTORY_SHA256=<64-hex>` | SHA-256 digest over the pinned Lean 4 proof inventory. |
| `LICENSE_MANIFEST_SHA256=<64-hex>` | SHA-256 digest over `NOTICE.md`, `baseline/ORIGINS.md`, and vendor/baseline license files. |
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
- `broken_model_controls: baseline/proof/RejectControl.lean, proofs/DistributedReject.lean, proofs/RecoveryReject.lean, proofs/HouseholdReject.lean` (all negative-control suites fail compilation on intentionally weakened invariants).

## 4. Complete License Boundary Inventory (Blocker Before Any Public Release)

This inventory reflects `NOTICE.md`, `baseline/ORIGINS.md`, `baseline/licenses/`, and `vendor/` as of the current private pilot revision. Do not assume a single repository-level license overrides file-level headers.

| Path / Tree | Provenance & Pinned Source | License Terms | Boundary & Distribution Constraint |
| --- | --- | --- | --- |
| `NOTICE.md` & new `src/`, `mac/`, `tests/`, `proofs/`, `docs/` | Private evaluation work for Drake Stapleton | No public license granted (private pilot only) | Do NOT publish, mirror to public Interplane, or push to GitHub. |
| `baseline/src/action.om`, `baseline/src/delegate.om`, `baseline/src/reserve.om` | `omega-mv` at `6c562dd1` (`seed/authority/*.om`) | **AGPL-3.0-only** (`baseline/licenses/AGPL-3.0.txt`) | Strong copyleft (`AGPL-3.0-only`). Linked into `ENGINE` (`src/dispatch.om` -> `baseline/src/action.om`). Any distribution of combined binaries triggers AGPL-3.0 source-offer obligations unless re-engineered or re-licensed by the copyright holder. |
| `baseline/src/cocoa-names.om`, `baseline/src/cocoa.om`, `baseline/src/appkit.om` | Adapted from `omega-browser` at `e2c5f3e` (`mac/om/omega_browser.om`) | `baseline/licenses/omega-browser.LICENSE` + `omega-browser.NOTICE` (`Apache-2.0 WITH LLVM-exception`) | Retain original copyright notice and notice file; browser web/process ops stripped. |
| `baseline/ng.units`, `PIN` | `omega-mv` at `6c562dd1` | `baseline/licenses/omega-mv.LICENSE` + `omega-mv.NOTICE` | Retain compiler manifest attribution and exact SHA-256 pins. |
| `vendor/halo/*.om` (`sha256`, `sha512`, `ed25519`, `ed_sign`, `chacha`, `halo_enroll_policy`, `halo_science_shard`) | Pinned `vendor/halo/REVISION` | **Apache-2.0 WITH LLVM-exception** (`vendor/halo/LICENSE`, `vendor/halo/NOTICE`) | Permissive; retain `LICENSE` and `NOTICE`. Note `ed_sign.om` is linked only into offline test/provenance tools, never into production runtime verifiers. |
| `vendor/omega/chacha.om`, `vendor/omega/json.om`, `vendor/omega/driver.om` | `omega-mv` at `6c562dd1` (`om/tls/chacha.om`, `seed/json/json.om`) | `baseline/licenses/omega-mv.LICENSE` + `NOTICE` (`Apache-2.0 WITH LLVM-exception`) | Retain file notices and origin attribution. |
| `vendor/omega/vectors/*` | RFC 8439 & Project Wycheproof test vectors | `vendor/omega/vectors/RFC8439.NOTICE`, `vendor/omega/vectors/WYCHEPROOF.LICENSE` (Apache-2.0) | Test vectors only; retain RFC and Wycheproof notices. |

### Required Owner Action Before Any External Release

1. Decide whether to re-license `baseline/src/action.om` (owned by Drake Stapleton's `omega-mv` project) from `AGPL-3.0-only` to `Apache-2.0 WITH LLVM-exception` or replace it with a clean-room Pure-OM-2 unit under `Apache-2.0 WITH LLVM-exception`.
2. Cut release signing keys strictly on Drake's offline owner hardware key (Mac root key); never reuse the synthetic drill seeds from `tests/gate_a/run_gate_a.sh`.
3. Archive the signed `OMREL01` manifest, `SHA256SUMS.txt`, and offline-verifiable restore bundle before authorizing any non-pilot deployment.

## 5. Reproduction Commands

```bash
# Run full Gate A suite (M03 + M23 + M24) across Spark Linux and Mac arm64
bash tests/gate_a/run_gate_a.sh build/gate-a

# Lint Gate A documentation receipts
node "$HOME/workspace/omega-harness/cli/dist/receipt-lint-cli.js" \
  docs/Accessibility-and-comprehension.md docs/Release-provenance-and-withdrawal.md
```
