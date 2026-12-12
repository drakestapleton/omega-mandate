# Test driver for child processes and independent command-line verification.
# The application and its adapters do not use these commands.
.PHONY: check-sessions check-oracle check-damage check-races
check-sessions: $(addprefix $(OUT)/,$(ACTORS) audit keeper)
	@set -eu; bin="$(abspath $(OUT))"; cases="$(abspath tests/process)"; \
	  lab=$$(mktemp -d "$$bin/sessions.XXXXXXXX"); printf '%s\n' "$$lab" >"$$bin/sessions.dir"; \
	  for name in restarts signed-jobs keeper-setup; do \
	    mkdir "$$lab/$$name"; cd "$$lab/$$name"; : > "$$bin/$$name.session"; \
	    while IFS='|' read -r actor expected command; do \
	      case "$$actor" in owner|provider|broker|backup|directory|scout|nova|pip|relay|keeper|successor|clock) ;; *) exit 87;; esac; \
	      rc=0; printf '%s\n' "$$command" | timeout 25 "$$bin/$$actor" >"$$lab/last.out" || rc=$$?; \
	      printf '%s | %s | exit %s\n' "$$actor" "$$command" "$$rc" >>"$$bin/$$name.session"; \
	      cat "$$lab/last.out" >>"$$bin/$$name.session"; test "$$expected" = "$$rc"; \
	    done <"$$cases/$$name.case"; \
	    cmp "$$cases/$$name.out" "$$bin/$$name.session"; echo "OK $$name complete transcript"; \
	  done; \
	  mkdir "$$lab/return"; cp example1.vlt "$$lab/return/"; cd "$$lab/return"; \
	  printf 'verify\n' | timeout 15 "$$bin/keeper"; \
	  cmp example1.vlt "$$lab/keeper-setup/example1.vlt"; \
	  head -c 335 example1.vlt >damaged; printf 'X' >>damaged; mv damaged example1.vlt; \
	  if echo verify | timeout 15 "$$bin/keeper" >denied; then exit 1; else test "$$?" = 36; fi; \
	  echo "OK return to an empty directory and refusal after a changed byte"

# The signed terms of the example are extracted from the independent processes'
# actual proposal records. Use OpenSSL for SHA-256 and Ed25519 outside Omega.
check-oracle: check-sessions
	@set -eu; bin="$(abspath $(OUT))"; file="$(abspath src/attestations.om)"; \
	  lab=$$(cat "$$bin/sessions.dir"); samples="$$lab/signed-jobs"; mkdir "$$lab/oracle"; cd "$$lab/oracle"; \
	  openssl version; \
	  for id in owner droid service issuer; do \
	    grep "^text h_public_$$id " "$$file" | cut -d '"' -f2 | xxd -r -p >"$$id.pub"; \
	    test "$$(wc -c <"$$id.pub")" -eq 32; \
	    printf '302a300506032b6570032100' | xxd -r -p >"$$id.der"; cat "$$id.pub" >>"$$id.der"; \
	  done; \
	  grep '^text h_transcript ' "$$file" | cut -d '"' -f2 | xxd -r -p >transcript; \
	  test "$$(wc -c <transcript)" -eq 821; \
	  grep '^text h_fact ' "$$file" | cut -d '"' -f2 | xxd -r -p >fact.sig; \
	  for pair in 'challenge 54' 'submission 245' 'realm 437' 'lease 629' 'intent 693' 'result 757'; do \
	    set -- $$pair; dd if=transcript bs=1 skip="$$2" count=64 of="$$1.sig" 2>/dev/null; \
	  done; \
	  printf 'OMEN01-CHAL-V1\000' >challenge.msg; cat droid.pub >>challenge.msg; \
	  dd if=transcript bs=1 skip=16 count=38 >>challenge.msg 2>/dev/null; \
	  printf 'OMEN01-SUB-V1\000' >submission.msg; dd if=transcript bs=1 skip=134 count=111 >>submission.msg 2>/dev/null; \
	  printf 'OMPR01-REALM-V1\000' >realm.msg; dd if=transcript bs=1 skip=309 count=128 >>realm.msg 2>/dev/null; \
	  printf 'OMHLV1-LEASE-V1\000' >lease.msg; dd if=transcript bs=1 skip=501 count=128 >>lease.msg 2>/dev/null; \
	  printf 'MANDATE-EXAMPLE-INTENT-V1\000' >intent.msg; printf 'MANDATE-EXAMPLE-RESULT-V1\000' >result.msg; \
	  for stage in intent result; do dd if="$$samples/omega002.txn" bs=1 skip=112 count=256 >>"$$stage.msg" 2>/dev/null; done; \
	  head -c 501 transcript | openssl dgst -sha256 -binary >>intent.msg; \
	  head -c 757 transcript | openssl dgst -sha256 -binary >>result.msg; \
	  printf 'MANDATE-EXAMPLE-FACT-V1\000' >fact.msg; dd if="$$samples/omega006.txn" bs=1 skip=112 count=256 >>fact.msg 2>/dev/null; \
	  printf '%s' 'reader.example|member=yes|actor=303|purpose=entry|nonce=42' | openssl dgst -sha256 -binary >>fact.msg; \
	  for pair in 'service challenge' 'droid submission' 'owner realm' 'service lease' 'owner intent' 'service result' 'issuer fact'; do \
	    set -- $$pair; test "$$(wc -c <"$$2.sig")" -eq 64; \
	    openssl pkeyutl -verify -rawin -pubin -keyform DER -inkey "$$1.der" -sigfile "$$2.sig" -in "$$2.msg" >"$$2.original"; \
	    cp "$$2.msg" changed; printf X >> changed; \
	    if openssl pkeyutl -verify -rawin -pubin -keyform DER -inkey "$$1.der" -sigfile "$$2.sig" -in changed >"$$2.modified" 2>"$$2.error"; then exit 1; else test "$$?" = 1; fi; \
	    grep -q 'Signature Verification Failure' "$$2.modified"; \
	    echo "OK $$2  verified original, rejected altered message"; \
	  done; \
	  shasum -a 256 *.msg *.sig *.der > "$$bin/oracle.sha256"

check-damage: check-sessions
	@set -eu; bin="$(abspath $(OUT))"; lab=$$(cat "$$bin/sessions.dir"); \
	  for name in gap absent-tip absent-event short empty extra stale genesis wrong-tip changed short-tip orphan; do \
	    cp -R "$$lab/restarts" "$$lab/$$name"; cd "$$lab/$$name"; \
	    case "$$name" in \
	      gap) mv omega002.txn event; mv omega002.tip tip;; \
	      absent-tip) mv omega011.tip tip;; \
	      absent-event) mv omega011.txn event;; \
	      short) head -c 95 omega005.txn >short; mv short omega005.txn;; \
	      empty) : > omega011.txn;; \
	      extra) printf X >>omega001.txn;; \
	      stale) cp omega004.txn omega008.txn; cp omega004.tip omega008.tip;; \
	      genesis) printf Q | dd of=omega000.txn bs=1 seek=2 conv=notrunc 2>/dev/null;; \
	      wrong-tip) cp omega008.tip omega011.tip;; \
	      changed) printf X | dd of=omega006.txn bs=1 seek=102 conv=notrunc 2>/dev/null; \
	        head -c 400 omega006.txn | openssl dgst -sha256 -binary >omega006.tip; \
	        dd if=omega006.tip of=omega006.txn bs=1 seek=400 conv=notrunc 2>/dev/null;; \
	      short-tip) head -c 31 omega011.tip >short; mv short omega011.tip;; \
	      orphan) cp omega011.txn omega015.txn; cp omega011.tip omega015.tip;; \
	    esac; \
	    shasum -a 256 omega* >before; \
	    for line in 'OM1 status' 'OM1 resume 11 0 0 0' 'OM1 setup'; do \
	      if echo "$$line" | timeout 15 "$$bin/owner" >result; then exit 1; else test "$$?" = 36; fi; \
	      grep -Fxq 'denied 36' result; \
	    done; \
	    shasum -a 256 omega* >after; cmp before after; \
	    echo "OK $$name   read, change and initialize refused   files unchanged"; \
	  done

check-races: $(addprefix $(OUT)/,owner scout nova provider broker)
	@set -eu; bin="$(abspath $(OUT))"; lab=$$(mktemp -d "$$bin/races.XXXXXXXX"); \
	  printf '%s\n' "$$lab" >"$$bin/races.dir"; \
	  for trial in 1 2 3 4 5 6 7 8; do \
	    mkdir "$$lab/spend-$$trial"; cd "$$lab/spend-$$trial"; \
	    echo 'OM1 setup' | timeout 15 "$$bin/owner" >init; \
	    echo 'OM1 allow 0 0 3000 0' | timeout 15 "$$bin/owner" >>init; \
	    echo 'OM1 allow 1 1 3000 0' | timeout 15 "$$bin/owner" >>init; \
	    (rc=0; echo 'OM1 propose 2 0 3000 0' | timeout 15 "$$bin/scout" >a || rc=$$?; echo $$rc >a.rc) & first=$$!; \
	    (rc=0; echo 'OM1 propose 2 1 3000 0' | timeout 15 "$$bin/nova" >b || rc=$$?; echo $$rc >b.rc) & second=$$!; \
	    wait "$$first"; wait "$$second"; \
	    case "$$(cat a.rc)-$$(cat b.rc)" in 0-20) loser=nova; slot=1;; 20-0) loser=scout; slot=0;; *) exit 84;; esac; \
	    if echo "OM1 propose 3 $$slot 3000 0" | timeout 15 "$$bin/$$loser" >again; then exit 1; else test "$$?" = 20; fi; \
	    echo 'OM1 status' | timeout 15 "$$bin/owner" >state; \
	    grep -qFx 'revision 3' state; grep -qFx 'held_cents 3000' state; \
	    grep -qFx 'committed_cents 0' state; grep -qFx 'automatic_exposure_cents 2000' state; \
	    echo "OK spending $$trial  Scout $$(cat a.rc)  Nova $$(cat b.rc)  retry refused  held 3000"; \
	  done; \
	  for trial in 1 2 3 4 5 6 7 8 stop-first accept-first; do \
	    mkdir "$$lab/withdraw-$$trial"; cd "$$lab/withdraw-$$trial"; \
	    echo 'OM1 setup' | timeout 15 "$$bin/owner" >init; \
	    echo 'OM1 allow 0 0 3000 0' | timeout 15 "$$bin/owner" >>init; \
	    echo 'OM1 propose 1 0 2400 0' | timeout 15 "$$bin/scout" >>init; \
	    printf 'OM1 accept 2 0 2400 0\n' >offer; printf 'OM1 stop 2 0 0 0\n' >stop; \
	    if test "$$trial" = accept-first; then \
	      timeout 15 "$$bin/provider" <offer >a; echo 0 >a.rc; \
	    else \
	      (rc=0; timeout 15 "$$bin/owner" <stop >b || rc=$$?; echo $$rc >b.rc) & second=$$!; \
	      if test "$$trial" = stop-first; then wait "$$second"; fi; \
	      (rc=0; timeout 15 "$$bin/provider" <offer >a || rc=$$?; echo $$rc >a.rc) & first=$$!; \
	      wait "$$first"; if test "$$trial" != stop-first; then wait "$$second"; fi; \
	    fi; \
	    if test "$$trial" = accept-first; then rc=0; timeout 15 "$$bin/owner" <stop >b || rc=$$?; echo $$rc >b.rc; fi; \
	    case "$$(cat a.rc)-$$(cat b.rc)" in \
	      0-23|0-36|0-37) amount=2400; echo 'OM1 stop 3 0 0 0' | timeout 15 "$$bin/owner" >final;; \
	      23-0|36-0|37-0) amount=0; \
	        if echo 'OM1 accept 3 0 2400 0' | timeout 15 "$$bin/provider" >late; then exit 1; else test "$$?" = 25; fi; \
	        echo 'OM1 reject 3 0 2400 0' | timeout 15 "$$bin/provider" >final;; \
	      *) exit 85;; \
	    esac; \
	    echo 'OM1 observe 4 0 2400 0' | timeout 15 "$$bin/broker" >>final; \
	    echo 'OM1 status' | timeout 15 "$$bin/owner" >state; \
	    grep -qFx 'revision 5' state; grep -qFx 'held_cents 0' state; \
	    grep -qFx "committed_cents $$amount" state; grep -qFx 'automatic_exposure_cents 0' state; \
	    echo "OK withdraw $$trial  accept $$(cat a.rc)  stop $$(cat b.rc)  committed $$amount"; \
	  done
