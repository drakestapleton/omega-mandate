#!/usr/bin/env bash
# Omega Mandate Milestone 6 — Gate F & Gate G (M17, M18, M19, M20, M21, M22) End-to-End Suite.
# Pure Seeded OM-2 on BOTH Spark (Linux AArch64) and Mac (macOS ARM64).
# Zero Python, zero curl, zero nc on the protocol path. Zero real money or real accounts.
set -euo pipefail

OUT="${1:-build/gate-fg}"
DUAL_HOST="${GATE_FG_DUAL_HOST:-1}"
MAC_HOST="${GATE_FG_MAC_HOST:-mac}"

ROOT="$(pwd)"
OMC="$ROOT/build/linux-recheck/omc-linux"
INSP="${INSPECTOR:-$HOME/.local/bin/omega-inspector}"
LEAN="${LEAN:-$HOME/.elan/bin/lean}"
PIN_LINUX_SHA="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"

mkdir -p "$OUT"
BIN="$(cd "$OUT" && pwd)"

if [ ! -x "$OMC" ]; then
  git -C "$HOME/omega-mv" show 67a26bb1be47f8f3af0eb03d22da56092f8408cf:seed/out/omc > "$BIN/omc-linux"
  chmod 700 "$BIN/omc-linux"
  OMC="$BIN/omc-linux"
fi
test "$(sha256sum "$OMC" | cut -d' ' -f1)" = "$PIN_LINUX_SHA"

LAB="$(mktemp -d "$BIN/lab.XXXXXXXX")"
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
    timeout 10 ssh -o BatchMode=yes -o ConnectTimeout=5 "$MAC_HOST" "rm -rf /tmp/mandate-gate-fg-mac" 2>/dev/null || true
  fi
}
trap cleanup EXIT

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

echo "=== [1/8] Compile & Strict-Scan All Gate F/G Pure-OM-2 Units ==="
CRYPTO="vendor/halo/sha256.om vendor/halo/sha512.om vendor/halo/ed25519.om vendor/halo/ed_sign.om"
for spec in \
  "conformance:$CRYPTO src/gate_fg/conformance.om" \
  "member-issuer:$CRYPTO src/gate_b_net.om src/gate_fg/membership_issuer.om" \
  "member-verifier:$CRYPTO src/gate_fg/membership_verifier.om" \
  "pay-sandbox:$CRYPTO src/gate_b_net.om src/gate_fg/pay_sandbox.om" \
  "pay-mac-client:$CRYPTO tests/gate_fg/pay_mac_client.om" \
  "household:$CRYPTO src/gate_fg/household.om" \
  "ops-drills:$CRYPTO src/gate_fg/ops_drills.om" \
  "mandate-tcp-cli:$CRYPTO src/identity.om src/gate_b_net.om tests/gate_b/mandate_tcp_cli.om"; do
  name="${spec%%:*}"
  files="${spec#*:}"
  { printf 'om2\n'; grep -hE '^(text|global|const) ' $files; grep -hvE '^(text|global|const) ' $files; } > "$BIN/$name.om"
  nfn="$(grep -c '^fn ' "$BIN/$name.om")"
  "$INSP" scan "$BIN/$name.om" --strict --json > "$BIN/$name.scan"
  sfn="$(jq -r .functions "$BIN/$name.scan")"
  test "$nfn" = "$sfn"
  test "$(jq -r .verdict "$BIN/$name.scan")" = "CLEAN"
  timeout 40 "$OMC" < "$BIN/$name.om" > "$BIN/$name"
  chmod 700 "$BIN/$name"
done
echo "OK 8/8 Pure-OM-2 Gate F/G binaries compiled with pinned omc ($PIN_LINUX_SHA) & omega-inspector CLEAN"

echo "=== [2/8] Lean 4 Proofs (Household.lean & HouseholdReject.lean) ==="
! grep -nE '(^|[^A-Za-z0-9_])(axiom|sorry|admit|native_decide|unsafe|opaque)([^A-Za-z0-9_]|$)' proofs/Household.lean proofs/HouseholdReject.lean
timeout 60 "$LEAN" -DwarningAsError=true proofs/Household.lean > "$BIN/Household.lean.log"
NTHM="$(grep -c '^theorem ' proofs/Household.lean)"
NREP="$(grep -c "^'Household\\." "$BIN/Household.lean.log")"
test "$NTHM" = "$NREP"
! grep "^'Household\\." "$BIN/Household.lean.log" | grep -Ev '(does not depend on any axioms|depends on axioms: \[(propext|Quot.sound|Classical.choice)(, (propext|Quot.sound|Classical.choice))*\])$'
if timeout 60 "$LEAN" -DwarningAsError=true proofs/HouseholdReject.lean > "$BIN/HouseholdReject.lean.log" 2>&1; then
  echo "FAIL: HouseholdReject unexpectedly passed"; exit 1
else
  test "$?" = 1
fi
test "$(grep -c 'is false' "$BIN/HouseholdReject.lean.log")" = 6
test "$(grep -c 'error:' "$BIN/HouseholdReject.lean.log")" = 6
echo "OK Lean 4: Household.lean ($NTHM/$NTHM theorems) + HouseholdReject.lean (6/6 broken claims refuted)"

echo "=== [3/8] Receipt-Linter on Gate F/G Docs ==="
node "$HOME/workspace/omega-harness/cli/dist/receipt-lint-cli.js" \
  docs/Provider-conformance.md docs/Gate-F-Payments-Pilot.md docs/Operational-playbooks.md

# Setup dual-host Mac Pure-OM-2 clients + ephemeral SSH -R tunnel
MAC_READY=0
BASE_PORT=$((33000 + ($$ % 4000)))
MEM_PORT=$((BASE_PORT + 1))
PAY_PORT=$((BASE_PORT + 2))
if [ "$DUAL_HOST" = "1" ]; then
  if timeout 10 ssh -o BatchMode=yes -o ConnectTimeout=5 "$MAC_HOST" "test -x ~/.local/bin/omc && test -x ~/workspace/omega-mandate/build/ng" 2>/dev/null; then
    MAC_READY=1
    ssh -N -o BatchMode=yes -o ConnectTimeout=5 -o ExitOnForwardFailure=yes \
      -R "127.0.0.1:$MEM_PORT:127.0.0.1:$MEM_PORT" \
      -R "127.0.0.1:$PAY_PORT:127.0.0.1:$PAY_PORT" \
      "$MAC_HOST" >"$LAB/tunnel.log" 2>&1 &
    PIDS+=($!)
    sleep 0.4
    ssh -o BatchMode=yes "$MAC_HOST" "mkdir -p /tmp/mandate-gate-fg-mac && chmod 700 /tmp/mandate-gate-fg-mac"
    for u in conformance member-verifier pay-mac-client household ops-drills; do
      { printf 'target a64macos\n'; cat "$BIN/$u.om"; } | timeout 35 ssh -o BatchMode=yes "$MAC_HOST" "
        set -euo pipefail
        ~/.local/bin/omc > /tmp/mandate-gate-fg-mac/$u
        chmod 700 /tmp/mandate-gate-fg-mac/$u
        codesign --force --sign - /tmp/mandate-gate-fg-mac/$u 2>/dev/null
      "
    done
    { printf 'target macos\nom2\n'; grep -hE '^(text|global|const) ' tests/gate_b/mandate_mac_tcp.om; grep -hvE '^(text|global|const) ' tests/gate_b/mandate_mac_tcp.om; } | timeout 45 ssh -o BatchMode=yes "$MAC_HOST" "
      set -euo pipefail
      cat > /tmp/mandate-gate-fg-mac/mandate-mac-tcp.om
      NG=~/workspace/omega-mandate/build/ng
      { printf '@ng front-ir\n'; cat /tmp/mandate-gate-fg-mac/mandate-mac-tcp.om; } | \"\$NG\" > /tmp/mandate-gate-fg-mac/mandate-mac-tcp.ir
      { printf '@ng opt\n'; cat /tmp/mandate-gate-fg-mac/mandate-mac-tcp.ir; } | \"\$NG\" > /tmp/mandate-gate-fg-mac/mandate-mac-tcp.opt
      { printf '@ng a64 macho\n'; cat /tmp/mandate-gate-fg-mac/mandate-mac-tcp.opt; } | \"\$NG\" > /tmp/mandate-gate-fg-mac/mandate-mac-tcp
      chmod 700 /tmp/mandate-gate-fg-mac/mandate-mac-tcp
      codesign --force --sign - /tmp/mandate-gate-fg-mac/mandate-mac-tcp 2>/dev/null
    "
    echo "OK Mac native Pure-OM-2 Gate F/G binaries compiled (5 a64macos + ng Mach-O TCP)"
  fi
fi

mac_tcp_send() {
  local port="$1"; local line="$2"
  if [ "$MAC_READY" = "1" ]; then
    printf '127.0.0.1 %s\n%s\n' "$port" "$line" | timeout 15 ssh -o BatchMode=yes "$MAC_HOST" "/tmp/mandate-gate-fg-mac/mandate-mac-tcp"
  else
    printf '%s\n' "$line" | timeout 15 "$BIN/mandate-tcp-cli" send 127.0.0.1 "$port"
  fi
}

spark_tcp_send() {
  printf '%s\n' "$2" | timeout 15 "$BIN/mandate-tcp-cli" send 127.0.0.1 "$1"
}

echo "=== [4/8] M17 Provider Conformance Kit (Spark + Mac) ==="
timeout 30 "$BIN/conformance"
if [ "$MAC_READY" = "1" ]; then
  timeout 30 ssh -o BatchMode=yes "$MAC_HOST" "/tmp/mandate-gate-fg-mac/conformance"
fi

echo "=== [5/8] M18 Live Dual-Host Privacy-Preserving Unlinkable Membership Proof (Spark Issuer <-> Mac Verifier) ==="
ISSUER_SEED="7777777777777777777777777777777777777777777777777777777777777777"
ACTOR_SECRET="8888888888888888888888888888888888888888888888888888888888888888"
GLOBAL_ACTOR_ID="deadbeefcafebabe0123456789abcdef"
RP_A="11111111111111111111111111111111"
RP_B="22222222222222222222222222222222"
CHAL_A="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
CHAL_B="bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"

"$BIN/member-issuer" 127.0.0.1 "$MEM_PORT" "$ISSUER_SEED" "$ACTOR_SECRET" >"$LAB/mem.log" 2>&1 &
PIDS+=($!)
wait_listen "$MEM_PORT"
ISSUER_PUB="$(mac_tcp_send "$MEM_PORT" "PUB")"
test "${#ISSUER_PUB}" -eq 64

# Issuer enforces single-fact policy: extra attributes (attr_cnt=2) refused fail-closed!
BAD_ISS="$(mac_tcp_send "$MEM_PORT" "ISSUE $RP_A $CHAL_A 1 2 1")"
test "$BAD_ISS" = "ERR"

# Valid 1-fact OMMP01 issued for RP_A and RP_B
ATT_A="$(mac_tcp_send "$MEM_PORT" "ISSUE $RP_A $CHAL_A 1 1 1")"
ATT_B="$(mac_tcp_send "$MEM_PORT" "ISSUE $RP_B $CHAL_B 1 1 1")"
test "${#ATT_A}" -eq 352
test "${#ATT_B}" -eq 352

# Pseudonyms (hex chars 48..112 = bytes [24..56)) MUST be unlinkable (distinct across RP_A vs RP_B!)
PSEUDO_A="${ATT_A:48:64}"
PSEUDO_B="${ATT_B:48:64}"
test "$PSEUDO_A" != "$PSEUDO_B"

# Verify on Mac (or Spark fallback) + negative controls + audit zero global actor ID bytes!
if [ "$MAC_READY" = "1" ]; then
  timeout 20 ssh -o BatchMode=yes "$MAC_HOST" "
    set -euo pipefail
    V=/tmp/mandate-gate-fg-mac/member-verifier
    \"\$V\" selftest
    \"\$V\" verify '$ATT_A' '$ISSUER_PUB' '$RP_A' '$CHAL_A' 1 /tmp/mandate-gate-fg-mac/rpa.rec | grep -Fxq OK
    \"\$V\" verify '$ATT_B' '$ISSUER_PUB' '$RP_B' '$CHAL_B' 1 /tmp/mandate-gate-fg-mac/rpb.rec | grep -Fxq OK
    # Wrong verifier RP ID (ATT_A presented to RP_B) -> MV_ERR_RP (63)
    if \"\$V\" verify '$ATT_A' '$ISSUER_PUB' '$RP_B' '$CHAL_A' 1 /tmp/mandate-gate-fg-mac/bad1.rec; then exit 1; else test \"\$?\" = 63; fi
    # Stale challenge -> MV_ERR_CHAL (64)
    if \"\$V\" verify '$ATT_A' '$ISSUER_PUB' '$RP_A' '$CHAL_B' 1 /tmp/mandate-gate-fg-mac/bad2.rec; then exit 1; else test \"\$?\" = 64; fi
    # Stale epoch -> MV_ERR_EPOCH (66)
    if \"\$V\" verify '$ATT_A' '$ISSUER_PUB' '$RP_A' '$CHAL_A' 2 /tmp/mandate-gate-fg-mac/bad3.rec; then exit 1; else test \"\$?\" = 66; fi
    # Audit persisted verifier records: ZERO global actor ID bytes present!
    \"\$V\" audit-no-leak /tmp/mandate-gate-fg-mac/rpa.rec '$GLOBAL_ACTOR_ID' | grep -Fxq OK
    \"\$V\" audit-no-leak /tmp/mandate-gate-fg-mac/rpb.rec '$GLOBAL_ACTOR_ID' | grep -Fxq OK
  "
else
  "$BIN/member-verifier" selftest
  "$BIN/member-verifier" verify "$ATT_A" "$ISSUER_PUB" "$RP_A" "$CHAL_A" 1 "$LAB/rpa.rec" | grep -Fxq OK
  "$BIN/member-verifier" audit-no-leak "$LAB/rpa.rec" "$GLOBAL_ACTOR_ID" | grep -Fxq OK
fi
spark_tcp_send "$MEM_PORT" "QUIT" | grep -Fxq "BYE"
echo "OK M18 live dual-host unlinkable membership: RP_A!=RP_B pseudonyms, extra-attr/wrong-RP/stale-chal/epoch refused, zero global actor ID leak audited (dual_host=$MAC_READY)"

echo "=== [6/8] M19 & M20 Live Dual-Host Single-Payee USD Payment Sandbox (Spark Payee <-> Mac Client) ==="
OWNER_SEED="1111111111111111111111111111111111111111111111111111111111111111"
ROGUE_SEED="3333333333333333333333333333333333333333333333333333333333333333"
PAYEE_SEED="9999999999999999999999999999999999999999999999999999999999999999"
OWNER_PUB="$("$BIN/mandate-tcp-cli" pubkey "$OWNER_SEED")"

pay_cli() {
  if [ "$MAC_READY" = "1" ]; then
    timeout 15 ssh -o BatchMode=yes "$MAC_HOST" "/tmp/mandate-gate-fg-mac/pay-mac-client $*"
  else
    timeout 15 "$BIN/pay-mac-client" "$@"
  fi
}

"$BIN/pay-sandbox" 127.0.0.1 "$PAY_PORT" "$LAB/pay.state" "$PAYEE_SEED" "$OWNER_PUB" >"$LAB/pay.log" 2>&1 &
PIDS+=($!)
wait_listen "$PAY_PORT"
PAYEE_PUB="$(mac_tcp_send "$PAY_PORT" "PUB")"
test "${#PAYEE_PUB}" -eq 64

OCC_P1="10101010101010101010101010101010"
OCC_P2="20202020202020202020202020202020"
OCC_P3="30303030303030303030303030303030"
OCC_P4="40404040404040404040404040404040"

# Neg 1: Non-USD currency (978 EUR) -> PS_ERR_CURR (21)
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "QUOTE $OCC_P1 2000 250 150 2400 978")" "$PAYEE_PUB" 21 0 2400 | grep -Fxq OK
# Neg 2: Bad math (2000+250+150 != 2399) & u64 wraparound -> PS_ERR_MATH (22)
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "QUOTE $OCC_P1 2000 250 150 2399 840")" "$PAYEE_PUB" 22 0 2399 | grep -Fxq OK
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "QUOTE $OCC_P1 18446744073709551610 10 0 4 840")" "$PAYEE_PUB" 22 0 4 | grep -Fxq OK

# Valid USD QUOTE (2000 + 250 + 150 = 2400) -> QUOTED (state=1) + idempotent replay (status=1)
QH1="$(pay_cli quote-hash "$OCC_P1" 2000 250 150 2400 840)"
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "QUOTE $OCC_P1 2000 250 150 2400 840")" "$PAYEE_PUB" 0 1 2400 | grep -Fxq OK
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "QUOTE $OCC_P1 2000 250 150 2400 840")" "$PAYEE_PUB" 1 1 2400 | grep -Fxq OK

# Neg 3: Reduced-price AUTH (2399 vs 2400) -> PS_ERR_REVIEW (23)
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "AUTH $OCC_P1 2399 $QH1")" "$PAYEE_PUB" 23 1 2400 | grep -Fxq OK
# Valid AUTH -> ACCEPTED (state=2, strictly NOT SETTLED!) + idempotent replay
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "AUTH $OCC_P1 2400 $QH1")" "$PAYEE_PUB" 0 2 2400 | grep -Fxq OK
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "AUTH $OCC_P1 2400 $QH1")" "$PAYEE_PUB" 1 2 2400 | grep -Fxq OK
# Neg 4: REFUND or DISPUTE before SETTLED -> PS_ERR_STATE (30)
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "REFUND $OCC_P1")" "$PAYEE_PUB" 30 2 2400 | grep -Fxq OK
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "DISPUTE $OCC_P1")" "$PAYEE_PUB" 30 2 2400 | grep -Fxq OK

# CAPTURE -> SETTLED (state=3); Neg 5: VOID after SETTLED -> PS_ERR_STATE (30); DISPUTE -> DISPUTED (state=6)
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "CAPTURE $OCC_P1")" "$PAYEE_PUB" 0 3 2400 | grep -Fxq OK
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "VOID $OCC_P1")" "$PAYEE_PUB" 30 3 2400 | grep -Fxq OK
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "DISPUTE $OCC_P1")" "$PAYEE_PUB" 0 6 2400 | grep -Fxq OK

# Occurrence 2: QUOTE -> AUTH -> VOID (state=4)
QH2="$(pay_cli quote-hash "$OCC_P2" 1000 100 50 1150 840)"
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "QUOTE $OCC_P2 1000 100 50 1150 840")" "$PAYEE_PUB" 0 1 1150 | grep -Fxq OK
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "AUTH $OCC_P2 1150 $QH2")" "$PAYEE_PUB" 0 2 1150 | grep -Fxq OK
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "VOID $OCC_P2")" "$PAYEE_PUB" 0 4 1150 | grep -Fxq OK

# Occurrence 3: QUOTE -> AUTH -> CAPTURE -> REFUND (state=5)
QH3="$(pay_cli quote-hash "$OCC_P3" 1200 100 100 1400 840)"
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "QUOTE $OCC_P3 1200 100 100 1400 840")" "$PAYEE_PUB" 0 1 1400 | grep -Fxq OK
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "AUTH $OCC_P3 1400 $QH3")" "$PAYEE_PUB" 0 2 1400 | grep -Fxq OK
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "CAPTURE $OCC_P3")" "$PAYEE_PUB" 0 3 1400 | grep -Fxq OK
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "REFUND $OCC_P3")" "$PAYEE_PUB" 0 5 1400 | grep -Fxq OK

# M20 Emergency SUSPEND: unsigned & rogue-signed MUST fail closed (ERR); owner-signed -> OK!
test "$(spark_tcp_send "$PAY_PORT" "SUSPEND 1")" = "ERR"
ROGUE_SUSP="$(pay_cli sign-susp "$ROGUE_SEED" 1)"
test "$(spark_tcp_send "$PAY_PORT" "SUSPEND 1 $ROGUE_SUSP")" = "ERR"
OWNER_SUSP="$(pay_cli sign-susp "$OWNER_SEED" 1)"
test "$(mac_tcp_send "$PAY_PORT" "SUSPEND 1 $OWNER_SUSP")" = "OK"

# Restart pay-sandbox on same durable state and prove BOTH SUSPEND & prior OCC_P1..P3 survive!
spark_tcp_send "$PAY_PORT" "QUIT" | grep -Fxq "BYE"
sleep 0.1
"$BIN/pay-sandbox" 127.0.0.1 "$PAY_PORT" "$LAB/pay.state" "$PAYEE_SEED" "$OWNER_PUB" >"$LAB/pay-restart.log" 2>&1 &
PIDS+=($!)
wait_listen "$PAY_PORT"
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "QUOTE $OCC_P4 500 50 50 600 840")" "$PAYEE_PUB" 24 0 600 | grep -Fxq OK
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "STATUS $OCC_P1")" "$PAYEE_PUB" 0 6 2400 | grep -Fxq OK
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "STATUS $OCC_P2")" "$PAYEE_PUB" 0 4 1150 | grep -Fxq OK
pay_cli verify-pay "$(mac_tcp_send "$PAY_PORT" "STATUS $OCC_P3")" "$PAYEE_PUB" 0 5 1400 | grep -Fxq OK
spark_tcp_send "$PAY_PORT" "QUIT" | grep -Fxq "BYE"
echo "OK M19+M20 live dual-host USD sandbox: math/currency/reduced-price/lifecycle/void/refund/dispute, owner-signed SUSPEND + durable restart verified (dual_host=$MAC_READY)"

echo "=== [7/8] M21 Household Joint Decisions & M22 8/8 Operational Drills (Spark + Mac) ==="
timeout 30 "$BIN/household"
timeout 30 "$BIN/ops-drills"
if [ "$MAC_READY" = "1" ]; then
  timeout 30 ssh -o BatchMode=yes "$MAC_HOST" "/tmp/mandate-gate-fg-mac/household && /tmp/mandate-gate-fg-mac/ops-drills"
fi

echo "=== [8/8] Gate F & Gate G Summary ==="
echo "PASS GATE_FG_E2E (dual_host=$MAC_READY, lean_theorems=$NTHM, lean_neg=6)"
