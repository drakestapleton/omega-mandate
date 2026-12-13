# Omega Mandate Daily-Driver and External TLS 1.3 Bridges

## What This Unlocks

Think of the core Omega Mandate vault and ledger as a bank vault sitting in a sealed room. These three Pure Seeded OM-2 bridges are the armored pass-through drawers that let you use that vault in daily life without ever handing raw secrets to a browser, a cloud relay, or an unverified payment server:

1. **Native Apple Silicon Keychain and Touch ID custody (`src/mac_custody/custody_macos.om`):** Your Mac can seal and unwrap the `OMDK01` device key envelope directly through Apple's `Security.framework` (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`) and probe Touch ID / device-owner authentication via `LocalAuthentication.framework` (`LAContext`), with zero C, zero Python, and zero third-party SDKs.
2. **Exact-origin browser autofill, TOTP, and passkeys (`src/browser_bridge/nm_host.om` + `extensions/mandate-autofill/`):** Chrome, Firefox, and Omega-Browser talk over standard 4-byte length-prefixed Native Messaging stdio frames (hard-capped at 8192 bytes) to a Pure-OM-2 host that fails closed while locked, refuses HTTP downgrades and look-alike subdomains, never exports the raw vault, generates RFC 6238 TOTP codes, and signs WebAuthn `ES256`/`EdDSA` passkey assertions with monotonic `signCount`.
3. **Outbound encrypted TLS 1.3 HTTPS payments and signed webhooks (`src/tls_payee/`):** Pure-OM-2 binaries execute full RFC 8446 TLS 1.3 handshakes with pinned X.509 P-256 certificate verification, perform encrypted HTTPS `POST /v1/quote` and `POST /v1/commit` calls, enforce exact quoted price matching (rejecting reduced or inflated prices), and verify constant-time HMAC-SHA256 webhook signatures (`X-Mandate-Sig: t=<ts>,v1=<hex>`) with a strict replay window.

---

## Architecture and File Map

| Bridge | Pure-OM-2 Source & Assets | Target Platforms | Verification Gate |
|---|---|---|---|
| Bridge 1: Mac Keychain & Touch ID | `src/mac_custody/custody_macos.om` | macOS arm64 (`ng target macos`, Mach-O, ad-hoc codesigned) | `SecItemAdd` -> `SecItemCopyMatching` -> `OMDK01` unwrap -> tamper reject -> `SecItemDelete` -> confirm `-25300` (`errSecItemNotFound`) + `LAContext` Touch ID & owner-auth probe |
| Bridge 2: Browser Native Messaging | `src/browser_bridge/nm_host.om`, `extensions/mandate-autofill/{manifest.json,background.js,content.js,native-host-manifest.template.json}` | Spark Linux aarch64 (`omc-linux`) and macOS arm64 (`a64macos`, codesigned) | Locked refusal, exact-origin HTTPS autofill, RFC 6238 TOTP (`287082` at `ts=59`), `ES256` & `EdDSA` passkeys (`signCount` `1 -> 2`), tampered challenge/replay/oversized-frame (`> 8192 B`)/invalid-JSON/export refusals |
| Bridge 3: TLS 1.3 HTTPS Payee & Webhooks | `src/tls_payee/{tls_payee_server.om,tls_payee_client.om,ecdsa_sign.om,tls_server_v3.om}` + pinned `omega-mv/om/tls/` | Spark Linux aarch64 (`omc-linux`, FIPS integrity sealed client) | Live TLS 1.3 `POST /v1/quote` & `/v1/commit`, pinned CA verification, untrusted CA refusal (`TLS_ERR_CERTIFICATE`), reduced-price refusal (`HTTP 409`), tampered HMAC (`rc=40`), expired timestamp (`rc=41`) |
| Unified Test Runner | `tests/extras/run_extras.sh` | Spark + Mac dual-host | Full automated build, strict `omega-inspector` scan, live execution, and clean teardown |

---

## Bridge 1: macOS Keychain & Touch ID / LocalAuthentication Custody

`src/mac_custody/custody_macos.om` compiles natively via pinned `ng target macos` (`@ng front-ir` -> `@ng opt` -> `@ng a64 macho`) and invokes Apple frameworks directly via `dlopen`/`dlsym`/`objc_msgSend`:

- **`Security.framework`:** `SecRandomCopyBytes`, `SecItemAdd`, `SecItemCopyMatching`, `SecItemDelete` using `kSecClassGenericPassword`, `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`, and service name strictly scoped to `com.omega.mandate.test.custody` (account `synthetic-device-key-v1`).
- **`LocalAuthentication.framework`:** Instantiates `LAContext`, queries `canEvaluatePolicy:1 error:` (`LAPolicyDeviceOwnerAuthenticationWithBiometrics`), `biometryType` (`1` = Touch ID), and `canEvaluatePolicy:2 error:` (`LAPolicyDeviceOwnerAuthentication` owner-auth seam), then calls `invalidate` and `release`.
- **`OMDK01` envelope integration:** Wraps and unwraps a synthetic 32-byte vault master key using bit-identical `OMDK01` (`Argon2id` 64 MiB `t=3` -> `HKDF-SHA256` -> `ChaCha20-Poly1305` AEAD) keyed by the 32-byte device secret stored in Keychain.
- **Headless SSH behavior:** When executed in a non-interactive SSH session where macOS reports `errSecInteractionNotAllowed` (`-25308`) for `login.keychain-db`, `custody_macos.om` reports `login_status=-25308` honestly and, when `MANDATE_CUSTODY_TEMP_KC` is set, exercises the exact same Apple `Security.framework` `SecItemAdd`/`SecItemCopyMatching`/`SecItemDelete` calls against an isolated disposable `.keychain-db` (`SecKeychainCreate` + `SecKeychainUnlock` + `kSecUseKeychain`/`kSecMatchSearchList`) and deletes it with `SecKeychainDelete` before exiting. Personal Keychain entries are never touched.

---

## Bridge 2: Browser Native-Messaging Autofill & Passkey Host

### Wire Protocol and Operations

`mandate-nm-host` (`src/browser_bridge/nm_host.om`) implements the standard Chrome, Firefox, and Omega-Browser Native Messaging stdio framing: an exact 4-byte little-endian `uint32` length prefix followed by a UTF-8 JSON object, hard-bounded at `8192` bytes. Any frame of length `0` or `> 8192` returns `{"ok":false,"err":"frame_too_large"}` and exits non-zero (`40`).

| Operation | Request Schema | Behavior and Security Controls |
|---|---|---|
| `status` | `{"op":"status"}` | Returns locked or unlocked state (`locked: true|false`); never leaks secrets. |
| `lock` | `{"op":"lock"}` | Immediately wipes decrypted vault records, TOTP seed, and passkey private keys in RAM (`vt_wipe` + `cpufence`) and returns `locked: true`. |
| `autofill_lookup` | `{"op":"autofill_lookup","origin":"https://..."}` | Requires unlocked vault and strict `https://` origin with no path/query/userinfo. Runs `vt_manual_signin` constant-time exact-origin lookup. Rejects HTTP downgrades (`invalid_origin`) and evil subdomains (`no_origin_match`). |
| `totp_code` | `{"op":"totp_code","origin":"https://...","ts":<unix_s>}` | Computes live 6-digit RFC 6238 TOTP via `src/crypto/totp.om` for exact matching origin only. |
| `passkey_assert` | `{"op":"passkey_assert","origin":"https://...","rpId":"...","challenge":"<b64url>"}` | Verifies exact origin, exact `rpId`, and strict base64url challenge (`16..128` chars), increments monotonic `signCount`, signs `authenticatorData || SHA-256(clientDataJSON)` with `ES256` (RFC 6979 P-256) or `EdDSA` (Ed25519) via `src/crypto/passkey.om`, and self-verifies before returning. |
| Any other `op` | e.g. `{"op":"export_all"}` | Rejected (`unsupported_op`). Raw vault export over Native Messaging does not exist. |

### Zero-Tracker WebExtension Registration (Manual Owner Opt-In)

Live browser profiles are never modified automatically. To wire `mandate-nm-host` into a browser manually:

1. Copy `extensions/mandate-autofill/native-host-manifest.template.json` to your browser's native messaging hosts directory as `com.omega.mandate.host.json`:
   - macOS Chrome: `~/Library/Application Support/Google/Chrome/NativeMessagingHosts/com.omega.mandate.host.json`
   - macOS Firefox: `~/Library/Application Support/Mozilla/NativeMessagingHosts/com.omega.mandate.host.json`
   - Linux Chrome/Chromium: `~/.config/google-chrome/NativeMessagingHosts/com.omega.mandate.host.json`
   - Linux Firefox: `~/.mozilla/native-messaging-hosts/com.omega.mandate.host.json`
2. Replace `__MANDATE_NM_HOST_PATH__` with the absolute path to your compiled and signed `mandate-nm-host` binary, and replace `__CHROME_EXTENSION_ID__` with the local unpacked extension ID.
3. Load `extensions/mandate-autofill/` as an unpacked extension. Autofill runs only on explicit owner hotkey (`Alt+Shift+M`) in top-level `https://` frames, with `content_security_policy` locking `connect-src 'none'`.

---

## Bridge 3: Outbound TLS 1.3 HTTPS Payee Client & Webhook Verifier

`src/tls_payee/` composes Spark's Pure-OM-2 TLS 1.3 stack (`omega-mv/om/tls/` for the FIPS-sealed client and `ecdsa_sign.om` + `tls_server_v3.om` for the sandbox server, preserving all original Apache-2.0 headers):

- **TLS 1.3 transport:** Full RFC 8446 handshake (`X25519`, `AES-128-GCM`/`AES-256-GCM`/`ChaCha20-Poly1305`, `ecdsa_secp256r1_sha256` P-256 `CertificateVerify`, ALPN `http/1.1`), strict X.509 leaf and CA signature/SAN/BasicConstraints validation via `tls_storef`.
- **Exact-price payee contract:** `POST /v1/quote` enforces USD-only currency and overflow-safe `subtotal + tax + fee == total`; `POST /v1/commit` requires `reviewed_total == quoted_total` and rejects both inflated and reduced totals with HTTP `409` (`price_mismatch`).
- **Webhook authentication:** Both `X-Mandate-Sig` and Stripe's `Stripe-Signature` follow the exact `t=<unix_ts>,v1=<64-hex-hmac-sha256>` scheme signed over `"<ts>.<raw_body>"`. `mandate-tls-payee-client` validates the 32-byte HMAC-SHA256 digest in constant time (`rc=40` on any 1-bit tamper) and rejects timestamps outside the replay skew window (`|now - ts| > max_skew_s`, default `300s`, `rc=41`).

### Plug-In Configuration for Real Stripe and Domain Registrar HTTPS Endpoints

When Drake approves transitioning a specific single-payee mandate from the local sandbox (`127.0.0.1`) to a live external HTTPS provider, swap only the target endpoint parameters, pinned CA trust store, and scoped API/webhook credentials (stored outside git in `0600` custody or macOS Keychain):

| Parameter | Local Sandbox (Verified Live) | Stripe Live/Test Plug-In | Domain Registrar Plug-In (e.g., Porkbun / Cloudflare / Namecheap) |
|---|---|---|---|
| SNI Hostname (`sni_host`) | `localhost` | `api.stripe.com` | `api.porkbun.com` or `api.cloudflare.com` |
| Connect Host (`connect_ip`) | `127.0.0.1` | `api.stripe.com` (resolved via `tls_dial`) | Registrar API hostname (resolved via `tls_dial`) |
| Port | Ephemeral loopback port | `443` | `443` |
| Pinned CA Store (`pinned_ca_pem`) | Ephemeral test CA PEM | System root bundle (`/etc/ssl/certs/ca-certificates.crt`) or DigiCert Global Root G2 PEM | System root bundle (`/etc/ssl/certs/ca-certificates.crt`) or registrar root CA PEM |
| Quote / Pre-Commit Endpoint | `POST /v1/quote` | `POST /v1/payment_intents` (`capture_method=manual`, `currency=usd`, exact integer cents) | Registrar domain availability + exact renewal price quote endpoint |
| Commit / Capture Endpoint | `POST /v1/commit` (exact `reviewed_total`) | `POST /v1/payment_intents/<pi_id>/capture` (only after owner-signed exact-total approval) | Registrar domain renew/register commit endpoint with exact quoted price cap |
| Auth Header & Scope | Local sandbox secret | Restricted Stripe key (`rk_test_...` / `rk_live_...`, single-payee PaymentIntents scope only, never account-wide `sk_live_`) | Scoped registrar token restricted strictly to target zone/domain renewal |
| Webhook Verification | `X-Mandate-Sig: t=<ts>,v1=<hex>` (`max_skew_s=300`) | `Stripe-Signature: t=<ts>,v1=<hex>` verified with `mandate-tls-payee-client verify-webhook "$STRIPE_WHSEC" "$SIG" "$BODY" "$NOW" 300` | Provider HMAC-SHA256 webhook header verified via `verify-webhook` with `max_skew_s=300` |
| Safety Floor | Synthetic USD only | Keep `capture_method=manual`, single USD currency, exact reviewed-total check, and owner emergency `SUSPEND` | Enforce per-domain exact annual price cap and reject any price change (higher or lower) before commit |

---

## Reproducible Verification Command & Evidence

Run all three bridges end-to-end across Spark (Linux aarch64) and Mac (macOS arm64):

```sh
timeout 120 bash tests/extras/run_extras.sh
```

Verified scope:
- `omega-inspector scan --strict --json`: `CLEAN` (`0` errors, `0` reg_over, `0` param_over6) on all 6 Pure-OM-2 bridge units (`custody_macos.om`, `nm_host.om`, `ecdsa_sign.om`, `tls_server_v3.om`, `tls_payee_server.om`, `tls_payee_client.om`).
- Bridge 1 (Mac arm64, `ng target macos`, `codesign --verify --strict` PASS): live `LAContext` probe (`bio_can=1`, `bio_type=1` Touch ID, `owner_can=1`), live `Security.framework` `SecItemAdd`/`SecItemCopyMatching`/`SecItemDelete` + `OMDK01` wrap/unwrap + 1-bit tamper rejection + delete confirmation (`errSecItemNotFound = -25300`).
- Bridge 2 (Spark Linux aarch64 + Mac arm64 `a64macos`, `codesign --verify --strict` PASS): locked-vault fail-closed refusal, exact-origin HTTPS autofill, RFC 6238 TOTP (`287082` at `ts=59`), `ES256` & `EdDSA` WebAuthn passkeys with monotonic `signCount` (`1 -> 2`), tampered challenge/replay/rpId/subdomain/HTTP-downgrade/invalid-JSON/export/oversized-frame (`> 8192 B`) refusals, zero-tracker WebExtension lint.
- Bridge 3 (Spark Linux aarch64, FIPS-sealed TLS 1.3 client + Pure-OM-2 TLS 1.3 server): live encrypted TLS 1.3 `POST /v1/quote` & `POST /v1/commit` with pinned P-256 CA + HMAC-SHA256 `X-Mandate-Sig`, plus all 5 negative controls (reduced price `HTTP 409`/`rc=30`, untrusted CA `TLS_ERR_CERTIFICATE`/`rc=27`, wrong webhook secret `rc=40`, tampered signature `rc=40`, expired timestamp `rc=41`).
- Real external Stripe/registrar live-money endpoints: `NOT_RUN` (by design; strictly synthetic localhost sandbox until Drake approves a live pilot).
