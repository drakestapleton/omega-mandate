# Local host test orchestration. The executables use only seeded Omega.
AG_NAMES := scout nova pip relay
AG_MCP := $(addprefix mandate-,$(AG_NAMES))
AG_WIRE := $(addprefix droid-,$(AG_NAMES))
AG_UNITS := ordinary cases history crash
AG_TESTS := $(addprefix agent-,$(AG_UNITS)) agent-decode agent-result agent-reply agent-loop
AG_HOST := prepare exceptions next-job
AG_ALL := $(AG_MCP) $(AG_WIRE) $(AG_HOST) $(AG_TESTS)
PROGRAMS += $(AG_ALL)
AG_START := $(CHECK_TEXT) $(ENGINE) $(STORAGE) $(ASSERT) agent/catalog.om
AG_ENGINE := $(AG_START) agent/history.om agent/drive.om
AG_RESULT := $(AG_ENGINE) agent/io.om agent/hex.om agent/result.om
AG_JSON := vendor/omega/json.om agent/decode.om
AG_RULES := tests/agent/check.mk

$(OUT)/prepare.om: $(AG_START) agent/seed.om agent/prepare.om
$(OUT)/exceptions.om: $(AG_ENGINE) agent/io.om agent/review.om agent/inbox.om
$(OUT)/agent-reply.om: $(AG_ENGINE) agent/hex.om agent/frame.om agent/review.om tests/agent/reply.om
$(OUT)/next-job.om: $(CHECK_TEXT) $(ASSERT) agent/hex.om agent/frame.om agent/peer.om
$(OUT)/agent-decode.om: $(CHECK_TEXT) $(ASSERT) agent/hex.om $(AG_JSON) tests/agent/decode.om
$(OUT)/agent-result.om: $(AG_RESULT) tests/agent/result.om
$(addprefix $(OUT)/,$(addsuffix .om,$(AG_MCP))): $(OUT)/mandate-%.om: $(AG_RESULT) src/roles/%.om $(AG_JSON) agent/reply.om agent/stdio.om agent/main.om
$(OUT)/agent-loop.om: $(AG_RESULT) src/roles/scout.om $(AG_JSON) agent/reply.om agent/stdio.om agent/seed.om tests/agent/loop.om
$(addprefix $(OUT)/,$(addsuffix .om,$(AG_WIRE))): $(OUT)/droid-%.om: $(AG_ENGINE) src/roles/%.om agent/io.om agent/hex.om agent/frame.om agent/wire.om
$(addprefix $(OUT)/agent-,$(addsuffix .om,$(AG_UNITS))): $(OUT)/agent-%.om: $(AG_ENGINE) agent/seed.om tests/agent/check.om tests/agent/%.om
$(addprefix $(OUT)/,$(addsuffix .om,$(AG_ALL))): $(AG_RULES)

.PHONY: agents check-agents check-agent-units check-agent-coverage
agents: $(addprefix $(OUT)/,$(AG_ALL))
check-agents: check-agent-coverage check-agent-units
	@echo 'OK agent-led fictional exercises'

check-agent-units: agents
	@set -eu; root="$(abspath tests/agent/data)"; bin="$(abspath $(OUT))"; \
	  for name in $(AG_UNITS); do \
	    dir=$$(mktemp -d "$$bin/unit.XXXXXXXX"); \
	    (cd "$$dir" && timeout 40 "$$bin/agent-$$name") >"$$bin/agent-$$name.out"; \
	    cmp "$$root/$$name.out" "$$bin/agent-$$name.out"; cat "$$bin/agent-$$name.out"; \
	  done; \
	  timeout 10 "$$bin/agent-decode" <"$$root/input.in" >"$$bin/agent-decode.out"; grep -qx '6' "$$bin/agent-decode.out"; \
	  timeout 10 "$$bin/agent-result" >"$$bin/agent-result.out"; \
	  awk 'NR%2' "$$bin/agent-result.out" | jq -c . >"$$bin/structured.out"; \
	  awk 'NR%2==0 {print "\"" $$0 "\""}' "$$bin/agent-result.out" | jq -cr 'fromjson' >"$$bin/quoted.out"; \
	  cmp "$$bin/structured.out" "$$bin/quoted.out"; test "$$(wc -l <"$$bin/quoted.out")" -eq 14; \
	  jq -se 'map(.state) | unique | length == 14' "$$bin/quoted.out" >/dev/null; \
	  jq -se 'map(select(.state|IN("blocked","changed","unavailable","reference_mismatch"))) | length==4 and all(length==5)' "$$bin/quoted.out" >/dev/null; \
	  timeout 10 "$$bin/next-job" <"$$root/peer.in" >"$$bin/next-job.out"; cmp "$$root/peer.out" "$$bin/next-job.out"; \
	  echo 'OK structured and text parity across 14 states and numeric peer'

check-agent-coverage: agents
	@set -eu; for name in $(AG_ALL); do \
	  base="$(abspath $(OUT))/$$name"; n=$$(grep -c '^fn ' "$$base.om"); \
	  if test "$$n" -le 256; then \
	    test "$$n" = "$$(jq -r .functions "$$base.scan")"; \
	  else \
	    sed '/^fn js_hg /,$$d' "$$base.om" >"$$base.leading.om"; \
	    { head -n 1 "$$base.om"; grep -E '^(text|const|global) ' "$$base.om"; sed -n '/^fn ag_amount /,$$p' "$$base.om"; } >"$$base.trailing.om"; \
	    for side in leading trailing; do \
	      omega-inspector scan "$$base.$$side.om" --strict --json >"$$base.$$side.scan"; \
	      test "$$(grep -c '^fn ' "$$base.$$side.om")" = "$$(jq -r .functions "$$base.$$side.scan")"; \
	    done; \
	    grep '^fn ' "$$base.om" | LC_ALL=C sort >"$$base.functions"; \
	    cat "$$base.leading.om" "$$base.trailing.om" | grep '^fn ' | LC_ALL=C sort -u >"$$base.covered"; \
	    cmp "$$base.functions" "$$base.covered"; \
	  fi; echo "OK $$name  $$n declarations covered"; \
	done

.PHONY: check-agent-protocol
check-agents: check-agent-protocol
check-agent-protocol: agents docs/agent-tools.json
	@set -eu; bin="$(abspath $(OUT))"; root="$(abspath tests/agent/data)"; \
	  lab=$$(mktemp -d "$$bin/protocol.XXXXXXXX"); cd "$$lab"; \
	  for role in $(AG_NAMES); do \
	    host="$$bin/mandate-$$role"; \
	    timeout 12 "$$host" <"$$root/protocol.in" >answers; \
	    jq -se --arg app "omega-mandate-$$role" 'length==6 and .[0].result._meta["io.modelcontextprotocol/serverInfo"].name==$$app and .[3].result.serverInfo.name==$$app and .[1].result.resultType=="complete" and .[4].result=={} and .[2].result.isError and .[5].result.structuredContent.state=="unavailable"' answers >/dev/null; \
	    timeout 12 "$$host" <"$$root/tools.in" >list; \
	    jq -S '.result.tools' list >tools; jq -S '.result|{tools}' list >schema; cmp "$(abspath docs/agent-tools.json)" schema; \
	  done; \
	  jq -e 'map(.name)==["mandate_check","mandate_run"] and all(.inputSchema.additionalProperties==false) and .[0].inputSchema.properties=={} and .[1].inputSchema.required==["reference"] and (.[1].inputSchema.properties|keys)==["reference"]' tools >/dev/null; \
	  printf '1\n' | timeout 20 "$$bin/prepare" >/dev/null; host="$$bin/mandate-scout"; \
	  timeout 12 "$$host" <"$$root/check.in" >read; ref=$$(jq -er '.result.structuredContent.reference' read); \
	  for part in negative classic run; do sed "s/TOKEN64/$$ref/g" "$$root/$$part.in" >"$$part.in"; done; \
	  timeout 16 "$$host" <negative.in >negative; jq -r '[ (.id//"-"),.error.code ]|@tsv' negative >got; cmp got "$$root/errors.tsv"; \
	  jq -se 'map(select(.id==14))[0].error.data=={"requested":"2099-01-01","supported":["2026-07-28","2025-11-25"]}' negative >/dev/null; \
	  timeout 16 "$$host" <classic.in >classic; \
	  jq -se 'length==4 and .[1].error.code == -32600 and .[3].result.structuredContent.state=="ready"' classic >/dev/null; \
	  jq -sS '.[2].result.tools' classic >classic-tools; cmp classic-tools tools; \
	  for i in 1 2; do \
	    if test "$$i" = 1; then head -c $$(($$(wc -c <run.in) - 1)) run.in >bad; \
	    else { printf "%08193d" 0; cat run.in run.in; } > bad; fi; \
	    if timeout 12 "$$host" <bad >rejected; then exit 1; else test "$$?" = 21; fi; test ! -s rejected; \
	  done; \
	  test ! -e omega005.txn; test ! -e send-000.job; \
	  { head -c 13 run.in; tail -c +14 run.in; cat run.in; } | timeout 20 "$$host" "$$lab" >pair; \
	  jq -se 'length==2 and .[0]==.[1] and .[0].result.structuredContent.state=="completed" and all(.result.structuredContent==(.result.content[0].text|fromjson))' pair >/dev/null; \
	  timeout 16 "$$host" "$$lab" <run.in >restart; head -n 1 pair >first; cmp first restart; \
	  timeout 16 "$$bin/mandate-nova" "$$lab" <run.in >sibling; \
	  jq -e '.result.isError and .result.structuredContent.state=="reference_mismatch" and (.result.structuredContent|length)==5' sibling >/dev/null; \
	  test -f omega009.tip; test ! -e omega010.txn; \
	  if timeout 10 "$$host" . <run.in >rejected; then exit 1; else test "$$?" = 39; fi; test ! -s rejected; \
	  test "$$(wc -l <negative.in)" -eq 43; echo 'OK 43 rejected or ignored inputs and two truncated or oversized frames. Both tool protocols. Stable receipt on restart.'

.PHONY: check-agent-native
check-agents: check-agent-native
check-agent-native: agents $(OUT)/owner
	@set -eu; bin="$(abspath $(OUT))"; lab=$$(mktemp -d "$$bin/wire.XXXXXXXX"); profile="$(abspath tests/request.sb)"; \
	  printf '%s\n' "$$lab" >"$$bin/wire.dir"; cd "$$lab"; export LC_ALL=C; \
	  if echo 9 | timeout 10 "$$bin/prepare"; then exit 1; else test "$$?" = 21; fi; \
	  if timeout 10 "$$bin/exceptions" >empty; then exit 1; else test "$$?" = 36; fi; test ! -s empty; \
	  echo 1 | timeout 15 "$$bin/prepare"; \
	  if echo 1 | timeout 15 "$$bin/prepare"; then exit 1; else test "$$?" = 37; fi; \
	  for s in 'OM1 approve 5 0 3500 5' 'OMDJ01 2 123' 'OMDJ01 1 ' 'OMDJ01 3' ''; do \
	    if printf '%s\n' "$$s" | timeout 15 "$$bin/droid-scout" >bad; then exit 1; else test "$$?" = 21; fi; test ! -s bad; \
	  done; \
	  if printf 'OMDJ01 1\nOMDJ01 1\n' | timeout 15 "$$bin/droid-scout" >bad; then exit 1; else test "$$?" = 21; fi; \
	  test ! -e omega005.txn; \
	  slot=0; for role in $(AG_NAMES); do \
	    exe="$$bin/droid-$$role"; echo 'OMDJ01 1' | timeout 15 "$$exe" "$$lab" >"$$role.state"; \
	    grep -Eq '^OMDR01 01 1 [0-9a-f]{64} 0{64}$$' "$$role.state"; \
	    timeout 12 /usr/bin/env -i /usr/bin/sandbox-exec -D "PROGRAM=$$bin/next-job" -f "$$profile" "$$bin/next-job" <"$$role.state" >"$$role.job"; \
	    grep -Eq '^OMDJ01 2 [0-9a-f]{64}$$' "$$role.job"; \
	    timeout 25 "$$exe" "$$lab" <"$$role.job" >"$$role.done"; \
	    grep -Eq '^OMDR01 07 0 [0-9a-f]{64} [0-9a-f]{64}$$' "$$role.done"; \
	    test "$$(cut -d' ' -f4 "$$role.state")" = "$$(cut -d' ' -f4 "$$role.done")"; \
	    timeout 12 "$$bin/next-job" <"$$role.done" >stop; test ! -s stop; \
	    sed 's/OMDR01 07 0/OMDR01 07 1/' "$$role.done" >bad; \
	    if timeout 12 "$$bin/next-job" <bad >rejected; then exit 1; else test "$$?" = 21; fi; test ! -s rejected; \
	    test "$$(wc -c <send-00$$slot.job)" -eq 64; \
	    tip=$$(ls omega*.tip | tail -1); \
	    { printf 'OMRCPT01'; tail -c 32 plan0001.cfg; printf "%02x00000000000000" "$$slot" | xxd -r -p; xxd -p -c32 "$$tip" | tr -d '\n'; } >material; \
	    test "$$(wc -c <material)" -eq 112; test "$$(shasum -a 256 material | cut -c1-64)" = "$$(cut -d' ' -f5 "$$role.done")"; \
	    timeout 20 "$$bin/exceptions" "$$lab" >pending; test ! -s pending; slot=$$((slot+1)); \
	  done; \
	  shasum -a 256 omega* send* plan0001.cfg >before; \
	  for role in $(AG_NAMES); do \
	    timeout 25 "$$bin/droid-$$role" <"$$role.job" >after; cmp "$$role.done" after; \
	    timeout 25 "$$bin/mandate-$$role" <"$(abspath tests/agent/data/check.in)" >tool; \
	    test "$$(jq -er .result.structuredContent.receipt tool)" = "$$(cut -d' ' -f5 "$$role.done")"; \
	  done; \
	  shasum -a 256 omega* send* plan0001.cfg >again; cmp before again; \
	  echo 'OM1 status' | timeout 20 "$$bin/owner" >audit; grep -Fx 'revision 20' audit; \
	  grep -Fx 'committed_cents 3900' audit; grep -Fx 'held_cents 0' audit; \
	  test "$$(cut -d' ' -f5 *.done | sort -u | wc -l)" -eq 4; \
	  mkdir other; (cd other && echo 1 | timeout 15 "$$bin/prepare" >/dev/null); \
	  timeout 15 "$$bin/droid-scout" "$$lab/other" <scout.job >cross; grep -Eq '^OMDR01 11 6 0{64} 0{64}$$' cross; test ! -e other/omega005.txn; \
	  echo 'OMDJ01 1' | timeout 15 "$$bin/droid-scout" "$$lab/other" >new; timeout 15 "$$bin/next-job" <new >other-job; \
	  timeout 20 "$$bin/droid-scout" "$$lab/other" <other-job >new; grep -q '^OMDR01 07 0 ' new; \
	  test "$$(cut -d' ' -f5 new)" != "$$(cut -d' ' -f5 scout.done)"; \
	  echo 'OK four native jobs with sandboxed peer. Matching MCP and independent receipts, silent owner channel and no change on repeat.'

.PHONY: check-agent-contention
check-agents: check-agent-contention
check-agent-contention: agents $(OUT)/owner
	@set -eu; bin="$(abspath $(OUT))"; lab=$$(mktemp -d "$$bin/contention.XXXXXXXX"); \
	  printf '%s\n' "$$lab" >"$$bin/contention.dir"; cd "$$lab"; \
	  for turn in 1 2 3 4 5 6 7 8; do \
	    for kind in same competing review; do \
	      mkdir "$$kind-$$turn"; cd "$$kind-$$turn"; \
	      roles='scout scout scout scout'; mode=1; \
	      if test "$$kind" = competing; then roles='scout nova'; mode=8; fi; \
	      if test "$$kind" = review; then mode=2; fi; \
	      echo "$$mode" | timeout 15 "$$bin/prepare" >/dev/null; \
	      for role in scout nova; do \
	        echo 'OMDJ01 1' | timeout 12 "$$bin/droid-$$role" >state; \
	        timeout 12 "$$bin/next-job" <state >"$$role.req"; test -s "$$role.req"; \
	      done; \
	      pids=''; i=0; for role in $$roles; do \
	        i=$$((i+1)); timeout 25 "$$bin/droid-$$role" <"$$role.req" >"result.$$i" & pids="$$pids $$!"; \
	      done; \
	      for pid in $$pids; do wait "$$pid"; done; \
	      for file in result.*; do \
	        grep -Eq '^OMDR01 (03 3|05 5|06 1|07 0|08 0|12 7|14 6) [0-9a-f]{64} [0-9a-f]{64}$$' "$$file"; \
	        case "$$kind" in \
	          same) grep -Eq '^OMDR01 (05 5|06 1|07 0|12 7|14 6) ' "$$file" ;; \
	          competing) grep -Eq '^OMDR01 (07 0|08 0|12 7|14 6) ' "$$file" ;; \
	          review) grep -Eq '^OMDR01 (03 3|12 7|14 6) ' "$$file" ;; \
	        esac; \
	      done; \
	      if test "$$kind" = same; then \
	        echo 'OMDJ01 1' | timeout 12 "$$bin/droid-scout" >settled; \
	        grep -Eq '^OMDR01 (06 1|07 0) ' settled; \
	        if grep -q '^OMDR01 06 1 ' settled; then \
	          timeout 20 "$$bin/droid-scout" <scout.req >continued; grep -q '^OMDR01 07 0 ' continued; \
	        fi; \
	        for i in 1 2 3 4; do echo 'OMDJ01 1' | timeout 15 "$$bin/droid-scout" >"final.$$i"; grep -q '^OMDR01 07 0 ' "final.$$i"; cmp final.1 "final.$$i"; done; \
	        for file in result.*; do if grep -q '^OMDR01 07 0 ' "$$file"; then cmp final.1 "$$file"; fi; done; \
	      fi; \
	      echo 'OM1 status' | timeout 18 "$$bin/owner" >audit; \
	      timeout 20 "$$bin/exceptions" >pending; grep -Fqx 'held_cents 0' audit; \
	      if test "$$kind" = review; then \
	        grep -Fqx 'revision 5' audit; grep -Fqx 'committed_cents 0' audit; \
	        test "$$(wc -l <pending)" -eq 1; jq -e '.decision==5' pending >/dev/null; \
	        test ! -e send-000.job; grep -hq '^OMDR01 03 3 ' result.*; \
	      else \
	        grep -Fqx 'revision 9' audit; test ! -s pending; \
	        test "$$(ls send-*.job | wc -l)" -eq 1; \
	        if test "$$kind" = same; then cat final.1 >winner; else grep -h '^OMDR01 07 0 ' result.* >winner; fi; \
	        test "$$(wc -l <winner)" -eq 1; \
	        for file in omega*.txn; do od -An -tu8 -j 64 -N 8 "$$file" | tr -d ' '; done >verbs; \
	        for v in 4 7 10 18 21; do test "$$(grep -c "^$$v$$" verbs)" = 1; done; \
	        if test "$$kind" = same; then grep -Fqx 'committed_cents 2400' audit; \
	        else \
	          grep -Fqx 'committed_cents 3000' audit; \
	          echo 'OMDJ01 1' | timeout 12 "$$bin/droid-scout" >a; echo 'OMDJ01 1' | timeout 12 "$$bin/droid-nova" >b; \
	          test "$$(grep -h '^OMDR01 08 0 ' a b | wc -l)" -eq 1; test "$$(grep -h '^OMDR01 07 0 ' a b | wc -l)" -eq 1; \
	        fi; \
	      fi; \
	      for file in result.*; do printf '%s\t%s\t%s\t' "$$kind" "$$turn" "$$file"; cut -d' ' -f2,3 "$$file"; done >>"$$lab/attempts.tsv"; \
	      cd "$$lab"; \
	    done; \
	  done; \
	  test "$$(wc -l <attempts.tsv)" -eq 80; \
	  echo 'OK 24 contention trials with 80 process calls. One effect, one shared-budget winner or one pending decision per trial.'

.PHONY: check-agent-exceptions
check-agents: check-agent-exceptions
check-agent-exceptions: agents $(OUT)/owner
	@set -eu; bin="$(abspath $(OUT))"; lab=$$(mktemp -d "$$bin/exception.XXXXXXXX"); \
	  printf '%s\n' "$$lab" >"$$bin/exception.dir"; cd "$$lab"; \
	  for caseid in approve decline stop other; do \
	    mkdir "$$caseid"; cd "$$caseid"; echo 2 | timeout 15 "$$bin/prepare" >/dev/null; \
	    echo 'OMDJ01 1' | timeout 15 "$$bin/droid-scout" >available; grep -q '^OMDR01 02 2 ' available; \
	    timeout 15 "$$bin/exceptions" >empty; test ! -s empty; timeout 15 "$$bin/next-job" <available >scout; \
	    sed 's/OMDJ01 2/OMDW01 1/' scout >early; timeout 15 "$$bin/droid-scout" <early >probe; cmp available probe; test ! -e omega005.txn; \
	    for i in 1 2 3 4; do \
	      timeout 15 "$$bin/droid-scout" <scout >asked; grep -q '^OMDR01 03 3 ' asked; \
	      timeout 15 "$$bin/droid-scout" <early >probe; cmp asked probe; timeout 15 "$$bin/next-job" <asked >idle; test ! -s idle; \
	      timeout 15 "$$bin/exceptions" >"row.$$i"; cmp row.1 "row.$$i"; \
	    done; \
	    test "$$(wc -l <row.1)" -eq 1; test ! -e omega006.txn; \
	    jq -e '.decision==5 and .payee=="Cedar Domains" and .droid=="Scout" and .site=="orbit.example" and .total_including_tax_and_fees_cents==3500 and .automatic_limit_cents==3000 and .scope=="this_occurrence_only"' row.1 >/dev/null; \
	    req=$$(jq -er .request row.1); printf 'OMDX01 1 %s\n' "$$req" >yes; printf 'OMDX01 2 %s\n' "$$req" >no; \
	    { printf 'OMASK001'; tail -c 32 plan0001.cfg; cat omega005.tip; } >material; test "$$req" = "$$(shasum -a 256 material | cut -c1-64)"; \
	    if timeout 15 "$$bin/droid-scout" <yes >bad; then exit 1; else test "$$?" = 21; fi; \
	    if printf 'OMDX01 1 %s\n' "$$(cut -d' ' -f3 scout)" | timeout 15 "$$bin/agent-reply"; then exit 1; else test "$$?" = 23; fi; \
	    test ! -e omega006.txn; \
	    case "$$caseid" in \
	      approve) \
	        echo 'OMDJ01 1' | timeout 15 "$$bin/droid-nova" >state; timeout 15 "$$bin/next-job" <state >nova; \
	        timeout 20 "$$bin/droid-nova" <nova >done; grep -q '^OMDR01 07 0 ' done; \
	        timeout 15 "$$bin/exceptions" >still; cmp row.1 still; \
	        timeout 15 "$$bin/agent-reply" <yes >signal; cmp early signal; \
	        timeout 15 "$$bin/droid-nova" <signal >misrouted; grep -q '^OMDR01 11 6 ' misrouted; \
	        timeout 25 "$$bin/droid-scout" <signal >done; grep -q '^OMDR01 07 0 ' done; \
	        timeout 25 "$$bin/droid-scout" <signal >repeated; cmp done repeated; \
	        echo 'OM1 status' | timeout 15 "$$bin/owner" >state; grep -Fqx 'committed_cents 5000' state ;; \
	      decline) \
	        timeout 15 "$$bin/agent-reply" <no >signal; cmp early signal; timeout 15 "$$bin/droid-scout" <signal >stopped; grep -q '^OMDR01 09 0 ' stopped; \
	        for i in 1 2; do timeout 15 "$$bin/droid-scout" <scout >blocked; grep -q '^OMDR01 09 0 ' blocked; done; \
	        test ! -e omega007.txn; test ! -e send-000.job ;; \
	      stop) \
	        echo 'OM1 stop 5 0 0 0' | timeout 15 "$$bin/owner" >/dev/null; \
	        timeout 15 "$$bin/droid-scout" <scout >stale; grep -q '^OMDR01 11 6 ' stale; \
	        echo 'OMDJ01 1' | timeout 15 "$$bin/droid-scout" >closed; grep -q '^OMDR01 13 0 ' closed ;; \
	      other) \
	        if timeout 15 "$$bin/agent-reply" <../approve/yes; then exit 1; else test "$$?" = 23; fi; \
	        test ! -e omega006.txn; timeout 15 "$$bin/agent-reply" <no >signal ;; \
	    esac; \
	    if timeout 15 "$$bin/agent-reply" <yes; then exit 1; else test "$$?" = 23; fi; \
	    timeout 20 "$$bin/exceptions" >empty; test ! -s empty; cd "$$lab"; \
	  done; echo 'OK exact ticket survived another job. Wake after answer, safe replay and no action from early, misrouted or stale signals.'

.PHONY: check-agent-failure
check-agents: check-agent-failure
check-agent-failure: agents $(OUT)/owner
	@set -eu; bin="$(abspath $(OUT))"; lab=$$(mktemp -d "$$bin/hidden.XXXXXXXX"); \
	  printf '%s\n' "$$lab" >"$$bin/hidden.dir"; cd "$$lab"; \
	  for mode in 3 4 5 6 7; do \
	    mkdir "$$mode"; cd "$$mode"; echo "$$mode" | timeout 20 "$$bin/prepare" >/dev/null; \
	    echo 'OMDJ01 1' | timeout 15 "$$bin/droid-scout" >state; timeout 15 "$$bin/next-job" <state >job; \
	    if test "$$mode" = 5 || test "$$mode" = 6; then \
	      grep -Eq '^OMDR01 08 0 0{64} 0{64}$$' state; test ! -s job; \
	      timeout 15 "$$bin/mandate-scout" <"$(abspath tests/agent/data/check.in)" >json; \
	      jq -e '.result.structuredContent | .state=="blocked" and length==5' json >/dev/null; test ! -e omega005.txn; \
	    else \
	      timeout 20 "$$bin/droid-scout" <job >answer; \
	      case $$mode in \
	        3) \
	          grep -Eq '^OMDR01 05 4 [0-9a-f]{64} 0{64}$$' answer; \
	          echo 'OMDJ01 1' | timeout 20 "$$bin/droid-nova" >sibling; grep -q '^OMDR01 08 0 ' sibling; \
	          echo 'OM1 status' | timeout 20 "$$bin/owner" >ledger; grep -Fqx 'held_cents 3500' ledger; \
	          timeout 15 "$$bin/next-job" <answer >observe; cmp observe job; \
	          timeout 20 "$$bin/droid-scout" <observe >seen; grep -q '^OMDR01 06 1 ' seen; \
	          test -f omega008.txn; test ! -e omega009.txn; \
	          timeout 20 "$$bin/droid-scout" <job >done; grep -q '^OMDR01 07 0 ' done; \
	          test -f omega010.txn; test ! -e omega011.txn ;; \
	        4) \
	          grep -q '^OMDR01 10 0 ' answer; echo 'OM1 status' | timeout 15 "$$bin/owner" >ledger; \
	          grep -Fqx 'held_cents 0' ledger; grep -Fqx 'committed_cents 0' ledger ;; \
	        7) \
	          grep -Eq '^OMDR01 05 5 [0-9a-f]{64} 0{64}$$' answer; \
	          timeout 15 "$$bin/next-job" <answer >idle; test ! -s idle; \
	          timeout 20 "$$bin/droid-scout" <job >repeat; cmp answer repeat; \
	          echo 'OM1 status' | timeout 15 "$$bin/owner" >ledger; grep -Fqx 'held_cents 2400' ledger; \
	          test -f omega006.txn; test ! -e omega007.txn ;; \
	      esac; test "$$(ls send-*.job|wc -l)" -eq 1; \
	    fi; \
	    timeout 15 "$$bin/exceptions" >pending; test ! -s pending; cd "$$lab"; \
	  done; \
	  for damage in config marker missing incomplete gap wrong; do \
	    cp -R 3 "$$damage"; cd "$$damage"; \
	    case "$$damage" in \
	      config) printf 'X' >>plan0001.cfg ;; \
	      marker) printf 'X' >>send-000.job ;; \
	      missing) mv send-000.job removed ;; \
	      incomplete) mv omega010.tip removed ;; \
	      gap) mv omega008.tip removed; mv omega008.txn partial ;; \
	      wrong) cp ../4/send-000.job send-000.job ;; \
	    esac; \
	    timeout 20 "$$bin/droid-scout" <job >refused; grep -Eq '^OMDR01 12 7 0{64} 0{64}$$' refused; \
	    if timeout 20 "$$bin/exceptions" >pending; then exit 1; else test "$$?" = 36; fi; test ! -s pending; \
	    test ! -e omega011.txn; cd "$$lab"; \
	  done; \
	  echo 'OK observation before settlement. Hard refusal, unavailable authority and ambiguous delivery stay quiet. Six damage cases closed.'

.PHONY: check-agent-loop check-agent-proof
check-agents: check-agent-loop check-agent-proof
check-agent-loop: agents
	@set -eu; bin="$(abspath $(OUT))"; lab=$$(mktemp -d "$$bin/loop.XXXXXXXX"); cd "$$lab"; \
	  timeout 25 "$$bin/agent-loop" <"$(abspath tests/agent/data/loop.in)" >"$$bin/loop.jsonl"; \
	  jq -se 'length==8 and .[1].result.structuredContent.state=="ready" and .[2].error.code == -32602 and .[3].result.structuredContent.state=="completed" and .[3].result.structuredContent==.[4].result.structuredContent and .[3].result.structuredContent==.[6].result.structuredContent and .[7].error.code == -32602' "$$bin/loop.jsonl" >/dev/null; \
	  test -f omega009.tip; test ! -e omega010.txn; \
	  if timeout 15 "$$bin/agent-loop" </dev/null; then exit 1; else test "$$?" = 39; fi; \
	  echo 'OK two-protocol job with rejected price, duplicate call, legacy read and forbidden decision'

check-agent-proof: | $(OUT)
	@! grep -nE '(^|[^A-Za-z0-9_])(axiom|sorry|admit|native_decide|unsafe|opaque)([^A-Za-z0-9_]|$$)' proofs/Agent.lean proofs/AgentReject.lean
	@timeout 60 lean -DwarningAsError=true proofs/Agent.lean >"$(OUT)/Agent.lean.log"
	@test "$$(grep -c "^'Agent\\." "$(OUT)/Agent.lean.log")" = "$$(grep -c '^theorem ' proofs/Agent.lean)"
	@! grep "^'Agent\\." "$(OUT)/Agent.lean.log" | grep -Ev '(does not depend on any axioms|depends on axioms: \[(propext|Quot.sound|Classical.choice)(, (propext|Quot.sound|Classical.choice))*\])$$'
	@if timeout 60 lean -DwarningAsError=true proofs/AgentReject.lean >"$(OUT)/AgentReject.lean.log" 2>&1; then exit 1; else test "$$?" = 1; fi
	@test "$$(grep -c 'is false' "$(OUT)/AgentReject.lean.log")" = 3
	@test "$$(grep -c 'error:' "$(OUT)/AgentReject.lean.log")" = 3
	@echo "OK agent proof, axiom reports and three rejected false claims"

AG_DEFECTS := $(sort $(wildcard tests/agent/defects/*.patch))
.PHONY: check-agent-controls
check-agents: check-agent-controls
check-agent-controls: check-agent-units
	@test "$(words $(AG_DEFECTS))" = 9
	@cd "$(OUT)" && shasum -a 256 -c "$(abspath tests/agent/defects/base.sha256)"
	@mkdir -p "$(OUT)/defects"
	@set -eu; for change in $(AG_DEFECTS); do \
	  name=$$(basename "$$change" .patch); unit=$$(printf '%s' "$$name" | cut -d- -f1); \
	  alt="$(abspath $(OUT))/defects/$$name"; \
	  patch -sf -o "$$alt.om.new" "$(OUT)/agent-$$unit.om" < "$$change"; mv "$$alt.om.new" "$$alt.om"; \
	  omega-inspector scan "$$alt.om" --strict --json > "$$alt.scan"; \
	  test "$$(grep -c '^fn ' "$$alt.om")" = "$$(jq -r .functions "$$alt.scan")"; \
	  { printf 'target a64macos\n'; cat "$$alt.om"; } | timeout 40 "$(OMC)" > "$$alt"; \
	  chmod 700 "$$alt"; codesign --force --sign - "$$alt"; codesign --verify --strict "$$alt"; \
	  dir=$$(mktemp -d "$(abspath $(OUT))/omission.XXXXXXXX"); \
	  if (cd "$$dir" && timeout 35 "$$alt") >"$$alt.txt"; then echo "survived $$name"; exit 1; else code=$$?; fi; \
	  test "$$code" = 81; grep -Eq '^First failed assertion  [0-9]+$$' "$$alt.txt"; \
	  printf '%s  rejected  exit %s  ' "$$name" "$$code"; cat "$$alt.txt"; \
	done
