# CAT OS design system (v0.5.0; visual identity unchanged since 0.4.0)

Status of this document: **design decisions and Flutter implementation, not yet visually verified on a device.** Anything about how it looks is a design intent until you send screenshots (see the checklist at the end).

## 1. Audit of v0.3.0 (what was wrong)

Found by reading the source; none of it has been seen on a screen by me.

| Problem | Where | Consequence |
|---|---|---|
| Same bordered rounded card (16 dp) around everything | every screen | No hierarchy: the target ring, the streak, a chart, a hint and a task list all weigh the same |
| Eight stacked sections on Today, the start button buried inside the third | dashboard | The most common action (study) needs scrolling past the exam card and takes 3 taps (Today -> Focus tab -> subject -> Start) |
| `FontFeature.tabularFigures()` on DM Sans, which has **no `tnum` feature** (checked in the font file; digit "1" is 328 units wide, "0" is 690) | timer, all numbers | The running clock changes width every second and jitters. Real bug |
| Progress ring + pills + chips + icons everywhere | dashboard, focus | The "generic fitness app" look the brief asks to avoid |
| Syllabus and revision hidden behind a card on Today, reachable only by tapping a card | dashboard | "Find topics due for revision" is not a first-class journey |
| Running-timer banner at the very top, needing a padding workaround | shell | Pushes content down, hard to reach one-handed, no pause control |
| Settings groups in letter-spaced capitals; checkbox, switch, segmented button all default Material | settings | Inconsistent, template look |
| Mock list: a card per mock repeating the same data | mocks | Hard to compare mocks, trend and section comparison missing |
| Section colours only as a 8 dp dot | everywhere | Weak non-colour cue |
| Insights as separate "insight cards" with icons | dashboard, mocks | Decoration; the sentence is enough |

Not changed: all domain logic, providers, repositories, SQLite schema, backup format, notification logic.

## 2. Two directions compared

**A. Instrument (chosen).** Charcoal surfaces, a condensed display face for numbers and titles, one highlighter-yellow signal colour, flat rows separated by hairlines, a ruler-tick scale as the one recurring graphic. Reads as a scoreboard for your own preparation: confident, dense, calm to look at for hours.

**B. Study notebook.** Warm paper, serif headings, ruled lines, hand-written feel. Pleasant, but it makes numbers (the product's real content: minutes, scores, percentiles) secondary, is weak in dark mode (night study is the main use) and is closest to the generic "warm cream + serif" AI default.

Why A: this app is mostly numbers read at a glance, several times a day, often at night. A is also the direction the brief points to (Matiks-like confidence, charcoal, compact metrics) while A's signature (highlighter + ruler) comes from the subject itself: students mark text with highlighters and measure time in ticks. It is not a copy of Matiks: no game chrome, no leaderboard language, different type, colour and layout.

## 3. Brand

- **Idea:** *a highlighter on a dark desk.* The only bright thing on screen is what you should do next.
- **Mark:** a heavy condensed "C" with a short ruler of tick marks under it, yellow on charcoal. Launcher icon and splash use it; the wordmark in-app is just "CAT OS" in the display face.
- **Voice:** plain, specific, no cheerleading. "2h 15m of 3h" not "You're crushing it". Sentence case everywhere, no all-caps labels. Empty states say what to do. Errors say what happened and what to do.
- **Boldness is spent in one place:** the Start slab on Today. Everything else is quiet.

## 4. Colour (semantic tokens in `AppPalette`)

Every colour is a role, never a raw value in a widget. Contrast ratios computed with the WCAG formula (script output, not estimates).

| Token | Dark | Light | Used for |
|---|---|---|---|
| `bg` | #0F1114 | #F2F3F5 | screen background |
| `surface` | #171A1E | #FFFFFF | sheets, dialogs, the few grouped panels |
| `raised` | #1F2328 | #E8EAED | inputs, pressed rows, empty chart cells |
| `line` | #2C3138 | #D8DBE0 | hairlines between rows (decorative, so no contrast requirement) |
| `control` | #69717C | #757D88 | outlines of inputs, checkboxes, unselected segments (3.8:1 / 3.75:1 on `bg`) |
| `text` | #F4F5F7 | #14161A | primary text (17.3:1 / 16.3:1) |
| `textMuted` | #A9AFB8 | #4A515A | secondary text (8.6:1 / 7.2:1) |
| `textFaint` | #8C939D | #626A74 | tertiary, disabled-looking hints (6.1:1 / 4.9:1; never below AA) |
| `primary` / `onPrimary` | #FFD93D / #14120A | #14161A / #FFD93D | the one primary action per screen (13.6:1 / 13.2:1) |
| `mark` | #FFD93D | #8A6600 | data marks and accent text on `bg`/`surface` (13.7:1 / 4.75:1) |
| `success` | #5BD68C | #17794A | goal reached, completed (10.3:1 / 4.9:1) |
| `danger` | #FF7070 | #C62F2F | overdue, destructive (7.0:1 / 4.9:1) |
| `qa` | #6EA8FF | #1F55C4 | Quantitative Aptitude (7.8:1 / 6.0:1) |
| `varc` | #FF8FA6 | #B8254B | Verbal and Reading Comprehension (8.8:1 / 5.6:1) |
| `dilr` | #3DD6B5 | #0A7561 | Data Interpretation and Logical Reasoning (10.3:1 / 5.1:1) |
| `general` | #A0A7B1 | #59616B | everything else (7.8:1 / 5.7:1) |

Rules
- The primary action is yellow-on-ink in dark mode and ink-with-yellow-label in light mode. Light-mode yellow fills on a pale background would have 1.2:1 contrast against the page, so light mode inverts instead of weakening the signature.
- Subject colour is never the only cue: each subject also has a **shape** (QA square, VARC triangle, DILR diamond, General circle) and always a text label.
- Colour is never the only carrier of status (overdue also says "overdue by 2 days"; success also says "Goal reached").
- No gradients, glows, blurs or shadows. Elevation is shown by `surface` vs `bg` and a hairline.

## 5. Typography

Two families, clearly different, both bundled (no network): **Barlow Condensed** (SIL OFL 1.1; SemiBold, Bold, ExtraBold) for numbers and titles, **DM Sans** (SIL OFL 1.1) for reading text. Barlow Condensed has a `tnum` feature (verified in the font file), so tabular numerals really work.

| Role | Font | Size / weight | Use |
|---|---|---|---|
| `displayLarge` | Barlow Condensed ExtraBold | 112, tabular | the running timer |
| `displayMedium` | Barlow Condensed ExtraBold | 72, tabular | Today's focus time, latest mock score |
| `displaySmall` | Barlow Condensed Bold | 40, tabular | metrics in scoreboards |
| `headlineLarge` | Barlow Condensed Bold | 36 | screen titles |
| `headlineMedium` | Barlow Condensed Bold | 28 | slab label, dialog values |
| `headlineSmall` | Barlow Condensed SemiBold | 22 | section titles |
| `titleLarge/Medium/Small` | DM Sans 700 / 600 / 600 | 20 / 16 / 14 | row titles, sheet titles |
| `bodyLarge/Medium/Small` | DM Sans 400 | 16 / 14 / 12.5 | text, captions |
| `labelLarge/Medium/Small` | DM Sans 700 / 600 / 500 | 15 / 13 / 12 | buttons, tags, nav |

Rules: body never below 12.5 sp; condensed face never below 20 sp; all sizes scale with the system font size (hero numerals sit in `FittedBox` so they shrink instead of overflowing); line length under 70 characters; left-aligned everywhere except the timer.

## 6. Layout, spacing, shape

- 4 dp base; named steps `Gap.xs 4, sm 8, md 12, lg 16, xl 24, xxl 32`. Screen side padding 20 dp (`Gap.screen`).
- Content is left-aligned, one column, separated by hairlines and space, not boxes. v0.4.0 uses **no cards at all**: the old bordered `AppCard` was deleted because nothing needed it. If a future screen has a genuinely grouped unit, add a panel then, with a reason.
- Radii: `Radii.sm` 4 (tags, ticks), `md` 10 (buttons, inputs, panels), `lg` 16 (sheets and dialogs, top corners only on sheets). Nothing is a pill except the switch.
- Touch targets 48 dp minimum (rows 56 dp). Phone widths 320-430 dp are supported; on wider screens content is centred in a 560 dp column.

## 7. Components

- **Start slab** (`PrimarySlab`): full-width, 64 dp, primary colour, condensed 28 sp label, the memorable element. Only on Today and Focus.
- **Buttons:** `FilledButton` = primary (one per screen/state), `OutlinedButton` = secondary (control-colour outline), `TextButton` = tertiary/inline. Radius 10, min height 52 (48 for compact).
- **Ruler** (`Ruler`): a row of ticks, filled up to the value; a long tick every 5th. Used for the daily target, the focus goal and the revision ladder. Has a semantic percentage.
- **SegmentBar:** text segments with an underline marker on the selected one (range selectors, Tasks/Syllabus). Selected = bold + underline + `text` colour (not colour alone).
- **Choice chips** (`ChoiceChipBar`): rectangular, 4 dp radius, for subjects, goals and mock issue tags. Selected = filled `raised` + `mark` outline + bold.
- **Rows** (`ListRow`): 56 dp, title + optional subtitle + trailing value, hairline below, ripple on tap. Used for tasks, topics, sessions, mocks, settings.
- **Section title** (`SectionTitle`): condensed 22 sp, optional text action on the right. No icon, no card.
- **Metrics** (`MetricRow`): 2-3 numbers in condensed type with a one-line caption, separated by vertical hairlines.
- **Subject mark** (`SubjectMark` / `SubjectTag`): shape + label.
- **Navigation bar** (private `_AppNavBar` in `shell_screen.dart`): five items (Today, Focus, Plan, Mocks, Stats), icon + label, selected = bold label + 3 dp yellow indicator on the top edge. Not the Material pill. Tasks and Syllabus now share the Plan tab (segment switch), so revision is one tap from Today and one tap from the bar.
- **Mini timer** (`_MiniTimer`): a strip above the nav bar on every tab except Focus while a session exists: subject mark, running clock, pause/resume button. Replaces the top banner.
- **Forms:** filled inputs on `raised`, 10 dp radius, 1.5 dp `control` outline always visible (not just on focus), label above-floating, error text under the field in `danger` with an icon-free sentence.
- **Dialogs/sheets:** `surface`, 16 dp top radius for sheets, one primary action, destructive action in `danger` text button.
- **Snackbars:** floating, `raised`, Undo action in `mark`.

## 8. Charts and data

- Always labelled with units ("Hours per day"), a zero baseline, and a text summary for screen readers.
- Bar chart: muted `mark` bars, today emphasised; optional dashed target line (daily target) labelled.
- Trend chart: 2 px line, 4 dp dots, y labels, x labels = mock number; fewer than 2 points shows text, not an empty chart.
- Section balance: one stacked bar plus a row per section (shape, name, time, share).
- Consistency grid: 4 intensity steps of `mark`, legend with "Less/More", cell size from available width.
- Empty history is never drawn as zero performance: "No mocks yet" instead of a flat chart.

## 9. Interaction and motion

- States: default, pressed (ripple), focused (2 dp `mark` outline for keyboard/switch access), disabled (`textFaint`), loading (inline 20 dp indicator in the button, label kept), error (field text), selected.
- Motion only answers actions: 120-180 ms for selection, 200 ms for sheet and route transitions; the bar and ruler fill animate once on load. Nothing loops. `MediaQuery.disableAnimations` turns fills into instant changes.
- Haptic: one medium tap when the focus goal is reached (existing).

## 10. Accessibility standards

- Text 4.5:1, large text and meaningful non-text 3:1 (table in section 4).
- 48 dp targets; every icon-only button has a tooltip/semantics label.
- Semantics: tabs report selected, rulers and charts report a spoken summary, task rows are checkboxes, subject marks are excluded from semantics because the label next to them carries the meaning.
- Respects Android back (existing `PopScope`), system font scale, reduced motion, safe areas and the keyboard (sheets pad by `viewInsets`). A widget test renders the five tabs at 200 % text size and fails on any overflow error; a unit test asserts the contrast ratios in section 4. Both are **written but not yet run** (see TEST_REPORT.md).

## 11. Empty and error states

Text first, one action. Examples: Tasks "Nothing planned for today. Add the first task below." Mocks "No mocks logged. Log one to see your trend." Stats "No sessions yet. Finish a focus session to see your time here." Load errors: "Could not load X. Close and reopen the app; your data is not deleted."

## 12. Account and sync (implemented in 0.5.0, built from existing components)

No new visual language was added. Written, not yet seen rendered.
- **Account row** is the first row of Settings: signed-in email or "Guest", with one line of `textMuted` sync status ("Synced 2 min ago", "Waiting for network", "Sync problem").
- **Account screen** (`AccountScreen`) reuses `SegmentBar` (Sign in / Create account), the standard filled fields, the primary button, an outlined "Continue with Google" (only when Google is configured in the build) and a text button "Continue as guest".
- **Signed-in view:** status rows, "Sync now", "Export my data", then sign-out and delete-account as text buttons in `danger` text where destructive. Both destructive actions use the existing confirm-dialog pattern.
- **Account conflict** (device holds another account's data): two plain options, merge or replace, no sync until chosen.
- **Not configured** (no Firebase settings in the build): a short explanation instead of a form; guest mode is unaffected.
- Errors are sentences under the field or in a snackbar, never codes ("Email or password is incorrect.").

### Selector wrapping rule (bug fix, 0.5.0)
Choice tags (`ChoiceTag`) sit in a `Wrap`. Their label was centred with `Center`, which expands to the maximum width it is given, so each tag took a full row (subject, duration and mock-issue selectors stacked vertically). The label now uses `Align(widthFactor: 1, heightFactor: 1)`, which sizes to its content. Rule: **never put an expanding widget (`Center`, `Expanded`, `SizedBox.expand`) inside a `Wrap` child.** Covered by `test/widgets_test.dart` (written, not run).

### Snackbar rule (bug fix, 0.5.0)
A `SnackBar` with an action stays on screen until dismissed unless `persist: false` is set (the framework default is persistent when an action is present). All app snackbars now go through `appSnackBar(...)`: `persist: false`, 4 s without an action, 6 s with one. The snackbar is also hidden when the tab changes, and screens that pop right after showing one use `showMessageOn(messenger, ...)` so the messenger is captured before navigation.

## 13. What to check on a phone (visual verification checklist)

Take these screenshots in **both** dark and light mode, ideally also once at the largest system font size, and send them in one batch:

1. Today, first launch (no data) and after one finished session with a task and a due revision.
2. Focus idle, running, paused, finish sheet.
3. Plan: Tasks with items; Plan: Syllabus with due topics; topic sheet.
4. Mocks empty, with 3+ mocks; mock entry form (with keyboard open).
5. Stats (30 d range), session history.
6. Settings; onboarding; the mini timer strip on another tab.
7. App icon on the home screen, splash on launch, running-timer notification.

Judge: can you start a session in one tap from Today; is anything clipped at 200 % font size; is any text hard to read; do the yellow and subject colours look right on your panel; do the numerals stay still while the timer runs.
