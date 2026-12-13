# Omega Mandate

**Private Mac pilot for fictional exercises only. Keep 1Password and your existing recovery path.** The program takes no live export, uses no personal login, joins no network and spends no money. Its example cryptographic material is deliberately public.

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
- [Source history](baseline/ORIGINS.md) and [private use and licensing](NOTICE.md)

## Reproduce on the development Mac

Use a writable checkout in a path without spaces. The toolchain uses a sibling `omega-mv` Git checkout containing the commit in [PIN](PIN), the matching `omega-harness` checkout and `~/.local/bin/omc`. The Makefile also needs macOS command line tools, `omega-inspector`, GNU `timeout`, `jq`, `lean`, OpenSSL with Ed25519 support and the host's disposable `sandbox-exec` test facility. The [tested versions and hashes](evidence/host/toolchain.out) identify this machine's inputs. No network or owner signing key is required for the build.

```sh
make -j2 OUT=build/recheck verify
```

Use a fresh output directory. `verify` assembles the actual Omega units, exercises the agent channels, test consoles and native UI, verifies the proof and its negative cases, and checks the private app bundle. `make OUT=build/preview pilot` only builds the app. `make check` runs the portable fixture subset. The separate pinned Linux runs, Lean MCP and Wolfram records are preserved in [evidence](evidence/README.md). Make does not call these services.

The app is signed locally with an ad hoc signature. It has no distribution identity or notarization. No personal data, real 1Password export, real signing key, or real money belongs in this project. Keep the repository strictly private (`0700`, backed up only to private storage).

## Unified Spark + Mac Verification Status (Milestones 0-7)

All Pure Seeded Omega (OM-2) modules across Gates A through G compile with the pinned `omega-mv` `6c562dd1` compiler on Spark Linux (`34d611ca...`) and Mac arm64 (`31e72871...`, `target a64macos`, `codesign --verify --strict`), pass `omega-inspector scan --strict --json`, and link against `omega-halo` (`9859e1b`) in closed-realm LAN mode only:

- **20/24 work items `EXERCISED`** (`M01-M12`, `M14-M15`, `M17-M19`, `M21-M22`, `M24`), including dual-host Spark <-> Mac identity, external witness, atomic budget, live provider, `OMVT01` Argon2id/HKDF/ChaCha20 vault, 2-of-3 Shamir recovery, Halo closed-realm `OMEN01`/`OMTN01` + `reconcile3`, M14 parity, M15 zero-disk CXF/1PUX migration, M17 conformance, M18 unlinkable membership proofs, M19 USD sandbox (external processor credential seam open), M21 household roles/recurrence, M22 8/8 operational drills, M03 22/22 sealed unseen suite, and M24 `OMREL01`/`OMWDR01` provenance + restore + withdrawal drills (baseline `AGPL-3.0-only` license boundary must be resolved before any public release).
- **4/24 honestly human/external-gated** (100% of automated technical prerequisites verified): `M13` (`CLOSED_REALM_EXERCISED / BLOCKED_ON_OWNER_DECISION`), `M16` (`SYNTHETIC_CANARY_EXERCISED / BLOCKED_ON_OWNER_CONSENT`), `M20` (`SANDBOX_SUSPENSION_EXERCISED / BLOCKED_ON_EXTERNAL_PROVIDER_AND_OWNER_CONSENT`), and `M23` (`AUTOMATED_A11Y_EXERCISED / READY_FOR_HUMAN_TRIAL`).
- **Lean 4 formal gate (`make check-all-proofs`):** All 12 files (`Ledger`, `Agent`, `Distributed`, `Recovery`, `HaloMandate`, `Household` + 6 `*Reject` suites) verify **118/118** theorems and **28/28** refuted broken models (`sorry_count: 0`, `native_decide_count: 0`, strictly standard core axioms).
- **Unified Spark + Mac command:** `make -j2 OUT=build/final-all verify-all` (Spark Linux + live Mac arm64 dual-host gates) and `make -j2 OUT=build/mac-final-recheck verify` (native Mac AppKit bundle + `sandbox-exec`). See [evidence/all_milestones_receipt.txt](evidence/all_milestones_receipt.txt) and [docs/Implementation.tsv](docs/Implementation.tsv).
