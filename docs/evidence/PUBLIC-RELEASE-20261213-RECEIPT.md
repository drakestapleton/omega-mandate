# Omega Mandate Public Release Verification Receipt (2026-12-13)

- **Repository:** `omega-mandate` (target slug `drakestapleton/omega-mandate`, base `HEAD 7f489ff`, Interplane canonical + public GitHub mirror)
- **Owner Authorization:** Explicitly authorized for public release by M. Drake Stapleton on `2026-12-13` (`"I authorize mandate."`)
- **License & Notice:** `Apache-2.0 WITH LLVM-exception` (`LICENSE` SHA-256 `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2`) + `NOTICE` (`SHA-256` `a685ba065dba0329c312479f6a2e82f08718e36a2ca5a14fb603e015a22e58f0`, reserving 9 marks)

## 1. Honest Pilot Scope & Pre-Publish Audit

- **Synthetic pilot fixtures only:** All cryptographic seeds, keys, exercises, and corpus entries are public synthetic test values; no live 1Password export, no personal login, no real money, and no real owner signing key are included.
- **Mac pilot signature:** `Omega Mandate Pilot.app` is locally ad-hoc signed (`codesign --force --sign -`) with no distribution identity or notarization; an offline owner Mac root key is required before any non-pilot production deployment.
- **Human/external-gated work items (`4/24`):** `M13` (`CLOSED_REALM_EXERCISED / BLOCKED_ON_OWNER_DECISION`), `M16` (`SYNTHETIC_CANARY_EXERCISED / BLOCKED_ON_OWNER_CONSENT`), `M20` (`SANDBOX_SUSPENSION_EXERCISED / BLOCKED_ON_EXTERNAL_PROVIDER_AND_OWNER_CONSENT`), and `M23` (`AUTOMATED_A11Y_EXERCISED / READY_FOR_HUMAN_TRIAL`), with `20/24` automated work items `EXERCISED`.
- **Clean-room & hygiene controls verified post-edit:**
  - `LICENSE` SHA-256 exact match (`c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2`), `NOTICE` SHA-256 exact match (`a685ba065dba0329c312479f6a2e82f08718e36a2ca5a14fb603e015a22e58f0`).
  - `baseline/` directory absent (`0` AGPL-3.0 files in tree).
  - Removed unused `SPARK_IP` hardcoded LAN default from `tests/gate_b/run_gate_b.sh`; `rg --no-ignore -n '192\.168\.'` across non-git/non-build tree returns `0` matches.
  - Stale `COMPILER_PIN_LINUX` hash `34d611ca...` in `docs/Release-provenance-and-withdrawal.md` updated to `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` (`0` stale `34d611ca` matches remaining in that document).
  - Private-only / do-not-publish notices updated across `README.md`, `NOTICE.md`, and `docs/Release-provenance-and-withdrawal.md` to reflect M. Drake Stapleton's `2026-12-13` public release authorization.

## 2. Post-Edit Verification Results (`OUT=build/linux-recheck`)

Command: `make OUT=build/linux-recheck pins verify-linux check-gate-a check-gate-b` (exit `0`, duration `1m24s`, `dual_host=1` Spark Linux AArch64 + Mac ARM64).

| Target | Verified Result |
|---|---|
| `pins` | `cmp PIN ~/workspace/omega-harness/PIN`, `omc-linux` SHA-256 `6ac2b1e7...`, `vendor-halo.sha256` (`6/6` OK), `omega-libraries.sha256` (`8/8` OK) |
| `verify-linux` | `all`, `check` (`375/375` ChaCha checks + `10/10` fixtures), `check-controls` (`15/15` rejected exit `81`), `check-proof` (`Ledger.lean` + `Reject.lean` `2/2`), `check-isolation` (`bwrap`), `check-restart-linux`, `check-races` (`8/8`), `check-damage` (`10/10` + `13/13`), `check-oracle` (`7/7`), `check-agents` (`Agent.lean` + `AgentReject.lean` `3/3`, `9/9` agent controls rejected exit `81`) |
| `check-gate-a` | `3/3` Spark + `3/3` Mac Gate A binaries compiled & codesigned, M03 unseen `22/22` (`UNSEEN_SCORE 22/22 PASS` + tampered corpus `rc=2`), M23 a11y (`12/12` contrast >= `4.5:1`, `452` copy literals, `4/4` negative controls), M24 `OMREL01`/`OMWDR01` (`VERIFY_RESTORE PASS 5/5`, withdrawal `rc=41`, `5/5` negative controls), `RECEIPT_LINT PASS files=2 errors=0 warnings=0` |
| `check-gate-b` | `Distributed.lean` (`20/20`) + `DistributedReject.lean` (`8/8`), Spark + Mac Gate B unit (`M05` `1+14`, `M06` `1+7`), Linux `bwrap` + macOS `sandbox-exec`, live Spark <-> Mac witness (`dual_host=1`), live atomic budget (`dual_host=1`), live independent provider (`12/12` negative controls, `dual_host=1`), `PASS GATE_B_E2E` |

## 3. Lean 4 Formal Proof Audit Metadata (Re-Verified Subset)

In this post-edit run (`verify-linux` + `check-gate-b`), `6/12` Lean 4 files were directly re-executed (`61/61` positive theorems + `13/13` broken-model negative controls; full `12/12` suite `121/121` + `31/31` is recorded in `docs/evidence/PIN-SYNC-20261213-RECEIPT.md`):

- `sorry_count: 0`
- `native_decide_count: 0`
- `axioms: [propext, Classical.choice, Quot.sound]`
- `broken_model_controls: proofs/Reject.lean (2), proofs/AgentReject.lean (3), proofs/DistributedReject.lean (8)` (`13/13` refuted with `is false`, exit `1`)

## 4. Documentation Receipt Linter & Integrity Manifest

- `node "$HOME/workspace/omega-harness/cli/dist/receipt-lint-cli.js" all README.md NOTICE.md docs/Release-provenance-and-withdrawal.md docs/evidence/PUBLIC-RELEASE-20261213-RECEIPT.md --json`: `errorCount: 0, warnCount: 0`.
- All updated and added release-gate files are pinned in `docs/evidence/SHA256SUMS.txt` and verified from repository root with `sha256sum -c docs/evidence/SHA256SUMS.txt`.
