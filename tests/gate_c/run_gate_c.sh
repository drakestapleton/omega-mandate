#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Copyright 2026 M. Drake Stapleton (Omega Mandate — Private Evaluation)
#
# Gate C Live Dual-Host Drill (M10 Encrypted Local Vault & Native Sign-In +
# M11 Second-Device Recovery, Lost-Device Revocation & Hold Preservation):
#   Device 1 = Mac (macOS arm64, target a64macos + codesign)
#   Device 2 = Spark (Linux aarch64, pinned omc-linux 6ac2b1e7...)
#   ZERO personal data, ZERO real vaults, ZERO droids running.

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

WORK="$(mktemp -d "${TMPDIR:-/tmp}/mandate-gate-c-spark.XXXXXX")"
MAC_WORK="/tmp/mandate-gate-c-mac.$$"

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

echo "=== 1. Strict omega-inspector scan & dual-platform build (Spark Linux + Mac arm64) ==="
for f in src/vault/argon2id_portable.om src/vault/vault_store.om src/vault/device_recovery.om; do
  scan_strict "$f"
done

SRCS=(
  src/crypto/sha2_hmac.om
  vendor/omega/chacha.om
  vendor/halo/sha512.om
  vendor/halo/ed25519.om
  vendor/halo/ed_sign.om
  src/crypto/shamir.om
  src/vault/argon2id_portable.om
  src/vault/vault_store.om
  src/vault/device_recovery.om
  tests/gate_c/gate_c_cli.om
)

MERGED="$WORK/gate_c_cli.om"
{
  printf 'om2\n'
  grep -hE '^(text|global|const) ' "${SRCS[@]}"
  grep -hvE '^(text|global|const) ' "${SRCS[@]}"
} > "$MERGED"
scan_strict "$MERGED"

timeout 45 "$OMC" < "$MERGED" > "$WORK/gate_c_cli_spark"
chmod 700 "$WORK/gate_c_cli_spark"

# Cross-compile natively on Mac with pinned Mac omc + ad-hoc codesign
{ printf 'target a64macos\n'; cat "$MERGED"; } | timeout 45 ssh -o BatchMode=yes "$MAC_HOST" "
  set -eu
  PATH=/opt/homebrew/bin:\$PATH
  mkdir -p '$MAC_WORK/dev1'
  chmod 700 '$MAC_WORK' '$MAC_WORK/dev1'
  /Users/drakestapleton/.local/bin/omc > '$MAC_WORK/gate_c_cli_mac'
  chmod 700 '$MAC_WORK/gate_c_cli_mac'
  codesign --force --sign - '$MAC_WORK/gate_c_cli_mac' >/dev/null 2>&1
  codesign --verify --strict '$MAC_WORK/gate_c_cli_mac'
"
echo "PASS dual-platform build (Spark Linux ELF + Mac signed Mach-O, inspector CLEAN)"

MAC_DEV="mac-device-00001"
MAC_SEC="mac-custody-secret-32bytes-00001"
MAC_PW="synthetic-owner-passphrase-dev1!"
SPK_DEV="spark-device-002"
SPK_SEC="spk-custody-secret-32bytes-00002"
SPK_PW="synthetic-owner-passphrase-dev2!"
RST_PW="synthetic-owner-reset-pass-dev2!"
HOLDS_CENTS="2400"

echo "=== 2. [M10] Mac Device 1 Enrollment, Exact-Origin Sign-In & Neg Controls (Droids OFF) ==="
MAC_OUT="$(timeout 60 ssh -o BatchMode=yes "$MAC_HOST" "
  set -eu
  PATH=/opt/homebrew/bin:\$PATH
  # Store synthetic device secret in protected 0600 custody file (macOS non-interactive SSH safe)
  printf '%s' '$MAC_SEC' > '$MAC_WORK/dev1/.custody.key'
  chmod 600 '$MAC_WORK/dev1/.custody.key'
  DEV_SEC=\$(cat '$MAC_WORK/dev1/.custody.key')

  # Enroll Device 1 (Argon2id 64 MiB + OMDK01 + OMVT01 + 2-of-3 OMSS01 + active hold 2400 cents)
  printf '%s\n%s\n%s\n%s\n' '$MAC_DEV' \"\$DEV_SEC\" '$MAC_PW' '$HOLDS_CENTS' | '$MAC_WORK/gate_c_cli_mac' enroll '$MAC_WORK/dev1'

  # Verify zero plaintext secrets on disk in vault dir
  if grep -rq 'SYN-BANK-PASS-9918' '$MAC_WORK/dev1'; then
    echo 'FAIL plaintext leak on Mac disk' >&2
    exit 1
  fi

  # Valid exact-origin sign-in (internally also asserts VT_STATE_LOCKED refuses sign-in)
  printf '%s\n%s\n%s\n%s\n%s\n' '$MAC_DEV' \"\$DEV_SEC\" '$MAC_PW' 'https://bank.example' '1' | '$MAC_WORK/gate_c_cli_mac' signin '$MAC_WORK/dev1'

  # Neg 1: evil subdomain origin rejected (rc=11)
  set +e
  printf '%s\n%s\n%s\n%s\n%s\n' '$MAC_DEV' \"\$DEV_SEC\" '$MAC_PW' 'https://bank.example.evil' '1' | '$MAC_WORK/gate_c_cli_mac' signin '$MAC_WORK/dev1'
  rc=\$?; test \"\$rc\" = 11 || { echo \"FAIL evil origin rc=\$rc\" >&2; exit 1; }

  # Neg 2: http scheme downgrade rejected (rc=11)
  printf '%s\n%s\n%s\n%s\n%s\n' '$MAC_DEV' \"\$DEV_SEC\" '$MAC_PW' 'http://bank.example' '1' | '$MAC_WORK/gate_c_cli_mac' signin '$MAC_WORK/dev1'
  rc=\$?; test \"\$rc\" = 11 || { echo \"FAIL http downgrade rc=\$rc\" >&2; exit 1; }

  # Neg 3: wrong passphrase rejected (rc=3)
  printf '%s\n%s\n%s\n%s\n%s\n' '$MAC_DEV' \"\$DEV_SEC\" 'wrong-passphrase' 'https://bank.example' '1' | '$MAC_WORK/gate_c_cli_mac' signin '$MAC_WORK/dev1'
  rc=\$?; test \"\$rc\" = 3 || { echo \"FAIL wrong pw rc=\$rc\" >&2; exit 1; }

  # Neg 4: stolen OMDK01 with wrong device secret rejected (rc=3)
  printf '%s\n%s\n%s\n%s\n%s\n' '$MAC_DEV' 'wrong-device-secret-32bytes-0000' '$MAC_PW' 'https://bank.example' '1' | '$MAC_WORK/gate_c_cli_mac' signin '$MAC_WORK/dev1'
  rc=\$?; test \"\$rc\" = 3 || { echo \"FAIL wrong dev secret rc=\$rc\" >&2; exit 1; }
  set -e
  echo 'MAC_DEV1_M10_PASS'
")"
printf '%s\n' "$MAC_OUT" | grep -Fxq 'ENROLL_OK epoch=1'
printf '%s\n' "$MAC_OUT" | grep -Fxq 'SIGNIN_OK'
printf '%s\n' "$MAC_OUT" | grep -Fxq 'MAC_DEV1_M10_PASS'
echo "PASS [M10] Mac Device 1 encrypted unlock, exact-origin sign-in, locked refusal & 4 neg controls (droids OFF)"

echo "=== 3. [M11] Simulate Device 1 Loss -> Transfer Encrypted Vault + Offline Shares to Spark Device 2 ==="
mkdir -p "$WORK/dev2"
chmod 700 "$WORK/dev2"
timeout 30 ssh -o BatchMode=yes "$MAC_HOST" "tar -C '$MAC_WORK/dev1' -cf - vault.omvt owner.seed owner.pub share1.omss share2.omss share3.omss" | tar -C "$WORK/dev2" -xf -
# Confirm Device 1's OMDK01 was NOT transferred to Device 2
test ! -e "$WORK/dev2/device.omdk"

# Verify active_holds_cents (offset 24, 8-byte LE) == 2400 before recovery
HOLDS_BEFORE="$(od -An -tu8 -j 24 -N 8 "$WORK/dev2/vault.omvt" | tr -d ' \n')"
test "$HOLDS_BEFORE" = "$HOLDS_CENTS" || { echo "FAIL holds before=$HOLDS_BEFORE" >&2; exit 1; }

# Neg 5: Droid-assisted recovery MUST fail closed (rc=20, DR_RC_DROID_FORBIDDEN)
set +e
printf '%s\n%s\n%s\n%s\n%s\n' 'droid' "$SPK_DEV" "$SPK_SEC" "$SPK_PW" "$MAC_DEV" | timeout 30 "$WORK/gate_c_cli_spark" recover "$WORK/dev2"
rc=$?
set -e
test "$rc" = 20 || { echo "FAIL droid recovery expected rc=20 got rc=$rc" >&2; exit 1; }
test ! -e "$WORK/dev2/device.omdk"
echo "PASS [M11] droid-assisted recovery refused fail-closed (rc=20)"

# Owner-only clean second-device restore on Spark Device 2 (2-of-3 shares -> epoch=2 + signed OMDR02)
REC_OUT="$(printf '%s\n%s\n%s\n%s\n%s\n' 'owner' "$SPK_DEV" "$SPK_SEC" "$SPK_PW" "$MAC_DEV" | timeout 60 "$WORK/gate_c_cli_spark" recover "$WORK/dev2")"
printf '%s\n' "$REC_OUT" | grep -Fxq 'RECOVER_OK new_epoch=2'

# Verify active_holds_cents == 2400 preserved verbatim in recovered vault AND in signed OMDR02 cert (offset 72)
HOLDS_AFTER="$(od -An -tu8 -j 24 -N 8 "$WORK/dev2/vault.omvt" | tr -d ' \n')"
HOLDS_CERT="$(od -An -tu8 -j 72 -N 8 "$WORK/dev2/revoke.omdr" | tr -d ' \n')"
test "$HOLDS_AFTER" = "$HOLDS_CENTS" || { echo "FAIL holds after=$HOLDS_AFTER" >&2; exit 1; }
test "$HOLDS_CERT" = "$HOLDS_CENTS"  || { echo "FAIL holds cert=$HOLDS_CERT" >&2; exit 1; }

# Verify Spark Device 2 unlocks and performs exact-origin sign-in at epoch=2 (droids OFF)
SPK_SIN="$(printf '%s\n%s\n%s\n%s\n%s\n' "$SPK_DEV" "$SPK_SEC" "$SPK_PW" 'https://mail.example' '2' | timeout 60 "$WORK/gate_c_cli_spark" signin "$WORK/dev2")"
printf '%s\n' "$SPK_SIN" | grep -Fxq 'SIGNIN_OK'
echo "PASS [M11] Spark Device 2 clean 2-of-3 restore, holds preserved ($HOLDS_AFTER cents), epoch=2 sign-in OK"

echo "=== 4. [M11] Propagate Signed OMDR02 to Lost Mac Device 1 -> Stale Authority Rejected ==="
cat "$WORK/dev2/revoke.omdr" | timeout 20 ssh -o BatchMode=yes "$MAC_HOST" "cat > '$MAC_WORK/dev1/revoke.omdr' && chmod 600 '$MAC_WORK/dev1/revoke.omdr'"

timeout 45 ssh -o BatchMode=yes "$MAC_HOST" "
  set -eu
  DEV_SEC=\$(cat '$MAC_WORK/dev1/.custody.key')
  set +e
  printf '%s\n%s\n%s\n%s\n%s\n' '$MAC_DEV' \"\$DEV_SEC\" '$MAC_PW' 'https://bank.example' '1' | '$MAC_WORK/gate_c_cli_mac' signin '$MAC_WORK/dev1'
  rc=\$?
  set -e
  test \"\$rc\" = 21 || { echo \"FAIL revoked Mac dev1 expected rc=21 got rc=\$rc\" >&2; exit 1; }

  # Tamper 1 byte in revoke.omdr deterministically (XOR 0xff) -> signature check fails closed (rc=23)
  cp '$MAC_WORK/dev1/revoke.omdr' '$MAC_WORK/dev1/revoke.orig'
  OLD_HEX=\$(od -An -tx1 -j 85 -N 1 '$MAC_WORK/dev1/revoke.omdr' | tr -d ' \n')
  NEW_DEC=\$(( 0x\$OLD_HEX ^ 0xff ))
  printf \"\\\\\$(printf '%03o' \"\$NEW_DEC\")\" | dd of='$MAC_WORK/dev1/revoke.omdr' bs=1 seek=85 count=1 conv=notrunc 2>/dev/null
  set +e
  printf '%s\n%s\n%s\n%s\n%s\n' '$MAC_DEV' \"\$DEV_SEC\" '$MAC_PW' 'https://bank.example' '1' | '$MAC_WORK/gate_c_cli_mac' signin '$MAC_WORK/dev1'
  rc=\$?
  set -e
  test \"\$rc\" = 23 || { echo \"FAIL tampered OMDR02 expected rc=23 got rc=\$rc\" >&2; exit 1; }
"
echo "PASS [M11] Mac Device 1 stale authority refused under signed OMDR02 (rc=21) + 1B tamper caught (rc=23)"

echo "=== 5. [M11] Lockout Contingency on Spark Device 2 ==="
LCK_OUT="$(printf '%s\n%s\n%s\n%s\n' "$SPK_DEV" "$SPK_SEC" "$RST_PW" 'wrong-locked-out-pass' | timeout 60 "$WORK/gate_c_cli_spark" lockout "$WORK/dev2")"
printf '%s\n' "$LCK_OUT" | grep -Fxq 'LOCKOUT_RECOVERY_OK'
SPK_SIN2="$(printf '%s\n%s\n%s\n%s\n%s\n' "$SPK_DEV" "$SPK_SEC" "$RST_PW" 'https://bank.example' '2' | timeout 60 "$WORK/gate_c_cli_spark" signin "$WORK/dev2")"
printf '%s\n' "$SPK_SIN2" | grep -Fxq 'SIGNIN_OK'
echo "PASS [M11] Lockout contingency verified (wrong pw refused rc=3 -> 2-of-3 offline recovery -> reset unlock OK)"

echo "GATE C LIVE DUAL-HOST DRILL (MAC <-> SPARK) PASSED (100%)"
