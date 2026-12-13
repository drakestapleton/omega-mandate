# Build orchestration only. The program, command decoding and fixture checks are Omega.
HOST_OS := $(shell uname -s)
OUT ?= build
HARNESS ?= $(HOME)/workspace/omega-harness
SEED_MAC := 31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72
SEED_LINUX := 6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173
SEED_REV := 67a26bb1be47f8f3af0eb03d22da56092f8408cf
# Linux omc-linux tracks SEED_REV (67a26bb1b -> 6ac2b1e7); Mac arm64 host omc remains pinned at
# SEED_MAC (31e72871) with the 5-unit mac/ng.units manifest from NG_REV (6c562dd1).
NG_REV := 6c562dd1f7ab01fd9a2638e74a7330ec4c941ad8
ifeq ($(HOST_OS),Linux)
MV ?= $(if $(wildcard $(HOME)/omega-mv/.git),$(HOME)/omega-mv,$(HOME)/workspace/omega-mv)
OMC ?= $(OUT)/omc-linux
SHA256 := sha256sum
INSPECTOR ?= $(if $(wildcard $(HOME)/.local/bin/omega-inspector),$(HOME)/.local/bin/omega-inspector,omega-inspector)
LEAN ?= $(if $(wildcard $(HOME)/.elan/bin/lean),$(HOME)/.elan/bin/lean,lean)
SEED_HASH := $(SEED_LINUX)
OMC_DEP := $(if $(filter $(OUT)/omc-linux,$(OMC)),$(OUT)/omc-linux)
COMPILE_OM = timeout 40 "$(OMC)" < "$(1)" > "$(2)" && chmod 700 "$(2)"
ISOLATE_EXEC = bwrap --unshare-all --die-with-parent --clearenv --ro-bind "$(1)" /app --tmpfs /empty --remount-ro /empty --chdir /empty /app
else
MV ?= $(HOME)/workspace/omega-mv
OMC ?= $(HOME)/.local/bin/omc
SHA256 := shasum -a 256
INSPECTOR ?= omega-inspector
LEAN ?= lean
SEED_HASH := $(SEED_MAC)
OMC_DEP :=
COMPILE_OM = { printf 'target a64macos\n'; cat "$(1)"; } | timeout 40 "$(OMC)" > "$(2)" && chmod 700 "$(2)" && codesign --force --sign - "$(2)" && codesign --verify --strict "$(2)"
ISOLATE_EXEC = /usr/bin/env -i /usr/bin/sandbox-exec -D "PROGRAM=$(1)" -f "$(2)" "$(1)"
endif
CHECK_TEXT := src/check_text_clean.om
ASSERT := src/assert_clean.om
TERMS := src/schema.om src/action_clean.om src/terms.om
PROOF_LIB := vendor/halo/sha256.om vendor/halo/sha512.om vendor/halo/ed25519.om vendor/halo/halo_enroll_policy.om vendor/halo/halo_science_shard.om
PROFILES := $(PROOF_LIB) src/bytes.om src/profile.om src/attestations.om src/verify.om
ENGINE := $(TERMS) src/authority.om $(PROFILES) src/effect.om src/dispatch.om
STORAGE := src/record.om src/files.om src/journal.om
CLIENT := $(CHECK_TEXT) $(ENGINE) $(STORAGE) src/protocol.om $(ASSERT) src/cli.om
ACTORS := owner broker provider scout nova pip relay successor clock directory backup
VAULT := $(CHECK_TEXT) src/schema.om src/bytes.om vendor/omega/chacha.om src/inventory.om src/capsule.om src/files.om $(ASSERT)
ORACLES := vendor/omega/vectors/rfc8439-vectors.txt vendor/omega/vectors/wycheproof-chacha20-counter.txt vendor/omega/vectors/wycheproof-chacha20-poly1305.txt
CHECKS := terms flow journal anchor admission profiles capsule capacity request preview exchange
DROID = scout nova pip relay successor
REQUESTS = $(addprefix ask-,$(DROID))
PROGRAMS = $(ACTORS) $(REQUESTS) boundary audit examples keeper vectors $(CHECKS)
.DEFAULT_GOAL := all
include tests/agent/check.mk

.PHONY: all check pins inspect
all: $(addprefix $(OUT)/,$(PROGRAMS))

$(OUT)/omc-linux: PIN Makefile | $(OUT)
	@git -C "$(MV)" show "$(SEED_REV):seed/out/omc" > "$@.new"
	@test "$$($(SHA256) "$@.new" | cut -d ' ' -f1)" = "$(SEED_LINUX)"
	@chmod 700 "$@.new"
	@mv "$@.new" "$@"

pins: $(OMC_DEP)
	@cmp PIN "$(HARNESS)/PIN"
	@test "$$($(SHA256) "$(OMC)" | cut -d ' ' -f1)" = "$(SEED_HASH)"
	@$(SHA256) -c tests/frozen/vendor-halo.sha256
	@$(SHA256) -c tests/frozen/omega-libraries.sha256

$(OUT):
	@mkdir -p "$@"

$(OUT)/request.om: $(CHECK_TEXT) $(TERMS) src/protocol.om $(ASSERT) src/request.om tests/request.om
$(OUT)/boundary.om: tests/boundary.om
$(addprefix $(OUT)/,$(addsuffix .om,$(REQUESTS))): $(OUT)/ask-%.om: src/roles/%.om src/request.om src/request-main.om
EXCHANGE := vendor/omega/json.om src/exchange-values.om src/exchange.om
$(OUT)/exchange.om: $(VAULT) $(EXCHANGE) tests/exchange.om
$(OUT)/capsule.om: $(VAULT) tests/capsule.om
$(OUT)/keeper.om: $(VAULT) src/keeper.om
$(OUT)/vectors.om: vendor/omega/chacha.om vendor/omega/driver.om
$(OUT)/profiles.om: $(CHECK_TEXT) $(ENGINE) $(ASSERT) tests/profiles/check.om
$(OUT)/examples.om: $(CHECK_TEXT) $(TERMS) $(PROOF_LIB) vendor/halo/ed_sign.om src/bytes.om src/profile.om $(ASSERT) tests/profiles/generate.om
$(OUT)/terms.om: $(CHECK_TEXT) $(TERMS) $(ASSERT) tests/terms.om
$(OUT)/preview.om: $(CHECK_TEXT) $(ENGINE) src/preview.om $(ASSERT) tests/preview.om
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
	@$(INSPECTOR) scan "$<" --strict --json > "$@.scan"
	@$(call COMPILE_OM,$<,$@.new)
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

# AppKit requires the pinned ng back end. The Linux seed rejects target macos.
MAC_FILE := $(CHECK_TEXT) mac/cocoa_names_clean.om mac/bridge.om $(ENGINE) src/record.om $(ASSERT) mac/cocoa_clean.om mac/files.om src/journal.om
MAC_SESSION := $(MAC_FILE) vendor/omega/chacha.om src/inventory.om src/capsule.om src/preview.om $(EXCHANGE) mac/session.om mac/preview.om
DESKTOP := $(MAC_SESSION) mac/appkit_clean.om mac/language.om mac/frame.om mac/job.om mac/activity.om mac/owner.om mac/editor.om mac/window.om mac/tour.om mac/main.om
NATIVE := macstorage macsession backstop desktop
NG_SRC := 1a76a2091720d1074dde58f53db377db66d000de2f29b3b9cb2a3859166cc297
NG_MAC := c986c0fc64d193ac08a466d7cde9d4f6705776d725308fadfae504cc356d9fd4
BUNDLE = $(abspath $(OUT))/Omega Mandate Pilot.app

.PHONY: pilot check-native verify-app
$(OUT)/ng: mac/ng.units Makefile | pins $(OUT)
	@git -C "$(MV)" show "$(NG_REV):seed/ng/ng.units" > "$(OUT)/ng.units"
	@cmp "$<" "$(OUT)/ng.units"
	@set -eu; { printf 'target a64macos\n'; while read -r digest part; do \
	  git -C "$(MV)" show "$(NG_REV):$$part" > "$(OUT)/compiler-part.om"; \
	  test "$$digest" = "$$(shasum -a 256 "$(OUT)/compiler-part.om" | cut -d ' ' -f1)"; \
	  cat "$(OUT)/compiler-part.om"; done < "$<"; } > "$(OUT)/compiler.om"
	@test "$$(shasum -a 256 "$(OUT)/compiler.om" | cut -d ' ' -f1)" = "$(NG_SRC)"
	@timeout 90 nice -n 15 "$(OMC)" < "$(OUT)/compiler.om" > "$@"
	@chmod 700 "$@"
	@codesign --force --sign - "$@"
	@codesign --verify --strict "$@"
	@test "$$(shasum -a 256 "$@" | cut -d ' ' -f1)" = "$(NG_MAC)"

$(OUT)/macstorage.om: $(MAC_FILE) tests/mac-storage.om
$(OUT)/backstop.om: $(MAC_SESSION) tests/backstop.om
$(OUT)/macsession.om: $(MAC_SESSION) tests/mac-session.om
$(OUT)/desktop.om: $(DESKTOP)
$(addprefix $(OUT)/,$(addsuffix .om,$(NATIVE))): Makefile | $(OUT)
	@{ printf 'target macos\nom2\n'; grep -hE '^(text|global|const) ' $(filter %.om,$^); grep -hvE '^(text|global|const) ' $(filter %.om,$^); } > "$@.new"
	@mv "$@.new" "$@"

$(addprefix $(OUT)/,$(NATIVE)): $(OUT)/%: $(OUT)/%.om $(OUT)/ng
	@test "$$(shasum -a 256 "$(OUT)/ng" | cut -d ' ' -f1)" = "$(NG_MAC)"
	@omega-inspector scan "$<" --strict --json > "$@.scan"
	@{ printf '@ng front-ir\n'; cat "$<"; } | timeout 45 "$(OUT)/ng" > "$@.ir"
	@{ printf '@ng opt\n'; cat "$@.ir"; } | timeout 45 "$(OUT)/ng" > "$@.opt"
	@{ printf '@ng a64 macho\n'; cat "$@.opt"; } | timeout 45 "$(OUT)/ng" > "$@.new"
	@chmod 700 "$@.new"
	@codesign --force --sign - "$@.new"
	@codesign --verify --strict "$@.new"
	@mv "$@.new" "$@"

$(OUT)/Mandate.icns: mac/icon_clean.om Makefile | pins $(OUT)
	@{ printf 'target a64macos\n'; cat "$<"; } | timeout 35 "$(OMC)" > "$(OUT)/icon"
	@chmod 700 "$(OUT)/icon"
	@codesign --force --sign - "$(OUT)/icon"
	@codesign --verify --strict "$(OUT)/icon"
	@timeout 30 "$(OUT)/icon" > "$(OUT)/icon.tga"
	@sips -s format png "$(OUT)/icon.tga" --out "$(OUT)/icon.png" >/dev/null
	@mkdir -p "$(OUT)/Mandate.iconset"
	@set -eu; for w in 16 32 128 256 512; do \
	  sips -z "$$w" "$$w" "$(OUT)/icon.png" --out "$(OUT)/Mandate.iconset/icon_$$w"x"$$w.png" >/dev/null; \
	  sips -z "$$((w*2))" "$$((w*2))" "$(OUT)/icon.png" --out "$(OUT)/Mandate.iconset/icon_$$w"x"$$w@2x.png" >/dev/null; \
	done
	@iconutil -c icns "$(OUT)/Mandate.iconset" -o "$@"

pilot: $(OUT)/desktop $(OUT)/Mandate.icns mac/Info.plist
	@mkdir -p "$(BUNDLE)/Contents/MacOS" "$(BUNDLE)/Contents/Resources"
	@cp "$(OUT)/desktop" "$(BUNDLE)/Contents/MacOS/MandatePilot"
	@cp "$(OUT)/Mandate.icns" "$(BUNDLE)/Contents/Resources/Mandate.icns"
	@cp mac/Info.plist "$(BUNDLE)/Contents/"
	@plutil -lint "$(BUNDLE)/Contents/Info.plist"
	@codesign --force --sign - "$(BUNDLE)"
	@codesign --verify --deep --strict "$(BUNDLE)"

verify-app: pilot
	@set -eu; dir=$$(mktemp -d "$(abspath $(OUT))/bundle.XXXXXXXX"); \
	  (cd "$$dir" && OMEGA_MANDATE_PILOT_CHECK=1 timeout 45 "$(BUNDLE)/Contents/MacOS/MandatePilot") > "$$dir/result"; \
	  cmp tests/fixtures/desktop.stdout "$$dir/result"; cat "$$dir/result"; \
	  (cd "$$dir" && OMEGA_MANDATE_PILOT_CHECK=1 timeout 45 "$(BUNDLE)/Contents/MacOS/MandatePilot") && exit 1 || test "$$?" = 86; \
	  echo "Existing test directory refused"

check-native: check-coverage $(addprefix $(OUT)/,$(NATIVE)) verify-app
	@set -eu; for item in $(NATIVE); do \
	  dir=$$(mktemp -d "$(abspath $(OUT))/native.XXXXXXXX"); \
	  (cd "$$dir" && OMEGA_MANDATE_PILOT_CHECK=1 timeout 45 "$(abspath $(OUT))/$$item") > "$$dir/result"; \
	  cmp "tests/fixtures/$$item.stdout" "$$dir/result"; cat "$$dir/result"; \
	done

# A process boundary experiment. Only a child adopts this disposable profile.
# sandbox-exec is deprecated on this host. It is a test tool, never a runtime dependency.
.PHONY: check-isolation
check-isolation: $(addprefix $(OUT)/,owner keeper scout ask-scout boundary)
	@set -eu; lab=$$(mktemp -d "$(abspath $(OUT))/boundary.XXXXXXXX"); bin="$(abspath $(OUT))"; \
	  profile="$(abspath tests/request.sb)"; cd "$$lab"; \
	  printf 'MANDATE SYNTHETIC SAMPLE\n' >sample-canary; \
	  echo 'OM1 setup' | timeout 15 "$$bin/owner"; \
	  echo 'OM1 allow 0 0 3000 0' | timeout 15 "$$bin/owner"; \
	  echo 'sample' | timeout 15 "$$bin/keeper"; \
	  if timeout 15 $(call ISOLATE_EXEC,$$bin/boundary,$$profile) >isolated; then exit 1; else test "$$?" = 20; fi; \
	  grep -Fx 'four reads and one create unavailable' isolated; test ! -e probe-created; \
	  timeout 15 "$$bin/boundary" >ordinary; \
	  grep -Fx 'control saw all four fixtures and created one marker' ordinary; test -f probe-created; \
	  echo 'ASK1 1 2400' | timeout 15 $(call ISOLATE_EXEC,$$bin/ask-scout,$$profile) >offer; \
	  printf 'OM1 propose 1 0 2400 0\n' >expected; cmp expected offer; \
	  timeout 15 "$$bin/scout" <offer >decision; grep -Fx 'request recorded' decision; \
	  if timeout 15 "$$bin/scout" <offer >repeat; then exit 1; else test "$$?" = 20; fi; \
	  grep -Fx 'request refused' repeat; \
	  if echo 'OM1 approve 2 0 2400 1' | timeout 15 $(call ISOLATE_EXEC,$$bin/ask-scout,$$profile) >rejected; then exit 1; else test "$$?" = 20; fi; \
	  test ! -s rejected; echo 'OM1 status' | timeout 15 "$$bin/owner" >state; \
	  grep -Fx 'revision 2' state; grep -Fx 'held_cents 2400' state; grep -Fx 'committed_cents 0' state; \
	  echo 'OK isolated proposal, read and write probes, duplicate and forged approval'

.PHONY: check-proof
check-proof: | $(OUT)
	@! grep -nE '(^|[^A-Za-z0-9_])(axiom|sorry|admit|native_decide|unsafe|opaque)([^A-Za-z0-9_]|$$)' proofs/Ledger.lean
	@timeout 60 "$(LEAN)" -DwarningAsError=true proofs/Ledger.lean > "$(OUT)/Ledger.lean.log"
	@test "$$(grep -c "^'Pilot\\." "$(OUT)/Ledger.lean.log")" = "$$(grep -c '^theorem ' proofs/Ledger.lean)"
	@! grep "^'Pilot\\." "$(OUT)/Ledger.lean.log" | grep -Ev '(does not depend on any axioms|depends on axioms: \[(propext|Quot.sound|Classical.choice)(, (propext|Quot.sound|Classical.choice))*\])$$'
	@if timeout 60 "$(LEAN)" -DwarningAsError=true proofs/Reject.lean > "$(OUT)/Reject.lean.log" 2>&1; then exit 1; else test "$$?" = 1; fi
	@test "$$(grep -c 'is false' "$(OUT)/Reject.lean.log")" = 2
	@test "$$(grep -c 'error:' "$(OUT)/Reject.lean.log")" = 2
	@echo "OK proof, axiom reports and two rejected false claims"

CONTROL_FILES := $(sort $(wildcard tests/controls/*.patch))
.PHONY: check-controls
check-controls: check
	@test "$(words $(CONTROL_FILES))" = 15
	@cd "$(OUT)" && $(SHA256) -c "$(abspath tests/controls/base.sha256)"
	@mkdir -p "$(OUT)/controls"
	@set -eu; for change in $(CONTROL_FILES); do \
	  name=$$(basename "$$change" .patch); unit=$$(printf '%s' "$$name" | cut -d- -f1); \
	  mutant="$(abspath $(OUT))/controls/$$name"; \
	  patch -sf -o "$$mutant.om.new" "$(OUT)/$$unit.om" < "$$change"; \
	  mv "$$mutant.om.new" "$$mutant.om"; \
	  $(INSPECTOR) scan "$$mutant.om" --strict --json > "$$mutant.scan"; \
	  $(call COMPILE_OM,$$mutant.om,$$mutant); \
	  dir=$$(mktemp -d "$(abspath $(OUT))/defect.XXXXXXXX"); \
	  if (cd "$$dir" && timeout 35 "$$mutant") > "$$mutant.txt"; then echo "survived $$name"; exit 1; else code=$$?; fi; \
	  test "$$code" = 81; grep -Eq '^First failed assertion  [0-9]+$$' "$$mutant.txt"; \
	  printf '%s  rejected  exit %s  ' "$$name" "$$code"; cat "$$mutant.txt"; \
	done

.PHONY: check-restart
check-restart: $(addprefix $(OUT)/,backstop scout broker provider audit owner)
	@set -eu; dir=$$(mktemp -d "$(abspath $(OUT))/restart.XXXXXXXX"); bin="$(abspath $(OUT))"; \
	  cd "$$dir"; mkdir original; \
	  (cd original && timeout 30 "$$bin/backstop") > first; cmp first "$(abspath tests/fixtures/backstop.stdout)"; \
	  (cd original && timeout 30 "$$bin/backstop") > reopened; \
	  printf 'verified prior observation\n2\n2400\n0\n' >expected; cmp reopened expected; \
	  (cd original/run-001 && timeout 10 "$$bin/audit" </dev/null) >prior; \
	  for copy in tail missing gap changed fork all_lost together healthy; do cp -R original "$$copy"; done; \
	  mv tail/run-001/omega002.txn tail/event; mv tail/run-001/omega002.tip tail/check; \
	  mv missing/run-001 missing/offline; mv gap/r001-001.wit gap/other; \
	  cp changed/r001-000.wit changed/r001-002.wit; \
	  mv fork/run-001/omega002.txn fork/event; mv fork/run-001/omega002.tip fork/check; \
	  (cd fork/run-001 && echo 'OM1 propose 1 0 1500 0' | timeout 15 "$$bin/scout"); \
	  mv all_lost/r001-000.wit all_lost/no-genesis; \
	  for copy in tail missing gap changed fork all_lost; do \
	    if (cd "$$copy" && timeout 30 "$$bin/backstop") >rejected; then exit 1; else code=$$?; fi; \
	    test "$$code" = 36; grep -Fqx 'history held for inspection' rejected; \
	    echo "$$copy refused  exit $$code"; \
	  done; \
	  (cd healthy/run-001 && echo 'OM1 accept 2 0 2400 0' | timeout 15 "$$bin/provider" && \
	    echo 'OM1 lost 3 0 2400 0' | timeout 15 "$$bin/broker"); \
	  (cd healthy && timeout 30 "$$bin/backstop") >held; printf 'verified prior observation\n4\n2400\n0\n' >expected; cmp held expected; \
	  (cd healthy/run-001 && echo 'OM1 pause 4 0 0 0' | timeout 15 "$$bin/owner" && \
	    echo 'OM1 observe 5 0 2400 0' | timeout 15 "$$bin/broker"); \
	  (cd healthy && timeout 30 "$$bin/backstop") >resolved; printf 'verified prior observation\n6\n0\n2400\n' >expected; cmp resolved expected; \
	  (cd healthy/run-001 && timeout 10 "$$bin/audit" <../../prior); \
	  echo "OK observed extension, acceptance, reply loss, restart and reconciliation during pause"; \
	  mv together/run-001/omega002.txn together/event; mv together/run-001/omega002.tip together/check; mv together/r001-002.wit together/witness; \
	  (cd together && timeout 30 "$$bin/backstop") >blind; printf 'verified prior observation\n1\n0\n0\n' >expected; cmp blind expected; \
	  if (cd together/run-001 && timeout 10 "$$bin/audit" <../../prior) >mismatch; then exit 1; else test "$$?" = 30; fi; \
	  echo "LIMIT two local copies rolled back together. An external checkpoint detected the loss."

include tests/process/check.mk

# The inspector tracks 256 function entries on this host. Also scan two
# overlapping source slices and require the reported counts to match.
.PHONY: check-coverage
check-coverage: $(addprefix $(OUT)/,$(addsuffix .om,$(NATIVE)))
	@set -eu; for name in $(NATIVE); do \
	  base="$(abspath $(OUT))/$$name"; n=$$(grep -c '^fn ' "$$base.om"); \
	  if test "$$n" -le 256; then \
	    omega-inspector scan "$$base.om" --strict --json >"$$base.coverage"; \
	    test "$$n" = "$$(jq -r .functions "$$base.coverage")"; \
	    echo "OK $$name  $$n declarations checked"; \
	  else \
	    sed '/^fn dp_shift /,$$d' "$$base.om" >"$$base.leading.om"; \
	    { head -n 2 "$$base.om"; grep -E '^(text|const|global) ' "$$base.om"; sed -n '/^fn v_batch /,$$p' "$$base.om"; } >"$$base.trailing.om"; \
	    for side in leading trailing; do \
	      omega-inspector scan "$$base.$$side.om" --strict --json >"$$base.$$side.scan"; \
	      test "$$(grep -c '^fn ' "$$base.$$side.om")" = "$$(jq -r .functions "$$base.$$side.scan")"; \
	    done; \
	    grep '^fn ' "$$base.om" | LC_ALL=C sort >"$$base.functions"; \
	    cat "$$base.leading.om" "$$base.trailing.om" | grep '^fn ' | LC_ALL=C sort -u >"$$base.covered"; \
	    cmp "$$base.functions" "$$base.covered"; \
	    echo "OK $$name  $$n declarations covered across two scans"; \
	  fi; \
	done

.PHONY: check-restart-linux check-gate-b check-gate-b-proof check-all-proofs check-crypto check-gate-c check-gate-d check-gate-e check-gate-fg check-gate-a check-extras verify-linux verify-all verify
GB_CRYPTO := vendor/halo/sha256.om vendor/halo/sha512.om vendor/halo/ed25519.om vendor/halo/ed_sign.om
GB_PORTABLE := gate-b-unit mandate-mac-client
GB_LINUX_ONLY := mandate-witness mandate-budget mandate-provider mandate-tcp-cli
GB_BINS := $(GB_PORTABLE) $(if $(filter Linux,$(HOST_OS)),$(GB_LINUX_ONLY))

$(OUT)/gate-b-unit.om: $(GB_CRYPTO) src/identity.om src/journal_compact.om tests/gate_b/gate_b_unit.om Makefile | $(OUT)
	@{ printf 'om2\n'; grep -hE '^(text|global|const) ' $(filter %.om,$^); grep -hvE '^(text|global|const) ' $(filter %.om,$^); } > "$@.new"
	@mv "$@.new" "$@"

$(OUT)/mandate-mac-client.om: $(GB_CRYPTO) src/identity.om tests/gate_b/mandate_mac_client.om Makefile | $(OUT)
	@{ printf 'om2\n'; grep -hE '^(text|global|const) ' $(filter %.om,$^); grep -hvE '^(text|global|const) ' $(filter %.om,$^); } > "$@.new"
	@mv "$@.new" "$@"

$(OUT)/mandate-witness.om: $(GB_CRYPTO) src/gate_b_net.om src/ext_witness.om Makefile | $(OUT)
	@{ printf 'om2\n'; grep -hE '^(text|global|const) ' $(filter %.om,$^); grep -hvE '^(text|global|const) ' $(filter %.om,$^); } > "$@.new"
	@mv "$@.new" "$@"

$(OUT)/mandate-budget.om: $(GB_CRYPTO) src/gate_b_net.om src/budget_coord.om Makefile | $(OUT)
	@{ printf 'om2\n'; grep -hE '^(text|global|const) ' $(filter %.om,$^); grep -hvE '^(text|global|const) ' $(filter %.om,$^); } > "$@.new"
	@mv "$@.new" "$@"

$(OUT)/mandate-provider.om: $(GB_CRYPTO) src/identity.om src/gate_b_net.om src/live_provider.om Makefile | $(OUT)
	@{ printf 'om2\n'; grep -hE '^(text|global|const) ' $(filter %.om,$^); grep -hvE '^(text|global|const) ' $(filter %.om,$^); } > "$@.new"
	@mv "$@.new" "$@"

$(OUT)/mandate-tcp-cli.om: $(GB_CRYPTO) src/identity.om src/gate_b_net.om tests/gate_b/mandate_tcp_cli.om Makefile | $(OUT)
	@{ printf 'om2\n'; grep -hE '^(text|global|const) ' $(filter %.om,$^); grep -hvE '^(text|global|const) ' $(filter %.om,$^); } > "$@.new"
	@mv "$@.new" "$@"

$(addprefix $(OUT)/,$(GB_BINS)): $(OUT)/%: $(OUT)/%.om | pins
	@$(INSPECTOR) scan "$<" --strict --json > "$@.scan"
	@test "$$(grep -c '^fn ' "$<")" = "$$(jq -r .functions "$@.scan")"
	@$(call COMPILE_OM,$<,$@.new)
	@mv "$@.new" "$@"

check-gate-b-proof: | $(OUT)
	@! grep -nE '(^|[^A-Za-z0-9_])(axiom|sorry|admit|native_decide|unsafe|opaque)([^A-Za-z0-9_]|$$)' proofs/Distributed.lean proofs/DistributedReject.lean
	@timeout 60 "$(LEAN)" -DwarningAsError=true proofs/Distributed.lean > "$(OUT)/Distributed.lean.log"
	@test "$$(grep -c "^'Distributed\\." "$(OUT)/Distributed.lean.log")" = "$$(grep -c '^theorem ' proofs/Distributed.lean)"
	@! grep "^'Distributed\\." "$(OUT)/Distributed.lean.log" | grep -Ev '(does not depend on any axioms|depends on axioms: \[(propext|Quot.sound|Classical.choice)(, (propext|Quot.sound|Classical.choice))*\])$$'
	@if timeout 60 "$(LEAN)" -DwarningAsError=true proofs/DistributedReject.lean > "$(OUT)/DistributedReject.lean.log" 2>&1; then exit 1; else test "$$?" = 1; fi
	@test "$$(grep -c 'is false' "$(OUT)/DistributedReject.lean.log")" = 8
	@test "$$(grep -c 'error:' "$(OUT)/DistributedReject.lean.log")" = 8
	@echo "OK Distributed.lean (20 theorems) + DistributedReject.lean (8 rejected false claims)"

check-gate-b: $(addprefix $(OUT)/,$(GB_BINS) owner scout keeper boundary) check-gate-b-proof
	@timeout 120 bash tests/gate_b/run_gate_b.sh "$(OUT)"

check-restart-linux: $(addprefix $(OUT)/,owner scout broker provider audit)
	@set -eu; dir=$$(mktemp -d "$(abspath $(OUT))/restart-linux.XXXXXXXX"); bin="$(abspath $(OUT))"; \
	  cd "$$dir"; mkdir original; \
	  (cd original && echo 'OM1 setup' | timeout 15 "$$bin/owner" >/dev/null && \
	    echo 'OM1 allow 0 0 3000 0' | timeout 15 "$$bin/owner" >/dev/null && \
	    echo 'OM1 propose 1 0 2400 0' | timeout 15 "$$bin/scout" >/dev/null); \
	  (cd original && timeout 10 "$$bin/audit" </dev/null) >prior; \
	  test "$$(wc -c <prior)" -eq 73; \
	  for copy in healthy tail fork missing corrupt; do cp -R original "$$copy"; done; \
	  (cd healthy && echo 'OM1 accept 2 0 2400 0' | timeout 15 "$$bin/provider" >/dev/null && \
	    echo 'OM1 lost 3 0 2400 0' | timeout 15 "$$bin/broker" >/dev/null && \
	    echo 'OM1 status' | timeout 15 "$$bin/owner" >held && \
	    grep -Fxq 'held_cents 2400' held && grep -Fxq 'committed_cents 0' held && \
	    echo 'OM1 pause 4 0 0 0' | timeout 15 "$$bin/owner" >/dev/null && \
	    echo 'OM1 observe 5 0 2400 0' | timeout 15 "$$bin/broker" >/dev/null && \
	    echo 'OM1 status' | timeout 15 "$$bin/owner" >resolved && \
	    grep -Fxq 'held_cents 0' resolved && grep -Fxq 'committed_cents 2400' resolved && \
	    timeout 10 "$$bin/audit" <../prior >ok && grep -Fxq 'verified recorded revision' ok); \
	  mv tail/omega002.txn tail/removed.txn; mv tail/omega002.tip tail/removed.tip; \
	  mv fork/omega002.txn fork/removed.txn; mv fork/omega002.tip fork/removed.tip; \
	  (cd fork && echo 'OM1 propose 1 0 1500 0' | timeout 15 "$$bin/scout" >/dev/null); \
	  for copy in tail fork; do \
	    if (cd "$$copy" && timeout 10 "$$bin/audit" <../prior) >mismatch; then exit 1; else test "$$?" = 30; fi; \
	    echo "$$copy refused  exit 30"; \
	  done; \
	  mv missing/omega001.tip missing/removed.tip; \
	  printf 'X' >>corrupt/omega002.txn; \
	  for copy in missing corrupt; do \
	    if (cd "$$copy" && timeout 10 "$$bin/audit" <../prior) >bad; then exit 1; else test "$$?" = 36; fi; \
	    echo "$$copy refused  exit 36"; \
	  done; \
	  echo "OK Linux portable restart, reply-loss, pause reconciliation and external witness rollback/fork checks"

check-all-proofs: | $(OUT)
	@set -eu; \
	  for f in proofs/Ledger.lean proofs/Reject.lean proofs/Agent.lean proofs/AgentReject.lean \
	    proofs/Distributed.lean proofs/DistributedReject.lean proofs/Recovery.lean proofs/RecoveryReject.lean \
	    proofs/HaloMandate.lean proofs/HaloMandateReject.lean proofs/Household.lean proofs/HouseholdReject.lean; do \
	    if sed 's/--.*//' "$$f" | grep -nE '(^|[^A-Za-z0-9_])(axiom|sorry|admit|native_decide|unsafe|opaque)([^A-Za-z0-9_]|$$)'; then \
	      echo "FAIL: banned Lean token in $$f"; exit 1; \
	    fi; \
	  done; \
	  for spec in \
	    "Ledger:Pilot:26" \
	    "Agent:Agent:15" \
	    "Distributed:Distributed:20" \
	    "Recovery:Recovery:22" \
	    "HaloMandate:HaloMandate:21" \
	    "Household:Household:17"; do \
	    file="$${spec%%:*}"; rest="$${spec#*:}"; ns="$${rest%%:*}"; want="$${rest#*:}"; \
	    timeout 60 "$(LEAN)" -DwarningAsError=true "proofs/$$file.lean" > "$(OUT)/$$file.all.log"; \
	    got=$$(grep -c "^'$$ns\\." "$(OUT)/$$file.all.log"); \
	    test "$$got" = "$$want"; \
	    test "$$got" = "$$(grep -c '^theorem ' "proofs/$$file.lean")"; \
	    ! grep "^'$$ns\\." "$(OUT)/$$file.all.log" | grep -Ev '(does not depend on any axioms|depends on axioms: \[(propext|Quot.sound|Classical.choice)(, (propext|Quot.sound|Classical.choice))*\])$$'; \
	  done; \
	  for spec in \
	    "Reject:2" \
	    "AgentReject:3" \
	    "DistributedReject:8" \
	    "RecoveryReject:6" \
	    "HaloMandateReject:6" \
	    "HouseholdReject:6"; do \
	    file="$${spec%%:*}"; want="$${spec#*:}"; \
	    if timeout 60 "$(LEAN)" -DwarningAsError=true "proofs/$$file.lean" > "$(OUT)/$$file.all.log" 2>&1; then \
	      echo "FAIL: $$file unexpectedly compiled"; exit 1; \
	    else test "$$?" = 1; fi; \
	    test "$$(grep -c 'is false' "$(OUT)/$$file.all.log")" = "$$want"; \
	    test "$$(grep -c 'error:' "$(OUT)/$$file.all.log")" = "$$want"; \
	  done; \
	  echo "OK Lean 4 all 12 files: 121/121 theorems + 31/31 broken controls refuted (0 sorry, 0 native_decide, core axioms only)"

check-crypto: pins
	@OMC="$(abspath $(OMC))" timeout 120 bash tests/crypto/run_crypto_tests.sh

check-gate-c: pins
	@OMC="$(abspath $(OMC))" timeout 120 bash tests/gate_c/run_gate_c.sh

check-gate-d: pins
	@timeout 120 bash tests/gate_d/run_gate_d.sh

check-gate-e: pins
	@OMC="$(abspath $(OMC))" timeout 120 bash tests/gate_e/run_gate_e.sh

check-gate-fg: pins
	@timeout 120 bash tests/gate_fg/run_gate_fg.sh "$(OUT)/gate-fg"

check-gate-a: pins
	@timeout 120 bash tests/gate_a/run_gate_a.sh "$(OUT)/gate-a"

check-extras: pins
	@OMC="$(abspath $(OMC))" timeout 120 bash tests/extras/run_extras.sh

verify-linux: all check check-controls check-proof check-isolation check-restart-linux check-races check-damage check-oracle check-agents
	@echo "OK private pilot portable Linux suite (macOS AppKit/Cocoa targets remain macOS-only)"

verify-all: verify-linux check-all-proofs check-crypto check-gate-b check-gate-c check-gate-d check-gate-e check-gate-fg check-gate-a check-extras
	@echo "OK unified private pilot Spark+Mac verification suite (Milestones 0-7, 12/12 Lean 4 files, Gates A-G + Daily-Driver Bridges)"

verify: all check-native check-controls check-proof check-isolation check-restart check-races check-damage check-oracle check-agents
	@echo "OK private pilot suite"
