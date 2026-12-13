# Omega Mandate PIN Sync Verification Receipt (2026-12-13)

- **Repository:** `omega-mandate` (base `HEAD c2138bd8c6e835e09960585d27bfcbd1736e39a8`, private `0700` repository)
- **Milestone:** `M2` — Sync `PIN` and Linux `omc` verification gates to active `omega-mv` `67a26bb1b` / `omc` `6ac2b1e7`
- **Landing Boundary:** Strictly private `origin` (`/home/drakestapleton/.private-git/omega-mandate.git`, `0700`). Per `README.md` and `docs/Release-provenance-and-withdrawal.md`, no public Interplane or GitHub repository is created unless M. Drake Stapleton explicitly authorizes publication.

## 1. Compiler PIN Sync and Linux/Mac Split

| Component | Previous Value | Synced Value | Status |
|---|---|---|---|
| `PIN` (`omega-mv` revision) | `6c562dd1f7ab01fd9a2638e74a7330ec4c941ad8` | `67a26bb1be47f8f3af0eb03d22da56092f8408cf` | `PASS` (matches `omega-harness/PIN`) |
| `PIN` (`omc-sha256` Linux) | `34d611ca0415eab1728d3234911d90e74af17ba9ab0c581d559f48274d7ca6d3` | `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` | `PASS` |
| `Makefile` `SEED_MAC` | `31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72` | `31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72` | `PRESERVED` (Mac ARM64 host `omc`) |
| `Makefile` `NG_REV` | Coupled to `SEED_REV` | `6c562dd1f7ab01fd9a2638e74a7330ec4c941ad8` | `DECOUPLED` (keeps 5-unit `mac/ng.units` intact) |

### Key Implementation Details

- **`Makefile` stale-cache fix:** Added `PIN Makefile` prerequisites to `$(OUT)/omc-linux` so any pre-existing `OUT` directory automatically re-materializes `omc-linux` at `SEED_LINUX` (`6ac2b1e7...`) whenever `PIN` or `Makefile` changes.
- **Rebased `mlock` compiler patch (`tests/crypto/omc_mlock_67a26bb1.patch`):** Rebased onto `67a26bb1be47f8f3af0eb03d22da56092f8408cf:seed/omc/omc.om`, adding `eff_cat3` category `32`, keyword entries `maplock` (`247`) and `mapunlk` (`248`), `progmode 0` allowlist entries, `SYS_mlock=228` + `SYS_madvise=233` (`MADV_DONTDUMP=16`) / `SYS_munlock=229` emission, and `v_call` dispatch.
- **Frozen vendor/library hashes preserved:** `tests/frozen/vendor-halo.sha256`, `tests/frozen/omega-libraries.sha256`, `vendor/*`, `src/*`, `proofs/*`, and `mac/ng.units` were left untouched.

## 2. Gate 1 Verification Summary (11/11 Targets Passed)

All 11 targets ran post-edit against `OUT=build/linux-recheck` using `omc-linux` (`6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`) on DGX Spark Linux AArch64 and live dual-host Mac ARM64 (`31e72871...`):

| # | Target | Key Verified Evidence | Verdict |
|---:|---|---|---|
| 1 | `make OUT=build/linux-recheck pins` | `cmp PIN ~/workspace/omega-harness/PIN`, `omc-linux` SHA-256 `6ac2b1e7...`, `vendor-halo.sha256` & `omega-libraries.sha256` `OK` | `PASS` |
| 2 | `make -j2 OUT=build/linux-recheck verify-linux` | `all`, `check`, `check-controls` (`15/15`), `check-proof`, `check-isolation`, `check-restart-linux`, `check-races`, `check-damage`, `check-oracle`, `check-agents` | `PASS` |
| 3 | `make OUT=build/linux-recheck check-all-proofs` | `12/12` Lean 4 files: `121/121` theorems + `31/31` broken-model negative controls refuted | `PASS` |
| 4 | `make OUT=build/linux-recheck check-crypto` | `8/8` inspector `CLEAN`, `5/5` Pure-OM-2 crypto suites, OpenSSL 3.0.13 PBKDF2-SHA256/SHA512 10k-iter cross-check, `omc_mlock_67a26bb1.patch`, `PASS mlock-linux`, `PASS mlock-macos` | `PASS` |
| 5 | `make OUT=build/linux-recheck check-gate-b` | `Distributed.lean` (`20/20`) + `DistributedReject.lean` (`8/8`) + dual-host Spark <-> Mac Gate B suite | `PASS` |
| 6 | `make OUT=build/linux-recheck check-gate-c` | Dual-host Spark <-> Mac vault enroll/signin, 2-of-3 Shamir recovery, signed `OMDR02` revocation & lockout drill | `PASS` |
| 7 | `make OUT=build/linux-recheck check-gate-d` | Dual-host closed-realm `omega-halo` (`OMEN01`/`OMTN01`/`OMHC01`), `reconcile3` + 4/4 tamper controls | `PASS` |
| 8 | `make OUT=build/linux-recheck check-gate-e` | Dual-host M14 parity (`OMVS01`/`OMSH01`), M15 CXF/1PUX 0-disk migration, M16 canary/rollback | `PASS` |
| 9 | `make OUT=build/linux-recheck check-gate-fg` | `Household.lean` (`17/17`) + `HouseholdReject.lean` (`6/6`), M17-M22 dual-host conformance/membership/USD/ops drills | `PASS` |
| 10 | `make OUT=build/linux-recheck check-gate-a` | M03 (`22/22` + tamper control), M23 a11y/copy (`1/1` + `4/4` neg), M24 `OMREL01`/`OMWDR01` dual-host (`COMPILER_PIN_LINUX=6ac2b1e7...`, `COMPILER_PIN_MAC=31e72871...`) | `PASS` |
| 11 | `make OUT=build/linux-recheck check-extras` | Bridge 1 Mac Keychain/`LAContext`, Bridge 2 Native Messaging (Spark + Mac), Bridge 3 live TLS 1.3 HTTPS payee + HMAC webhooks | `PASS` |

## 3. Lean 4 Formal Verification Audit Metadata

- `sorry_count: 0`
- `native_decide_count: 0`
- `axioms: [propext, Classical.choice, Quot.sound]`
- `positive_theorems: 121/121` (`proofs/Ledger.lean` 26, `proofs/Agent.lean` 15, `proofs/Distributed.lean` 20, `proofs/Recovery.lean` 22, `proofs/HaloMandate.lean` 21, `proofs/Household.lean` 17)
- `broken_model_controls: proofs/Reject.lean (2), proofs/AgentReject.lean (3), proofs/DistributedReject.lean (8), proofs/RecoveryReject.lean (6), proofs/HaloMandateReject.lean (6), proofs/HouseholdReject.lean (6)` (`31/31` intentionally broken models refuted with `is false`, exit `1`)

## 4. Gate 2 Review & Integrity Manifest

- **Gate 2 Review:** Passed code/patch review with `0` defects across all modified scripts, `Makefile`, `PIN`, `omc_mlock_67a26bb1.patch`, `README.md`, and `docs/receipts/versions.txt`.
- **Integrity Manifest:** All M2 modified/added files and this receipt are pinned in `docs/evidence/SHA256SUMS.txt` and verified from the repository root with `sha256sum -c docs/evidence/SHA256SUMS.txt`.
