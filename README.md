# Space (`snxz.space`)

![Space overview](preview.png)

A spatial window and workspace overview overlay plugin for [Omarchy](https://omarchy.org) on Hyprland. Built as an enhanced fork of `expose.window-overview` with native `hyprctl` state, seamless side-by-side workspace separation, live/still/privacy preview modes, a compact tmpfs still cache, low-memory GPU optimizations, and a streamlined borderless UI.

## Features

- **Native Hyprland state (`HyprctlState.qml`)**: Queries `hyprctl -j --batch "clients; workspaces; monitors"` with raw payload deduplication to keep window geometry, tiled layouts (including scrolling workspaces), hidden group tabs, and monitor bounds in sync.
- **Seamless side-by-side workspaces**: Separates windows into horizontal, left-to-right workspace columns with hairline dividers, floating headers, horizontal overflow scrolling, and cross-workspace drag targets—without heavy enclosing cards.
- **In-place workspace strip filtering**: Click a workspace tile in the top strip (or press `1–9` / `0`) to inspect only that workspace's windows inside Space; double-click (or press `Enter` on an empty workspace) to jump there directly, or press `Tab` to toggle all workspaces.
- **Flexible preview & privacy modes (`offscreenPreviews`)**:
  - **Auto**: Live captures when visible, automatically falling back to stills for off-viewport, scrolled, other-workspace, hidden, or minimized windows.
  - **Still only**: Captures an initial frame and switches to cached stills to save memory.
  - **Off**: Disables previews for non-visible windows.
  - **Privacy**: Hides all window content—including currently active windows—leaving app icons, names, and workspace layout silhouettes across cards, Quick Look, and strip thumbnails.
- **Low-memory mode (`lowMemoryMode`)**: Enabled by default (`1x` offscreen layers, downscaled desktop blur, `Text.Raised` footers, throttled staggered JPEG tmpfs cache in `$XDG_RUNTIME_DIR/snxz-space/stills/`, and surface teardown on close).
- **Borderless Spotlight & unbounded HUD**: Clean bottom-hairline search bar, keyboard hints without container card clutter, interactive Quick Look preview (`Space`), hot corners, and configurable trackpad gestures.

## Installation

Install directly from GitHub and enable it with the Omarchy CLI:

```bash
omarchy plugin add https://github.com/shakilnwz/space --enable
```

Update later with:

```bash
omarchy plugin update snxz.space
```

## Usage & IPC

Bind or trigger Space through `omarchy-shell`:

```bash
# Toggle / open / close overview
omarchy-shell space toggle
omarchy-shell space open
omarchy-shell space close

# Query JSON state
omarchy-shell space state

# Toggle preview & privacy modes via IPC
omarchy-shell space offscreenPreviews privacy
omarchy-shell space offscreenPreviews auto
omarchy-shell space workspaceGrouping separated
omarchy-shell space lowMemoryMode on
```

Key shortcuts while Space is open:

- Type to filter windows (`Esc` clears preview/drag or closes Space)
- `Arrow keys` navigate between cards (`Shift+Arrow` swaps/reorders)
- `Space` opens Quick Look enlargement
- `Tab` toggles between **All workspaces** and the inspected/current workspace
- `1–9` / `0` filters Space to a workspace slot in the strip
- `Shift+Q` closes the selected window

## Validation

Run the offline validation and test suite (requires `qmltestrunner`, `qmllint`, `quickshell`, `jq`, and `omarchy`):

```bash
./validate
```

## License & Attribution

MIT License — see [LICENSE](LICENSE). Derived from `expose.window-overview` (Copyright (c) 2026 Harel Malka, Copyright (c) 2026 kristofferR) with modifications and new components by Shakil Nawaz (SNXZ).
