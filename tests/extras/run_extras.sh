#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Copyright 2026 M. Drake Stapleton (Omega Mandate — Private Evaluation)
#
# Unified verification runner for the three Pure-OM-2 daily-driver & external-TLS bridges:
#   Bridge 1: macOS Keychain & Touch ID / LocalAuthentication custody (ng target macos)
#   Bridge 2: Browser Native-Messaging autofill, RFC 6238 TOTP & WebAuthn passkey host (Spark + Mac)
#   Bridge 3: Outbound Pure-OM-2 TLS 1.3 HTTPS payee client + server + HMAC-SHA256 webhook verifier
#
# Zero C, zero gcc, zero Python protocol code. Never touches personal vaults, real browser
# profiles, personal Keychain items, or real money. Always cleans up temporary state on exit.

set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
cd "$ROOT"

OMC="${OMC:-$ROOT/build/linux-recheck/omc-linux}"
PIN_SHA="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
INSP="${INSPECTOR:-$HOME/.local/bin/omega-inspector}"
TLSDIR="${TLSDIR:-$HOME/omega-mv/om/tls}"
MAC_HOST="${MAC_HOST:-mac}"

test -x "$OMC"  || { echo "FAIL: missing pinned omc at $OMC" >&2; exit 2; }
test -x "$INSP" || { echo "FAIL: missing omega-inspector at $INSP" >&2; exit 2; }
test -d "$TLSDIR" || { echo "FAIL: missing omega-mv TLS dir at $TLSDIR" >&2; exit 2; }
test "$(sha256sum "$OMC" | awk '{print $1}')" = "$PIN_SHA" || { echo "FAIL: omc pin mismatch" >&2; exit 2; }

WORK="$(mktemp -d "${TMPDIR:-/tmp}/mandate-extras-spark.XXXXXX")"
MAC_WORK="/tmp/mandate-extras-mac.$$"
SPID=""

cleanup() {
  set +e
  if [ -n "$SPID" ]; then
    kill "$SPID" 2>/dev/null || true
    wait "$SPID" 2>/dev/null || true
  fi
  rm -rf "$WORK"
  timeout 15 ssh -o BatchMode=yes -o ConnectTimeout=5 "$MAC_HOST" "rm -rf '$MAC_WORK'" >/dev/null 2>&1 || true
}
trap cleanup EXIT

scan_strict() {
  local out
  out="$(timeout 30 "$INSP" scan "$1" --strict --json)"
  printf '%s\n' "$out" | grep -q '"verdict":"CLEAN"' || { echo "FAIL inspector $1: $out" >&2; exit 1; }
}

echo "=== [0/3] Strict omega-inspector scan & WebExtension zero-tracker validation ==="
for f in \
  src/mac_custody/custody_macos.om \
  src/browser_bridge/nm_host.om \
  src/tls_payee/ecdsa_sign.om \
  src/tls_payee/tls_server_v3.om \
  src/tls_payee/tls_payee_server.om \
  src/tls_payee/tls_payee_client.om; do
  scan_strict "$f"
done
jq empty extensions/mandate-autofill/manifest.json
jq empty extensions/mandate-autofill/native-host-manifest.template.json
if grep -rnE 'https?://[A-Za-z0-9]|analytics|telemetry|eval\(|XMLHttpRequest|fetch\(' extensions/mandate-autofill/background.js extensions/mandate-autofill/content.js; then
  echo "FAIL: external URL or tracker pattern in extensions/mandate-autofill/" >&2
  exit 1
fi
echo "PASS [0/3] 6/6 Pure-OM-2 bridge units CLEAN in omega-inspector + WebExtension manifests valid (zero trackers)"

echo "=== [1/3] Bridge 1: macOS Keychain & Touch ID / LocalAuthentication Custody (live on Mac) ==="
MAC_SRCS=(
  src/crypto/sha2_hmac.om
  vendor/omega/chacha.om
  src/vault/argon2id_portable.om
  src/mac_custody/custody_macos.om
)
{
  printf 'target macos\nom2\n'
  grep -hE '^(text|global|const) ' "${MAC_SRCS[@]}"
  grep -hvE '^(text|global|const) ' "${MAC_SRCS[@]}"
} > "$WORK/custody_macos.om"
scan_strict "$WORK/custody_macos.om"

B1_OUT="$(cat "$WORK/custody_macos.om" | timeout 75 ssh -o BatchMode=yes "$MAC_HOST" "
  set -euo pipefail
  mkdir -p '$MAC_WORK/b1' && chmod 700 '$MAC_WORK' '$MAC_WORK/b1'
  cat > '$MAC_WORK/b1/custody_macos.om'
  NG=~/workspace/omega-mandate/build/ng
  { printf '@ng front-ir\n'; cat '$MAC_WORK/b1/custody_macos.om'; } | \"\$NG\" > '$MAC_WORK/b1/custody.ir'
  { printf '@ng opt\n'; cat '$MAC_WORK/b1/custody.ir'; } | \"\$NG\" > '$MAC_WORK/b1/custody.opt'
  { printf '@ng a64 macho\n'; cat '$MAC_WORK/b1/custody.opt'; } | \"\$NG\" > '$MAC_WORK/b1/custody-macos'
  chmod 700 '$MAC_WORK/b1/custody-macos'
  codesign --force --sign - '$MAC_WORK/b1/custody-macos' >/dev/null 2>&1
  codesign --verify --strict '$MAC_WORK/b1/custody-macos'
  file '$MAC_WORK/b1/custody-macos'
  MANDATE_CUSTODY_TEMP_KC='$MAC_WORK/b1/synthetic-test.keychain-db' '$MAC_WORK/b1/custody-macos'
")"
printf '%s\n' "$B1_OUT"
printf '%s\n' "$B1_OUT" | grep -q 'Mach-O 64-bit executable arm64'
printf '%s\n' "$B1_OUT" | grep -q 'LACONTEXT_PROBE '
printf '%s\n' "$B1_OUT" | grep -q 'PASS mac_custody OMDK01 Keychain round-trip + delete-confirm(rc=-25300) + LAContext probe'
echo "PASS [1/3] Bridge 1 live Mac Keychain + OMDK01 + Touch ID/LAContext verified"

echo "=== [2/3] Bridge 2: Browser Native-Messaging Autofill, TOTP & Passkey Host (Spark + Mac) ==="
NM_SRCS=(
  src/crypto/sha2_hmac.om
  src/crypto/sha1.om
  src/crypto/totp.om
  src/crypto/p256_ecdsa.om
  vendor/omega/chacha.om
  vendor/halo/sha512.om
  vendor/halo/ed25519.om
  vendor/halo/ed_sign.om
  src/crypto/passkey.om
  src/vault/argon2id_portable.om
  src/vault/vault_store.om
  src/browser_bridge/nm_host.om
)
{
  printf 'om2\n'
  grep -hE '^(text|global|const) ' "${NM_SRCS[@]}"
  grep -hvE '^(text|global|const) ' "${NM_SRCS[@]}"
} > "$WORK/nm_host.om"

timeout 45 "$OMC" < "$WORK/nm_host.om" > "$WORK/mandate-nm-host-spark"
chmod 700 "$WORK/mandate-nm-host-spark"

{ printf 'target a64macos\n'; cat "$WORK/nm_host.om"; } | timeout 45 ssh -o BatchMode=yes "$MAC_HOST" "
  set -euo pipefail
  mkdir -p '$MAC_WORK/b2' && chmod 700 '$MAC_WORK/b2'
  ~/.local/bin/omc > '$MAC_WORK/b2/mandate-nm-host-mac'
  chmod 700 '$MAC_WORK/b2/mandate-nm-host-mac'
  codesign --force --sign - '$MAC_WORK/b2/mandate-nm-host-mac' >/dev/null 2>&1
  codesign --verify --strict '$MAC_WORK/b2/mandate-nm-host-mac'
  file '$MAC_WORK/b2/mandate-nm-host-mac'
"

cat > "$WORK/run_nm_matrix.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
BIN="$1"
WDIR="$2"
LABEL="$3"

nm_pack() {
  local s="$1"
  local n=${#s}
  local b0=$((n & 255))
  local b1=$(((n >> 8) & 255))
  local b2=$(((n >> 16) & 255))
  local b3=$(((n >> 24) & 255))
  printf "\\$(printf "%03o" "$b0")\\$(printf "%03o" "$b1")\\$(printf "%03o" "$b2")\\$(printf "%03o" "$b3")%s" "$s"
}

nm_unpack_all() {
  local f="$1"
  local off=0
  local sz
  sz=$(wc -c < "$f" | tr -d ' ')
  while [ "$off" -lt "$sz" ]; do
    local len
    len=$(od -An -tu4 -j "$off" -N 4 "$f" | tr -d ' \n')
    off=$((off + 4))
    dd if="$f" bs=1 skip="$off" count="$len" 2>/dev/null
    printf '\n'
    off=$((off + len))
  done
}

# 1. Locked vault MUST fail closed on autofill/totp/passkey
{
  nm_pack '{"op":"status"}'
  nm_pack '{"op":"autofill_lookup","origin":"https://bank.example"}'
  nm_pack '{"op":"totp_code","origin":"https://bank.example","ts":59}'
  nm_pack '{"op":"passkey_assert","origin":"https://bank.example","rpId":"bank.example","challenge":"AAAAAAAAAAAAAAAAAAAAAA"}'
} | "$BIN" > "$WDIR/locked.out"
nm_unpack_all "$WDIR/locked.out" > "$WDIR/locked.lines"
grep -Fxq '{"ok":true,"locked":true,"state":"locked"}' "$WDIR/locked.lines"
test "$(grep -c '"err":"vault_locked"' "$WDIR/locked.lines")" = 3

# 2. Unlocked positive & negative matrix
CHAL1="Y2hhbGxlbmdlLXRlc3QtMDAx"
CHAL2="Y2hhbGxlbmdlLXRlc3QtMDAy"
CHAL_BAD="Y2hhbGxlbmdlLXRlc3QtOTk5"
{
  nm_pack '{"op":"status"}'
  nm_pack '{"op":"autofill_lookup","origin":"https://bank.example"}'
  nm_pack '{"op":"autofill_lookup","origin":"https://bank.example.evil"}'
  nm_pack '{"op":"autofill_lookup","origin":"https://evil.bank.example"}'
  nm_pack '{"op":"autofill_lookup","origin":"http://bank.example"}'
  nm_pack '{"op":"autofill_lookup"}'
  nm_pack '{"op":"totp_code","origin":"https://bank.example","ts":59}'
  nm_pack "{\"op\":\"passkey_assert\",\"origin\":\"https://bank.example\",\"rpId\":\"bank.example\",\"challenge\":\"$CHAL1\"}"
  nm_pack "{\"op\":\"passkey_assert\",\"origin\":\"https://bank.example\",\"rpId\":\"bank.example\",\"challenge\":\"$CHAL2\"}"
  nm_pack "{\"op\":\"passkey_assert\",\"origin\":\"https://mandate.example\",\"rpId\":\"mandate.example\",\"challenge\":\"$CHAL1\"}"
  nm_pack "{\"op\":\"passkey_assert\",\"origin\":\"https://bank.example\",\"rpId\":\"evil.example\",\"challenge\":\"$CHAL1\"}"
  nm_pack '{"op":"passkey_assert","origin":"https://bank.example","rpId":"bank.example","challenge":"bad!chal"}'
  nm_pack '{"op":"export_all"}'
  nm_pack '{bad json'
  nm_pack '{"op":"lock"}'
  nm_pack '{"op":"autofill_lookup","origin":"https://bank.example"}'
} | "$BIN" unlocked > "$WDIR/unl.out"
nm_unpack_all "$WDIR/unl.out" > "$WDIR/unl.lines"

grep -Fq '"password":"SYN-BANK-AUTOFILL-7741"' "$WDIR/unl.lines"
test "$(sed -n '3p' "$WDIR/unl.lines")" = '{"ok":false,"err":"no_origin_match"}'
test "$(sed -n '4p' "$WDIR/unl.lines")" = '{"ok":false,"err":"no_origin_match"}'
test "$(sed -n '5p' "$WDIR/unl.lines")" = '{"ok":false,"err":"invalid_origin"}'
test "$(sed -n '6p' "$WDIR/unl.lines")" = '{"ok":false,"err":"invalid_origin"}'
grep -Fq '"code":"287082"' "$WDIR/unl.lines"
test "$(sed -n '11p' "$WDIR/unl.lines")" = '{"ok":false,"err":"rpid_mismatch"}'
test "$(sed -n '12p' "$WDIR/unl.lines")" = '{"ok":false,"err":"bad_challenge"}'
test "$(sed -n '13p' "$WDIR/unl.lines")" = '{"ok":false,"err":"unsupported_op"}'
test "$(sed -n '14p' "$WDIR/unl.lines")" = '{"ok":false,"err":"invalid_json"}'
test "$(sed -n '15p' "$WDIR/unl.lines")" = '{"ok":true,"locked":true,"state":"locked"}'
test "$(sed -n '16p' "$WDIR/unl.lines")" = '{"ok":false,"err":"vault_locked"}'

ES1="$(sed -n '8p' "$WDIR/unl.lines")"
ES2="$(sed -n '9p' "$WDIR/unl.lines")"
ED1="$(sed -n '10p' "$WDIR/unl.lines")"

json_field() {
  local line="$1" key="$2"
  printf '%s' "$line" | sed -n "s/.*\"$key\":\"\([^\"]*\)\".*/\1/p"
}
json_num() {
  local line="$1" key="$2"
  printf '%s' "$line" | sed -n "s/.*\"$key\":\([0-9]*\).*/\1/p"
}

test "$(json_num "$ES1" signCount)" = "1"
test "$(json_num "$ES2" signCount)" = "2"
test "$(json_field "$ED1" alg)" = "EdDSA"

"$BIN" verify-assert ES256 "https://bank.example" "bank.example" "$CHAL1" \
  "$(json_field "$ES1" authenticatorData)" "$(json_field "$ES1" signature)" "$(json_field "$ES1" publicKey)" 0
"$BIN" verify-assert ES256 "https://bank.example" "bank.example" "$CHAL2" \
  "$(json_field "$ES2" authenticatorData)" "$(json_field "$ES2" signature)" "$(json_field "$ES2" publicKey)" 1
"$BIN" verify-assert EdDSA "https://mandate.example" "mandate.example" "$CHAL1" \
  "$(json_field "$ED1" authenticatorData)" "$(json_field "$ED1" signature)" "$(json_field "$ED1" publicKey)" 0

set +e
"$BIN" verify-assert ES256 "https://bank.example" "bank.example" "$CHAL_BAD" \
  "$(json_field "$ES1" authenticatorData)" "$(json_field "$ES1" signature)" "$(json_field "$ES1" publicKey)" 0
rc1=$?
"$BIN" verify-assert EdDSA "https://mandate.example" "mandate.example" "$CHAL_BAD" \
  "$(json_field "$ED1" authenticatorData)" "$(json_field "$ED1" signature)" "$(json_field "$ED1" publicKey)" 0
rc2=$?
"$BIN" verify-assert ES256 "https://bank.example" "bank.example" "$CHAL1" \
  "$(json_field "$ES1" authenticatorData)" "$(json_field "$ES1" signature)" "$(json_field "$ES1" publicKey)" 1
rc3=$?
printf '\001\040\000\000' | "$BIN" > "$WDIR/big.out"
rc4=$?
set -e
test "$rc1" = 31
test "$rc2" = 31
test "$rc3" = 30
test "$rc4" = 40
nm_unpack_all "$WDIR/big.out" | grep -Fxq '{"ok":false,"err":"frame_too_large"}'

echo "PASS Bridge 2 Native Messaging full matrix ($LABEL)"
EOF
chmod 700 "$WORK/run_nm_matrix.sh"

mkdir -p "$WORK/nm_spark"
timeout 45 bash "$WORK/run_nm_matrix.sh" "$WORK/mandate-nm-host-spark" "$WORK/nm_spark" "Spark Linux aarch64"

cat "$WORK/run_nm_matrix.sh" | timeout 45 ssh -o BatchMode=yes "$MAC_HOST" "
  set -euo pipefail
  cat > '$MAC_WORK/b2/run_nm_matrix.sh'
  chmod 700 '$MAC_WORK/b2/run_nm_matrix.sh'
  mkdir -p '$MAC_WORK/b2/run'
  bash '$MAC_WORK/b2/run_nm_matrix.sh' '$MAC_WORK/b2/mandate-nm-host-mac' '$MAC_WORK/b2/run' 'Mac arm64 a64macos'
"
echo "PASS [2/3] Bridge 2 verified live on BOTH Spark Linux and Mac arm64"

echo "=== [3/3] Bridge 3: Live Outbound Pure-OM-2 TLS 1.3 HTTPS Payee + HMAC-SHA256 Webhook ==="
SRV_SRCS=(
  "$TLSDIR/sha2.om"
  "$TLSDIR/hkdf.om"
  "$TLSDIR/x25519.om"
  "$TLSDIR/aesgcm.om"
  "$TLSDIR/chacha.om"
  "$TLSDIR/ec.om"
  "$TLSDIR/ecdh.om"
  src/tls_payee/ecdsa_sign.om
  src/tls_payee/tls_server_v3.om
  src/tls_payee/tls_payee_server.om
)
{
  printf 'om2\n'
  cat "${SRV_SRCS[@]}"
} > "$WORK/tls_payee_server.om"
timeout 45 "$OMC" < "$WORK/tls_payee_server.om" > "$WORK/mandate-tls-payee-server"
chmod 700 "$WORK/mandate-tls-payee-server"

timeout 45 sh "$TLSDIR/build.sh" "$OMC" src/tls_payee/tls_payee_client.om "$WORK/mandate-tls-payee-client"
chmod 700 "$WORK/mandate-tls-payee-client"

# Ephemeral P-256 test PKI (valid pinned CA + leaf + unrelated rogue CA)
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out "$WORK/ca.key" 2>/dev/null
openssl req -x509 -new -key "$WORK/ca.key" -subj "/CN=mandate-test-ca" -days 7 -sha256 \
  -addext "basicConstraints=critical,CA:TRUE" -addext "keyUsage=critical,keyCertSign,cRLSign" \
  -out "$WORK/ca.pem" 2>/dev/null

openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out "$WORK/srv.key" 2>/dev/null
openssl req -new -key "$WORK/srv.key" -subj "/CN=localhost" -out "$WORK/srv.csr" 2>/dev/null
cat > "$WORK/leaf.ext" <<EOF
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature
extendedKeyUsage=serverAuth
subjectAltName=DNS:localhost
EOF
openssl x509 -req -in "$WORK/srv.csr" -CA "$WORK/ca.pem" -CAkey "$WORK/ca.key" -CAcreateserial \
  -days 7 -sha256 -extfile "$WORK/leaf.ext" -out "$WORK/srv.pem" 2>/dev/null

openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out "$WORK/rogue_ca.key" 2>/dev/null
openssl req -x509 -new -key "$WORK/rogue_ca.key" -subj "/CN=rogue-test-ca" -days 7 -sha256 \
  -addext "basicConstraints=critical,CA:TRUE" -addext "keyUsage=critical,keyCertSign,cRLSign" \
  -out "$WORK/rogue_ca.pem" 2>/dev/null

PORT=$((34000 + ($$ % 3000)))
WSEC="whsec_synthetic_mandate_tls13_test_key_v1"

"$WORK/mandate-tls-payee-server" "$PORT" "$WORK/srv.pem" "$WORK/srv.key" "$WSEC" 16 > "$WORK/srv.log" 2>&1 &
SPID=$!
for _ in $(seq 1 40); do
  if grep -q "TLS_PAYEE_READY" "$WORK/srv.log" 2>/dev/null; then break; fi
  sleep 0.05
done
grep -q "TLS_PAYEE_READY" "$WORK/srv.log"

CLI="$WORK/mandate-tls-payee-client"
Q_OUT="$(timeout 20 "$CLI" post localhost 127.0.0.1 "$PORT" "$WORK/ca.pem" /v1/quote '{"occ":"occ-tls-001","subtotal":2000,"tax":200,"fee":200,"total":2400,"currency":"USD"}' "$WSEC" 300)"
printf '%s\n' "$Q_OUT" | grep -q 'HTTP=200 SIG_OK=1'
printf '%s\n' "$Q_OUT" | grep -q '"status":"quoted"'

C_OUT="$(timeout 20 "$CLI" post localhost 127.0.0.1 "$PORT" "$WORK/ca.pem" /v1/commit '{"occ":"occ-tls-001","reviewed_total":2400,"currency":"USD"}' "$WSEC" 300)"
printf '%s\n' "$C_OUT" | grep -q 'HTTP=200 SIG_OK=1'
printf '%s\n' "$C_OUT" | grep -q '"status":"committed"'

set +e
R_OUT="$(timeout 20 "$CLI" post localhost 127.0.0.1 "$PORT" "$WORK/ca.pem" /v1/commit '{"occ":"occ-tls-001","reviewed_total":1999,"currency":"USD"}' "$WSEC" 300)"
rc_red=$?
U_OUT="$(timeout 20 "$CLI" post localhost 127.0.0.1 "$PORT" "$WORK/rogue_ca.pem" /v1/quote '{"occ":"occ-tls-002","subtotal":1000,"tax":0,"fee":0,"total":1000,"currency":"USD"}' "$WSEC" 300 2>&1)"
rc_cert=$?
W_OUT="$(timeout 20 "$CLI" post localhost 127.0.0.1 "$PORT" "$WORK/ca.pem" /v1/quote '{"occ":"occ-tls-003","subtotal":1000,"tax":0,"fee":0,"total":1000,"currency":"USD"}' 'whsec_wrong_secret_key' 300)"
rc_ws=$?
set -e
test "$rc_red" = 30
printf '%s\n' "$R_OUT" | grep -q 'HTTP=409'
printf '%s\n' "$R_OUT" | grep -q 'price_mismatch'
test "$rc_cert" -ge 10
printf '%s\n' "$U_OUT" | grep -q 'TLS_ERR'
test "$rc_ws" = 40
printf '%s\n' "$W_OUT" | grep -q 'SIG_OK=0 ERR=40'

SIG_VAL="$(printf '%s\n' "$C_OUT" | sed -n 's/.*SIG=\([^ ]*\) BODY=.*/\1/p')"
BODY_VAL="$(printf '%s\n' "$C_OUT" | sed -n 's/.*BODY=\(.*\)/\1/p')"
TS_VAL="$(printf '%s' "$SIG_VAL" | sed -n 's/^t=\([0-9]*\),.*/\1/p')"
timeout 10 "$CLI" verify-webhook "$WSEC" "$SIG_VAL" "$BODY_VAL" "$TS_VAL" 300 >/dev/null
TAMPER_SIG="${SIG_VAL%?}0"
if [ "$TAMPER_SIG" = "$SIG_VAL" ]; then TAMPER_SIG="${SIG_VAL%?}1"; fi
set +e
timeout 10 "$CLI" verify-webhook "$WSEC" "$TAMPER_SIG" "$BODY_VAL" "$TS_VAL" 300 >/dev/null
rc_tamp=$?
timeout 10 "$CLI" verify-webhook "$WSEC" "$SIG_VAL" "$BODY_VAL" $((TS_VAL + 301)) 300 >/dev/null
rc_exp=$?
set -e
test "$rc_tamp" = 40
test "$rc_exp" = 41
echo "PASS [3/3] Bridge 3 live TLS 1.3 HTTPS quote/commit + pinned cert + HMAC-SHA256 webhook + 5 neg controls"

echo "ALL 3 PURE-OM-2 DAILY-DRIVER & TLS 1.3 BRIDGES PASSED (100% SPARK + MAC)"
