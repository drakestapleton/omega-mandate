# Build orchestration only. The program, command decoding and fixture checks are Omega.
OUT ?= build
OMC ?= $(HOME)/.local/bin/omc
MV ?= $(HOME)/workspace/omega-mv
HARNESS ?= $(HOME)/workspace/omega-harness
SEED_MAC := 31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72
SEED_REV := 6c562dd1f7ab01fd9a2638e74a7330ec4c941ad8
CHECK_TEXT := baseline/src/check-text.om
ASSERT := baseline/src/assert.om
TERMS := src/schema.om baseline/src/action.om src/terms.om
ENGINE := $(TERMS) src/authority.om tests/no-halo.om src/effect.om src/dispatch.om
STORAGE := vendor/halo/sha256.om src/record.om src/files.om src/journal.om
CLIENT := $(CHECK_TEXT) $(ENGINE) $(STORAGE) src/protocol.om $(ASSERT) src/cli.om
ACTORS := owner broker provider scout nova pip relay successor clock directory backup
CHECKS := terms flow journal anchor admission
PROGRAMS = $(ACTORS) audit $(CHECKS)

.PHONY: all check pins inspect
all: $(addprefix $(OUT)/,$(PROGRAMS))

pins:
	@cmp PIN "$(HARNESS)/PIN"
	@test "$$(shasum -a 256 "$(OMC)" | cut -d ' ' -f1)" = "$(SEED_MAC)"
	@shasum -a 256 -c tests/frozen/baseline.sha256

$(OUT):
	@mkdir -p "$@"

$(OUT)/terms.om: $(CHECK_TEXT) $(TERMS) $(ASSERT) tests/terms.om
$(OUT)/flow.om: $(CHECK_TEXT) $(ENGINE) $(ASSERT) tests/flow.om
$(OUT)/admission.om: $(CHECK_TEXT) $(ENGINE) src/protocol.om $(ASSERT) tests/admission.om
$(OUT)/journal.om: $(CHECK_TEXT) $(ENGINE) $(STORAGE) $(ASSERT) tests/journal.om
$(OUT)/anchor.om: $(CHECK_TEXT) $(ENGINE) $(STORAGE) $(ASSERT) src/witness.om tests/anchor.om
$(OUT)/audit.om: $(CHECK_TEXT) $(ENGINE) $(STORAGE) $(ASSERT) src/witness.om src/audit.om
$(addprefix $(OUT)/,$(addsuffix .om,$(ACTORS))): $(OUT)/%.om: src/roles/%.om $(CLIENT)

# Place every declaration before the first function, preserving the fragment order.
$(addprefix $(OUT)/,$(addsuffix .om,$(PROGRAMS))): Makefile | $(OUT)
	@{ printf 'om2\n'; grep -hE '^(text|global|const) ' $(filter %.om,$^); grep -hvE '^(text|global|const) ' $(filter %.om,$^); } > "$@.new"
	@mv "$@.new" "$@"

$(addprefix $(OUT)/,$(PROGRAMS)): $(OUT)/%: $(OUT)/%.om | pins
	@omega-inspector scan "$<" --strict --json > "$@.scan"
	@{ printf 'target a64macos\n'; cat "$<"; } | timeout 40 "$(OMC)" > "$@.new"
	@chmod 700 "$@.new"
	@codesign --force --sign - "$@.new"
	@codesign --verify --strict "$@.new"
	@mv "$@.new" "$@"

check: $(addprefix $(OUT)/,$(CHECKS))
	@set -eu; for item in $(CHECKS); do \
	  dir=$$(mktemp -d "$(abspath $(OUT))/check.XXXXXXXX"); \
	  (cd "$$dir" && timeout 35 "$(abspath $(OUT))/$$item") > "$$dir/result"; \
	  cmp "tests/fixtures/$$item.stdout" "$$dir/result"; cat "$$dir/result"; \
	done
