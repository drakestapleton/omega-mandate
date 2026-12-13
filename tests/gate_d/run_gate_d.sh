#!/usr/bin/env bash
# Omega Mandate Gate D (M12 + M13) End-to-End Dual-Host Closed-Realm Verification Runner.
# Exercises Pure-OM-2 halo_adapter, omen_mac_tcp, omen_linux_tcp, reconcile3, and hardened
# omega-halo (91f775e, OM_WAIST_V1.1) daemons live across Spark (Independent Halo Issuer/Exit) <-> Mac (Owner/Broker/Relay).
# Strictly private closed-realm LAN only (zero public Halo network, zero personal vaults/keys).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
HALO_ROOT="${GATE_D_HALO_ROOT:-/home/drakestapleton/workspace/omega-halo}"
MAC_HOST="${GATE_D_MAC_HOST:-mac}"
DUAL_HOST="${GATE_D_DUAL_HOST:-1}"

OMC_LINUX="$ROOT/build/linux-recheck/omc-linux"
HALO_BIN="$HALO_ROOT/bin/omega-halo-a64linux"
OMSD_BIN="$HALO_ROOT/bin/omega-halo-omsd-a64linux"
ENROLL_BIN="$HALO_ROOT/bin/omega-halo-enroll-a64linux"
EXIT_BIN="$HALO_ROOT/bin/omega-halo-exit-a64linux"
CLI_LINUX="$HALO_ROOT/bin/omega-halo-client-a64linux"
CLI_MACOS="$HALO_ROOT/bin/omega-halo-client-macos"
INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"

unset http_proxy https_proxy HTTP_PROXY HTTPS_PROXY all_proxy ALL_PROXY

for bin in "$OMC_LINUX" "$HALO_BIN" "$OMSD_BIN" "$ENROLL_BIN" "$EXIT_BIN" "$CLI_LINUX" "$CLI_MACOS" "$INSPECTOR"; do
  [ -x "$bin" ] || { echo "FAIL: missing executable $bin" >&2; exit 1; }
done

# Pin exact Spark omc-linux SHA-256
OMC_SHA="$(sha256sum "$OMC_LINUX" | awk '{print $1}')"
[ "$OMC_SHA" = "6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173" ] || {
  echo "FAIL: unexpected Spark omc-linux SHA-256: $OMC_SHA" >&2; exit 1;
}

LAB="$(mktemp -d "$ROOT/build/gate-d.XXXXXXXX")"
chmod 700 "$LAB"
MAC_LAB="/tmp/mandate-gate-d-mac-$$"

PIDS=()
cleanup() {
  set +e
  for pid in "${PIDS[@]:-}"; do
    kill "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
  done
  rm -rf "$LAB"
  if [ "${MAC_READY:-0}" = "1" ]; then
    timeout 10 ssh -o BatchMode=yes -o ConnectTimeout=5 "$MAC_HOST" "pkill -f '$MAC_LAB' 2>/dev/null || true; rm -rf '$MAC_LAB'" 2>/dev/null || true
  fi
}
trap cleanup EXIT

echo "=== [1/9] Static Audit (omega-inspector --strict) & Pure-OM-2 Compilation (Spark + Mac) ==="
for src in \
  "$ROOT/src/gate_d/omen_mac_tcp.om" \
  "$ROOT/src/gate_d/omen_linux_tcp.om" \
  "$ROOT/src/gate_d/halo_adapter.om" \
  "$ROOT/src/gate_d/reconcile3.om"; do
  OUT_INS="$("$INSPECTOR" scan "$src" --strict --json)"
  echo "$src -> $OUT_INS"
  printf '%s\n' "$OUT_INS" | grep -q '"verdict":"CLEAN"' || { echo "FAIL: inspector not CLEAN for $src" >&2; exit 1; }
done

HALO_LIBS=(
  "$ROOT/vendor/halo/sha256.om"
  "$ROOT/vendor/halo/sha512.om"
  "$ROOT/vendor/halo/ed25519.om"
  "$ROOT/vendor/halo/ed_sign.om"
  "$ROOT/vendor/halo/halo_enroll_policy.om"
  "$ROOT/vendor/halo/halo_science_shard.om"
)
VER_LIBS=(
  "$ROOT/vendor/halo/sha256.om"
  "$ROOT/vendor/halo/sha512.om"
  "$ROOT/vendor/halo/ed25519.om"
)

{ printf 'om2\n'; grep -hE '^(text|global|const) ' "${HALO_LIBS[@]}" "$ROOT/src/gate_d/halo_adapter.om"; grep -hvE '^(text|global|const) ' "${HALO_LIBS[@]}" "$ROOT/src/gate_d/halo_adapter.om"; } > "$LAB/halo_adapter.om"
"$OMC_LINUX" < "$LAB/halo_adapter.om" > "$LAB/halo-adapter"
chmod 700 "$LAB/halo-adapter"

{ printf 'om2\n'; grep -hE '^(text|global|const) ' "${VER_LIBS[@]}" "$ROOT/src/gate_d/reconcile3.om"; grep -hvE '^(text|global|const) ' "${VER_LIBS[@]}" "$ROOT/src/gate_d/reconcile3.om"; } > "$LAB/reconcile3.om"
"$OMC_LINUX" < "$LAB/reconcile3.om" > "$LAB/reconcile3"
chmod 700 "$LAB/reconcile3"

{ printf 'om2\n'; grep -hE '^(text|global|const) ' "$ROOT/src/gate_d/omen_linux_tcp.om"; grep -hvE '^(text|global|const) ' "$ROOT/src/gate_d/omen_linux_tcp.om"; } > "$LAB/omen_linux_tcp.om"
"$OMC_LINUX" < "$LAB/omen_linux_tcp.om" > "$LAB/omen-linux-tcp"
chmod 700 "$LAB/omen-linux-tcp"

MAC_READY=0
if [ "$DUAL_HOST" = "1" ]; then
  MAC_OMC_SHA="$(timeout 10 ssh -o BatchMode=yes -o ConnectTimeout=5 "$MAC_HOST" "test -x ~/.local/bin/omc && test -x ~/workspace/omega-mandate/build/ng && shasum -a 256 ~/.local/bin/omc | awk '{print \$1}'" 2>/dev/null || true)"
  if [ "$MAC_OMC_SHA" = "31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72" ]; then
    MAC_READY=1
  else
    echo "FAIL: Dual-host Gate D requires Mac pinned omc (31e72871...) and ng; got '$MAC_OMC_SHA'" >&2
    exit 1
  fi
fi

# Dynamic high ports on Spark 127.0.0.1 forwarded ephemerally to Mac 127.0.0.1 via SSH -R
BASE_PORT=$((33000 + ($$ % 3000)))
ENROLL_PORT_1=$((BASE_PORT + 1))
EXIT_PORT_1=$((BASE_PORT + 2))
ENROLL_PORT_D=$((BASE_PORT + 3))
ENROLL_PORT_E=$((BASE_PORT + 4))
ENROLL_PORT_F=$((BASE_PORT + 5))
MAC_SOCKS_PORT=$((BASE_PORT + 6))

if [ "$MAC_READY" = "1" ]; then
  timeout 15 ssh -o BatchMode=yes "$MAC_HOST" "mkdir -p '$MAC_LAB' && chmod 700 '$MAC_LAB'"
  { printf 'target a64macos\n'; cat "$LAB/halo_adapter.om"; } | timeout 35 ssh -o BatchMode=yes "$MAC_HOST" "
    set -euo pipefail
    ~/.local/bin/omc > '$MAC_LAB/halo-adapter'
    chmod 700 '$MAC_LAB/halo-adapter'
    codesign --force --sign - '$MAC_LAB/halo-adapter' 2>/dev/null
  "
  { printf 'target a64macos\n'; cat "$LAB/reconcile3.om"; } | timeout 35 ssh -o BatchMode=yes "$MAC_HOST" "
    set -euo pipefail
    ~/.local/bin/omc > '$MAC_LAB/reconcile3'
    chmod 700 '$MAC_LAB/reconcile3'
    codesign --force --sign - '$MAC_LAB/reconcile3' 2>/dev/null
  "
  { printf 'target macos\nom2\n'; grep -hE '^(text|global|const) ' "$ROOT/src/gate_d/omen_mac_tcp.om"; grep -hvE '^(text|global|const) ' "$ROOT/src/gate_d/omen_mac_tcp.om"; } | timeout 45 ssh -o BatchMode=yes "$MAC_HOST" "
    set -euo pipefail
    cat > '$MAC_LAB/omen_mac_tcp.om'
    NG=~/workspace/omega-mandate/build/ng
    { printf '@ng front-ir\n'; cat '$MAC_LAB/omen_mac_tcp.om'; } | \"\$NG\" > '$MAC_LAB/omen_mac_tcp.ir'
    { printf '@ng opt\n'; cat '$MAC_LAB/omen_mac_tcp.ir'; } | \"\$NG\" > '$MAC_LAB/omen_mac_tcp.opt'
    { printf '@ng a64 macho\n'; cat '$MAC_LAB/omen_mac_tcp.opt'; } | \"\$NG\" > '$MAC_LAB/omen-mac-tcp'
    chmod 700 '$MAC_LAB/omen-mac-tcp'
    codesign --force --sign - '$MAC_LAB/omen-mac-tcp' 2>/dev/null
    codesign --verify --strict '$MAC_LAB/omen-mac-tcp'
  "
  timeout 15 scp -q -o BatchMode=yes "$CLI_MACOS" "$MAC_HOST:$MAC_LAB/omega-halo-client-macos"
  timeout 15 ssh -o BatchMode=yes "$MAC_HOST" "chmod 700 '$MAC_LAB/omega-halo-client-macos' && codesign --force --sign - '$MAC_LAB/omega-halo-client-macos' 2>/dev/null"

  ssh -N -o BatchMode=yes -o ConnectTimeout=5 -o ExitOnForwardFailure=yes \
    -R "127.0.0.1:$ENROLL_PORT_1:127.0.0.1:$ENROLL_PORT_1" \
    -R "127.0.0.1:$EXIT_PORT_1:127.0.0.1:$EXIT_PORT_1" \
    -R "127.0.0.1:$ENROLL_PORT_D:127.0.0.1:$ENROLL_PORT_D" \
    -R "127.0.0.1:$ENROLL_PORT_E:127.0.0.1:$ENROLL_PORT_E" \
    -R "127.0.0.1:$ENROLL_PORT_F:127.0.0.1:$ENROLL_PORT_F" \
    "$MAC_HOST" > "$LAB/tunnel.log" 2>&1 &
  PIDS+=($!)
  sleep 0.6
  echo "OK Dual-host Mac native Pure-OM-2 binaries built (omc a64macos + ng Mach-O OMEN01 TCP + omega-halo-client-macos) & SSH -R tunnels active"
fi

wait_listen() {
  local p="$1"
  for _ in $(seq 1 40); do
    local ss_out
    ss_out="$(ss -tln)"
    if printf '%s\n' "$ss_out" | grep -q ":$p "; then return 0; fi
    sleep 0.05
  done
  echo "FAIL: Spark port $p did not start listening" >&2; exit 20
}

mac_run() {
  if [ "$MAC_READY" = "1" ]; then
    timeout 25 ssh -o BatchMode=yes "$MAC_HOST" "$1"
  else
    timeout 25 bash -c "$1"
  fi
}

mac_omen_tx() {
  local port="$1" mode="$2" hex="$3"
  if [ "$MAC_READY" = "1" ]; then
    printf '127.0.0.1 %s %s\n%s\n' "$port" "$mode" "$hex" | timeout 15 ssh -o BatchMode=yes "$MAC_HOST" "'$MAC_LAB/omen-mac-tcp'"
  else
    printf '127.0.0.1 %s %s\n%s\n' "$port" "$mode" "$hex" | timeout 15 "$LAB/omen-linux-tcp"
  fi
}

spark_omen_tx() {
  local port="$1" mode="$2" hex="$3"
  printf '127.0.0.1 %s %s\n%s\n' "$port" "$mode" "$hex" | timeout 15 "$LAB/omen-linux-tcp"
}

MDIR="$LAB"
if [ "$MAC_READY" = "1" ]; then
  MDIR="$MAC_LAB"
fi

echo "=== [2/9] Independent Key Generation & Closed-Realm Spark Issuer/Exit Bring-Up ==="
# Fictional test seeds ONLY (never real credentials; Owner & Droid seeds stay on Mac, Issuer & Exit seeds stay on Spark!)
OWNER_SEED="a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1"
DROID1_SEED="b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1"
DROID2_SEED="b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2"
DROIDD_SEED="b3b3b3b3b3b3b3b3b3b3b3b3b3b3b3b3b3b3b3b3b3b3b3b3b3b3b3b3b3b3b3b3"
DROIDE_SEED="b4b4b4b4b4b4b4b4b4b4b4b4b4b4b4b4b4b4b4b4b4b4b4b4b4b4b4b4b4b4b4b4"
DROIDF_SEED="b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5"

OWNER_PUB="$(mac_run "'$MDIR/halo-adapter' pubkey '$OWNER_SEED'")"
DROID1_PUB="$(mac_run "'$MDIR/halo-adapter' pubkey '$DROID1_SEED'")"
DROID2_PUB="$(mac_run "'$MDIR/halo-adapter' pubkey '$DROID2_SEED'")"
DROIDD_PUB="$(mac_run "'$MDIR/halo-adapter' pubkey '$DROIDD_SEED'")"
DROIDE_PUB="$(mac_run "'$MDIR/halo-adapter' pubkey '$DROIDE_SEED'")"
DROIDF_PUB="$(mac_run "'$MDIR/halo-adapter' pubkey '$DROIDF_SEED'")"

# Spark Independent Issuer (HOT_ROOT) & Exit (SRV) keys generated exclusively on Spark
"$HALO_BIN" root-init "$LAB/hot"
"$HALO_BIN" root-init "$LAB/seed_id"
"$EXIT_BIN" keygen "$LAB/srv"
HOT_PUB="$(cat "$LAB/hot.pub")"
SRV_PUB="$(cat "$LAB/srv.pub")"
SEED_PUB="$(cat "$LAB/seed_id.pub")"
printf '%s\n' "$OWNER_PUB" > "$LAB/owner.pub"

NOW_S="$(date +%s)"
cat > "$LAB/seeds_spec.tsv" <<EOF
$SEED_PUB us-c 15 1000000 4294967296 127.0.0.1 $EXIT_PORT_1 $ENROLL_PORT_1 0 0 $SRV_PUB
EOF
"$OMSD_BIN" mint "$LAB/hot.key" "$LAB/seeds_spec.tsv" "$((NOW_S - 60))" "$((NOW_S + 86400))" "$LAB/valid.omsd"
"$OMSD_BIN" mint "$LAB/hot.key" "$LAB/seeds_spec.tsv" "$((NOW_S - 3600))" "$((NOW_S - 10))" "$LAB/expired.omsd"

if [ "$MAC_READY" = "1" ]; then
  timeout 15 scp -q -o BatchMode=yes "$LAB/valid.omsd" "$LAB/expired.omsd" "$MAC_HOST:$MAC_LAB/"
fi

# Realm 42001 primary closed-realm issuer + exit on Spark
mkdir -p "$LAB/r1/lease_dir" "$LAB/r1/rcpt_dir"
: > "$LAB/r1/state.tsv"
"$ENROLL_BIN" serve "127.0.0.1:${ENROLL_PORT_1}" \
  --key "$LAB/hot.key" \
  --state "$LAB/r1/state.tsv" \
  --owner "$LAB/owner.pub" \
  --allow "$LAB/r1/allow.pub" \
  --leases "$LAB/r1/leases.tsv" \
  --status-json "$LAB/r1/status.json" \
  --max-prefix 10 \
  --max-base 100 > "$LAB/r1/enroll1.log" 2>&1 &
ENROLL1_PID=$!
PIDS+=("$ENROLL1_PID")
wait_listen "$ENROLL_PORT_1"

cat > "$LAB/r1/exit_allow.pub" <<EOF
$OWNER_PUB
$DROID1_PUB
EOF

"$EXIT_BIN" serve "127.0.0.1:${EXIT_PORT_1}" \
  --key "$LAB/srv.key" \
  --allow-peer "$LAB/r1/exit_allow.pub" \
  --owner-peer "$LAB/owner.pub" \
  --issuer-pub "$LAB/hot.pub" \
  --lease-dir "$LAB/r1/lease_dir" \
  --acct-file "$LAB/r1/acct.bin" \
  --receipt-dir "$LAB/r1/rcpt_dir" \
  --peer-cap-bytes 65536 > "$LAB/r1/exit.log" 2>&1 &
PIDS+=($!)
wait_listen "$EXIT_PORT_1"
echo "OK Spark closed-realm Issuer (:$ENROLL_PORT_1) & Exit (:$EXIT_PORT_1) live"

echo "=== [3/9] Case (a): Fresh Closed-Realm Base Enrollment (Mac <-> Spark) + Live Metered Exit + OMHC01 ==="
# Mac Owner mints pinned 192B OMPR01 cert ref and signed closed-realm Base grant (realm=42001, occ=1001, max_lane=1)
mac_run "
  set -euo pipefail
  '$MDIR/halo-adapter' mint-cert '$OWNER_SEED' '$DROID1_PUB' '$MDIR/droid1.ompr'
  '$MDIR/halo-adapter' mint-grant '$OWNER_SEED' 42001 1001 '$DROID1_PUB' '$HOT_PUB' $((NOW_S - 60)) $((NOW_S + 3600)) 1 '$MDIR/occ1.omgr'
  test \"\$(wc -c < '$MDIR/droid1.ompr' | tr -d ' ')\" -eq 192
  test \"\$(wc -c < '$MDIR/occ1.omgr' | tr -d ' ')\" -eq 176
"

# Negative control on expired OMSD01 before enrollment
set +e
mac_run "'$MDIR/halo-adapter' prepare-chal '$OWNER_PUB' 42001 '$HOT_PUB' '$MDIR/occ1.omgr' '$MDIR/droid1.ompr' '$MDIR/expired.omsd' '$MDIR/jrn_exp.ombo' >/dev/null 2>&1"
RC_EXP_OMSD=$?
set -e
[ "$RC_EXP_OMSD" -eq 62 ] || { echo "FAIL: expired OMSD01 expected rc=62 got $RC_EXP_OMSD" >&2; exit 1; }
echo "NEG_CTRL PASS: expired OMSD01 rejected fail-closed (rc=62)"

# Mac prepares CHALLENGE_REQ -> live TCP to Spark -> solve -> live TCP SUBMIT_REQ -> verify OMHLV1
CHAL_REQ_1="$(mac_run "'$MDIR/halo-adapter' prepare-chal '$OWNER_PUB' 42001 '$HOT_PUB' '$MDIR/occ1.omgr' '$MDIR/droid1.ompr' '$MDIR/valid.omsd' '$MDIR/jrn1.ombo'")"
[ "${#CHAL_REQ_1}" -eq 96 ] || { echo "FAIL: CHALLENGE_REQ hex len != 96" >&2; exit 1; }
CHAL_RESP_1="$(mac_omen_tx "$ENROLL_PORT_1" 0 "$CHAL_REQ_1")"
[ "${#CHAL_RESP_1}" -eq 236 ] || { echo "FAIL: CHALLENGE_RESP hex len != 236 (got ${#CHAL_RESP_1})" >&2; exit 1; }
SUB_REQ_1="$(mac_run "'$MDIR/halo-adapter' solve-submit '$DROID1_SEED' '$MDIR/occ1.omgr' '$MDIR/valid.omsd' '$CHAL_RESP_1' '$MDIR/jrn1.ombo' 0")"
SUB_RESP_1="$(mac_omen_tx "$ENROLL_PORT_1" 0 "$SUB_REQ_1")"
FSB_OUT="$(mac_run "'$MDIR/halo-adapter' finish-submit '$MDIR/occ1.omgr' '$SUB_RESP_1' '$MDIR/jrn1.ombo' '$MDIR/droid1.omhl'")"
[ "$FSB_OUT" = "OK" ] || { echo "FAIL: finish-submit returned '$FSB_OUT'" >&2; exit 1; }

# Pull issued 192B OMHLV1 to Spark exit lease_dir (authoritative lease verification by omega-halo-exit!)
if [ "$MAC_READY" = "1" ]; then
  timeout 15 scp -q -o BatchMode=yes "$MAC_HOST:$MAC_LAB/droid1.omhl" "$LAB/r1/lease_dir/${DROID1_PUB}.omhl"
else
  cp "$LAB/droid1.omhl" "$LAB/r1/lease_dir/${DROID1_PUB}.omhl"
fi
"$LAB/halo-adapter" check-omhl "$HOT_PUB" "$DROID1_PUB" "$LAB/r1/lease_dir/${DROID1_PUB}.omhl" > "$LAB/r1/chk_omhl.out"
[ "$(cat "$LAB/r1/chk_omhl.out")" = "OK" ] || { echo "FAIL: Spark check-omhl failed" >&2; exit 1; }

# Live metered OMTN01 exit traffic from Mac (omega-halo-client-macos) -> SSH -R -> Spark omega-halo-exit -> 1.1.1.1!
if [ "$MAC_READY" = "1" ]; then
  HTTP_CODE="$(timeout 30 ssh -o BatchMode=yes "$MAC_HOST" "
    set -euo pipefail
    printf '%s\n' '$DROID1_SEED' > '$MAC_LAB/droid1.key'
    chmod 600 '$MAC_LAB/droid1.key'
    OMEGA_EXIT_SRV_IP=127.0.0.1 \
    OMEGA_EXIT_SRV_PORT='${EXIT_PORT_1}' \
    OMEGA_EXIT_KEY='$MAC_LAB/droid1.key' \
    OMEGA_EXIT_PEER='$SRV_PUB' \
    OMEGA_EXIT_BIND_PORT='${MAC_SOCKS_PORT}' \
    '$MAC_LAB/omega-halo-client-macos' > '$MAC_LAB/cli.log' 2>&1 &
    CPID=\$!
    sleep 0.5
    CODE=\$(curl -sS -o /dev/null -w '%{http_code}' --max-time 8 --socks5-hostname '127.0.0.1:${MAC_SOCKS_PORT}' https://1.1.1.1/cdn-cgi/trace)
    kill \$CPID 2>/dev/null || true
    wait \$CPID 2>/dev/null || true
    printf '%s\n' \"\$CODE\"
  ")"
else
  printf '%s\n' "$DROID1_SEED" > "$LAB/droid1.key"
  chmod 600 "$LAB/droid1.key"
  "$CLI_LINUX" connect "127.0.0.1:${MAC_SOCKS_PORT}" --server "127.0.0.1:${EXIT_PORT_1}" --key "$LAB/droid1.key" --peer "$SRV_PUB" --mux > "$LAB/cli.log" 2>&1 &
  CPID=$!
  PIDS+=("$CPID")
  sleep 0.4
  HTTP_CODE="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 8 --socks5-hostname "127.0.0.1:${MAC_SOCKS_PORT}" https://1.1.1.1/cdn-cgi/trace)"
  kill "$CPID" 2>/dev/null || true
  wait "$CPID" 2>/dev/null || true
fi
[ "$HTTP_CODE" = "200" ] || { echo "FAIL: live dual-host metered exit expected HTTP 200 got $HTTP_CODE" >&2; exit 1; }

ISSUER_OMCR="$LAB/r1/rcpt_dir/${DROID1_PUB}.omcr"
[ -f "$ISSUER_OMCR" ] || { echo "FAIL: Spark exit did not emit OMHC01 receipt" >&2; exit 1; }
[ "$(wc -c < "$ISSUER_OMCR" | tr -d ' ')" -eq 176 ] || { echo "FAIL: OMHC01 receipt size != 176" >&2; exit 1; }
RV_OUT="$("$HALO_BIN" receipt-verify "$LAB/srv.pub" "$ISSUER_OMCR" "$DROID1_PUB")"
echo "Spark exit OMHC01: $RV_OUT"

if [ "$MAC_READY" = "1" ]; then
  timeout 15 scp -q -o BatchMode=yes "$ISSUER_OMCR" "$MAC_HOST:$MAC_LAB/droid1.omcr"
else
  cp "$ISSUER_OMCR" "$LAB/droid1.omcr"
fi
RCR_OUT="$(mac_run "'$MDIR/halo-adapter' record-omcr '$SRV_PUB' '$MDIR/occ1.omgr' '$MDIR/droid1.omcr' '$MDIR/jrn1.ombo'")"
[ "$RCR_OUT" = "OK" ] || { echo "FAIL: Mac record-omcr returned '$RCR_OUT'" >&2; exit 1; }
echo "POS_CTRL PASS (a): Fresh closed-realm Base admission + live Mac->Spark OMTN01 exit (HTTP 200) + signed 176B OMHC01 verified"

echo "=== [4/9] Case (b): Altered Challenge Nonce/Signature Rejected Fail-Closed ==="
mac_run "
  set -euo pipefail
  '$MDIR/halo-adapter' mint-cert '$OWNER_SEED' '$DROID2_PUB' '$MDIR/droid2.ompr'
  '$MDIR/halo-adapter' mint-grant '$OWNER_SEED' 42001 1002 '$DROID2_PUB' '$HOT_PUB' $((NOW_S - 60)) $((NOW_S + 3600)) 1 '$MDIR/occ2.omgr'
"
CHAL_REQ_2="$(mac_run "'$MDIR/halo-adapter' prepare-chal '$OWNER_PUB' 42001 '$HOT_PUB' '$MDIR/occ2.omgr' '$MDIR/droid2.ompr' '$MDIR/valid.omsd' '$MDIR/jrn2.ombo'")"
# mode=2 flips 1 bit in the live challenge nonce in transit!
CHAL_RESP_2_TAMP="$(mac_omen_tx "$ENROLL_PORT_1" 2 "$CHAL_REQ_2")"
set +e
mac_run "'$MDIR/halo-adapter' solve-submit '$DROID2_SEED' '$MDIR/occ2.omgr' '$MDIR/valid.omsd' '$CHAL_RESP_2_TAMP' '$MDIR/jrn2.ombo' 0 >/dev/null 2>&1"
RC_ALT_CHAL=$?
set -e
[ "$RC_ALT_CHAL" -eq 61 ] || { echo "FAIL: altered challenge expected rc=61 got $RC_ALT_CHAL" >&2; exit 1; }
echo "NEG_CTRL PASS (b): altered live challenge nonce/signature rejected fail-closed (rc=61)"

echo "=== [5/9] Case (c): Exact Replay & Cross-Client Replay Across Spark Issuer Restart ==="
# 1. Exact replay from Mac BEFORE restart -> status=3 (rc=66)
REP_RESP_1="$(mac_omen_tx "$ENROLL_PORT_1" 0 "$SUB_REQ_1")"
# status u16 LE is at byte offset 16 (hex chars 32..36): 0300 = status 3 (REFUSE_CHAL / REPLAY)
[ "${REP_RESP_1:32:4}" = "0300" ] || { echo "FAIL: pre-restart replay expected status=0300 got ${REP_RESP_1:32:4}" >&2; exit 1; }

# 2. Kill & RESTART Spark omega-halo-enroll on SAME port & SAME durable state.tsv + state.tsv.nonces
[ -s "$LAB/r1/state.tsv.nonces" ] || { echo "FAIL: state.tsv.nonces missing before restart" >&2; exit 1; }
kill "$ENROLL1_PID" 2>/dev/null || true
wait "$ENROLL1_PID" 2>/dev/null || true

"$ENROLL_BIN" serve "127.0.0.1:${ENROLL_PORT_1}" \
  --key "$LAB/hot.key" \
  --state "$LAB/r1/state.tsv" \
  --owner "$LAB/owner.pub" \
  --allow "$LAB/r1/allow.pub" \
  --leases "$LAB/r1/leases.tsv" \
  --status-json "$LAB/r1/status.json" \
  --max-prefix 10 \
  --max-base 100 > "$LAB/r1/enroll2.log" 2>&1 &
ENROLL1_PID2=$!
PIDS+=("$ENROLL1_PID2")
wait_listen "$ENROLL_PORT_1"

# 3. Post-restart replay from Mac (omen-mac-tcp) AND cross-client replay from Spark (omen-linux-tcp)
REP_RESP_MAC="$(mac_omen_tx "$ENROLL_PORT_1" 0 "$SUB_REQ_1")"
REP_RESP_SPK="$(spark_omen_tx "$ENROLL_PORT_1" 0 "$SUB_REQ_1")"
[ "${REP_RESP_MAC:32:4}" = "0300" ] || { echo "FAIL: post-restart Mac replay expected 0300 got ${REP_RESP_MAC:32:4}" >&2; exit 1; }
[ "${REP_RESP_SPK:32:4}" = "0300" ] || { echo "FAIL: post-restart Spark cross-client replay expected 0300 got ${REP_RESP_SPK:32:4}" >&2; exit 1; }
R1_ROWS="$(grep -vc '^#' "$LAB/r1/state.tsv")"
[ "$R1_ROWS" -eq 1 ] || { echo "FAIL: Realm 42001 expected 1 lease row after replays, got $R1_ROWS" >&2; exit 1; }
echo "NEG_CTRL PASS (c): exact Mac replay + post-restart Mac & Spark cross-client replay ALL refused (status=3, leases=1)"

echo "=== [6/9] Case (d): Lost Response Simulation (Hold Preserved + Reconciled Without Second Lease) ==="
mkdir -p "$LAB/rd"
: > "$LAB/rd/state.tsv"
"$ENROLL_BIN" serve "127.0.0.1:${ENROLL_PORT_D}" \
  --key "$LAB/hot.key" \
  --state "$LAB/rd/state.tsv" \
  --owner "$LAB/owner.pub" \
  --max-prefix 10 \
  --max-base 100 > "$LAB/rd/enroll.log" 2>&1 &
PIDS+=($!)
wait_listen "$ENROLL_PORT_D"

mac_run "
  set -euo pipefail
  '$MDIR/halo-adapter' mint-cert '$OWNER_SEED' '$DROIDD_PUB' '$MDIR/droid_d.ompr'
  '$MDIR/halo-adapter' mint-grant '$OWNER_SEED' 42002 2001 '$DROIDD_PUB' '$HOT_PUB' $((NOW_S - 60)) $((NOW_S + 3600)) 1 '$MDIR/occ_d.omgr'
"
CHAL_REQ_D="$(mac_run "'$MDIR/halo-adapter' prepare-chal '$OWNER_PUB' 42002 '$HOT_PUB' '$MDIR/occ_d.omgr' '$MDIR/droid_d.ompr' '$MDIR/valid.omsd' '$MDIR/jrn_d.ombo'")"
CHAL_RESP_D="$(mac_omen_tx "$ENROLL_PORT_D" 0 "$CHAL_REQ_D")"
SUB_REQ_D="$(mac_run "'$MDIR/halo-adapter' solve-submit '$DROIDD_SEED' '$MDIR/occ_d.omgr' '$MDIR/valid.omsd' '$CHAL_RESP_D' '$MDIR/jrn_d.ombo' 0")"

# mode=1 sends SUBMIT_REQ to Spark (which commits!) then DROPS SUBMIT_RESP with exit 70!
set +e
mac_omen_tx "$ENROLL_PORT_D" 1 "$SUB_REQ_D" >/dev/null 2>&1
RC_DROP=$?
set -e
[ "$RC_DROP" -eq 70 ] || { echo "FAIL: lost-reply mode=1 expected rc=70 got $RC_DROP" >&2; exit 1; }

# 1. Mac Broker MUST refuse a fresh prepare-chal on occ_d (rc=72 HOLD_LOCKED — hold preserved!)
set +e
mac_run "'$MDIR/halo-adapter' prepare-chal '$OWNER_PUB' 42002 '$HOT_PUB' '$MDIR/occ_d.omgr' '$MDIR/droid_d.ompr' '$MDIR/valid.omsd' '$MDIR/jrn_d.ombo' >/dev/null 2>&1"
RC_HOLD_D=$?
set -e
[ "$RC_HOLD_D" -eq 72 ] || { echo "FAIL: lost-reply re-prepare expected rc=72 got $RC_HOLD_D" >&2; exit 1; }

# 2. Replaying SUB_REQ_D to Spark MUST return status=3 (zero second lease!)
REP_D="$(mac_omen_tx "$ENROLL_PORT_D" 0 "$SUB_REQ_D")"
[ "${REP_D:32:4}" = "0300" ] || { echo "FAIL: lost-reply replay expected 0300 got ${REP_D:32:4}" >&2; exit 1; }

# 3. Reconcile from authoritative Spark issuer state.tsv + state.tsv.nonces (using exact issued_s/expires_s committed by issuer)
RD_LINE="$(grep -v '^#' "$LAB/rd/state.tsv")"
RD_ISS="$(printf '%s\n' "$RD_LINE" | awk -F'\t' '{print $6}')"
RD_EXP="$(printf '%s\n' "$RD_LINE" | awk -F'\t' '{print $7}')"
"$HALO_BIN" lease-mint "$LAB/hot.key" "$DROIDD_PUB" 0 0 "$RD_ISS" "$RD_EXP" "$LAB/rd/droid_d.omhl"
if [ "$MAC_READY" = "1" ]; then
  timeout 15 scp -q -o BatchMode=yes "$LAB/rd/state.tsv" "$LAB/rd/state.tsv.nonces" "$LAB/rd/droid_d.omhl" "$MAC_HOST:$MAC_LAB/"
  RCV_D="$(mac_run "'$MDIR/halo-adapter' recover-dispatched '$MDIR/occ_d.omgr' '$MDIR/state.tsv' '$MDIR/state.tsv.nonces' '$MDIR/droid_d.omhl' '$MDIR/jrn_d.ombo'")"
else
  RCV_D="$("$LAB/halo-adapter" recover-dispatched "$LAB/occ_d.omgr" "$LAB/rd/state.tsv" "$LAB/rd/state.tsv.nonces" "$LAB/rd/droid_d.omhl" "$LAB/jrn_d.ombo")"
fi
[ "$RCV_D" = "OK" ] || { echo "FAIL: lost-reply recover-dispatched returned '$RCV_D'" >&2; exit 1; }
RD_ROWS="$(grep -vc '^#' "$LAB/rd/state.tsv")"
[ "$RD_ROWS" -eq 1 ] || { echo "FAIL: lost-reply state.tsv expected 1 row got $RD_ROWS" >&2; exit 1; }
echo "POS+NEG PASS (d): lost response preserved occurrence hold (rc=72), blocked replay (status=3), and reconciled cleanly (leases=1)"

echo "=== [7/9] Case (e): Crash-Before-Receipt Recovery (Zero Double Admission) ==="
mkdir -p "$LAB/re"
: > "$LAB/re/state.tsv"
"$ENROLL_BIN" serve "127.0.0.1:${ENROLL_PORT_E}" \
  --key "$LAB/hot.key" \
  --state "$LAB/re/state.tsv" \
  --owner "$LAB/owner.pub" \
  --max-prefix 10 \
  --max-base 100 > "$LAB/re/enroll.log" 2>&1 &
PIDS+=($!)
wait_listen "$ENROLL_PORT_E"

mac_run "
  set -euo pipefail
  '$MDIR/halo-adapter' mint-cert '$OWNER_SEED' '$DROIDE_PUB' '$MDIR/droid_e.ompr'
  '$MDIR/halo-adapter' mint-grant '$OWNER_SEED' 42003 3001 '$DROIDE_PUB' '$HOT_PUB' $((NOW_S - 60)) $((NOW_S + 3600)) 1 '$MDIR/occ_e.omgr'
"
CHAL_REQ_E="$(mac_run "'$MDIR/halo-adapter' prepare-chal '$OWNER_PUB' 42003 '$HOT_PUB' '$MDIR/occ_e.omgr' '$MDIR/droid_e.ompr' '$MDIR/valid.omsd' '$MDIR/jrn_e.ombo'")"
CHAL_RESP_E="$(mac_omen_tx "$ENROLL_PORT_E" 0 "$CHAL_REQ_E")"
SUB_REQ_E="$(mac_run "'$MDIR/halo-adapter' solve-submit '$DROIDE_SEED' '$MDIR/occ_e.omgr' '$MDIR/valid.omsd' '$CHAL_RESP_E' '$MDIR/jrn_e.ombo' 0")"
SUB_RESP_E="$(mac_omen_tx "$ENROLL_PORT_E" 0 "$SUB_REQ_E")"
# Simulate crash right here BEFORE finish-submit persists droid_e.omhl or updates jrn_e.ombo!
# After restart: attempting prepare-chal again MUST fail closed (rc=72 HOLD_LOCKED)!
set +e
mac_run "'$MDIR/halo-adapter' prepare-chal '$OWNER_PUB' 42003 '$HOT_PUB' '$MDIR/occ_e.omgr' '$MDIR/droid_e.ompr' '$MDIR/valid.omsd' '$MDIR/jrn_e.ombo' >/dev/null 2>&1"
RC_CRASH_HOLD=$?
set -e
[ "$RC_CRASH_HOLD" -eq 72 ] || { echo "FAIL: crash-before-receipt re-prepare expected rc=72 got $RC_CRASH_HOLD" >&2; exit 1; }
# Now recover cleanly from persisted in-flight SUBMIT_RESP without sending any second request!
FSB_E="$(mac_run "'$MDIR/halo-adapter' finish-submit '$MDIR/occ_e.omgr' '$SUB_RESP_E' '$MDIR/jrn_e.ombo' '$MDIR/droid_e.omhl'")"
[ "$FSB_E" = "OK" ] || { echo "FAIL: crash-before-receipt finish-submit returned '$FSB_E'" >&2; exit 1; }
RE_ROWS="$(grep -vc '^#' "$LAB/re/state.tsv")"
[ "$RE_ROWS" -eq 1 ] || { echo "FAIL: crash-before-receipt state.tsv expected 1 row got $RE_ROWS" >&2; exit 1; }
echo "POS+NEG PASS (e): crash-before-receipt refused double admission (rc=72) and recovered cleanly (leases=1)"

echo "=== [8/9] Case (f): Stale Grant, Wrong-Realm Grant & Scope Expansion Refused / Bounded to Base ==="
mac_run "
  set -euo pipefail
  '$MDIR/halo-adapter' mint-cert '$OWNER_SEED' '$DROIDF_PUB' '$MDIR/droid_f.ompr'
  '$MDIR/halo-adapter' mint-grant '$OWNER_SEED' 42001 4001 '$DROIDF_PUB' '$HOT_PUB' $((NOW_S - 3600)) $((NOW_S - 10)) 1 '$MDIR/occ_stale.omgr'
  '$MDIR/halo-adapter' mint-grant '$OWNER_SEED' 99999 4002 '$DROIDF_PUB' '$HOT_PUB' $((NOW_S - 60)) $((NOW_S + 3600)) 1 '$MDIR/occ_wrongrealm.omgr'
  '$MDIR/halo-adapter' mint-grant '$OWNER_SEED' 42001 4003 '$DROIDF_PUB' '$HOT_PUB' $((NOW_S - 60)) $((NOW_S + 3600)) 2 '$MDIR/occ_express.omgr'
  '$MDIR/halo-adapter' mint-grant '$OWNER_SEED' 42004 4004 '$DROIDF_PUB' '$HOT_PUB' $((NOW_S - 60)) $((NOW_S + 3600)) 1 '$MDIR/occ_f.omgr'
"
set +e
mac_run "'$MDIR/halo-adapter' prepare-chal '$OWNER_PUB' 42001 '$HOT_PUB' '$MDIR/occ_stale.omgr' '$MDIR/droid_f.ompr' '$MDIR/valid.omsd' '$MDIR/jrn_f1.ombo' >/dev/null 2>&1"
RC_STALE=$?
mac_run "'$MDIR/halo-adapter' prepare-chal '$OWNER_PUB' 42001 '$HOT_PUB' '$MDIR/occ_wrongrealm.omgr' '$MDIR/droid_f.ompr' '$MDIR/valid.omsd' '$MDIR/jrn_f2.ombo' >/dev/null 2>&1"
RC_WRLM=$?
mac_run "'$MDIR/halo-adapter' prepare-chal '$OWNER_PUB' 42001 '$HOT_PUB' '$MDIR/occ_express.omgr' '$MDIR/droid_f.ompr' '$MDIR/valid.omsd' '$MDIR/jrn_f3.ombo' >/dev/null 2>&1"
RC_EXPR=$?
set -e
[ "$RC_STALE" -eq 61 ] || { echo "FAIL: stale grant expected rc=61 got $RC_STALE" >&2; exit 1; }
[ "$RC_WRLM" -eq 64 ] || { echo "FAIL: wrong-realm grant expected rc=64 got $RC_WRLM" >&2; exit 1; }
[ "$RC_EXPR" -eq 61 ] || { echo "FAIL: Express max_lane=2 grant expected rc=61 got $RC_EXPR" >&2; exit 1; }

# Live wire client self-escalation probe (escalate_flag=1 -> omrc_flag=1, delta_ub=1e12) against hardened Spark enroll
mkdir -p "$LAB/rf"
: > "$LAB/rf/state.tsv"
"$ENROLL_BIN" serve "127.0.0.1:${ENROLL_PORT_F}" \
  --key "$LAB/hot.key" \
  --state "$LAB/rf/state.tsv" \
  --owner "$LAB/owner.pub" \
  --max-prefix 10 \
  --max-base 100 > "$LAB/rf/enroll.log" 2>&1 &
PIDS+=($!)
wait_listen "$ENROLL_PORT_F"

CHAL_REQ_F="$(mac_run "'$MDIR/halo-adapter' prepare-chal '$OWNER_PUB' 42004 '$HOT_PUB' '$MDIR/occ_f.omgr' '$MDIR/droid_f.ompr' '$MDIR/valid.omsd' '$MDIR/jrn_f.ombo'")"
CHAL_RESP_F="$(mac_omen_tx "$ENROLL_PORT_F" 0 "$CHAL_REQ_F")"
SUB_REQ_F="$(mac_run "'$MDIR/halo-adapter' solve-submit '$DROIDF_SEED' '$MDIR/occ_f.omgr' '$MDIR/valid.omsd' '$CHAL_RESP_F' '$MDIR/jrn_f.ombo' 1")"
SUB_RESP_F="$(mac_omen_tx "$ENROLL_PORT_F" 0 "$SUB_REQ_F")"
FSB_F="$(mac_run "'$MDIR/halo-adapter' finish-submit '$MDIR/occ_f.omgr' '$SUB_RESP_F' '$MDIR/jrn_f.ombo' '$MDIR/droid_f.omhl'")"
[ "$FSB_F" = "OK" ] || { echo "FAIL: forged self-escalation was not bounded cleanly to Base (got '$FSB_F')" >&2; exit 1; }
RF_LINE="$(grep -v '^#' "$LAB/rf/state.tsv")"
RF_LANE="$(printf '%s\n' "$RF_LINE" | awk -F'\t' '{print $2}')"
RF_UB="$(printf '%s\n' "$RF_LINE" | awk -F'\t' '{print $3}')"
[ "$RF_LANE" = "1" ] && [ "$RF_UB" = "0" ] || { echo "FAIL: forged self-escalation escalated to lane=$RF_LANE ub=$RF_UB" >&2; exit 1; }

# Also verify adapter rejects an Express (lane=2, turing_ub=1000000) OMHLV1 lease fail-closed (rc=75)!
"$HALO_BIN" lease-mint "$LAB/hot.key" "$DROIDF_PUB" 1000000 0 "$((NOW_S - 60))" "$((NOW_S + 3600))" "$LAB/rf/express_lease.omhl"
set +e
"$LAB/halo-adapter" check-omhl "$HOT_PUB" "$DROIDF_PUB" "$LAB/rf/express_lease.omhl" >/dev/null 2>&1
RC_OMHL_EXP=$?
set -e
[ "$RC_OMHL_EXP" -eq 75 ] || { echo "FAIL: adapter accepted Express OMHLV1 lease (expected rc=75 got $RC_OMHL_EXP)" >&2; exit 1; }
echo "NEG_CTRL PASS (f): stale grant (rc=61), wrong-realm (rc=64), Express grant (rc=61), Express OMHLV1 (rc=75) refused; live omrc_flag=1/delta_ub=1e12 bounded to Base (lane=1, ub=0)"

echo "=== [9/9] Case (g): Full Independent 3-Way Reconciliation (Mac + Spark) & 1-Byte Tamper Controls ==="
# Gather Party 1 (Owner) + Party 2 (Broker) artifacts from Mac and Party 3 (Spark Issuer + Exit) artifacts for Realm 42001
if [ "$MAC_READY" = "1" ]; then
  timeout 15 scp -q -o BatchMode=yes \
    "$MAC_HOST:$MAC_LAB/occ1.omgr" \
    "$MAC_HOST:$MAC_LAB/droid1.ompr" \
    "$MAC_HOST:$MAC_LAB/jrn1.ombo" \
    "$MAC_HOST:$MAC_LAB/droid1.omhl" \
    "$MAC_HOST:$MAC_LAB/droid1.omcr" \
    "$LAB/r1/"
  timeout 15 scp -q -o BatchMode=yes \
    "$LAB/r1/state.tsv" \
    "$LAB/r1/state.tsv.nonces" \
    "$ISSUER_OMCR" \
    "$MAC_HOST:$MAC_LAB/"
  mv "$LAB/r1/droid1.omcr" "$LAB/r1/broker_droid1.omcr"
  MAC_REC_OUT="$(mac_run "'$MDIR/reconcile3' '$OWNER_PUB' '$HOT_PUB' '$SRV_PUB' 42001 '$MDIR/occ1.omgr' '$MDIR/droid1.ompr' '$MDIR/jrn1.ombo' '$MDIR/droid1.omhl' '$MDIR/droid1.omcr' '$MDIR/state.tsv' '$MDIR/state.tsv.nonces' '$MDIR/${DROID1_PUB}.omcr'")"
  echo "Mac reconcile3:   $MAC_REC_OUT"
  printf '%s\n' "$MAC_REC_OUT" | grep -q '^RECONCILE3_OK realm=42001 occ=1001 leases=1 consumed_nonces=1 lane=1 quota_mib=5120 bytes=' || {
    echo "FAIL: Mac reconcile3 output mismatch" >&2; exit 1;
  }
else
  cp "$LAB/occ1.omgr" "$LAB/droid1.ompr" "$LAB/jrn1.ombo" "$LAB/droid1.omhl" "$LAB/r1/"
  cp "$LAB/droid1.omcr" "$LAB/r1/broker_droid1.omcr"
fi

SPK_REC_OUT="$("$LAB/reconcile3" "$OWNER_PUB" "$HOT_PUB" "$SRV_PUB" 42001 \
  "$LAB/r1/occ1.omgr" "$LAB/r1/droid1.ompr" "$LAB/r1/jrn1.ombo" "$LAB/r1/droid1.omhl" "$LAB/r1/broker_droid1.omcr" \
  "$LAB/r1/state.tsv" "$LAB/r1/state.tsv.nonces" "$ISSUER_OMCR")"
echo "Spark reconcile3: $SPK_REC_OUT"
printf '%s\n' "$SPK_REC_OUT" | grep -q '^RECONCILE3_OK realm=42001 occ=1001 leases=1 consumed_nonces=1 lane=1 quota_mib=5120 bytes=' || {
  echo "FAIL: Spark reconcile3 output mismatch" >&2; exit 1;
}

# 4 x 1-byte tamper negative controls on reconcile3 (deterministic XOR 0xff, MUST ALL fail closed!)
flip_byte_d() {
  local f="$1" off="$2" oh nd
  oh="$(od -An -tx1 -j "$off" -N 1 "$f" | tr -d ' \n')"
  nd=$(( 0x$oh ^ 0xff ))
  printf "\\$(printf '%03o' "$nd")" | dd of="$f" bs=1 seek="$off" count=1 conv=notrunc 2>/dev/null
}
cp "$ISSUER_OMCR" "$LAB/r1/tamp_issuer.omcr"
flip_byte_d "$LAB/r1/tamp_issuer.omcr" 80
cp "$LAB/r1/jrn1.ombo" "$LAB/r1/tamp_jrn.ombo"
flip_byte_d "$LAB/r1/tamp_jrn.ombo" 100
cp "$LAB/r1/state.tsv" "$LAB/r1/tamp_state.tsv"
printf '%s\t1\t0\t0\t0\t%s\t%s\n' "$DROID2_PUB" "$NOW_S" "$((NOW_S + 3600))" >> "$LAB/r1/tamp_state.tsv"
cp "$LAB/r1/droid1.omhl" "$LAB/r1/tamp_omhl.omhl"
flip_byte_d "$LAB/r1/tamp_omhl.omhl" 90

set +e
"$LAB/reconcile3" "$OWNER_PUB" "$HOT_PUB" "$SRV_PUB" 42001 "$LAB/r1/occ1.omgr" "$LAB/r1/droid1.ompr" "$LAB/r1/jrn1.ombo" "$LAB/r1/droid1.omhl" "$LAB/r1/broker_droid1.omcr" "$LAB/r1/state.tsv" "$LAB/r1/state.tsv.nonces" "$LAB/r1/tamp_issuer.omcr" >/dev/null 2>&1
RC_T_IOMCR=$?
"$LAB/reconcile3" "$OWNER_PUB" "$HOT_PUB" "$SRV_PUB" 42001 "$LAB/r1/occ1.omgr" "$LAB/r1/droid1.ompr" "$LAB/r1/tamp_jrn.ombo" "$LAB/r1/droid1.omhl" "$LAB/r1/broker_droid1.omcr" "$LAB/r1/state.tsv" "$LAB/r1/state.tsv.nonces" "$ISSUER_OMCR" >/dev/null 2>&1
RC_T_JRN=$?
"$LAB/reconcile3" "$OWNER_PUB" "$HOT_PUB" "$SRV_PUB" 42001 "$LAB/r1/occ1.omgr" "$LAB/r1/droid1.ompr" "$LAB/r1/jrn1.ombo" "$LAB/r1/droid1.omhl" "$LAB/r1/broker_droid1.omcr" "$LAB/r1/tamp_state.tsv" "$LAB/r1/state.tsv.nonces" "$ISSUER_OMCR" >/dev/null 2>&1
RC_T_STATE=$?
"$LAB/reconcile3" "$OWNER_PUB" "$HOT_PUB" "$SRV_PUB" 42001 "$LAB/r1/occ1.omgr" "$LAB/r1/droid1.ompr" "$LAB/r1/jrn1.ombo" "$LAB/r1/tamp_omhl.omhl" "$LAB/r1/broker_droid1.omcr" "$LAB/r1/state.tsv" "$LAB/r1/state.tsv.nonces" "$ISSUER_OMCR" >/dev/null 2>&1
RC_T_OMHL=$?
set -e
[ "$RC_T_IOMCR" -eq 33 ] || { echo "FAIL: tampered issuer OMHC01 expected rc=33 got $RC_T_IOMCR" >&2; exit 1; }
[ "$RC_T_JRN" -eq 21 ] || { echo "FAIL: tampered broker OMBO01 expected rc=21 got $RC_T_JRN" >&2; exit 1; }
[ "$RC_T_STATE" -eq 31 ] || { echo "FAIL: extra lease in issuer state.tsv expected rc=31 got $RC_T_STATE" >&2; exit 1; }
[ "$RC_T_OMHL" -eq 22 ] || { echo "FAIL: tampered OMHLV1 expected rc=22 got $RC_T_OMHL" >&2; exit 1; }
echo "NEG_CTRL PASS (g): 1-byte tampered issuer OMHC01 (rc=33), broker OMBO01 (rc=21), extra lease state.tsv (rc=31), tampered OMHLV1 (rc=22) ALL failed closed"

echo "=== Gate D Reconciled SHA-256 Artifact Digests (Realm 42001, Occ 1001) ==="
sha256sum \
  "$LAB/r1/droid1.ompr" \
  "$LAB/r1/occ1.omgr" \
  "$LAB/r1/jrn1.ombo" \
  "$LAB/r1/droid1.omhl" \
  "$LAB/r1/broker_droid1.omcr" \
  "$ISSUER_OMCR" \
  "$LAB/r1/state.tsv" \
  "$LAB/r1/state.tsv.nonces" | sed "s|$LAB/r1/||g; s|$LAB/r1/rcpt_dir/||g"

echo "PASS GATE_D_E2E (dual_host=$MAC_READY, cases=a..g, inspector=4/4 CLEAN, reconcile3_neg_controls=4/4)"
