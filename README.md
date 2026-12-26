# Omega Mandate

**Public pilot release (originally authorized by M. Drake Stapleton on 2026-12-13 under `Apache-2.0 WITH LLVM-exception` + `NOTICE`, now under the [MIT License](LICENSE) + `NOTICE`; Interplane + public GitHub mirror) for fictional/synthetic exercises only. Keep 1Password and your existing recovery path.** The program takes no live 1Password export, uses no personal login, joins no network in the core pilot, spends no real money, and ships no owner signing key. Its example cryptographic material is deliberately public synthetic test material.

Mandate asks what a particular droid may do for a particular person. Scout can renew a domain once. The owner keeps control of the account. A service can check a job without receiving the owner's vault. A lost reply keeps part of the budget on hold until the original result is known.

## Start with a job

Use [the agent-first plan](docs/Agent-plan.md) for product direction and the [agent instructions](docs/Droid.md) for the runtime. A preconfigured droid can finish one assigned fictional job without the Mac app. An explicit event starts the work. Routine results go to the calling system. The owner sees a decision only if the rule permits one and the quote needs it.

- [Machine contract](docs/agent-contract.json), [the two tool schemas](docs/agent-tools.json) and [the native message format](docs/Agent-protocol.md)
- [Agent evidence and reproduction](evidence/agent/README.md), [review](evidence/agent/Review.md) and [model boundaries](proofs/Agent-scope.md)
- [Halo analysis, migration criteria and recovery](docs/Execution.md) and [24 work items with responsible roles](docs/Implementation.tsv)

For the Mac development host use `make -j2 OUT=build/agent-check check-agents`. The agents have no owner or recovery tool. The setup and simulated response programs belong to the isolated test host. A fixed executable alone cannot establish secure identity. The project has no network listener or automatic background job.

## Optional desktop diagnostics

Open **Omega Mandate Pilot.app** on the Apple Silicon development Mac. In **Permissions**, open Scout and select **Allow up to $30 → $35 total → Approve $35 once → Accept at service → Lose reply**. Quit and reopen. Check the $35 hold. Open Nova, allow $30 and try $24. Only $15 remains. Pause new work, resolve Scout and inspect **Activity**. Use **Exercises** to explore another outcome without clearing the first one.

- [Controls, recovery and exact reproduction of record 10](docs/Controls.md)
- [Evidence index and limitations](evidence/README.md) and [critical review](evidence/Review.md)
- [Test service and Halo](docs/verification-profile.md), [exchange rehearsal](docs/exchange.md) and [proof scope](proofs/Scope.md)
- [Approved design](docs/approved-design.md), [original plan](docs/approved-plan.tsv) and [initial release tests](docs/acceptance.md)
- [License](LICENSE), [trademark notice](NOTICE), and [pilot scope and licensing](NOTICE.md)

## Reproduce on the development Mac

Use a writable checkout in a path without spaces. The toolchain uses a sibling `omega-mv` Git checkout containing the commit in [PIN](PIN), the matching `omega-harness` checkout and `~/.local/bin/omc`. The Makefile also needs macOS command line tools, `omega-inspector`, GNU `timeout`, `jq`, `lean`, OpenSSL with Ed25519 support and the host's disposable `sandbox-exec` test facility. The [tested versions and hashes](evidence/host/toolchain.out) identify this machine's inputs. No network or owner signing key is required for the build.

```sh
make -j2 OUT=build/recheck verify
```

Use a fresh output directory. `verify` assembles the actual Omega units, exercises the agent channels, test consoles and native UI, verifies the proof and its negative cases, and checks the private app bundle. `make OUT=build/preview pilot` only builds the app. `make check` runs the portable fixture subset. The separate pinned Linux runs, Lean MCP and Wolfram records are preserved in [evidence](evidence/README.md). Make does not call these services.

The app is signed locally with an ad hoc signature. It has no distribution identity or notarization. No personal data, real 1Password export, real owner signing key, or real money belongs in this public repository; all included fixtures and seeds are synthetic test exercises only.

## Unified Spark + Mac Verification Status (Milestones 0-7)

All Pure Seeded Omega (OM-2) modules across Gates A through G and the daily-driver bridges compile with the pinned `omega-mv` `67a26bb1b` compiler on Spark Linux (`6ac2b1e7...`) and Mac arm64 (`31e72871...`, `target a64macos`, `codesign --verify --strict`, using `mac/ng.units` from `NG_REV` `6c562dd1` during the Linux/Mac PIN split), pass `omega-inspector scan --strict --json`, and link against `omega-halo` (`91f775e`, `OM_WAIST_V1.1`, `104/104` Lean 4, `24/24` `OMEV01`) in closed-realm LAN mode only:

- **20/24 work items `EXERCISED`** (`M01-M12`, `M14-M15`, `M17-M19`, `M21-M22`, `M24`), including dual-host Spark <-> Mac weight-bound `OMDI01-V2` (`weights_sha256`, 1 TiB streaming Merkle) identity, external witness (`OMWT01`), atomic budget (`OMMB01` / `OMMB01-HOLD-V1`, 160 B), live provider (`OMMC01` / `OMMC01-CHAL-V1`, 144 B), `OMVT01` Argon2id/HKDF/ChaCha20 vault + real kernel `mlock`/`MADV_DONTDUMP`, 2-of-3 Shamir recovery, Halo closed-realm `OMEN01`/`OMTN01`/`OMHC01` (`OMHC01-RCPT-V1`) + `reconcile3`, M14 parity, M15 zero-disk CXF/1PUX migration, M17 conformance, M18 unlinkable membership proofs, M19 USD sandbox + live RFC 8446 TLS 1.3 HTTPS payee & HMAC-SHA256 webhooks, M21 household roles/recurrence, M22 8/8 operational drills, M03 22/22 sealed unseen suite, and M24 `OMREL01`/`OMWDR01` provenance + restore + withdrawal drills (100% clean-room, now under the [MIT License](LICENSE), `0` AGPL files remaining; public release explicitly authorized by M. Drake Stapleton on 2026-12-13 for Interplane and public GitHub mirror).
- **Daily-driver & TLS 1.3 bridges (`docs/Daily-driver-bridges.md`):** Native macOS Keychain + `LAContext` Touch ID custody (`src/mac_custody/`), Browser Native-Messaging autofill/TOTP/passkey host (`src/browser_bridge/` + zero-tracker `extensions/mandate-autofill/`), and live RFC 8446 TLS 1.3 HTTPS payee + HMAC-SHA256 webhooks (`src/tls_payee/`).
- **4/24 honestly human/external-gated** (100% of automated technical prerequisites verified): `M13` (`CLOSED_REALM_EXERCISED / BLOCKED_ON_OWNER_DECISION`), `M16` (`SYNTHETIC_CANARY_EXERCISED / BLOCKED_ON_OWNER_CONSENT`), `M20` (`SANDBOX_SUSPENSION_EXERCISED / BLOCKED_ON_EXTERNAL_PROVIDER_AND_OWNER_CONSENT`), and `M23` (`AUTOMATED_A11Y_EXERCISED / READY_FOR_HUMAN_TRIAL`, with `setNextKeyView:` tab-order + `setAccessibilityRole:`/`setAccessibilityHelp:` VoiceOver polish).
- **Lean 4 formal gate (`make check-all-proofs`):** All 12 files (`Ledger`, `Agent`, `Distributed`, `Recovery`, `HaloMandate`, `Household` + 6 `*Reject` suites) verify **121/121** theorems and **31/31** refuted broken models:
  - `sorry_count: 0`
  - `native_decide_count: 0`
  - `axioms: [propext, Classical.choice, Quot.sound]`
  - `broken_model_controls: proofs/Reject.lean (2), proofs/AgentReject.lean (3), proofs/DistributedReject.lean (8), proofs/RecoveryReject.lean (6), proofs/HaloMandateReject.lean (6), proofs/HouseholdReject.lean (6)` (**31/31** intentionally broken claims refuted with `is false`, exit `1`).
- **Unified Spark + Mac command:** `make OUT=build/final-all2 verify-all` (Spark Linux + live Mac arm64 dual-host gates + daily-driver bridges) and `make -j2 OUT=build/mac-final2 verify` (native Mac AppKit bundle + `sandbox-exec`). See [evidence/all_milestones_receipt.txt](evidence/all_milestones_receipt.txt) and [docs/Implementation.tsv](docs/Implementation.tsv).
