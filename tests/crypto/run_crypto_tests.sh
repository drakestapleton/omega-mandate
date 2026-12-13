#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Copyright 2026 M. Drake Stapleton (Omega Mandate — Private Evaluation)
#
# Self-contained verification gate for Pure-OM-2 Crypto, Custody & Vault Primitives
# (M10, M11, M14, M15):
#   1. Verifies pinned Linux omc SHA-256 (6c562dd1: 34d611ca...)
#   2. Runs omega-inspector scan --strict --json on all 8 library .om files + 5 assembled tests
#   3. Compiles and runs all 5 Pure-OM-2 test binaries (Argon2id >=64 MiB, PBKDF2, Shamir,
#      SHA-1 + HOTP/TOTP, WebAuthn/FIDO2 Passkey)
#   4. Runs live OpenSSL 3.0.13 PBKDF2-HMAC-SHA256 & SHA-512 10,000-iter cross-checks
#   5. Verifies Lean 4 proofs/Recovery.lean (22/22, 0 sorry, 0 native_decide, core axioms)
#      and proofs/RecoveryReject.lean (6/6 broken models refuted)

set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
cd "$ROOT"

OMC="${OMC:-$ROOT/build/linux-recheck/omc-linux}"
PIN_SHA="34d611ca0415eab1728d3234911d90e74af17ba9ab0c581d559f48274d7ca6d3"
INSP="${INSPECTOR:-$HOME/.local/bin/omega-inspector}"
LEAN="${LEAN:-$HOME/.elan/bin/lean}"

test -x "$OMC"  || { echo "FAIL: missing pinned omc at $OMC" >&2; exit 2; }
test -x "$INSP" || { echo "FAIL: missing omega-inspector at $INSP" >&2; exit 2; }
test -x "$LEAN" || { echo "FAIL: missing lean at $LEAN" >&2; exit 2; }

GOT_SHA="$(sha256sum "$OMC" | awk '{print $1}')"
if [ "$GOT_SHA" != "$PIN_SHA" ]; then
  echo "FAIL: omc SHA-256 mismatch ($GOT_SHA != $PIN_SHA)" >&2
  exit 2
fi
echo "PASS pin omc-linux sha256=$GOT_SHA"

WORK="$(mktemp -d "${TMPDIR:-/tmp}/mandate-crypto-gate.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

scan_strict() {
  local f="$1"
  local out
  out="$(timeout 30 "$INSP" scan "$f" --strict --json)"
  printf '%s\n' "$out" | grep -q '"verdict":"CLEAN"' || {
    echo "FAIL inspector $f: $out" >&2
    exit 1
  }
}

assemble_and_build() {
  local name="$1"
  shift
  local merged="$WORK/$name.om"
  local bin="$WORK/$name"
  {
    printf 'om2\n'
    grep -hE '^(text|global|const) ' "$@"
    grep -hvE '^(text|global|const) ' "$@"
  } > "$merged"
  scan_strict "$merged"
  timeout 45 "$OMC" < "$merged" > "$bin"
  chmod 700 "$bin"
}

echo "=== 1. Strict omega-inspector scan on all 8 src/crypto/*.om libraries ==="
for lib in \
  src/crypto/sha2_hmac.om \
  src/crypto/p256_ecdsa.om \
  src/crypto/argon2id.om \
  src/crypto/pbkdf2.om \
  src/crypto/shamir.om \
  src/crypto/sha1.om \
  src/crypto/totp.om \
  src/crypto/passkey.om; do
  scan_strict "$lib"
done
echo "PASS inspector 8/8 src/crypto/*.om libraries CLEAN"

echo "=== 2. Compile, strict-scan, and execute all 5 Pure-OM-2 crypto test suites ==="
assemble_and_build test_argon2id \
  src/crypto/argon2id.om \
  tests/crypto/test_argon2id.om
timeout 90 "$WORK/test_argon2id"

assemble_and_build test_pbkdf2 \
  src/crypto/sha2_hmac.om \
  src/crypto/pbkdf2.om \
  tests/crypto/test_pbkdf2.om
timeout 60 "$WORK/test_pbkdf2"

echo "=== 3. Live OpenSSL PBKDF2-HMAC-SHA256 & SHA-512 10,000-iter cross-check ==="
OM_VEC="$(timeout 30 "$WORK/test_pbkdf2" --openssl-vec)"
OM_256="$(printf '%s\n' "$OM_VEC" | sed -n '1p')"
OM_512="$(printf '%s\n' "$OM_VEC" | sed -n '2p')"
OSSL_256="$(timeout 30 openssl kdf -keylen 32 -kdfopt digest:SHA256 -kdfopt pass:mandate-1pux-compat-pass -kdfopt salt:mandate-salt-16b -kdfopt iter:10000 PBKDF2 | tr -d ':\n' | tr 'A-F' 'a-f')"
OSSL_512="$(timeout 30 openssl kdf -keylen 64 -kdfopt digest:SHA512 -kdfopt pass:mandate-1pux-compat-pass -kdfopt salt:mandate-salt-16b -kdfopt iter:10000 PBKDF2 | tr -d ':\n' | tr 'A-F' 'a-f')"
test "$OM_256" = "$OSSL_256" || { echo "FAIL OpenSSL SHA256 mismatch" >&2; exit 1; }
test "$OM_512" = "$OSSL_512" || { echo "FAIL OpenSSL SHA512 mismatch" >&2; exit 1; }
echo "PASS openssl cross-check PBKDF2-HMAC-SHA256 & SHA512 (10,000 iter bit-exact)"

assemble_and_build test_shamir \
  src/crypto/sha2_hmac.om \
  src/crypto/shamir.om \
  tests/crypto/test_shamir.om
timeout 60 "$WORK/test_shamir"

assemble_and_build test_totp \
  src/crypto/sha2_hmac.om \
  src/crypto/sha1.om \
  src/crypto/totp.om \
  tests/crypto/test_totp.om
timeout 60 "$WORK/test_totp"

assemble_and_build test_passkey \
  src/crypto/sha2_hmac.om \
  src/crypto/p256_ecdsa.om \
  vendor/halo/sha512.om \
  vendor/halo/ed25519.om \
  vendor/halo/ed_sign.om \
  src/crypto/passkey.om \
  tests/crypto/test_passkey.om
timeout 60 "$WORK/test_passkey"

echo "=== 4. Lean 4 proofs/Recovery.lean & proofs/RecoveryReject.lean ==="
! grep -nE '(^|[^A-Za-z0-9_])(axiom|sorry|admit|native_decide|unsafe|opaque)([^A-Za-z0-9_]|$)' proofs/Recovery.lean
timeout 60 "$LEAN" -DwarningAsError=true proofs/Recovery.lean > "$WORK/Recovery.lean.log"
N_THM="$(grep -c '^theorem ' proofs/Recovery.lean)"
N_AX="$(grep -c "^'Recovery\." "$WORK/Recovery.lean.log")"
test "$N_THM" = "$N_AX" || { echo "FAIL axiom print count mismatch ($N_AX != $N_THM)" >&2; exit 1; }
! grep "^'Recovery\." "$WORK/Recovery.lean.log" | grep -Ev '(does not depend on any axioms|depends on axioms: \[(propext|Quot.sound|Classical.choice)(, (propext|Quot.sound|Classical.choice))*\])$'

if timeout 60 "$LEAN" -DwarningAsError=true proofs/RecoveryReject.lean > "$WORK/RecoveryReject.lean.log" 2>&1; then
  echo "FAIL: RecoveryReject.lean unexpectedly succeeded" >&2
  exit 1
else
  rc=$?
  test "$rc" = 1 || { echo "FAIL: RecoveryReject.lean unexpected rc=$rc" >&2; exit 1; }
fi
N_FALSE="$(grep -c 'is false' "$WORK/RecoveryReject.lean.log")"
N_ERR="$(grep -c 'error:' "$WORK/RecoveryReject.lean.log")"
test "$N_FALSE" = 6 || { echo "FAIL: expected 6 false claims, got $N_FALSE" >&2; exit 1; }
test "$N_ERR" = 6 || { echo "FAIL: expected 6 errors, got $N_ERR" >&2; exit 1; }
echo "PASS lean4 Recovery.lean ($N_THM/$N_THM theorems, 0 sorry, 0 native_decide, core axioms) + RecoveryReject.lean (6/6 broken models refuted)"

echo "ALL CRYPTO, CUSTODY & LEAN 4 GATES PASSED (100%)"
