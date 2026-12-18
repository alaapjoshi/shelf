# Shelf

> A floating local shelf for files, text, and links.

**Status:** Experimental. Built and self-tested; GUI behavior checked by launch smoke test only. Bug reports welcome.

## About

Shelf is a small macOS menu-bar app for temporarily holding items you are moving between apps. It has no account, server, or network connection. It stores the item list under the current user's Application Support directory.

Shelf is a free alternative to paid shelf utilities such as Yoink or Dropover.

## Features

- Drag files, URLs, or text onto the floating panel.
- Drag saved items back out to Finder or another application.
- Show or hide Shelf with `Command-Shift-S` or the menu-bar item.
- Shake the pointer horizontally to show the panel when global mouse monitoring is permitted.
- Remove individual items or clear the entire shelf.
- Items persist locally between launches.

## Install

Homebrew, after the first release: `brew install --cask alaapjoshi/tap/shelf`

You can also build and install locally:

```sh
make install
```

## Usage

Run `make run`, then use the `Shelf` menu-bar item. The app is a `LSUIElement` accessory, so it does not add a dock icon.

Use the menu to show Shelf, clear it, open the Accessibility preference pane for the global hotkey, or quit. You may also press `Command-Shift-S` while Shelf has local keyboard focus or when macOS grants global event access.

Drag a file, URL, or text selection into the panel. Drag a saved row out again. The `x` button removes one row.

## How It Works

Shelf uses AppKit and `NSPanel` to provide an off-Dock floating window. `NSDraggingDestination` accepts Finder files and pasteboard text or URLs. Items are encoded as JSON in `~/Library/Application Support/Shelf/items.json`.

The global hotkey and pointer-shake monitor use `NSEvent` global event monitors. A local monitor also handles `Command-Shift-S` while Shelf is receiving events.

## Limitations

- macOS may require granting Accessibility permission for global event monitors. Without it, the menu and local shortcut remain available.
- Shake detection is a best-effort convenience and can be affected by pointer settings or macOS event restrictions.
- Clipboard text is stored as text; file paths and HTTP-style text are distinguished best-effort.
- This app uses AppKit only and does not provide cloud synchronization or encryption of stored item metadata.
- It has been built for macOS 13 or newer, but the exact shake and global-monitor behavior may vary by macOS release.

## Contributing

Build with `make build`, test with `make test`, and check formatting and compiler warnings with `make lint`. Release artifacts are made with `make release`.

## Author

Alaap Joshi - Computer Science + Data Science, Rutgers University-New Brunswick

## License

MIT
