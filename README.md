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

The app is signed locally with an ad hoc signature. It has no distribution identity or notarization. It is a model of permissions and failure handling, with a simulated owner and service on one Mac. Independent custody, authentic service commitments, credentials on real devices, multi-device safety, accessibility acceptance and public distribution remain open. No personal data should enter this project. Keep the pilot separate from Halo and private.
