#!/usr/bin/env bash
# Omega Mandate Gate A (M23): Automated Accessibility & Owner-Comprehension Check.
# Pure Seeded OM-2 static & semantic audit of mac/ AppKit sources, WCAG 2.1 AA contrast,
# keyboard/VoiceOver hooks, and human-facing UI & CLI copy, plus 3 negative controls.
set -euo pipefail

OUT="${1:-build/gate-a}"
ROOT="$(pwd)"
OMC="${OMC:-$ROOT/build/linux-recheck/omc-linux}"
INSP="${INSPECTOR:-$HOME/.local/bin/omega-inspector}"
PIN_LINUX_SHA="34d611ca0415eab1728d3234911d90e74af17ba9ab0c581d559f48274d7ca6d3"

mkdir -p "$OUT"
BIN="$(cd "$OUT" && pwd)"

if [ "$(uname -s)" = "Linux" ]; then
  if [ ! -x "$OMC" ]; then
    git -C "$HOME/omega-mv" show 6c562dd1f7ab01fd9a2638e74a7330ec4c941ad8:seed/out/omc > "$BIN/omc-linux"
    chmod 700 "$BIN/omc-linux"
    OMC="$BIN/omc-linux"
  fi
  test "$(sha256sum "$OMC" | cut -d' ' -f1)" = "$PIN_LINUX_SHA"
fi

{ printf 'om2\n'; grep -hE '^(text|global|const) ' src/gate_a/a11y_audit.om; grep -hvE '^(text|global|const) ' src/gate_a/a11y_audit.om; } > "$BIN/a11y-audit.om"
nfn="$(grep -c '^fn ' "$BIN/a11y-audit.om")"
if [ -x "$INSP" ]; then
  "$INSP" scan "$BIN/a11y-audit.om" --strict --json > "$BIN/a11y-audit.scan"
  test "$(jq -r .functions "$BIN/a11y-audit.scan")" = "$nfn"
  test "$(jq -r .verdict "$BIN/a11y-audit.scan")" = "CLEAN"
fi

if [ "$(uname -s)" = "Linux" ]; then
  timeout 40 "$OMC" < "$BIN/a11y-audit.om" > "$BIN/a11y-audit"
  chmod 700 "$BIN/a11y-audit"
else
  { printf 'target a64macos\n'; cat "$BIN/a11y-audit.om"; } | timeout 40 "$HOME/.local/bin/omc" > "$BIN/a11y-audit"
  chmod 700 "$BIN/a11y-audit"
  codesign --force --sign - "$BIN/a11y-audit"
  codesign --verify --strict "$BIN/a11y-audit"
fi

LAB="$(mktemp -d "$BIN/a11y-lab.XXXXXXXX")"
chmod 700 "$LAB"
cleanup() { rm -rf "$LAB"; }
trap cleanup EXIT

# Positive control: audit real mac/ AppKit UI + owner CLI sources
POS_OUT="$(timeout 30 "$BIN/a11y-audit" \
  mac/appkit_clean.om mac/bridge.om \
  mac/language.om mac/job.om mac/owner.om mac/editor.om mac/frame.om mac/activity.om src/cli.om)"
printf '%s\n' "$POS_OUT"
printf '%s\n' "$POS_OUT" | grep -q '^A11Y_HOOKS PASS '
printf '%s\n' "$POS_OUT" | grep -q '^A11Y_CONTRAST PASS 12/12 '
printf '%s\n' "$POS_OUT" | grep -q '^A11Y_COPY PASS '
printf '%s\n' "$POS_OUT" | grep -q '^A11Y_AUDIT PASS$'

# Negative control 1: unexplained raw hex dump in human-facing text prompt MUST fail
cat > "$LAB/bad_hex.om" <<'EOF'
text badPrompt "Confirm hash 0xdeadbeef12345678 before continuing"
EOF
set +e
NEG1_OUT="$(timeout 30 "$BIN/a11y-audit" \
  mac/appkit_clean.om mac/bridge.om \
  mac/language.om mac/job.om "$LAB/bad_hex.om")"
NEG1_RC=$?
set -e
test "$NEG1_RC" -ne 0
printf '%s\n' "$NEG1_OUT" | grep -q 'raw_hex=1'
echo "OK M23 Negative Control 1: unexplained raw hex prompt rejected (rc=$NEG1_RC)"

# Negative control 2: banned "bot" wording in human-facing prompt MUST fail
cat > "$LAB/bad_jargon.om" <<'EOF'
text badBot "Your bot requested a payment"
EOF
set +e
NEG2_OUT="$(timeout 30 "$BIN/a11y-audit" \
  mac/appkit_clean.om mac/bridge.om \
  mac/language.om mac/job.om "$LAB/bad_jargon.om")"
NEG2_RC=$?
set -e
test "$NEG2_RC" -ne 0
printf '%s\n' "$NEG2_OUT" | grep -q 'banned_jargon=1'
echo "OK M23 Negative Control 2: banned jargon ('bot') rejected (rc=$NEG2_RC)"

# Negative control 3: missing setAccessibilityLabel: + low-contrast palette MUST fail
sed 's/m_name/m_removed/g; s/0x046857/0xcccccc/g' mac/appkit_clean.om > "$LAB/bad_appkit.om"
set +e
NEG3_OUT="$(timeout 30 "$BIN/a11y-audit" \
  "$LAB/bad_appkit.om" mac/bridge.om \
  mac/language.om mac/job.om)"
NEG3_RC=$?
set -e
test "$NEG3_RC" -ne 0
printf '%s\n' "$NEG3_OUT" | grep -q '^A11Y_HOOKS FAIL '
printf '%s\n' "$NEG3_OUT" | grep -q '^A11Y_CONTRAST FAIL '
echo "OK M23 Negative Control 3: missing a11y label & low-contrast palette rejected (rc=$NEG3_RC)"

# Negative control 4: missing setNextKeyView: / setAccessibilityRole: / setAccessibilityHelp: MUST fail
sed 's/m_next_kv/m_removed_nkv/g; s/m_a11y_role/m_removed_role/g; s/m_a11y_help/m_removed_help/g' mac/appkit_clean.om > "$LAB/bad_tab.om"
set +e
NEG4_OUT="$(timeout 30 "$BIN/a11y-audit" \
  "$LAB/bad_tab.om" mac/bridge.om \
  mac/language.om mac/job.om)"
NEG4_RC=$?
set -e
test "$NEG4_RC" -ne 0
printf '%s\n' "$NEG4_OUT" | grep -q '^A11Y_HOOKS FAIL missing=3$'
echo "OK M23 Negative Control 4: missing tab-order & VoiceOver role/help hooks rejected (rc=$NEG4_RC)"

echo "PASS M23_A11Y_AUDIT (pos=1/1, neg=4/4)"
