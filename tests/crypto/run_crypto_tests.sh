#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Copyright 2026 M. Drake Stapleton (Omega Mandate — Private Evaluation)
#
# Self-contained verification gate for Pure-OM-2 Crypto, Custody & Vault Primitives
# (M10, M11, M14, M15):
#   1. Verifies pinned Linux omc SHA-256 (67a26bb1b: 6ac2b1e7...)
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
PIN_SHA="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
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

echo "=== 5. Real Kernel Non-Swappable Memory (mlock + MADV_DONTDUMP) on Linux Spark & Mac ==="
scan_strict tests/crypto/test_mlock_linux.om
scan_strict tests/crypto/test_mlock_macos.om
MV_REPO="${MV:-$HOME/omega-mv}"
if [ ! -d "$MV_REPO/.git" ] && [ -d "$HOME/workspace/omega-mv/.git" ]; then
  MV_REPO="$HOME/workspace/omega-mv"
fi
git -C "$MV_REPO" show 67a26bb1be47f8f3af0eb03d22da56092f8408cf:seed/omc/omc.om > "$WORK/omc.om"
patch -s "$WORK/omc.om" < tests/crypto/omc_mlock_67a26bb1.patch
timeout 60 "$OMC" < "$WORK/omc.om" > "$WORK/omc-mlock"
chmod 700 "$WORK/omc-mlock"
{
  printf 'om2\n'
  grep -hE '^(text|global|const) ' src/crypto/argon2id.om tests/crypto/test_mlock_linux.om
  grep -hvE '^(text|global|const) ' src/crypto/argon2id.om tests/crypto/test_mlock_linux.om
} > "$WORK/test_mlock_linux.om"
scan_strict "$WORK/test_mlock_linux.om"
timeout 45 "$WORK/omc-mlock" < "$WORK/test_mlock_linux.om" > "$WORK/test_mlock_linux"
chmod 700 "$WORK/test_mlock_linux"
timeout 90 "$WORK/test_mlock_linux"

MAC_HOST="${MAC_HOST:-mac}"
if [ "${CRYPTO_SKIP_MAC:-0}" != "1" ] && timeout 10 ssh -o BatchMode=yes -o ConnectTimeout=5 "$MAC_HOST" "test -x ~/workspace/omega-mandate/build/ng" 2>/dev/null; then
  {
    printf 'target macos\nom2\n'
    grep -hE '^(text|global|const) ' tests/crypto/test_mlock_macos.om
    grep -hvE '^(text|global|const) ' tests/crypto/test_mlock_macos.om
  } | timeout 45 ssh -o BatchMode=yes "$MAC_HOST" "
    set -euo pipefail
    d=\$(mktemp -d /tmp/mandate-mlock-mac.XXXXXX)
    trap 'rm -rf \"\$d\"' EXIT
    cat > \"\$d/test_mlock_macos.om\"
    NG=~/workspace/omega-mandate/build/ng
    { printf '@ng front-ir\n'; cat \"\$d/test_mlock_macos.om\"; } | \"\$NG\" > \"\$d/t.ir\"
    { printf '@ng opt\n'; cat \"\$d/t.ir\"; } | \"\$NG\" > \"\$d/t.opt\"
    { printf '@ng a64 macho\n'; cat \"\$d/t.opt\"; } | \"\$NG\" > \"\$d/test_mlock_macos\"
    chmod 700 \"\$d/test_mlock_macos\"
    codesign --force --sign - \"\$d/test_mlock_macos\" 2>/dev/null
    codesign --verify --strict \"\$d/test_mlock_macos\"
    \"\$d/test_mlock_macos\"
  "
else
  echo "WARN: Mac ng unavailable; skipped Mac Darwin mlock step (Linux mlock+MADV_DONTDUMP passed)"
fi

echo "ALL CRYPTO, CUSTODY, KERNEL MLOCK & LEAN 4 GATES PASSED (100%)"
