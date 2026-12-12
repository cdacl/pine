---
paths:
  - "Pine/Terminal/**"
  - "Pine/QuickTerminal/**"
  - "PineTests/Terminal*"
  - "PineUITests/Terminal*"
---

# Terminal, renderer, and quick terminal

- **Quick terminal:** a system-wide ⌃⌥Space hotkey (`Carbon RegisterEventHotKey`, no Accessibility permission required, works in the App Sandbox) toggles a floating drop-down terminal over any application (#1113). The session is keep-alive — scrollback survives toggles; Esc, ⌘W, and the panel's close button hide it (`performClose` is overridden to hide, so teardown stays on `close()`); the panel is closable and resizable (#1648) — a user resize is written back into the height-fraction setting at live-resize end, so the panel reopens at the dragged size. The working directory resolves to an open Pine project (current implementation picks `openProjects.keys.first` — Dictionary order, not the key window; key-window resolution is a follow-up), else the most-recent project, else `$HOME`. Disable with `--disable-quick-terminal` or `PINE_DISABLE_QUICK_TERMINAL` (used by UI tests). Agent detection (#950) does NOT cover the quick-terminal tab (it lives outside the pane tree) — a follow-up wires it in. A menu item, Settings UI (custom hotkey, screen edge, height), and per-pane quick terminals are follow-ups — v1 ships the hotkey + window only.

- **Known issue:** Pine's terminal opts into SwiftTerm's Metal renderer (`setUseMetal(true)`) once the view lands in a window, replacing the layer-backed CoreGraphics raster with a GPU swapchain and eliminating the entire black-screen class (#64, #661, #871, #918, #923, #966, #1094, #1108). On failure (headless CI VM, old GPU, virtual display without a Metal device) it silently falls back to CoreGraphics. UI tests pass `--disable-metal` to pin CoreGraphics on macOS-26 virtual displays; production users can opt out with `--disable-metal` or `PINE_DISABLE_METAL`.

- **Terminal rendering compatibility:** manually reproduce rendering bugs once through the default path (Metal when available; record any fallback-to-CoreGraphics log) and once after relaunching with `--disable-metal` or `PINE_DISABLE_METAL=1` to force CoreGraphics. Record the effective renderer, Mac model/chip, display configuration, and whether the result differs on macOS 26 versus macOS 27

- **Content padding:** the SwiftTerm view is inset from the pane by `TerminalContainerView.contentPadding` (10 pt horizontal, 4 pt vertical) and the pane background behind that band is the tab's resolved terminal background (`TerminalPaneContent`), so the grid never sits on the pane border. Do not paint the band with an `NSView.draw(_:)` override on `TerminalContainerView`: an opaque draw in the view that hosts SwiftTerm's `CAMetalLayer` stops the surrounding SwiftUI detail column from compositing, which leaves the editor pane blank. Install terminal frames through `TerminalContainerView.terminalContentFrame(in:)`; assigning `terminalView.frame = bounds` directly puts the first/last glyph columns back on the border, which reads as clipped text. The scroll interceptor keeps the full container bounds so wheel handling is unchanged.
