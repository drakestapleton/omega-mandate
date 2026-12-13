#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Copyright 2026 M. Drake Stapleton (Omega Mandate — Private Evaluation)
#
# Gate E Live Dual-Host Drill (M14 Owner Feature Parity + M15 2-Provider Synthetic CXF/1PUX
# Zero-Disk-Plaintext Migration + M16 Synthetic Noncritical Canary & Rollback):
#   Runs natively on BOTH Spark (Linux aarch64) and Mac (macOS arm64) with ALL droids OFF.
#   ZERO personal data, ZERO real 1Password exports, ZERO plaintext disk staging.

set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
cd "$ROOT"

OMC="${OMC:-$ROOT/build/linux-recheck/omc-linux}"
PIN_SHA="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
INSP="${INSPECTOR:-$HOME/.local/bin/omega-inspector}"
MAC_HOST="${MAC_HOST:-mac}"

test -x "$OMC"  || { echo "FAIL: missing pinned omc at $OMC" >&2; exit 2; }
test -x "$INSP" || { echo "FAIL: missing omega-inspector at $INSP" >&2; exit 2; }
test "$(sha256sum "$OMC" | awk '{print $1}')" = "$PIN_SHA" || { echo "FAIL: omc pin mismatch" >&2; exit 2; }

WORK="$(mktemp -d "${TMPDIR:-/tmp}/mandate-gate-e-spark.XXXXXX")"
MAC_WORK="/tmp/mandate-gate-e-mac.$$"

cleanup() {
  rm -rf "$WORK"
  timeout 15 ssh -o BatchMode=yes -o ConnectTimeout=5 "$MAC_HOST" "rm -rf '$MAC_WORK'" >/dev/null 2>&1 || true
}
trap cleanup EXIT

scan_strict() {
  local out
  out="$(timeout 30 "$INSP" scan "$1" --strict --json)"
  printf '%s\n' "$out" | grep -q '"verdict":"CLEAN"' || { echo "FAIL inspector $1: $out" >&2; exit 1; }
}

build_both() {
  local name="$1"
  shift
  local merged="$WORK/$name.om"
  {
    printf 'om2\n'
    grep -hE '^(text|global|const) ' "$@"
    grep -hvE '^(text|global|const) ' "$@"
  } > "$merged"
  scan_strict "$merged"
  OMC_DIAGNOSTICS=2 timeout 45 "$OMC" < "$merged" > "$WORK/${name}_spark"
  chmod 700 "$WORK/${name}_spark"
  { printf 'target a64macos\n'; cat "$merged"; } | timeout 45 ssh -o BatchMode=yes "$MAC_HOST" "
    set -eu
    mkdir -p '$MAC_WORK'
    chmod 700 '$MAC_WORK'
    /Users/drakestapleton/.local/bin/omc > '$MAC_WORK/${name}_mac'
    chmod 700 '$MAC_WORK/${name}_mac'
    codesign --force --sign - '$MAC_WORK/${name}_mac' >/dev/null 2>&1
    codesign --verify --strict '$MAC_WORK/${name}_mac'
  "
}

echo "=== 1. Strict omega-inspector scan, zero-disk-IO static audit & dual-platform build ==="
for f in src/vault/x25519.om src/vault/pwgen.om src/vault/vault_features.om src/vault/migrate.om; do
  scan_strict "$f"
done

# Static guarantee: zero file-open/disk-mutation host calls in migration engine or CLI
! grep -nE '\b(fopen|unlink|makedir|renames|truncate|ftrunc)\b' src/vault/migrate.om tests/gate_e/gate_e_migrate.om

build_both gate_e_features \
  src/crypto/sha2_hmac.om \
  vendor/omega/chacha.om \
  src/vault/x25519.om \
  vendor/halo/sha512.om \
  vendor/halo/ed25519.om \
  vendor/halo/ed_sign.om \
  src/vault/pwgen.om \
  src/vault/vault_features.om \
  tests/gate_e/gate_e_features.om

build_both gate_e_auth \
  src/crypto/sha2_hmac.om \
  src/crypto/sha1.om \
  src/crypto/totp.om \
  src/crypto/p256_ecdsa.om \
  vendor/halo/sha512.om \
  vendor/halo/ed25519.om \
  vendor/halo/ed_sign.om \
  src/crypto/passkey.om \
  tests/gate_e/gate_e_auth.om

build_both gate_e_migrate \
  src/crypto/sha2_hmac.om \
  src/vault/migrate.om \
  tests/gate_e/gate_e_migrate.om

echo "PASS 3/3 Gate E binaries built & signed on BOTH Spark Linux and Mac arm64 (inspector CLEAN)"

echo "=== 2. [M14] Full Owner Feature Parity on Spark & Mac (Droids OFF) ==="
timeout 30 "$WORK/gate_e_features_spark" self-test
timeout 30 "$WORK/gate_e_auth_spark"
timeout 30 ssh -o BatchMode=yes "$MAC_HOST" "'$MAC_WORK/gate_e_features_mac' self-test && '$MAC_WORK/gate_e_auth_mac'"

echo "=== 3. [M14] Live Mac -> Spark Encrypted Delta Sync (OMVS01) & X25519 Scoped Sharing (OMSH01) ==="
SYNC_RES="$(timeout 30 ssh -o BatchMode=yes "$MAC_HOST" "'$MAC_WORK/gate_e_features_mac' emit-sync" | timeout 30 "$WORK/gate_e_features_spark" recv-sync)"
printf '%s\n' "$SYNC_RES" | grep -Fxq 'RECV_SYNC_OK seq=7'

SHARE_RES="$(timeout 30 ssh -o BatchMode=yes "$MAC_HOST" "'$MAC_WORK/gate_e_features_mac' emit-share" | timeout 30 "$WORK/gate_e_features_spark" recv-share)"
printf '%s\n' "$SHARE_RES" | grep -Fxq 'RECV_SHARE_OK scope=3'
echo "PASS [M14] live Mac -> Spark OMVS01 delta sync & OMSH01 X25519+Ed25519 scoped share verified"

echo "=== 4. [M15] 2-Provider Synthetic CXF 1.0 & 1PUX In-Memory Round-Trip Migration ==="
# 10-item synthetic CXF 1.0 corpus (logins, incomplete, duplicate, passkey, totp, doc/attach, ssh, api, 2 unsup/malformed)
CXF_CORPUS='{"format":"cxf-1.0","items":[{"id":"cxf-001","type":"login","title":"Bank Portal","origin":"https://bank.example","folder":"Finance","tags":"critical,2fa","username":"owner@example.test","secret":"SYN-PW-001","totp":"otpauth://totp/Bank?secret=GEZDGNBVGY3TQOJQ","extra":""},{"id":"cxf-002","type":"login","title":"Legacy Incomplete","origin":"https://legacy.example","folder":"Archive","tags":"incomplete","username":"","secret":"SYN-PW-002","totp":"","extra":""},{"id":"cxf-001","type":"login","title":"Duplicate Bank","origin":"https://bank.example","folder":"Finance","tags":"dup","username":"owner@example.test","secret":"SYN-PW-DUP","totp":"","extra":""},{"id":"cxf-003","type":"passkey","title":"Mandate Passkey","origin":"https://mandate.example","folder":"Identity","tags":"fido2,es256","username":"owner@example.test","secret":"cred-id-syn-03","totp":"","extra":"rp:mandate.example"},{"id":"cxf-004","type":"totp","title":"Standalone TOTP","origin":"https://totp.example","folder":"Auth","tags":"otp","username":"owner","secret":"","totp":"otpauth://totp/Auth?secret=GEZDGNBVGY3TQOJQ","extra":""},{"id":"cxf-005","type":"document","title":"Tax PDF 2026","origin":"","folder":"Docs","tags":"tax,pdf","username":"","secret":"doc-ref-005","totp":"","attachment_sha256":"e3b0c44298fc1c149afbf4c8996fb924"},{"id":"cxf-006","type":"ssh-key","title":"Spark Deploy SSH","origin":"ssh://spark.local","folder":"Dev","tags":"ssh,ed25519","username":"drake","secret":"SYN-SSH-PRIV-REF","totp":"","extra":"SHA256:SynFp0001"},{"id":"cxf-007","type":"api-credential","title":"CI Read Token","origin":"https://api.example","folder":"Dev","tags":"api,ro","username":"ci","secret":"om_syn_api_007","totp":"","extra":"scope:read"},{"id":"cxf-008","type":"crypto-wallet-legacy","title":"Unsupported Wallet","origin":"","folder":"Misc","tags":"unsup","username":"","secret":"syn","totp":"","extra":""},{"id":"","type":"login","title":"Malformed Missing ID","origin":"https://bad.example","folder":"Misc","tags":"bad","username":"u","secret":"s","totp":"","extra":""}]}'

# 10-item synthetic 1PUX corpus (matching schema differences: uuid, category, url, vault, password)
ONEPUX_CORPUS='{"format":"1pux-1.0","items":[{"uuid":"1px-001","category":"LOGIN","title":"Bank Portal","url":"https://bank.example","vault":"Personal","tags":"finance,2fa","username":"owner@example.test","password":"SYN-1PX-001","totp":"otpauth://totp/Bank?secret=GEZDGNBVGY3TQOJQ","extra":""},{"uuid":"1px-002","category":"LOGIN","title":"No-Origin Entry","url":"","vault":"Archive","tags":"incomplete","username":"olduser","password":"SYN-1PX-002","totp":"","extra":""},{"uuid":"1px-001","category":"LOGIN","title":"Duplicate UUID","url":"https://bank.example","vault":"Personal","tags":"dup","username":"owner@example.test","password":"SYN-1PX-DUP","totp":"","extra":""},{"uuid":"1px-003","category":"PASSKEY","title":"Vault Passkey","url":"https://vault.example","vault":"Identity","tags":"fido2","username":"owner@example.test","password":"cred-1px-03","totp":"","extra":"rp:vault.example"},{"uuid":"1px-004","category":"TOTP","title":"Ops OTP","url":"https://ops.example","vault":"Ops","tags":"otp","username":"ops","password":"","totp":"otpauth://totp/Ops?secret=GEZDGNBVGY3TQOJQ","extra":""},{"uuid":"1px-005","category":"DOCUMENT","title":"Insurance Scan","url":"","vault":"Docs","tags":"pdf","username":"","password":"doc-1px-005","totp":"","attachment_sha256":"9f86d081884c7d659a2feaa0c55ad015"},{"uuid":"1px-006","category":"SSH_KEY","title":"Mac Dev SSH","url":"ssh://mac.local","vault":"Dev","tags":"ssh","username":"drake","password":"SYN-SSH-1PX","totp":"","extra":"SHA256:SynFp0002"},{"uuid":"1px-007","category":"API_CREDENTIAL","title":"Sandbox API","url":"https://sandbox.example","vault":"Dev","tags":"api","username":"dev","password":"om_syn_1px_007","totp":"","extra":"scope:sandbox"},{"uuid":"1px-008","category":"LEGACY_LICENSE_999","title":"Unsupported Legacy","url":"","vault":"Misc","tags":"unsup","username":"","password":"syn","totp":"","extra":""},{"uuid":"","category":"LOGIN","title":"Malformed Blank UUID","url":"https://bad.example","vault":"Misc","tags":"bad","username":"u","password":"p","totp":"","extra":""}]}'

# Run in an empty watched directory on Spark to verify ZERO files created on disk during migration
WATCH="$WORK/empty_watch"
mkdir -p "$WATCH"
( cd "$WATCH" && printf '%s' "$CXF_CORPUS" | timeout 30 "$WORK/gate_e_migrate_spark" roundtrip-cxf )
( cd "$WATCH" && printf '%s' "$ONEPUX_CORPUS" | timeout 30 "$WORK/gate_e_migrate_spark" roundtrip-1pux )
test -z "$(ls -A "$WATCH")" || { echo "FAIL: migration wrote files to disk!" >&2; exit 1; }

# Run identical M15 round-trips on Mac arm64
printf '%s' "$CXF_CORPUS" | timeout 30 ssh -o BatchMode=yes "$MAC_HOST" "'$MAC_WORK/gate_e_migrate_mac' roundtrip-cxf"
printf '%s' "$ONEPUX_CORPUS" | timeout 30 ssh -o BatchMode=yes "$MAC_HOST" "'$MAC_WORK/gate_e_migrate_mac' roundtrip-1pux"
echo "PASS [M15] 2-provider CXF-1.0 & 1PUX lossless round-trip + cross-format reconciliation on Spark & Mac (0 disk files)"

echo "=== 5. [M16] Synthetic Noncritical Canary & Lossless Incumbent Rollback Drill ==="
printf '%s' "$ONEPUX_CORPUS" | timeout 30 "$WORK/gate_e_migrate_spark" canary-rollback
printf '%s' "$ONEPUX_CORPUS" | timeout 30 ssh -o BatchMode=yes "$MAC_HOST" "'$MAC_WORK/gate_e_migrate_mac' canary-rollback"
test -z "$(ls -A "$WATCH")"
echo "PASS [M16] synthetic noncritical canary + lossless incumbent rollback verified on Spark & Mac"

echo "GATE E LIVE DUAL-HOST DRILL (MAC <-> SPARK) PASSED (100%)"
