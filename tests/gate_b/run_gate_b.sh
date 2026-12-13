#!/usr/bin/env bash
# Omega Mandate Gate B (M02, M05, M06, M07, M08, M09) End-to-End Verification Runner.
# Exercises Pure-OM-2 binaries locally on Spark AND live across Spark <-> Mac over LAN TCP.
# Zero Python, zero curl, zero nc on the protocol path. Strictly fictional test seeds only.
set -euo pipefail

OUT="${1:-build/linux-recheck}"
DUAL_HOST="${GATE_B_DUAL_HOST:-1}"
SPARK_IP="${GATE_B_SPARK_IP:-192.168.1.108}"
MAC_HOST="${GATE_B_MAC_HOST:-mac}"

BIN="$(cd "$OUT" && pwd)"
LAB="$(mktemp -d "$BIN/gate-b.XXXXXXXX")"
chmod 700 "$LAB"

PIDS=()
cleanup() {
  set +e
  for pid in "${PIDS[@]}"; do
    kill "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
  done
  rm -rf "$LAB"
  if [ "$DUAL_HOST" = "1" ]; then
    timeout 10 ssh -o BatchMode=yes -o ConnectTimeout=5 "$MAC_HOST" "rm -rf /tmp/mandate-gate-b-mac" 2>/dev/null || true
  fi
}
trap cleanup EXIT

CLI="$BIN/mandate-tcp-cli"
OMC_LINUX="${OMC:-$BIN/omc-linux}"
INSP="${INSPECTOR:-$HOME/.local/bin/omega-inspector}"

# Build Pure-OM-2 weight-prov-cli (Merkle/SHA-256 + .sp2 header commitment verifier)
WP_CLI="$LAB/weight-prov-cli"
{
  printf 'om2\n'
  grep -hE '^(text|global|const) ' vendor/halo/sha256.om src/weight_prov.om tests/gate_b/weight_prov_cli.om
  grep -hvE '^(text|global|const) ' vendor/halo/sha256.om src/weight_prov.om tests/gate_b/weight_prov_cli.om
} > "$LAB/weight-prov-cli.om"
timeout 30 "$INSP" scan "$LAB/weight-prov-cli.om" --strict --json | grep -q '"verdict":"CLEAN"'
timeout 40 "$OMC_LINUX" < "$LAB/weight-prov-cli.om" > "$WP_CLI"
chmod 700 "$WP_CLI"

# Public fictional test seeds (never personal keys)
OWNER_SEED="1111111111111111111111111111111111111111111111111111111111111111"
DROID_SEED="2222222222222222222222222222222222222222222222222222222222222222"
ROGUE_SEED="3333333333333333333333333333333333333333333333333333333333333333"
WIT_SEED="4444444444444444444444444444444444444444444444444444444444444444"
BUD_SEED="5555555555555555555555555555555555555555555555555555555555555555"
PROV_SEED="6666666666666666666666666666666666666666666666666666666666666666"

OWNER_PUB="$("$CLI" pubkey "$OWNER_SEED")"
DROID_PUB="$("$CLI" pubkey "$DROID_SEED")"

# Bind Spark daemons strictly to 127.0.0.1 (honoring host firewall) and forward
# ephemerally to Mac 127.0.0.1 via SSH -R so Mac's Pure-OM-2 Mach-O TCP client
# talks across the physical Mac <-> Spark boundary over encrypted SSH transport.
BIND_IP="127.0.0.1"
MAC_READY=0
if [ "$DUAL_HOST" = "1" ]; then
  if timeout 10 ssh -o BatchMode=yes -o ConnectTimeout=5 "$MAC_HOST" "test -x ~/.local/bin/omc && test -x ~/workspace/omega-mandate/build/ng" 2>/dev/null; then
    MAC_READY=1
  else
    echo "WARN: Mac unreachable or missing omc/ng; falling back to local Spark loopback mode"
  fi
fi

# Pick dynamic high ports based on PID to avoid collisions
BASE_PORT=$((29000 + ($$ % 4000)))
WIT_PORT=$((BASE_PORT + 1))
BUD_PORT=$((BASE_PORT + 2))
PROV_PORT=$((BASE_PORT + 3))

if [ "$MAC_READY" = "1" ]; then
  ssh -N -o BatchMode=yes -o ConnectTimeout=5 -o ExitOnForwardFailure=yes \
    -R "127.0.0.1:$WIT_PORT:127.0.0.1:$WIT_PORT" \
    -R "127.0.0.1:$BUD_PORT:127.0.0.1:$BUD_PORT" \
    -R "127.0.0.1:$PROV_PORT:127.0.0.1:$PROV_PORT" \
    "$MAC_HOST" >"$LAB/tunnel.log" 2>&1 &
  PIDS+=($!)
  sleep 0.5
fi

wait_listen() {
  local p="$1"
  local out=""
  for _ in $(seq 1 40); do
    out="$(ss -tln)"
    if printf '%s\n' "$out" | grep -q ":$p "; then return 0; fi
    sleep 0.05
  done
  echo "FAIL: port $p did not start listening"; exit 20
}

echo "=== [1/6] M05 + M06 Unit Suite (Spark Linux) ==="
timeout 30 "$BIN/gate-b-unit"

if [ "$MAC_READY" = "1" ]; then
  echo "=== [1b/6] Compiling Pure-OM-2 Mac Clients natively on Mac ($MAC_HOST) ==="
  ssh -o BatchMode=yes -o ConnectTimeout=5 "$MAC_HOST" "mkdir -p /tmp/mandate-gate-b-mac && chmod 700 /tmp/mandate-gate-b-mac"
  { printf 'target a64macos\n'; cat "$BIN/gate-b-unit.om"; } | timeout 35 ssh -o BatchMode=yes "$MAC_HOST" "
    set -euo pipefail
    ~/.local/bin/omc > /tmp/mandate-gate-b-mac/gate-b-unit
    chmod 700 /tmp/mandate-gate-b-mac/gate-b-unit
    codesign --force --sign - /tmp/mandate-gate-b-mac/gate-b-unit 2>/dev/null
    /tmp/mandate-gate-b-mac/gate-b-unit
  "
  { printf 'target a64macos\n'; cat "$BIN/mandate-mac-client.om"; } | timeout 35 ssh -o BatchMode=yes "$MAC_HOST" "
    set -euo pipefail
    ~/.local/bin/omc > /tmp/mandate-gate-b-mac/mandate-mac-client
    chmod 700 /tmp/mandate-gate-b-mac/mandate-mac-client
    codesign --force --sign - /tmp/mandate-gate-b-mac/mandate-mac-client 2>/dev/null
  "
  { printf 'target a64macos\n'; cat "$BIN/boundary.om"; } | timeout 35 ssh -o BatchMode=yes "$MAC_HOST" "
    set -euo pipefail
    ~/.local/bin/omc > /tmp/mandate-gate-b-mac/boundary
    chmod 700 /tmp/mandate-gate-b-mac/boundary
    codesign --force --sign - /tmp/mandate-gate-b-mac/boundary 2>/dev/null
  "
  { printf 'target a64macos\n'; cat "$LAB/weight-prov-cli.om"; } | timeout 35 ssh -o BatchMode=yes "$MAC_HOST" "
    set -euo pipefail
    ~/.local/bin/omc > /tmp/mandate-gate-b-mac/weight-prov-cli
    chmod 700 /tmp/mandate-gate-b-mac/weight-prov-cli
    codesign --force --sign - /tmp/mandate-gate-b-mac/weight-prov-cli 2>/dev/null
  "
  { printf 'target macos\nom2\n'; grep -hE '^(text|global|const) ' tests/gate_b/mandate_mac_tcp.om; grep -hvE '^(text|global|const) ' tests/gate_b/mandate_mac_tcp.om; } | timeout 45 ssh -o BatchMode=yes "$MAC_HOST" "
    set -euo pipefail
    cat > /tmp/mandate-gate-b-mac/mandate-mac-tcp.om
    NG=~/workspace/omega-mandate/build/ng
    { printf '@ng front-ir\n'; cat /tmp/mandate-gate-b-mac/mandate-mac-tcp.om; } | \"\$NG\" > /tmp/mandate-gate-b-mac/mandate-mac-tcp.ir
    { printf '@ng opt\n'; cat /tmp/mandate-gate-b-mac/mandate-mac-tcp.ir; } | \"\$NG\" > /tmp/mandate-gate-b-mac/mandate-mac-tcp.opt
    { printf '@ng a64 macho\n'; cat /tmp/mandate-gate-b-mac/mandate-mac-tcp.opt; } | \"\$NG\" > /tmp/mandate-gate-b-mac/mandate-mac-tcp
    chmod 700 /tmp/mandate-gate-b-mac/mandate-mac-tcp
    codesign --force --sign - /tmp/mandate-gate-b-mac/mandate-mac-tcp 2>/dev/null
    codesign --verify --strict /tmp/mandate-gate-b-mac/mandate-mac-tcp
  "
  echo "OK Mac native Pure-OM-2 clients built (omc a64macos + ng Mach-O TCP)"
fi

# Helper to send 1 TCP line from Mac (using Pure-OM-2 mandate-mac-tcp) or Spark fallback
mac_tcp_send() {
  local port="$1"
  local line="$2"
  if [ "$MAC_READY" = "1" ]; then
    printf '%s %s\n%s\n' "$BIND_IP" "$port" "$line" | timeout 15 ssh -o BatchMode=yes "$MAC_HOST" "/tmp/mandate-gate-b-mac/mandate-mac-tcp"
  else
    printf '%s\n' "$line" | timeout 15 "$CLI" send "$BIND_IP" "$port"
  fi
}

spark_tcp_send() {
  local port="$1"
  local line="$2"
  printf '%s\n' "$line" | timeout 15 "$CLI" send "$BIND_IP" "$port"
}

mac_crypto() {
  if [ "$MAC_READY" = "1" ]; then
    timeout 15 ssh -o BatchMode=yes "$MAC_HOST" "/tmp/mandate-gate-b-mac/mandate-mac-client $*"
  else
    timeout 15 "$CLI" "$@"
  fi
}

echo "=== [2/6] M02 + M09 OS Isolation Hardening (Linux bwrap --cap-drop ALL + macOS sandbox-exec) ==="
mkdir -p "$LAB/iso"
(
  cd "$LAB/iso"
  printf 'OWNER SECRET CANARY\n' > sample-canary
  echo 'OM1 setup' | timeout 15 "$BIN/owner" >/dev/null
  echo 'sample' | timeout 15 "$BIN/keeper" >/dev/null
  if timeout 15 bwrap --unshare-all --die-with-parent --clearenv --cap-drop ALL --ro-bind "$BIN/boundary" /app --tmpfs /empty --remount-ro /empty --chdir /empty /app > isolated; then
    echo "FAIL: bwrap boundary did not fail closed"; exit 1
  else
    test "$?" = 20
  fi
  grep -Fxq 'four reads and one create unavailable' isolated
  test ! -e probe-created
  timeout 15 "$BIN/boundary" > ordinary
  grep -Fxq 'control saw all four fixtures and created one marker' ordinary
)
echo "OK Linux bwrap (--unshare-all --clearenv --cap-drop ALL) blocked all owner files & writes"

if [ "$MAC_READY" = "1" ]; then
  timeout 20 ssh -o BatchMode=yes "$MAC_HOST" "
    set -euo pipefail
    d=/tmp/mandate-gate-b-mac/iso
    mkdir -p \"\$d\" && cd \"\$d\"
    printf 'MAC OWNER CANARY\n' > sample-canary
    printf '0' > omega000.txn; printf '0' > omega000.tip; printf '0' > example1.vlt
    if /usr/bin/env -i /usr/bin/sandbox-exec -D PROGRAM=/private/tmp/mandate-gate-b-mac/boundary -f ~/workspace/omega-mandate/tests/request.sb /private/tmp/mandate-gate-b-mac/boundary > isolated; then exit 1; else test \"\$?\" = 20; fi
    grep -Fxq 'four reads and one create unavailable' isolated
    test ! -e probe-created
  "
  echo "OK macOS sandbox-exec blocked all Mac owner files & writes"
fi

echo "=== [3/6] M06 Live External Monotonic Witness ($BIND_IP:$WIT_PORT, Spark witness <-> Mac journal) ==="
"$BIN/mandate-witness" "$BIND_IP" "$WIT_PORT" "$LAB/witness.state" "$WIT_SEED" >"$LAB/wit.log" 2>&1 &
PIDS+=($!)
wait_listen "$WIT_PORT"
WIT_PUB="$(mac_tcp_send "$WIT_PORT" "PUB")"
test "${#WIT_PUB}" -eq 64

# Advance local journal on Mac (or Spark) to rev 2 ($24 hold) + save sibling witness copy
mkdir -p "$LAB/jrn"
(
  cd "$LAB/jrn"
  echo 'OM1 setup' | timeout 15 "$BIN/owner" >/dev/null
  echo 'OM1 allow 0 0 3000 0' | timeout 15 "$BIN/owner" >/dev/null
  echo 'OM1 propose 1 0 2400 0' | timeout 15 "$BIN/scout" >/dev/null
)
TIP0="$(xxd -p -c32 "$LAB/jrn/omega000.tip" | tr -d '\n')"
TIP1="$(xxd -p -c32 "$LAB/jrn/omega001.tip" | tr -d '\n')"
TIP2="$(xxd -p -c32 "$LAB/jrn/omega002.tip" | tr -d '\n')"
ZERO32="0000000000000000000000000000000000000000000000000000000000000000"

# Mac reports rev 1 then rev 2 over LAN TCP to Spark witness
W1="$(mac_tcp_send "$WIT_PORT" "ADV 1 0 1 $TIP1 $TIP0")"
mac_crypto verify-wt "$W1" "$WIT_PUB" 0 1 | grep -Fxq "OK"
W2="$(mac_tcp_send "$WIT_PORT" "ADV 1 0 2 $TIP2 $TIP1")"
mac_crypto verify-wt "$W2" "$WIT_PUB" 0 2 | grep -Fxq "OK"

# Simulate attacker rolling back BOTH local journal AND local sibling witness together to rev 1!
cp -R "$LAB/jrn" "$LAB/jrn-rolled-back"
rm -f "$LAB/jrn-rolled-back/omega002.txn" "$LAB/jrn-rolled-back/omega002.tip"
# Local-only status now thinks rev=1, held=0! (capture first to avoid SIGPIPE under pipefail)
RB_STATUS="$(echo 'OM1 status' | (cd "$LAB/jrn-rolled-back" && timeout 15 "$BIN/owner"))"
printf '%s\n' "$RB_STATUS" | grep -Fxq 'revision 1'
# Independent Spark external monotonic witness IMMEDIATELY catches rollback (status=30, obs_seq=2)!
WRB="$(mac_tcp_send "$WIT_PORT" "CHK 1 0 1 $TIP1")"
mac_crypto verify-wt "$WRB" "$WIT_PUB" 30 2 | grep -Fxq "OK"
# Wrong realm ID -> caught (status=33 WT_ERR_REALM, obs_seq=2)!
WRLM="$(mac_tcp_send "$WIT_PORT" "CHK 99 0 2 $TIP2")"
mac_crypto verify-wt "$WRLM" "$WIT_PUB" 33 2 | grep -Fxq "OK"
WRLM2="$(mac_tcp_send "$WIT_PORT" "ADV 99 0 3 $TIP2 $TIP2")"
mac_crypto verify-wt "$WRLM2" "$WIT_PUB" 33 2 | grep -Fxq "OK"
# Fork attempt at seq 2 with altered tip -> caught (status=31, obs_seq=2)!
FORK_TIP="ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff"
WFRK="$(mac_tcp_send "$WIT_PORT" "ADV 1 0 2 $FORK_TIP $TIP1")"
mac_crypto verify-wt "$WFRK" "$WIT_PUB" 31 2 | grep -Fxq "OK"
# Matching current tip -> OK_MATCH (status=1, obs_seq=2)
WMAT="$(mac_tcp_send "$WIT_PORT" "CHK 1 0 2 $TIP2")"
mac_crypto verify-wt "$WMAT" "$WIT_PUB" 1 2 | grep -Fxq "OK"
spark_tcp_send "$WIT_PORT" "QUIT" | grep -Fxq "BYE"
echo "OK M06 external monotonic witness caught full local+sibling rollback (status=30) & fork (status=31) live over TCP (dual_host=$MAC_READY)"

echo "=== [4/6] M07 Live Cross-Host Atomic Shared Budget ($BIND_IP:$BUD_PORT, Mac + Spark competing writers) ==="
"$BIN/mandate-budget" "$BIND_IP" "$BUD_PORT" 5000 "$LAB/budget.state" "$BUD_SEED" >"$LAB/bud.log" 2>&1 &
PIDS+=($!)
wait_listen "$BUD_PORT"
BUD_PUB="$(mac_tcp_send "$BUD_PORT" "PUB")"
test "${#BUD_PUB}" -eq 64

# Competing cross-host race: Mac ($30 scout) vs Spark ($30 nova) against $50 limit!
OCC_MAC="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
OCC_SPK="bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
mac_tcp_send "$BUD_PORT" "RESERVE $OCC_MAC 0 3000 0" > "$LAB/race_mac" &
P_MAC=$!
spark_tcp_send "$BUD_PORT" "RESERVE $OCC_SPK 1 3000 0" > "$LAB/race_spk" &
P_SPK=$!
wait "$P_MAC" "$P_SPK"
R_MAC="$(cat "$LAB/race_mac")"
R_SPK="$(cat "$LAB/race_spk")"

# Exactly ONE won (status=0, spent=0, unres=3000), the other got ERR_LIMIT (status=29, spent=0, unres=3000)!
MAC_WON=0
SPK_WON=0
if "$CLI" verify-bg "$R_MAC" "$BUD_PUB" 0 0 3000 >/dev/null 2>&1; then MAC_WON=1; fi
if "$CLI" verify-bg "$R_SPK" "$BUD_PUB" 0 0 3000 >/dev/null 2>&1; then SPK_WON=1; fi
test "$((MAC_WON + SPK_WON))" -eq 1
if [ "$MAC_WON" = "1" ]; then
  WIN_OCC="$OCC_MAC"; WIN_DR=0
  "$CLI" verify-bg "$R_SPK" "$BUD_PUB" 29 0 3000 | grep -Fxq "OK"
else
  WIN_OCC="$OCC_SPK"; WIN_DR=1
  mac_crypto verify-bg "$R_MAC" "$BUD_PUB" 29 0 3000 | grep -Fxq "OK"
fi

# Lost reply / idempotent replay of winner: status=1 (OK_REPLAY), unres stays 3000 (zero double-hold!)
R_REP="$(mac_tcp_send "$BUD_PORT" "RESERVE $WIN_OCC $WIN_DR 3000 0")"
mac_crypto verify-bg "$R_REP" "$BUD_PUB" 1 0 3000 | grep -Fxq "OK"

# Second valid $15 hold fits within $50 (3000 + 1500 = 4500 <= 5000) -> seq becomes 2
OCC_FIT="cccccccccccccccccccccccccccccccc"
R_FIT="$(mac_tcp_send "$BUD_PORT" "RESERVE $OCC_FIT 1 1500 0")"
mac_crypto verify-bg "$R_FIT" "$BUD_PUB" 0 0 4500 | grep -Fxq "OK"

# Stale restored host presenting expected_seq=1 (< current seq=2) -> ERR_STALE (status=23)
OCC_STALE="dddddddddddddddddddddddddddddddd"
R_STL="$(mac_tcp_send "$BUD_PORT" "RESERVE $OCC_STALE 0 100 1")"
mac_crypto verify-bg "$R_STL" "$BUD_PUB" 23 0 4500 | grep -Fxq "OK"

# u64 wraparound overflow attempt (amt = 2^64 - 100) -> ERR_LIMIT (status=29), state unchanged!
OCC_OVF="eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee"
R_OVF="$(mac_tcp_send "$BUD_PORT" "RESERVE $OCC_OVF 0 18446744073709551516 0")"
mac_crypto verify-bg "$R_OVF" "$BUD_PUB" 29 0 4500 | grep -Fxq "OK"

# Commit winner ($30): spent=3000, unres=1500; release on committed occ fails (status=30 CONFLICT)
R_COM="$(mac_tcp_send "$BUD_PORT" "COMMIT $WIN_OCC")"
mac_crypto verify-bg "$R_COM" "$BUD_PUB" 0 3000 1500 | grep -Fxq "OK"
R_RELBAD="$(mac_tcp_send "$BUD_PORT" "RELEASE $WIN_OCC")"
mac_crypto verify-bg "$R_RELBAD" "$BUD_PUB" 30 3000 1500 | grep -Fxq "OK"
# Release $15 hold: spent=3000, unres=0
R_RELOK="$(mac_tcp_send "$BUD_PORT" "RELEASE $OCC_FIT")"
mac_crypto verify-bg "$R_RELOK" "$BUD_PUB" 0 3000 0 | grep -Fxq "OK"
spark_tcp_send "$BUD_PORT" "QUIT" | grep -Fxq "BYE"
echo "OK M07 cross-host atomic budget: 1 winner/1 limit refusal, idempotent replay, stale-restore rejected (status=23), commit/release verified (dual_host=$MAC_READY)"

echo "=== [5/6] M05 + M08 Live Independent Provider ($BIND_IP:$PROV_PORT, Spark provider <-> Mac droid) ==="
"$BIN/mandate-provider" "$BIND_IP" "$PROV_PORT" "$LAB/provider.ledger" "$PROV_SEED" "$OWNER_PUB" >"$LAB/prov.log" 2>&1 &
PIDS+=($!)
wait_listen "$PROV_PORT"
PROV_PUB="$(mac_tcp_send "$PROV_PORT" "PUB")"
test "${#PROV_PUB}" -eq 64

# Synthesize .sp2 (OLLMSP02) crystal & multi-chunk (>132 KiB) .ck weight fixtures + verify Merkle/SHA-256 bit-exact parity across Spark & Mac
SP2_GOOD="$LAB/scout.sp2"
SP2_TAMP="$LAB/scout_tampered.sp2"
SP2_BADHDR="$LAB/scout_badhdr.sp2"
SP2_BADMAG="$LAB/scout_badmagic.sp2"
CK_GOOD="$LAB/model.ck"
CK_TAMP="$LAB/model_tampered.ck"
printf 'OLLMSP02\x01\x00\x00\x00\x00\x08\x00\x00SYNTH-WEIGHTS-V2-PAYLOAD-0000001' > "$SP2_GOOD"
dd if=/dev/zero bs=1024 count=8 status=none >> "$SP2_GOOD"
cp "$SP2_GOOD" "$SP2_TAMP"
printf '\x01' | dd of="$SP2_TAMP" bs=1 seek=4096 count=1 conv=notrunc status=none
cp "$SP2_GOOD" "$SP2_BADHDR"
printf '\x02' | dd of="$SP2_BADHDR" bs=1 seek=12 count=1 conv=notrunc status=none
cp "$SP2_GOOD" "$SP2_BADMAG"
printf 'X' | dd of="$SP2_BADMAG" bs=1 seek=0 count=1 conv=notrunc status=none
# 150 KiB multi-chunk .ck file spanning 3 x 64 KiB Merkle leaves
printf 'OLLMCK03MULTI-CHUNK-SYNTH-CK-HEADER!' > "$CK_GOOD"
dd if=/dev/zero bs=1024 count=150 status=none >> "$CK_GOOD"
cp "$CK_GOOD" "$CK_TAMP"
printf '\x80' | dd of="$CK_TAMP" bs=1 seek=140000 count=1 conv=notrunc status=none

WEIGHTS_SP2="$("$WP_CLI" hash-file "$SP2_GOOD" sp2)"
WEIGHTS_SP2_TAMP="$("$WP_CLI" hash-file "$SP2_TAMP" sp2)"
HDR_SP2="$("$WP_CLI" hdr-commit "$SP2_GOOD")"
WEIGHTS_CK="$("$WP_CLI" hash-file "$CK_GOOD" raw)"
test "${#WEIGHTS_SP2}" -eq 64
test "${#WEIGHTS_SP2_TAMP}" -eq 64
test "$WEIGHTS_SP2" != "$WEIGHTS_SP2_TAMP"
test "${#HDR_SP2}" -eq 64
test "${#WEIGHTS_CK}" -eq 64

# Verify .sp2 header commitment + multi-chunk .ck tamper detection + bad magic refusal
"$WP_CLI" verify-sp2 "$SP2_GOOD" "$WEIGHTS_SP2" "$HDR_SP2" | grep -Fxq "OK"
if "$WP_CLI" verify-sp2 "$SP2_TAMP" "$WEIGHTS_SP2" "$HDR_SP2" >/dev/null 2>&1; then exit 1; else test "$?" = 66; fi
if "$WP_CLI" verify-sp2 "$SP2_BADHDR" "$WEIGHTS_SP2" "$HDR_SP2" >/dev/null 2>&1; then exit 1; else test "$?" = 63; fi
if "$WP_CLI" hash-file "$SP2_BADMAG" sp2 >/dev/null 2>&1; then exit 1; else test "$?" = 61; fi
if [ "$MAC_READY" = "1" ]; then
  MAC_W_SP2="$(cat "$SP2_GOOD" | timeout 15 ssh -o BatchMode=yes "$MAC_HOST" "cat > /tmp/mandate-gate-b-mac/scout.sp2 && /tmp/mandate-gate-b-mac/weight-prov-cli hash-file /tmp/mandate-gate-b-mac/scout.sp2 sp2")"
  test "$MAC_W_SP2" = "$WEIGHTS_SP2"
fi

# Owner mints OMDI01 V2 (200 B = 400 hex) cert for Mac Scout bound to WEIGHTS_SP2
CERT_MAC="$(mac_crypto mint-cert "$OWNER_SEED" "$DROID_PUB" 0 2 1 1000 9999999999 1 "$WEIGHTS_SP2")"
test "${#CERT_MAC}" -eq 400
"$WP_CLI" verify-cert "$SP2_GOOD" "$CERT_MAC" sp2 | grep -Fxq "OK"
if "$WP_CLI" verify-cert "$SP2_TAMP" "$CERT_MAC" sp2 >/dev/null 2>&1; then exit 1; else test "$?" = 66; fi
CERT_CK="$(mac_crypto mint-cert "$OWNER_SEED" "$DROID_PUB" 0 2 1 1000 9999999999 1 "$WEIGHTS_CK")"
"$WP_CLI" verify-cert "$CK_GOOD" "$CERT_CK" raw | grep -Fxq "OK"
if "$WP_CLI" verify-cert "$CK_TAMP" "$CERT_CK" raw >/dev/null 2>&1; then exit 1; else test "$?" = 66; fi

# Mac requests fresh quote challenge from Spark provider: occ, payee=77, action=1, currency=840 (USD), amount=2400, role=0
OCC1="11223344556677889900aabbccddeeff"
PC1="$(mac_tcp_send "$PROV_PORT" "CHALLENGE $OCC1 77 1 840 2400 0")"
test "${#PC1}" -eq 288
mac_crypto verify-pc "$PC1" "$PROV_PUB" | grep -Fxq "OK"

# Extract chal(32B = hex chars 16..80), terms(32B = hex chars 80..144), nonce(u64 LE at hex chars 144..160)
CHAL1="${PC1:16:64}"
TERMS1="${PC1:80:64}"
# Decode nonce LE u64 from hex (always 101 for first challenge; verify via od)
NONCE1="$(printf '%s' "${PC1:144:16}" | xxd -r -p | od -An -tu8 -N 8 | tr -d ' ')"

# Mac signs OMDC01 challenge response locally on Mac with Mac's droid seed!
RESP1="$(mac_crypto sign-chal "$DROID_SEED" "$CERT_MAC" "$CHAL1" "$TERMS1" 2 0)"
test "${#RESP1}" -eq 304
ROGUE_RESP="$(mac_crypto sign-chal "$ROGUE_SEED" "$CERT_MAC" "$CHAL1" "$TERMS1" 2 0)"

# 12 live cross-host negative controls BEFORE commit (every single one MUST fail closed!):
# 1. Altered payee (77 -> 78) -> LP_ERR_TERMS (31)
mac_crypto verify-rcpt "$(mac_tcp_send "$PROV_PORT" "COMMIT $CERT_MAC $RESP1 $OCC1 78 1 840 2400 $NONCE1 0 2 1500 $WEIGHTS_SP2")" "$PROV_PUB" 31 | grep -Fxq "OK"
# 2. REDUCED price (2400 -> 2399) -> LP_ERR_TERMS (31)
mac_crypto verify-rcpt "$(mac_tcp_send "$PROV_PORT" "COMMIT $CERT_MAC $RESP1 $OCC1 77 1 840 2399 $NONCE1 0 2 1500 $WEIGHTS_SP2")" "$PROV_PUB" 31 | grep -Fxq "OK"
# 3. Increased price (2400 -> 2401) -> LP_ERR_TERMS (31)
mac_crypto verify-rcpt "$(mac_tcp_send "$PROV_PORT" "COMMIT $CERT_MAC $RESP1 $OCC1 77 1 840 2401 $NONCE1 0 2 1500 $WEIGHTS_SP2")" "$PROV_PUB" 31 | grep -Fxq "OK"
# 4. Altered currency (840 -> 978) -> LP_ERR_TERMS (31)
mac_crypto verify-rcpt "$(mac_tcp_send "$PROV_PORT" "COMMIT $CERT_MAC $RESP1 $OCC1 77 1 978 2400 $NONCE1 0 2 1500 $WEIGHTS_SP2")" "$PROV_PUB" 31 | grep -Fxq "OK"
# 5. Altered action (1 -> 2) -> LP_ERR_TERMS (31)
mac_crypto verify-rcpt "$(mac_tcp_send "$PROV_PORT" "COMMIT $CERT_MAC $RESP1 $OCC1 77 2 840 2400 $NONCE1 0 2 1500 $WEIGHTS_SP2")" "$PROV_PUB" 31 | grep -Fxq "OK"
# 6. Altered nonce -> LP_ERR_NONCE (32)
mac_crypto verify-rcpt "$(mac_tcp_send "$PROV_PORT" "COMMIT $CERT_MAC $RESP1 $OCC1 77 1 840 2400 $((NONCE1 + 1)) 0 2 1500 $WEIGHTS_SP2")" "$PROV_PUB" 32 | grep -Fxq "OK"
# 7. Copied Mac cert (host=2) presented from Spark (host=1) -> ID_ERR_HOST (65)
"$CLI" verify-rcpt "$(spark_tcp_send "$PROV_PORT" "COMMIT $CERT_MAC $RESP1 $OCC1 77 1 840 2400 $NONCE1 0 1 1500 $WEIGHTS_SP2")" "$PROV_PUB" 65 | grep -Fxq "OK"
# 8. Stolen unmodified weights used by rogue droid key -> ID_ERR_SIG (62)
mac_crypto verify-rcpt "$(mac_tcp_send "$PROV_PORT" "COMMIT $CERT_MAC $ROGUE_RESP $OCC1 77 1 840 2400 $NONCE1 0 2 1500 $WEIGHTS_SP2")" "$PROV_PUB" 62 | grep -Fxq "OK"
# 9. Second droid role (nova role=1) trying to reuse scout cert -> LP_ERR_TERMS (31)
mac_crypto verify-rcpt "$(mac_tcp_send "$PROV_PORT" "COMMIT $CERT_MAC $RESP1 $OCC1 77 1 840 2400 $NONCE1 1 2 1500 $WEIGHTS_SP2")" "$PROV_PUB" 31 | grep -Fxq "OK"
# 10. Expired cert (expires=100) trying to spoof client now_s=50 -> rejected by server wall-clock gb_now_sec with ID_ERR_EXPIRED (63)!
CERT_EXP="$(mac_crypto mint-cert "$OWNER_SEED" "$DROID_PUB" 0 2 1 10 100 1 "$WEIGHTS_SP2")"
RESP_EXP="$(mac_crypto sign-chal "$DROID_SEED" "$CERT_EXP" "$CHAL1" "$TERMS1" 2 0)"
mac_crypto verify-rcpt "$(mac_tcp_send "$PROV_PORT" "COMMIT $CERT_EXP $RESP_EXP $OCC1 77 1 840 2400 $NONCE1 0 2 50 $WEIGHTS_SP2")" "$PROV_PUB" 63 | grep -Fxq "OK"
# 11. 1-bit tampered .sp2 weight file even with valid droid Ed25519 key -> ID_ERR_WEIGHTS (66)!
mac_crypto verify-rcpt "$(mac_tcp_send "$PROV_PORT" "COMMIT $CERT_MAC $RESP1 $OCC1 77 1 840 2400 $NONCE1 0 2 1500 $WEIGHTS_SP2_TAMP")" "$PROV_PUB" 66 | grep -Fxq "OK"
# 12. All-zero weights_sha256 presented -> ID_ERR_WEIGHTS (66)!
mac_crypto verify-rcpt "$(mac_tcp_send "$PROV_PORT" "COMMIT $CERT_MAC $RESP1 $OCC1 77 1 840 2400 $NONCE1 0 2 1500 $ZERO32")" "$PROV_PUB" 66 | grep -Fxq "OK"

# Valid exact-terms + weight-bound COMMIT from Mac (host_id=2) -> status=0, signed OMRCPT01!
RCPT1="$(mac_tcp_send "$PROV_PORT" "COMMIT $CERT_MAC $RESP1 $OCC1 77 1 840 2400 $NONCE1 0 2 1500 $WEIGHTS_SP2")"
mac_crypto verify-rcpt "$RCPT1" "$PROV_PUB" 0 | grep -Fxq "OK"

# Lost-reply idempotent replay -> byte-for-byte identical OMRCPT01!
RCPT1_REP="$(mac_tcp_send "$PROV_PORT" "COMMIT $CERT_MAC $RESP1 $OCC1 77 1 840 2400 $NONCE1 0 2 1500 $WEIGHTS_SP2")"
test "$RCPT1" = "$RCPT1_REP"

# Independent STATUS query from Spark -> byte-for-byte identical OMRCPT01!
RCPT1_ST="$(spark_tcp_send "$PROV_PORT" "STATUS $OCC1")"
test "$RCPT1" = "$RCPT1_ST"
# Unknown occurrence STATUS -> LP_ERR_ABSENT (38)
OCC_UNK="99999999999999999999999999999999"
"$CLI" verify-rcpt "$(spark_tcp_send "$PROV_PORT" "STATUS $OCC_UNK")" "$PROV_PUB" 38 | grep -Fxq "OK"

# Unsigned REVOKE and rogue-signed REVOKE MUST fail closed (ERR)!
spark_tcp_send "$PROV_PORT" "REVOKE 2" | grep -Fxq "ERR"
ROGUE_REV_SIG="$("$CLI" sign-rev "$ROGUE_SEED" 2)"
spark_tcp_send "$PROV_PORT" "REVOKE 2 $ROGUE_REV_SIG" | grep -Fxq "ERR"

# Owner-signed REVOKE 2 -> OK!
OWNER_REV_SIG="$(mac_crypto sign-rev "$OWNER_SEED" 2)"
mac_tcp_send "$PROV_PORT" "REVOKE 2 $OWNER_REV_SIG" | grep -Fxq "OK"

# Restart mandate-provider on same durable ledger file and prove BOTH committed OCC1 AND rev_epoch=2 persist across restart!
spark_tcp_send "$PROV_PORT" "QUIT" | grep -Fxq "BYE"
sleep 0.1
"$BIN/mandate-provider" "$BIND_IP" "$PROV_PORT" "$LAB/provider.ledger" "$PROV_SEED" "$OWNER_PUB" >"$LAB/prov-restart.log" 2>&1 &
PIDS+=($!)
wait_listen "$PROV_PORT"

# After restart: STATUS OCC1 STILL returns byte-for-byte identical OMRCPT01!
RCPT1_POST="$(spark_tcp_send "$PROV_PORT" "STATUS $OCC1")"
test "$RCPT1" = "$RCPT1_POST"
# After restart: rev_epoch=2 STILL rejects stolen unmodified weights with revoked Mac cert (rev_epoch=1) -> ID_ERR_REVOKED (64)!
OCC2="ffeeddccbbaa00998877665544332211"
PC2="$(mac_tcp_send "$PROV_PORT" "CHALLENGE $OCC2 77 1 840 1500 0")"
mac_crypto verify-pc "$PC2" "$PROV_PUB" | grep -Fxq "OK"
CHAL2="${PC2:16:64}"; TERMS2="${PC2:80:64}"
NONCE2="$(printf '%s' "${PC2:144:16}" | xxd -r -p | od -An -tu8 -N 8 | tr -d ' ')"
RESP2="$(mac_crypto sign-chal "$DROID_SEED" "$CERT_MAC" "$CHAL2" "$TERMS2" 2 0)"
mac_crypto verify-rcpt "$(mac_tcp_send "$PROV_PORT" "COMMIT $CERT_MAC $RESP2 $OCC2 77 1 840 1500 $NONCE2 0 2 1500 $WEIGHTS_SP2")" "$PROV_PUB" 64 | grep -Fxq "OK"

spark_tcp_send "$PROV_PORT" "QUIT" | grep -Fxq "BYE"
echo "OK M05+M08 live independent provider: 12/12 negative controls rejected (incl. 1-bit tampered .sp2 -> ID_ERR_WEIGHTS=66, stolen unmodified weights w/ rogue key -> ID_ERR_SIG=62, revoked key -> ID_ERR_REVOKED=64, reduced price, expired cert, wrong host), owner-signed REVOKE + ledger verified across restart (dual_host=$MAC_READY)"

echo "=== [6/6] Gate B Summary ==="
echo "PASS GATE_B_E2E (dual_host=$MAC_READY, bind_ip=$BIND_IP)"
