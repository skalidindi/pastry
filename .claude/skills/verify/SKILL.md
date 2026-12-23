---
name: verify
description: Verify Pastry changes with lint, build, unit tests, and visual snapshots. Reserve end-to-end tests for the final pre-merge check.
---

# Verify a Pastry change

Run the applicable steps. Report each as passed, failed (with output), or skipped (with the reason).

## 1. Static checks

```sh
mise run lint
```

Fix formatting with `mise run format`, then rerun. Tools come from `mise install`. If `mise` is missing, say so and stop.

## 2. Build and unit tests

```sh
mise run build
mise run test
```

`swift test` needs full Xcode (the Testing and SwiftUI macro plugins ship only with Xcode).
Check with `xcode-select -p`. If it prints `/Library/Developer/CommandLineTools`, mark tests skipped and say why.

## 3. Look at the UI

```sh
mise run snapshots
```

Then open every PNG in `build/snapshots/` with the Read tool and check it against this list.
A change that touches `Sources/Pastry/UI` is not verified until you have looked. For changes to
`Sources/Pastry/Settings`, also look at `build/snapshots/settings/` (each pane, light and dark, plus
`<pane>-full.png`, a tall render that shows rows below the fold).

- Headers show a subtle source-app tint, a legible type and time, and the full app icon. Card bodies are warm porcelain in light mode and espresso in dark mode.
- Text and code cards end with a "From <app>" footer (plus the site, when copied from a web page).
- The glass action bar below the cards shows the paste destination, Copy, a type-specific action and the shelves menu. It leaves the selected card’s title and footer readable.
- No text overlaps another element. Long text fades out at the bottom of the card instead of being cut mid-line.
- A single selection has a thin caramel or amber ring and a small lift. In the multiple scene, only the two selected cards have layered lower edges and the action bar shows Paste as Stack (2).
- Images fill their card. The size pill (for example `6,016 × 6,016`) is readable.
- Code is monospaced and syntax colored.
- Dark mode: cards are dark gray, and all text has enough contrast.
- Tabs show the sample shelves Trip, Launch, and Swift.
- Search shows the accent ring, the Link chip and date suggestions in a row above the results. The first result’s header remains visible.
- Settings: a sidebar with General, Pasting, History, Privacy, and Labs, the selected one highlighted, and the version and update status at the bottom. Nothing overlaps the window buttons. Rows don't wrap awkwardly in either appearance. ("Accessibility: Not allowed" is expected in snapshots.) Rows sit in rounded gray cards: icon on the left, title and subtitle, control on the right, hairlines between rows. The selected sidebar icon is accent blue. The shortcut shows as a keycap. General ends with the Configuration row (config.toml path, Open, Show in Finder) and Quit Pastry. Switches look gray in snapshots because the window is inactive; that is expected.

If you changed the UI on purpose, re-record the snapshot test references with `mise run snapshots-record`, and say so.

## 4. End-to-end (final pre-merge check only)

Run this once immediately before merging or when explicitly requested. Skip it during iteration. It interrupts the running app and changes the clipboard.

```sh
mise run e2e
```

This generates the Xcode project with Tuist (`Project.swift`) and runs the XCUITest suite in `UITests/` against the real app in `--demo` mode.
It needs Xcode, and the test runner may ask for Accessibility access the first time.

## 5. What automation cannot check

Global hotkey, real clipboard capture, and pasting into another app need a person (or Screen Recording plus Accessibility access).
List these as not verified unless the user tested them. To try them: `mise run demo`, press ⇧⌘V, copy something, and paste with Return.
