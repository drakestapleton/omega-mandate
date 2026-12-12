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
PROOF_LIB := vendor/halo/sha256.om vendor/halo/sha512.om vendor/halo/ed25519.om vendor/halo/halo_enroll_policy.om vendor/halo/halo_science_shard.om
PROFILES := $(PROOF_LIB) src/bytes.om src/profile.om src/attestations.om src/verify.om
ENGINE := $(TERMS) src/authority.om $(PROFILES) src/effect.om src/dispatch.om
STORAGE := src/record.om src/files.om src/journal.om
CLIENT := $(CHECK_TEXT) $(ENGINE) $(STORAGE) src/protocol.om $(ASSERT) src/cli.om
ACTORS := owner broker provider scout nova pip relay successor clock directory backup
VAULT := $(CHECK_TEXT) src/schema.om src/bytes.om vendor/omega/chacha.om src/inventory.om src/capsule.om src/files.om $(ASSERT)
ORACLES := vendor/omega/vectors/rfc8439-vectors.txt vendor/omega/vectors/wycheproof-chacha20-counter.txt vendor/omega/vectors/wycheproof-chacha20-poly1305.txt
CHECKS := terms flow journal anchor admission profiles capsule capacity
PROGRAMS = $(ACTORS) audit examples keeper vectors $(CHECKS)

.PHONY: all check pins inspect
all: $(addprefix $(OUT)/,$(PROGRAMS))

pins:
	@cmp PIN "$(HARNESS)/PIN"
	@test "$$(shasum -a 256 "$(OMC)" | cut -d ' ' -f1)" = "$(SEED_MAC)"
	@shasum -a 256 -c tests/frozen/baseline.sha256

$(OUT):
	@mkdir -p "$@"

$(OUT)/capsule.om: $(VAULT) tests/capsule.om
$(OUT)/keeper.om: $(VAULT) src/keeper.om
$(OUT)/vectors.om: vendor/omega/chacha.om vendor/omega/driver.om
$(OUT)/profiles.om: $(CHECK_TEXT) $(ENGINE) $(ASSERT) tests/profiles/check.om
$(OUT)/examples.om: $(CHECK_TEXT) $(TERMS) $(PROOF_LIB) vendor/halo/ed_sign.om src/bytes.om src/profile.om $(ASSERT) tests/profiles/generate.om
$(OUT)/terms.om: $(CHECK_TEXT) $(TERMS) $(ASSERT) tests/terms.om
$(OUT)/capacity.om: $(CHECK_TEXT) $(ENGINE) $(ASSERT) tests/capacity.om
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

check: $(addprefix $(OUT)/,$(CHECKS)) $(OUT)/examples $(OUT)/vectors
	@cat $(ORACLES) | timeout 35 "$(OUT)/vectors" > "$(OUT)/vectors.stdout"
	@cmp tests/fixtures/vectors.stdout "$(OUT)/vectors.stdout"
	@cat "$(OUT)/vectors.stdout"
	@timeout 35 "$(OUT)/examples" > "$(OUT)/example-values.om"
	@cmp src/attestations.om "$(OUT)/example-values.om"
	@set -eu; for item in $(CHECKS); do \
	  dir=$$(mktemp -d "$(abspath $(OUT))/check.XXXXXXXX"); \
	  (cd "$$dir" && timeout 35 "$(abspath $(OUT))/$$item") > "$$dir/result"; \
	  cmp "tests/fixtures/$$item.stdout" "$$dir/result"; cat "$$dir/result"; \
	done
