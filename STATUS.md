# STATUS

## Built

- Native macOS LSUIElement menu-bar app with a floating drag-and-drop shelf.
- File, URL, and text pasteboard ingestion.
- Drag-out support for saved items.
- Individual removal and clear-all actions.
- Local JSON persistence in Application Support.
- Local `Command-Shift-S` shortcut and global hotkey monitoring attempt.
- Pointer-shake detection and a menu action for opening Accessibility preferences.
- MIT license, README, Makefile, app bundle, and release ZIP.

## Passed

- `make test`
- `make lint`
- `make release`
- Release ZIP SHA-256:
  - `3620170000bfd4f122e5e074b44e58cb4f9aa588962ce4e94419bd67e624cdeb`

## Unverified

- Real drag-and-drop interaction and visual arrangement require manual macOS GUI testing.
- Global shortcut and pointer-shake behavior require Accessibility permission and manual testing outside the app.
- Application launch and persistence have not been exercised in a graphical session here.
