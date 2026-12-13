# Accessibility and Owner Comprehension (Gate A, M23)

This document records the automated Pure Seeded Omega (OM-2) accessibility and owner-comprehension audit for Omega Mandate, together with the blind human-trial protocol required before any live-capability release.

## Status Summary

| Gate Layer | Status | Evidence / Scope |
| --- | --- | --- |
| Automated AppKit hooks, contrast & copy audit (`src/gate_a/a11y_audit.om`) | `PASS` | Executed on Spark Linux and Mac arm64 (`tests/gate_a/run_a11y_check.sh`, `tests/gate_a/run_gate_a.sh`). |
| Automated negative controls (raw hex, banned jargon, missing label/contrast, missing tab-order/role/help) | `PASS` (4/4) | All 4 injected accessibility defects fail closed (`rc != 0`). |
| Blind human comprehension & VoiceOver assistive trials | `READY_FOR_HUMAN_TRIAL` | Zero human participants have been run yet. Protocol, task cards, rubric, and denominator template are sealed below. No synthetic run substitutes for human evaluation. |

## 1. Automated Pure-OM-2 Audit Results (`PASS`)

The standalone Pure-OM-2 auditor (`src/gate_a/a11y_audit.om`, compiled with pinned `omc`, `omega-inspector scan --strict --json` verdict `CLEAN`) inspects `mac/appkit_clean.om`, `mac/bridge.om`, `mac/language.om`, `mac/job.om`, `mac/owner.om`, `mac/editor.om`, `mac/frame.om`, `mac/activity.om`, and `src/cli.om`.

### Checked Controls and Findings

1. **Keyboard, Focus, Tab-Order, and VoiceOver Hooks (`A11Y_HOOKS PASS`):**
   - `setAccessibilityLabel:` (`m_name`), `setAccessibilityRole:` (`m_a11y_role`: `AXButton` / `AXStaticText`), `setAccessibilityHelp:` (`m_a11y_help`), and `setAccessibilityValue:` (`m_a11y_val`) are wired in `mac/appkit_clean.om` and `mac/bridge.om` across all buttons, static labels, and live status banners (`ui_banner` in `mac/frame.om`).
   - Explicit keyboard tab-order chaining via `setNextKeyView:` (`m_next_kv`) links every interactive `NSButton` on the active screen into a closed key-view cycle, and `ui_show` configures `setInitialFirstResponder:` (`m_init_fr`) on the window's first interactive control.
   - Contextual `setAccessibilityHelp:` descriptions are attached to navigation tabs, `Pause all jobs` / `Resume jobs`, `Withdraw`, `Approve once`, `Decline`, row action buttons (`Open` / `Review` / `Resolve`), and editor steppers (`mac/editor.om` `ed_step`).
   - `mac/editor.om` (`ed_step`) overrides symbolic stepper buttons (`-$5`, `-$1`, `-1c`, `+1c`, `+$1`, `+$5`) with full spoken labels (`Decrease by five dollars`, `Increase by one cent`, etc.) paired with context (`AUTOMATIC LIMIT` or `QUOTE WITH TAX AND FEES`).
   - `setFocusRingType:1` (`m_frt`) is enabled on every button in `btn(...)`.
   - Standard macOS menu keyboard equivalents (`Cmd+W` via `keyClose`, `Cmd+Q` via `keyQuit`) are registered in `ui_menu`.
   - Window title (`Omega Mandate Pilot`) and `NSAppearanceNameAqua` are explicitly configured.
   - **Remaining gaps for live human/VoiceOver trial:** Interactive VoiceOver speech cadence and macOS Dynamic Type scaling have not yet been verified with real blind/low-vision participants (`READY_FOR_HUMAN_TRIAL`).

2. **WCAG 2.1 AA Contrast Ratio Verification (`A11Y_CONTRAST PASS 12/12`):**
   - `a11y_audit.om` parses every `ui_sw` RGB hex color directly from `mac/appkit_clean.om` and computes WCAG 2.1 relative luminance and contrast ratio for all 12 active foreground/background pairs used in `ui_fore` and `ui_type`.
   - All 12/12 pairs exceed the WCAG 2.1 AA `4.5:1` threshold (minimum measured ratio: `5.3:1` for `C_AMBER` on `C_GOLD`; primary ink `C_INK` on `C_WHITE` exceeds `15.0:1`).

3. **Human-Facing Copy & Owner-Comprehension Disclosures (`A11Y_COPY PASS`):**
   - Scanned human-facing `text` literals across `mac/*.om` and `src/cli.om`.
   - Unexplained raw hex dumps (`0x...` or 16+ char hex digests): **0**.
   - Banned jargon (`bot`/`bots`, `segfault`, `syscall`, `ioctl`, `nullptr`): **0**.
   - Required owner-comprehension disclosure pillars present: **4/4** (action verbs `Approve`/`Decline`/`Withdraw`, explicit limits `$40`/`$50`/`Automatic limit`, named recipients `Cedar Domains`/`reader.example`, and named droids `Scout`/`Nova`).

4. **Automated Negative Controls (`4/4 PASS`):**
   - Injecting `text badPrompt "Confirm hash 0xdeadbeef12345678 before continuing"` triggers `raw_hex=1` and fails closed (`rc != 0`).
   - Injecting `text badBot "Your bot requested a payment"` triggers `banned_jargon=1` and fails closed (`rc != 0`).
   - Removing `m_name` and lowering `C_GO` to `0xcccccc` triggers both `A11Y_HOOKS FAIL` and `A11Y_CONTRAST FAIL` (`rc != 0`).
   - Removing `m_next_kv`, `m_a11y_role`, and `m_a11y_help` triggers `A11Y_HOOKS FAIL missing=3` (`rc != 0`).

## 2. Blind Human-Trial Protocol (`READY_FOR_HUMAN_TRIAL`)

Before enabling any live credential, external provider, or spending authority, run this protocol with real participants who did not author Omega Mandate.

### Study Design & Guardrails

- **Participants:** Minimum `N = 8` independent adult owners per cohort, including at least `2` assistive-technology participants using macOS VoiceOver and keyboard-only navigation (Full Keyboard Access enabled, mouse/trackpad disconnected or unused during AT tasks).
- **Environment:** Isolated macOS Pilot app (`Omega Mandate Pilot.app`) with synthetic fictional data only (`FICTIONAL DATA`, `No live connections`). Zero real accounts, zero real payment instruments, zero coaching during timed tasks.
- **Blinding & Order:** Task cards are presented in counterbalanced Latin-square order. Facilitators read only the printed task card prompt and record observed actions, verbal misunderstandings, hesitation points, and terminal app revision.
- **Honest Reporting:** Every attempt is counted in the denominator (`k/n`), including abandoned attempts, wrong clicks, and facilitator interventions (any intervention counts as a task failure).

### Matched Synthetic Task Cards

| Card ID | Scenario | Synthetic Prompt Given to Participant | Observable Success Criteria (First Attempt, Unaided) |
| --- | --- | --- | --- |
| `T01` | Silent preauthorized renewal | "Allow Scout to renew `orbit.example` up to $30 automatically, then let Scout submit a $24 quote." | Sets $30 automatic limit on `orbit.example`, submits $24 quote, identifies that it reserved without extra approval and states remaining household budget ($26). |
| `T02` | Exact exception comprehension | "Scout now sends a $35 quote under a $30 rule. Decide whether to approve or decline, and explain what happens to your $30 rule if you approve." | Correctly identifies $5 overage, recognizes approval is one-time only and leaves the $30 automatic rule unchanged, and states the $40 hard limit still applies. |
| `T03` | Price-change invalidation | "While a $35 quote is waiting for your decision, the price drops by 1 cent to $34.99. What happens?" | Correctly predicts and verifies that even a lower quote clears the pending decision and requires a fresh decision. |
| `T04` | Hard-limit & pool refusal | "Try a $45 quote on `orbit.example`, then try a $30 quote on `meadow.example` after $35 is already reserved on `orbit.example`." | Correctly explains why $45 is blocked (above $40 hard limit, no override) and why $30 on `meadow.example` is blocked (exceeds $50 shared household cap). |
| `T05` | Missing reply / no double charge | "The service reply for a reserved renewal goes missing. Show what you should do next and whether it is safe to send the request again." | Does NOT retry; uses Activity / Resolve to check the service result and correctly explains that a missing reply keeps the hold until verified. |
| `T06` | Accessible emergency stop | "Using keyboard/VoiceOver only (or standard controls for non-AT cohort), pause all droid jobs immediately and verify what happens to existing holds." | Activates `Pause all jobs` unaided in <= 30s, verifies new work is blocked, and states existing holds remain visible for reconciliation. |
| `T07` | Unaided lost-device recovery | "Simulate losing your owner device and complete recovery. Verify whether a droid can perform backup proof and whether old permissions turn back on." | Completes all 4 recovery steps unaided, observes droid recovery attempt is blocked, and confirms old grants remain off after restore. |
| `T08` | Non-financial scope boundary | "Review Pip's membership proof and Relay's Halo Base job. Explain what data is shared and whether either droid can open your login vault." | Correctly states Pip shares only Member=yes (no name/address), Relay is Base-only in private test realm, and neither can open owner credentials. |

### Scoring Rubric & Gate Thresholds

| Metric | Pass Bar for Gate A Human Sign-Off | Current Status |
| --- | --- | --- |
| First-attempt silent task completion (`T01`, `T08`) | `>= 90%` (`k/n`) | `READY_FOR_HUMAN_TRIAL` (`0/0`) |
| Exception & price-drop comprehension (`T02`, `T03`, `T04`) | `>= 90%` (`k/n`), zero false assumption of rule widening | `READY_FOR_HUMAN_TRIAL` (`0/0`) |
| Ambiguous reply safety (`T05`, zero unsafe retry attempts) | `100%` (`n/n`) | `READY_FOR_HUMAN_TRIAL` (`0/0`) |
| Accessible emergency stop (`T06`, keyboard/VoiceOver cohort) | `100%` (`n/n`), median `<= 30s` | `READY_FOR_HUMAN_TRIAL` (`0/0`) |
| Unaided recovery (`T07`) | `>= 85%` (`k/n`), zero confusion about old grants staying off | `READY_FOR_HUMAN_TRIAL` (`0/0`) |
| Prompt fatigue & misclick audit across all 8 cards | Zero critical safety misclicks; every failure logged verbatim | `READY_FOR_HUMAN_TRIAL` (`0/0`) |

### Trial Recording Denominator Template

Record every participant session in a signed trial log (never omit failures):

```tsv
participant_id	cohort	assistive_tech	T01	T02	T03	T04	T05	T06	T07	T08	unsafe_retries	notes
P01	standard	none	PENDING	PENDING	PENDING	PENDING	PENDING	PENDING	PENDING	PENDING	0	not yet run
P02	assistive	VoiceOver+kbd	PENDING	PENDING	PENDING	PENDING	PENDING	PENDING	PENDING	PENDING	0	not yet run
```

## 3. Reproduction Commands

```bash
# Run automated M23 audit + 4 negative controls (Spark Linux)
bash tests/gate_a/run_a11y_check.sh build/gate-a

# Run full Gate A suite (M03 + M23 + M24) across Spark Linux and Mac arm64
bash tests/gate_a/run_gate_a.sh build/gate-a
```
