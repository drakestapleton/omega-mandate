# Omega Mandate Gate D Decision Record (M12 & M13)

## 1. Executive Summary & Honest Gate D Status

**What this unlocks:** A Mac-controlled Omega Mandate owner and broker can now authorize exactly one closed-realm Base admission against a separately controlled Spark Omega Halo issuer and exit, meter real encrypted traffic end-to-end, and cryptographically reconcile all three independent parties' records with zero extra leases and zero cross-realm bleed.

- **Technical Gate D Verification (M12 + M13):** **PASS** (live dual-host Spark AArch64 Issuer/Exit <-> Mac Apple Silicon ARM64 Owner/Broker/Relay, `dual_host=1`, all 7 cases `a..g` + 13 live negative controls + 4/4 `omega-inspector --strict` CLEAN + 21/21 Lean 4 theorems + 6/6 Lean 4 broken-model refutations).
- **External Owner / Production Halo Pilot Status:** **CLOSED_REALM_ONLY (BLOCKED_ON_OWNER_CONSENT for any public Halo network or production credentials).** All runs used synthetic closed-realm keys on ephemeral `127.0.0.1` SSH-forwarded LAN ports (`Realm 42001..42004`). Zero public Halo relays, zero real accounts, and zero personal vault files were touched.

## 2. Independent Control Topology & Toolchain Pins

| Role | Host & Isolation | Pure-OM-2 Binaries & Toolchain | Secret Boundary |
| --- | --- | --- | --- |
| **Owner Authority** | Mac (`Apple Silicon ARM64`) | `src/gate_d/halo_adapter.om` compiled with pinned Mac `omc` (`SHA-256 31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72`) | Owns `OWNER_SEED` exclusively on Mac; shares only `owner.pub`, signed `OMPR01`, and signed `OMGR01`. |
| **Broker & Droid Relay** | Mac (`Apple Silicon ARM64`) | `halo-adapter` (`a64macos`), `src/gate_d/omen_mac_tcp.om` (`ng target macos` Darwin `libSystem` TCP), hardened `omega-halo-client-macos` (`omega-halo` `91f775e`, `OM_WAIST_V1.1`, `104/104` Lean 4, `24/24` `OMEV01`), `src/gate_d/reconcile3.om` (`a64macos`) | Owns droid seed exclusively on Mac; maintains sealed `OMBO01` (256 B) occurrence journal; cannot self-escalate or re-prepare once `DISPATCHED`. |
| **Independent Halo Issuer & Exit** | Spark (`Linux AArch64`) | Hardened `omega-halo-enroll-a64linux`, `omega-halo-exit-a64linux`, `omega-halo-omsd-a64linux`, `omega-halo-a64linux` (`omega-halo` commit `91f775e502d820f89c7febb5972416093ecdb7e7`, `OM_WAIST_V1.1`, `104/104` Lean 4, `24/24` `OMEV01`), `src/gate_d/omen_linux_tcp.om`, `reconcile3` (`omc-linux` `SHA-256 34d611ca0415eab1728d3234911d90e74af17ba9ab0c581d559f48274d7ca6d3`) | Owns `hot.key` (`HOT_ROOT`) and `srv.key` (Exit) exclusively on Spark; enforces durable `state.tsv` + `state.tsv.nonces`, strict Base-only admission (ignores client `omrc_flag`/`delta_ub`), strict signed `OMHLV1` at exit, and signed `176 B OMHC01` consumption receipts. |

## 3. Pinned 192-Byte `OMPR01` Certificate Reference & Wire Formats

Every closed-realm admission binds all six Pure-OM-2 binary formats under domain-separated Ed25519 signatures (`DOMAIN_TAG || 0x00 || SIGNED_BODY`):

| Format | Size | Domain Tag | Purpose & Key Fields |
| --- | --- | --- | --- |
| **`OMPR01`** | `192 B` | `OMPR01-REALM-V1` | `[0..6)` magic, `[6]=1, [7]=0`, `[8..40)` `droid_pub`, `[40..72)` `root_pub` (`owner_pub`), `[72..104)` `strand_sha256`, `[104..128)` `rsv=0`, `[128..192)` `owner_sig`. Live Realm `42001` reference (`droid1.ompr`, `droid_pub=4721b5b6...770fae`): `SHA-256 00d48ec59cec60172f1d095ce992e60c1863f7b61cc97b1ca59c4d6112c6655a`. |
| **`OMGR01`** | `176 B` | `OMGR01-GRANT-V1` | Owner closed-realm grant binding `(realm_id, occ_id, droid_pub, issuer_pub, issued_s, expires_s, max_lane=1)` under `owner_pub`. |
| **`OMSD01`** | `64 + 128*N + 64 B` | `OMSD01-DIR-V1` | Issuer-signed seed directory with agile envelope `(1,1,1)` and wall-clock `issued_s <= now_s <= expires_s`. |
| **`OMEN01`** | `16 + plen B` | `OMEN01-CHAL-V1` / `OMEN01-SUB-V1` | Live TCP challenge (`mt=1 -> 2`, 102 B payload) and LABS/CA science-shard submission (`mt=3 -> 4`, 24 B status + optional 192 B `OMHLV1`). |
| **`OMHLV1`** | `192 B` | `OMHLV1-LEASE-V1` | Issuer-signed Base lease (`lane=1, quota_mib=5120, turing_ub=0, strikes=0, quarantined=0`) verified by both Mac adapter and Spark `omega-halo-exit`. |
| **`OMHC01`** | `176 B` | `OMHC01-RCPT-V1` | Exit-signed bidirectional metered consumption receipt (`bytes_in > 0, bytes_out > 0, bytes_in + bytes_out == total_peer_bytes <= quota_bytes`). |
| **`OMBO01`** | `256 B` | `OMBO01-JRN-V1` (SHA-256 seal) | Broker single-occurrence journal tracking monotonic phases `HOLD(1) -> DISPATCHED(2) -> ADMITTED(3) -> RECONCILED_CONSUMED(4)` with bound `chal_nonce[16]`, `omhl_sha256`, and `omcr_sha256`. |

## 4. Dual-Host Closed-Realm Verification Matrix (`tests/gate_d/run_gate_d.sh`)

All 7 required cases `(a)` through `(g)` were executed live across Mac <-> Spark (`dual_host=1`, 19 s total, clean teardown on both hosts):

| Case | Scenario | Expected & Observed Live Result | Status |
| --- | --- | --- | --- |
| **(a)** | Fresh eligible closed-realm Base admission (`Realm 42001`, `Occ 1001`) + live metered Mac->Spark `OMTN01` exit + signed `OMHC01` | Expired `OMSD01` rejected fail-closed (`rc=62`); fresh `OMEN01` Base enrollment returned valid `192 B OMHLV1` (`lane=1, quota_mib=5120, turing_ub=0`); Mac `omega-halo-client-macos` -> Spark `omega-halo-exit-a64linux` returned `HTTP 200`; Spark emitted `176 B OMHC01` (`bytes_in=549, bytes_out=3094, total_bytes=3643` on initial receipt, `3667` after stream close, `quota_bytes=65536`); Mac `record-omcr` passed. | **PASS** |
| **(b)** | Altered live challenge nonce/signature in transit (`omen-mac-tcp` `mode=2`) | Mac `halo-adapter solve-submit` rejected tampered `CHALLENGE_RESP` fail-closed (`rc=61`), never solved shard, never dispatched `SUBMIT_REQ`. | **PASS** |
| **(c)** | Exact replay from Mac & cross-client replay from Spark ACROSS Spark `omega-halo-enroll` daemon restart | Pre-restart Mac replay -> `status=3` (`0300`); after killing and restarting `omega-halo-enroll` on durable `state.tsv` + `state.tsv.nonces`, BOTH Mac (`omen-mac-tcp`) and Spark (`omen-linux-tcp`) replays returned `status=3` (`REPLAY_REFUSED`); `state.tsv` remained at `1` lease row. | **PASS** |
| **(d)** | Lost response simulation (`Realm 42002`, `Occ 2001`, `omen-mac-tcp` `mode=1` drops `SUBMIT_RESP` after Spark commits, exit `70`) | Mac broker preserved `DISPATCHED` hold and refused re-prepare (`rc=72`); replay returned `status=3`; Mac `recover-dispatched` reconciled against Spark `state.tsv` + `state.tsv.nonces` + `OMHLV1` cleanly with `leases=1`. | **PASS** |
| **(e)** | Crash-before-receipt recovery (`Realm 42003`, `Occ 3001`, simulated crash after `SUBMIT_RESP` before `finish-submit`) | Post-crash `prepare-chal` refused (`rc=72`); recovery completed `DISPATCHED -> ADMITTED` without a second wire enrollment; `state.tsv` remained at `1` lease row. | **PASS** |
| **(f)** | Stale grant, wrong-realm grant, Express grant, Express `OMHLV1`, and live wire `omrc_flag=1 / delta_ub=1e12` self-escalation probe | Stale grant refused (`rc=61`), wrong realm `99999` refused (`rc=64`), Express `max_lane=2` grant refused (`rc=61`), Express `lane=2` `OMHLV1` refused (`rc=75`); live `omrc_flag=1/delta_ub=1e12` probe (`Realm 42004`) bounded strictly to Base (`lane=1, turing_ub=0`); Realm `42001` untouched. | **PASS** |
| **(g)** | Independent 3-way reconciliation (`reconcile3` on Mac & Spark) + 4 x 1-byte tamper negative controls | Both Mac and Spark printed `RECONCILE3_OK realm=42001 occ=1001 leases=1 consumed_nonces=1 lane=1 quota_mib=5120 bytes=3667` (`rc=0`). 1-byte tampered Spark `OMHC01` (`rc=33`), 1-byte tampered Mac `OMBO01` (`rc=21`), extra lease row appended to `state.tsv` (`rc=31`), and 1-byte tampered `OMHLV1` (`rc=22`) ALL failed closed. | **PASS** |

## 5. Independent 3-Way Reconciled Artifact Digests (Live Run Reference)

Recorded from live dual-host closed-realm run (`Realm 42001`, `Occ 1001`, `droid_pub=4721b5b632272e65a68dda7ac25b4185f8b01916db185c14287db92e2b770fae`):

| Party | Artifact | Size / Role | SHA-256 Digest |
| --- | --- | --- | --- |
| Owner (Mac) | `droid1.ompr` | `192 B` pinned `OMPR01` cert ref | `00d48ec59cec60172f1d095ce992e60c1863f7b61cc97b1ca59c4d6112c6655a` |
| Owner (Mac) | `occ1.omgr` | `176 B` signed closed-realm Base grant | `08e5b29251faf60438b56893305692d023dfe348d076a51f53ad731fc84daae8` |
| Broker (Mac) | `jrn1.ombo` | `256 B` sealed `OMBO01` occurrence journal | `80b80c4a2777c08429917ce075f85156f3367c96a26a813d750b8577150f23d6` |
| Broker (Mac) | `droid1.omhl` | `192 B` issuer-signed `OMHLV1` Base lease | `ad9511f5e3dcc284b4033d3f479fded6bd3269918e107bdf313e5f6696282214` |
| Broker (Mac) | `broker_droid1.omcr` | `176 B` exit-signed `OMHC01` receipt | `ddbfe8dfbe1a181fbf3d5070f428659e9283312a007be0549ffdd295b18d1d3d` |
| Exit (Spark) | `rcpt_dir/4721b5b6...omcr` | `176 B` authoritative `OMHC01` (bit-exact match) | `ddbfe8dfbe1a181fbf3d5070f428659e9283312a007be0549ffdd295b18d1d3d` |
| Issuer (Spark) | `state.tsv` | Durable issuer ledger (`1` Base row) | `848dcfde9d62d5bd51a80a632ec8e7c51839e537fb46a6e4402bee55ec8db7c4` |
| Issuer (Spark) | `state.tsv.nonces` | Durable single-use nonce journal (`1` consumed) | `c2b3b98444274fdc37192e4858925c5b5fcc822122e8a8a0129ee09e9ac8733d` |

*(Note: Ephemeral timestamps and freshly generated Spark issuer/exit keys vary across fresh runs of `tests/gate_d/run_gate_d.sh`, while the deterministic `OMPR01` digest for the fixed synthetic owner/droid seed pair and all structural/cryptographic invariants reproduce identically.)*

## 6. Static Analysis & Formal Verification (`proofs/HaloMandate.lean`)

- **Static `.om` hazard audit (`omega-inspector scan --strict --json`):** `4/4` files `CLEAN` (`src/gate_d/omen_mac_tcp.om` `max_regs=9`, `src/gate_d/omen_linux_tcp.om` `max_regs=12`, `src/gate_d/halo_adapter.om` `max_regs=14`, `src/gate_d/reconcile3.om` `max_regs=13`; `reg_over=0`, `param_over6=0` across all 4).
- **Lean 4 formal proofs (`~/.elan/bin/lean -DwarningAsError=true proofs/HaloMandate.lean`):** `21/21` theorems verified covering closed-realm grant/OMSD01 gating, altered challenge rejection, restart-safe single-use nonce replay rejection, anti-self-escalation Base non-expansion, broker hold preservation and lost-reply/crash-before-receipt at-most-one lease, and 3-way reconciliation uniqueness and tamper refusal.

```text
sorry_count: 0
native_decide_count: 0
axioms: [propext, Classical.choice, Quot.sound]
broken_model_controls: 6/6 deliberately broken Gate D claims refuted in proofs/HaloMandateReject.lean
```

## 7. Reproduction Commands

```bash
cd /home/drakestapleton/workspace/omega-mandate
timeout 120 ./tests/gate_d/run_gate_d.sh
timeout 60 ~/.elan/bin/lean -DwarningAsError=true proofs/HaloMandate.lean
timeout 60 ~/.elan/bin/lean proofs/HaloMandateReject.lean  # MUST exit 1 with 6 refuted controls
node ~/workspace/omega-harness/cli/dist/receipt-lint-cli.js docs/Gate-D-Decision-Record.md
```
