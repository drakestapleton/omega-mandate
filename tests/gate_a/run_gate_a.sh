#!/usr/bin/env bash
# Omega Mandate Milestone 7 — Gate A (M03, M23, M24) End-to-End Suite.
# Pure Seeded OM-2 on BOTH Spark (Linux AArch64) and Mac (macOS ARM64).
# Exercises:
#   - M03: Sealed unseen corpus (>=16 cases, 22 cases across 10 categories) + tampered-corpus negative control
#   - M23: Static/runtime AppKit accessibility, WCAG 2.1 AA contrast, & owner copy audit + 3 negative controls
#   - M24: Ed25519 OMREL01 release provenance, clean-dir restore drill, OMWDR01 withdrawal drill, + 4 negative controls
#   - Receipt-linter on both Gate A docs (0 errors, 0 warnings)
#   - Dual-host verification on BOTH Spark Linux and Mac arm64
set -euo pipefail

OUT="${1:-build/gate-a}"
DUAL_HOST="${GATE_A_DUAL_HOST:-1}"
MAC_HOST="${GATE_A_MAC_HOST:-mac}"

ROOT="$(pwd)"
OMC="$ROOT/build/linux-recheck/omc-linux"
INSP="${INSPECTOR:-$HOME/.local/bin/omega-inspector}"
PIN_LINUX_SHA="34d611ca0415eab1728d3234911d90e74af17ba9ab0c581d559f48274d7ca6d3"
PIN_MAC_SHA="31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72"

mkdir -p "$OUT"
BIN="$(cd "$OUT" && pwd)"

if [ ! -x "$OMC" ]; then
  git -C "$HOME/omega-mv" show 6c562dd1f7ab01fd9a2638e74a7330ec4c941ad8:seed/out/omc > "$BIN/omc-linux"
  chmod 700 "$BIN/omc-linux"
  OMC="$BIN/omc-linux"
fi
test "$(sha256sum "$OMC" | cut -d' ' -f1)" = "$PIN_LINUX_SHA"

LAB="$(mktemp -d "$BIN/lab.XXXXXXXX")"
chmod 700 "$LAB"
cleanup() {
  set +e
  rm -rf "$LAB"
  if [ "$DUAL_HOST" = "1" ]; then
    timeout 10 ssh -o BatchMode=yes -o ConnectTimeout=5 "$MAC_HOST" "rm -rf /tmp/mandate-gate-a-mac" 2>/dev/null || true
  fi
}
trap cleanup EXIT

echo "=== [1/6] Compile & Strict-Scan All Gate A Pure-OM-2 Units (Spark Linux) ==="
ENGINE="src/schema.om baseline/src/action.om src/terms.om src/authority.om vendor/halo/sha256.om vendor/halo/sha512.om vendor/halo/ed25519.om vendor/halo/halo_enroll_policy.om vendor/halo/halo_science_shard.om src/bytes.om src/profile.om src/attestations.om src/verify.om src/effect.om src/dispatch.om"
CRYPTO="vendor/halo/sha256.om vendor/halo/sha512.om vendor/halo/ed25519.om vendor/halo/ed_sign.om"

for spec in \
  "unseen-scorer:$ENGINE src/gate_a/unseen_scorer.om" \
  "a11y-audit:src/gate_a/a11y_audit.om" \
  "release-prov:$CRYPTO src/gate_a/release_prov.om"; do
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
echo "OK 3/3 Pure-OM-2 Gate A binaries compiled with pinned omc ($PIN_LINUX_SHA) & omega-inspector CLEAN"

echo "=== [2/6] M03: Sealed Unseen Reference Suite (Spark Linux) ==="
sha256sum -c tests/unseen/corpus.sha256
M03_OUT="$(timeout 30 "$BIN/unseen-scorer" tests/unseen/corpus.tsv tests/unseen/corpus.sha256)"
printf '%s\n' "$M03_OUT"
printf '%s\n' "$M03_OUT" | grep -q '^SEALED_CORPUS_SHA256 PASS '
printf '%s\n' "$M03_OUT" | grep -q '^UNSEEN_SCORE 22/22 PASS$'

# M03 negative control: 1-byte tampered corpus must fail sealed SHA-256 check
sed 's/2250/2251/' tests/unseen/corpus.tsv > "$LAB/tampered_corpus.tsv"
set +e
M03_NEG="$(timeout 30 "$BIN/unseen-scorer" "$LAB/tampered_corpus.tsv" tests/unseen/corpus.sha256)"
M03_NEG_RC=$?
set -e
test "$M03_NEG_RC" -ne 0
printf '%s\n' "$M03_NEG" | grep -q '^SEALED_CORPUS_SHA256 FAIL MISMATCH$'
echo "OK M03 Negative Control: tampered unseen corpus rejected (rc=$M03_NEG_RC)"

echo "=== [3/6] M23: Automated Accessibility & Owner-Comprehension Audit (Spark Linux) ==="
bash tests/gate_a/run_a11y_check.sh "$OUT"

echo "=== [4/6] M24: Release Provenance, Clean Restore & Withdrawal Drills (Spark Linux) ==="
run_m24_suite() {
  local rp_bin="$1"
  local workdir="$2"
  local label="$3"

  # Synthetic test-only Ed25519 seeds (NEVER real keys)
  local REL_SEED="a1a2a3a4a5a6a7a8b1b2b3b4b5b6b7b8c1c2c3c4c5c6c7c8d1d2d3d4d5d6d7d8"
  local ROGUE_SEED="1112131415161718212223242526272831323334353637384142434445464748"
  local REL_PK ROGUE_PK
  REL_PK="$(timeout 20 "$rp_bin" pubkey "$REL_SEED")"
  ROGUE_PK="$(timeout 20 "$rp_bin" pubkey "$ROGUE_SEED")"
  test "${#REL_PK}" = 64
  test "${#ROGUE_PK}" = 64
  test "$REL_PK" != "$ROGUE_PK"

  # Stage isolated clean restore directory with release artifacts
  local rdir="$workdir/restore-clean"
  mkdir -p "$rdir/bin" "$rdir/docs"
  cp "$BIN/unseen-scorer" "$rdir/bin/unseen-scorer"
  cp "$BIN/a11y-audit" "$rdir/bin/a11y-audit"
  cp "$BIN/release-prov" "$rdir/bin/release-prov"
  cp tests/unseen/corpus.tsv "$rdir/docs/corpus.tsv"
  cp NOTICE.md "$rdir/docs/NOTICE.md"

  local GIT_SHA PROOF_SHA LIC_SHA H1 H2 H3 H4 H5
  GIT_SHA="$(git rev-parse HEAD)"
  PROOF_SHA="$(sha256sum baseline/proof/Mandate.lean baseline/proof/RejectControl.lean proofs/Distributed.lean proofs/Recovery.lean | sha256sum | cut -d' ' -f1)"
  LIC_SHA="$(sha256sum NOTICE.md baseline/ORIGINS.md baseline/licenses/AGPL-3.0.txt vendor/halo/LICENSE vendor/halo/NOTICE | sha256sum | cut -d' ' -f1)"
  H1="$(sha256sum "$rdir/bin/unseen-scorer" | cut -d' ' -f1)"
  H2="$(sha256sum "$rdir/bin/a11y-audit" | cut -d' ' -f1)"
  H3="$(sha256sum "$rdir/bin/release-prov" | cut -d' ' -f1)"
  H4="$(sha256sum "$rdir/docs/corpus.tsv" | cut -d' ' -f1)"
  H5="$(sha256sum "$rdir/docs/NOTICE.md" | cut -d' ' -f1)"

  cat > "$workdir/payload.omrel01" <<EOF
MAGIC=OMREL01
RELEASE_ID=omega-mandate-v0.3.0-gate-a-drill
GIT_COMMIT=$GIT_SHA
COMPILER_PIN_LINUX=$PIN_LINUX_SHA
COMPILER_PIN_MAC=$PIN_MAC_SHA
PROOF_INVENTORY_SHA256=$PROOF_SHA
LICENSE_MANIFEST_SHA256=$LIC_SHA
TARGET=bin/unseen-scorer:$H1
TARGET=bin/a11y-audit:$H2
TARGET=bin/release-prov:$H3
TARGET=docs/corpus.tsv:$H4
TARGET=docs/NOTICE.md:$H5
EOF

  # (a) Sign & verify OMREL01 release manifest
  timeout 20 "$rp_bin" sign-manifest "$REL_SEED" "$workdir/payload.omrel01" > "$workdir/manifest.omrel01"
  local VM_OUT
  VM_OUT="$(timeout 20 "$rp_bin" verify-manifest "$REL_PK" "$workdir/manifest.omrel01")"
  printf '%s\n' "$VM_OUT"
  printf '%s\n' "$VM_OUT" | grep -q '^VERIFY_MANIFEST PASS '

  # (b) Isolated clean-directory restore drill (bit-for-bit SHA-256 verification)
  local VR_OUT
  VR_OUT="$(timeout 20 "$rp_bin" verify-restore "$REL_PK" "$workdir/manifest.omrel01" "$rdir")"
  printf '%s\n' "$VR_OUT"
  printf '%s\n' "$VR_OUT" | grep -q '^VERIFY_RESTORE PASS 5/5 targets bit-exact$'

  # Check status before withdrawal = ACTIVE (rc=0)
  local CS_ACT
  CS_ACT="$(timeout 20 "$rp_bin" check-status "$REL_PK" "$workdir/manifest.omrel01" NONE)"
  printf '%s\n' "$CS_ACT"
  printf '%s\n' "$CS_ACT" | grep -q '^RELEASE_STATUS ACTIVE '

  # (c) Signed release withdrawal drill (OMWDR01) -> check-status MUST fail closed (rc=41)
  timeout 20 "$rp_bin" sign-withdraw "$REL_SEED" "$workdir/manifest.omrel01" "DRILL_EMERGENCY_RECALL" 1 > "$workdir/withdraw.omwdr01"
  local VW_OUT
  VW_OUT="$(timeout 20 "$rp_bin" verify-withdraw "$REL_PK" "$workdir/manifest.omrel01" "$workdir/withdraw.omwdr01")"
  printf '%s\n' "$VW_OUT"
  printf '%s\n' "$VW_OUT" | grep -q '^VERIFY_WITHDRAW PASS '

  set +e
  local CS_WDR CS_WDR_RC
  CS_WDR="$(timeout 20 "$rp_bin" check-status "$REL_PK" "$workdir/manifest.omrel01" "$workdir/withdraw.omwdr01")"
  CS_WDR_RC=$?
  set -e
  test "$CS_WDR_RC" -eq 41
  printf '%s\n' "$CS_WDR" | grep -q '^RELEASE_STATUS WITHDRAWN '
  echo "OK [$label] M24 Withdrawal Drill: withdrawn release failed closed (rc=$CS_WDR_RC)"

  # (d) Negative Control 1: 1-byte tampered manifest rejected
  sed 's/gate-a-drill/gate-a-drilx/' "$workdir/manifest.omrel01" > "$workdir/tampered_manifest.omrel01"
  set +e
  local N1 N1_RC
  N1="$(timeout 20 "$rp_bin" verify-manifest "$REL_PK" "$workdir/tampered_manifest.omrel01")"
  N1_RC=$?
  set -e
  test "$N1_RC" -ne 0
  printf '%s\n' "$N1" | grep -q '^VERIFY_MANIFEST FAIL BAD_SIGNATURE$'
  echo "OK [$label] M24 Neg 1: 1-byte tampered manifest rejected (rc=$N1_RC)"

  # (d) Negative Control 2: rogue signer rejected
  timeout 20 "$rp_bin" sign-manifest "$ROGUE_SEED" "$workdir/payload.omrel01" > "$workdir/rogue_manifest.omrel01"
  set +e
  local N2 N2_RC
  N2="$(timeout 20 "$rp_bin" verify-manifest "$REL_PK" "$workdir/rogue_manifest.omrel01")"
  N2_RC=$?
  set -e
  test "$N2_RC" -ne 0
  printf '%s\n' "$N2" | grep -q '^VERIFY_MANIFEST FAIL ROGUE_SIGNER$'
  echo "OK [$label] M24 Neg 2: rogue signer manifest rejected (rc=$N2_RC)"

  # (d) Negative Control 3: unsigned / forged withdrawal rejected
  grep -v '^SIG_ED25519=' "$workdir/withdraw.omwdr01" > "$workdir/unsigned_withdraw.omwdr01"
  set +e
  local N3 N3_RC
  N3="$(timeout 20 "$rp_bin" verify-withdraw "$REL_PK" "$workdir/manifest.omrel01" "$workdir/unsigned_withdraw.omwdr01")"
  N3_RC=$?
  set -e
  test "$N3_RC" -ne 0
  printf '%s\n' "$N3" | grep -q '^VERIFY_WITHDRAW FAIL$'
  echo "OK [$label] M24 Neg 3: unsigned withdrawal rejected (rc=$N3_RC)"

  # (d) Negative Control 4: rogue-signed withdrawal rejected
  timeout 20 "$rp_bin" sign-withdraw "$ROGUE_SEED" "$workdir/manifest.omrel01" "ROGUE_RECALL" 1 > "$workdir/rogue_withdraw.omwdr01"
  set +e
  local N4 N4_RC
  N4="$(timeout 20 "$rp_bin" verify-withdraw "$REL_PK" "$workdir/manifest.omrel01" "$workdir/rogue_withdraw.omwdr01")"
  N4_RC=$?
  set -e
  test "$N4_RC" -ne 0
  printf '%s\n' "$N4" | grep -q '^VERIFY_WITHDRAW FAIL$'
  echo "OK [$label] M24 Neg 4: rogue-signed withdrawal rejected (rc=$N4_RC)"

  # (d) Negative Control 5: 1-byte tampered restored file rejected
  local rdir_bad="$workdir/restore-tampered"
  cp -r "$rdir" "$rdir_bad"
  printf 'X' >> "$rdir_bad/docs/NOTICE.md"
  set +e
  local N5 N5_RC
  N5="$(timeout 20 "$rp_bin" verify-restore "$REL_PK" "$workdir/manifest.omrel01" "$rdir_bad")"
  N5_RC=$?
  set -e
  test "$N5_RC" -ne 0
  printf '%s\n' "$N5" | grep -q '^VERIFY_RESTORE FAIL TARGET_MISMATCH$'
  echo "OK [$label] M24 Neg 5: tampered restored artifact rejected (rc=$N5_RC)"
}

run_m24_suite "$BIN/release-prov" "$LAB/m24-spark" "Spark-Linux"

echo "=== [5/6] Dual-Host Verification on Mac arm64 (M03 + M23 + M24) ==="
MAC_OK=0
if [ "$DUAL_HOST" = "1" ]; then
  if timeout 10 ssh -o BatchMode=yes -o ConnectTimeout=5 "$MAC_HOST" "test -x \$HOME/.local/bin/omc" 2>/dev/null; then
    timeout 15 ssh -o BatchMode=yes -o ConnectTimeout=5 "$MAC_HOST" "rm -rf /tmp/mandate-gate-a-mac && mkdir -p /tmp/mandate-gate-a-mac/restore/bin /tmp/mandate-gate-a-mac/restore/docs /tmp/mandate-gate-a-mac/mac /tmp/mandate-gate-a-mac/baseline/src /tmp/mandate-gate-a-mac/src /tmp/mandate-gate-a-mac/tests/unseen"
    timeout 25 scp -q -o BatchMode=yes -o ConnectTimeout=5 \
      "$BIN/unseen-scorer.om" "$BIN/a11y-audit.om" "$BIN/release-prov.om" \
      "$MAC_HOST:/tmp/mandate-gate-a-mac/"
    timeout 25 scp -q -o BatchMode=yes -o ConnectTimeout=5 \
      tests/unseen/corpus.tsv tests/unseen/corpus.sha256 \
      "$MAC_HOST:/tmp/mandate-gate-a-mac/tests/unseen/"
    timeout 25 scp -q -o BatchMode=yes -o ConnectTimeout=5 \
      baseline/src/appkit.om "$MAC_HOST:/tmp/mandate-gate-a-mac/baseline/src/"
    timeout 25 scp -q -o BatchMode=yes -o ConnectTimeout=5 \
      mac/bridge.om mac/language.om mac/job.om mac/owner.om mac/editor.om mac/frame.om mac/activity.om \
      "$MAC_HOST:/tmp/mandate-gate-a-mac/mac/"
    timeout 25 scp -q -o BatchMode=yes -o ConnectTimeout=5 \
      src/cli.om "$MAC_HOST:/tmp/mandate-gate-a-mac/src/"
    timeout 25 scp -q -o BatchMode=yes -o ConnectTimeout=5 \
      NOTICE.md "$MAC_HOST:/tmp/mandate-gate-a-mac/restore/docs/"

    MAC_RUN_OUT="$(timeout 90 ssh -o BatchMode=yes -o ConnectTimeout=5 "$MAC_HOST" "bash -s" <<'MAC_EOF'
set -euo pipefail
export LC_ALL=C
export PATH="/opt/homebrew/bin:/usr/bin:/bin:$PATH"
cd /tmp/mandate-gate-a-mac
PIN_MAC_SHA="31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72"
test "$(shasum -a 256 "$HOME/.local/bin/omc" | cut -d' ' -f1)" = "$PIN_MAC_SHA"

for name in unseen-scorer a11y-audit release-prov; do
  { printf 'target a64macos\n'; cat "$name.om"; } | timeout 40 "$HOME/.local/bin/omc" > "$name"
  chmod 700 "$name"
  codesign --force --sign - "$name"
  codesign --verify --strict "$name"
done
echo "OK [Mac-arm64] 3/3 Gate A binaries compiled with pinned Mac omc ($PIN_MAC_SHA) & codesigned"

# Mac M03 positive + negative
M03M="$(timeout 30 ./unseen-scorer tests/unseen/corpus.tsv tests/unseen/corpus.sha256)"
printf '%s\n' "$M03M" | grep -q '^SEALED_CORPUS_SHA256 PASS '
printf '%s\n' "$M03M" | grep -q '^UNSEEN_SCORE 22/22 PASS$'
sed 's/2250/2251/' tests/unseen/corpus.tsv > tampered.tsv
set +e
M03MN="$(timeout 30 ./unseen-scorer tampered.tsv tests/unseen/corpus.sha256)"
M03MN_RC=$?
set -e
test "$M03MN_RC" -ne 0
printf '%s\n' "$M03MN" | grep -q '^SEALED_CORPUS_SHA256 FAIL MISMATCH$'
echo "OK [Mac-arm64] M03: 22/22 PASS + tampered-corpus negative control PASS (rc=$M03MN_RC)"

# Mac M23 positive + negative
M23M="$(timeout 30 ./a11y-audit baseline/src/appkit.om mac/bridge.om mac/language.om mac/job.om mac/owner.om mac/editor.om mac/frame.om mac/activity.om src/cli.om)"
printf '%s\n' "$M23M" | grep -q '^A11Y_AUDIT PASS$'
printf 'text badHex "Raw key 0xabcdef1234567890"\n' > bad_hex.om
set +e
M23MN="$(timeout 30 ./a11y-audit baseline/src/appkit.om mac/bridge.om mac/language.om mac/job.om bad_hex.om)"
M23MN_RC=$?
set -e
test "$M23MN_RC" -ne 0
echo "OK [Mac-arm64] M23: A11Y_AUDIT PASS + raw-hex negative control PASS (rc=$M23MN_RC)"

# Mac M24 positive + restore + withdrawal + negative controls
REL_SEED="a1a2a3a4a5a6a7a8b1b2b3b4b5b6b7b8c1c2c3c4c5c6c7c8d1d2d3d4d5d6d7d8"
ROGUE_SEED="1112131415161718212223242526272831323334353637384142434445464748"
REL_PK="$(timeout 20 ./release-prov pubkey "$REL_SEED")"
cp unseen-scorer a11y-audit release-prov restore/bin/
cp tests/unseen/corpus.tsv restore/docs/
H1="$(shasum -a 256 restore/bin/unseen-scorer | cut -d' ' -f1)"
H2="$(shasum -a 256 restore/bin/a11y-audit | cut -d' ' -f1)"
H3="$(shasum -a 256 restore/bin/release-prov | cut -d' ' -f1)"
H4="$(shasum -a 256 restore/docs/corpus.tsv | cut -d' ' -f1)"
H5="$(shasum -a 256 restore/docs/NOTICE.md | cut -d' ' -f1)"
cat > payload.omrel01 <<EOF
MAGIC=OMREL01
RELEASE_ID=omega-mandate-v0.3.0-gate-a-mac
GIT_COMMIT=31f877a000000000000000000000000000000000
COMPILER_PIN_LINUX=34d611ca0415eab1728d3234911d90e74af17ba9ab0c581d559f48274d7ca6d3
COMPILER_PIN_MAC=$PIN_MAC_SHA
PROOF_INVENTORY_SHA256=0000000000000000000000000000000000000000000000000000000000000001
LICENSE_MANIFEST_SHA256=0000000000000000000000000000000000000000000000000000000000000002
TARGET=bin/unseen-scorer:$H1
TARGET=bin/a11y-audit:$H2
TARGET=bin/release-prov:$H3
TARGET=docs/corpus.tsv:$H4
TARGET=docs/NOTICE.md:$H5
EOF
./release-prov sign-manifest "$REL_SEED" payload.omrel01 > manifest.omrel01
VM="$(./release-prov verify-manifest "$REL_PK" manifest.omrel01)"
printf '%s\n' "$VM" | grep -q '^VERIFY_MANIFEST PASS '
VR="$(./release-prov verify-restore "$REL_PK" manifest.omrel01 restore)"
printf '%s\n' "$VR" | grep -q '^VERIFY_RESTORE PASS 5/5 targets bit-exact$'
./release-prov sign-withdraw "$REL_SEED" manifest.omrel01 "MAC_DRILL_RECALL" 1 > withdraw.omwdr01
set +e
CS="$(./release-prov check-status "$REL_PK" manifest.omrel01 withdraw.omwdr01)"
CS_RC=$?
set -e
test "$CS_RC" -eq 41
printf '%s\n' "$CS" | grep -q '^RELEASE_STATUS WITHDRAWN '

# Mac negative controls: tampered manifest, rogue signer, unsigned withdrawal, rogue withdrawal, tampered restore
sed 's/gate-a-mac/gate-a-max/' manifest.omrel01 > bad_manifest.omrel01
set +e
./release-prov verify-manifest "$REL_PK" bad_manifest.omrel01 >/dev/null
RC_TM=$?
./release-prov sign-manifest "$ROGUE_SEED" payload.omrel01 > rogue_manifest.omrel01
./release-prov verify-manifest "$REL_PK" rogue_manifest.omrel01 >/dev/null
RC_RG=$?
grep -v '^SIG_ED25519=' withdraw.omwdr01 > unsigned_wdr.omwdr01
./release-prov verify-withdraw "$REL_PK" manifest.omrel01 unsigned_wdr.omwdr01 >/dev/null
RC_UW=$?
./release-prov sign-withdraw "$ROGUE_SEED" manifest.omrel01 "MAC_ROGUE_RECALL" 1 > rogue_wdr.omwdr01
./release-prov verify-withdraw "$REL_PK" manifest.omrel01 rogue_wdr.omwdr01 >/dev/null
RC_RW=$?
cp -R restore restore_bad
printf 'X' >> restore_bad/docs/NOTICE.md
./release-prov verify-restore "$REL_PK" manifest.omrel01 restore_bad >/dev/null
RC_TR=$?
set -e
test "$RC_TM" -ne 0
test "$RC_RG" -ne 0
test "$RC_UW" -ne 0
test "$RC_RW" -ne 0
test "$RC_TR" -ne 0
echo "OK [Mac-arm64] M24: manifest+restore(5/5)+withdraw(rc=41)+neg(5/5) PASS"
MAC_EOF
)"
    printf '%s\n' "$MAC_RUN_OUT"
    MAC_OK=1
  else
    echo "FAIL: Dual-host requested (GATE_A_DUAL_HOST=1) but Mac omc not reachable"
    exit 30
  fi
fi

echo "=== [6/6] Receipt-Linter on Gate A Docs ==="
node "$HOME/workspace/omega-harness/cli/dist/receipt-lint-cli.js" \
  docs/Accessibility-and-comprehension.md docs/Release-provenance-and-withdrawal.md

echo "PASS GATE_A_E2E (m03=22/22, m23=12/12_contrast+452_copy+3neg, m24=manifest+restore5/5+withdraw+5neg, dual_host=$MAC_OK)"
