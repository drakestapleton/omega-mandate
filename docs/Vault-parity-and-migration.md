# Omega Mandate Vault Feature Parity & Two-Provider Migration Report (Gate C & Gate E: M10, M11, M14, M15)

## What This Unlocks
You can unlock an encrypted local vault, sign in manually with exact-origin checks, generate unbiased passwords and passphrases, compute TOTP/HOTP codes, verify WebAuthn passkeys, store encrypted documents, sync encrypted deltas between Mac and Spark, share scoped secrets over X25519, recover cleanly onto a second device while revoking a lost one, and migrate a full synthetic two-provider vault corpus (FIDO CXF 1.0 and 1Password 1PUX) in memory with zero plaintext staged on disk and all droids disabled.

> Scope note: Private evaluation work inside `omega-mandate`. Zero personal vault data, zero real 1Password exports, and zero real accounts were used in any test or migration drill.

---

## 1. Per-Platform Owner Feature Parity Matrix (M10, M11, M14, Droids OFF)

All runtime units are Pure Seeded Omega (`OM-2`), scanned with `~/.local/bin/omega-inspector scan --strict --json` (`verdict=CLEAN`), and compiled natively on both Spark Linux AArch64 (pinned `build/linux-recheck/omc-linux`, SHA-256 `34d611ca0415eab1728d3234911d90e74af17ba9ab0c581d559f48274d7ca6d3`) and macOS ARM64 (`target a64macos` with pinned Mac `omc` SHA-256 `31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72` + `codesign --verify --strict`).

| Capability | Pure-OM-2 Module | Linux AArch64 (Spark) | macOS ARM64 (Mac) | Verification Evidence |
|---|---|---|---|---|
| Vault KDF (Argon2id `>= 64 MiB`, `t >= 3`) | `src/crypto/argon2id.om`, `src/vault/argon2id_portable.om` | PASS (`mmap` + 64 MiB BSS) | PASS (64 MiB BSS) | RFC 9106 §5.1/5.2/5.3 + live 64 MiB derive + weak-param refusals |
| Legacy KDF (PBKDF2-HMAC-SHA256/512) | `src/crypto/pbkdf2.om` | PASS | PASS (portable unit) | 8 RFC 6070/8018 KATs + OpenSSL 3.0.13 10,000-iter bit-exact match |
| Encrypted local vault (`OMVT01`) & device wrap (`OMDK01`) | `src/vault/vault_store.om` | PASS | PASS | `tests/gate_c/run_gate_c.sh` (droids OFF, zero plaintext on disk) |
| Lock/unlock state machine & exact-origin manual sign-in | `src/vault/vault_store.om` | PASS | PASS | Locked state returns `-10`; evil subdomain & HTTP downgrade return `11` |
| Threshold recovery (`OMSS01` k-of-n Shamir) & lost-device revocation (`OMDR02`) | `src/crypto/shamir.om`, `src/vault/device_recovery.om` | PASS (Device 2) | PASS (Device 1) | Live Mac -> Spark 2-of-3 restore; droid recovery refused (`rc=20`); revoked Mac refused (`rc=21`); active hold (`2400` cents) preserved |
| Lockout contingency recovery | `src/vault/device_recovery.om` | PASS | PASS (portable CLI) | Wrong passphrase refused (`rc=3`) -> offline 2-of-3 share recovery -> reset unlock PASS |
| Unbiased CSPRNG password & passphrase generator | `src/vault/pwgen.om` | PASS | PASS | Rejection-sampled 4-class passwords (`>= 96` bits) & 256-word passphrases (`8.0` bits/word) |
| TOTP / HOTP & `otpauth://` URI parser | `src/crypto/sha1.om`, `src/crypto/totp.om` | PASS | PASS | 10/10 RFC 4226 App D + 18/18 RFC 6238 App B (`SHA1`/`SHA256`/`SHA512`) + 8 neg controls |
| WebAuthn / FIDO2 Passkeys (`ES256` P-256 + `EdDSA`) | `src/crypto/p256_ecdsa.om`, `src/crypto/passkey.om` | PASS | PASS | CTAP2 canonical CBOR, on-curve check, exact origin, monotonic `signCount`, 9 neg controls |
| Encrypted documents & attachments (`OMAT01`) | `src/vault/vault_features.om` | PASS | PASS | ChaCha20-Poly1305 AEAD chunks + SHA-256 digest; 1-bit tamper refused (`VF_RC_BAD_AUTH`) |
| Local in-memory indexed search | `src/vault/vault_features.om` | PASS | PASS | Case-insensitive substring search in memory, zero disk staging |
| Encrypted monotonic delta sync (`OMVS01`) | `src/vault/vault_features.om` | PASS (Receiver) | PASS (Sender) | Live Mac -> Spark sync (`seq=7`), replay (`seq <= 7`) & 1-bit tamper refused |
| Dev credentials (SSH keys & API tokens) | `src/vault/vault_features.om`, `src/vault/migrate.om` | PASS | PASS | Typed `SSH_KEY` & `API_CREDENTIAL` records preserved losslessly |
| Scoped sharing (`OMSH01` X25519 + HKDF + AEAD + Ed25519) | `src/vault/x25519.om`, `src/vault/vault_features.om` | PASS (Recipient) | PASS (Owner) | Live Mac -> Spark `READ_ONLY|NO_EXPORT` share; expired, wrong-recipient & tampered scope refused |

### Honest Platform Custody Boundary Notes
- Linux AArch64 (`src/crypto/argon2id.om`): uses private anonymous `mmap` (`mapnew`/`mapdrop`), explicit zeroization + `cpufence`, `prlimit(RLIMIT_CORE=0)`, and `/proc/self/coredump_filter=0`. Pinned `omc` (`6c562dd1`) does not expose raw `mlock`/`madvise` syscalls.
- macOS ARM64 (`tests/gate_c/run_gate_c.sh`): non-interactive SSH exercises used a `0600` protected device-custody key file inside an isolated `0700` temp directory (`rm -rf` on exit). Interactive GUI macOS Keychain / Secure Enclave enrollment remains a Mac-console step before M16 real-vault consent.
- Native browser autofill extension and OS-level CTAP2 USB/HID transport are outside headless CLI scope and remain `NOT_RUN` until desktop/browser packaging.

---

## 2. Two-Provider Synthetic Migration & Reconciliation Report (M15)

Module: `src/vault/migrate.om` (verified zero file-open/disk-mutation host calls: zero `fopen`, `unlink`, `makedir`, `renames`, `truncate`, or `ftrunc`).
Harness: `tests/gate_e/run_gate_e.sh` (executed in an empty watched directory on Spark and over SSH pipe on Mac; confirmed `0` files created on disk).

| Provider Corpus (Synthetic, 10 items each) | Imported Valid | Logins (incl. Incomplete) | Passkeys | TOTPs (standalone + attached) | Docs / Attachments | SSH & API Dev Creds | Duplicates Skipped | Unsupported / Malformed Quarantined | Same-Format Round-Trip Digest | Cross-Provider Digest (`CXF <-> 1PUX`) |
|---|---|---|---|---|---|---|---|---|---|---|
| Provider A: FIDO CXF 1.0 (`cxf-1.0`) | `7` | `2` (`1` incomplete) | `1` | `2` | `1` | `2` | `1` (`cxf-001` dup) | `2` (`crypto-wallet-legacy`, blank `id`) | BIT-EXACT PASS | BIT-EXACT PASS |
| Provider B: 1Password 1PUX (`1pux-1.0`) | `7` | `2` (`1` incomplete) | `1` | `2` | `1` | `2` | `1` (`1px-001` dup) | `2` (`LEGACY_LICENSE_999`, blank `uuid`) | BIT-EXACT PASS | BIT-EXACT PASS |

### Reconciliation Guarantee
Canonical SHA-256 reconciliation (`mig_reconcile_digest`) hashes every imported canonical item (`id`, `kind`, `flags`, `title`, `origin`, `folder`, `tags`, `user`, `secret`, `totp`, `extra`) independent of provider wrapper format. Both Spark Linux and Mac ARM64 reproduced identical canonical SHA-256 digests across:
1. `CXF 1.0 -> internal -> CXF 1.0 -> internal`
2. `CXF 1.0 -> internal -> 1PUX -> internal`
3. `1PUX -> internal -> 1PUX -> internal`
4. `1PUX -> internal -> CXF 1.0 -> internal`

---

## 3. Formal Verification & Reproducible Commands

- **Lean 4 (`proofs/Recovery.lean`, `Lean 4.36.0`, `-DwarningAsError=true`):** `22/22` theorems PASS, `sorry_count: 0`, `native_decide_count: 0`, verified via `#print axioms` (`axioms: [propext, Quot.sound]` or `[]`, zero `Classical.choice`, zero custom axioms).
- **Lean 4 Negative Controls (`proofs/RecoveryReject.lean`):** `broken_model_controls: 6/6` deliberately broken models refuted (`is false`, exit `1`): below-threshold recovery (`2 >= 3`), revoked epoch acceptance (`42 <= 41`), duplicate share `x` distinctness (`1 != 1`), weak Argon2id `< 64 MiB` (`65536 <= 16384`), replayed WebAuthn `signCount` (`2 < 2`), and forged subdomain origin exact match.

```sh
timeout 120 ./tests/crypto/run_crypto_tests.sh
timeout 120 ./tests/gate_c/run_gate_c.sh
timeout 120 ./tests/gate_e/run_gate_e.sh
```
