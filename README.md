# Clip

https://github.com/m38d1/clip

A tiny menu bar clipboard manager for macOS, text-only, in the spirit of [Maccy](https://maccy.app) — built with plain Swift + AppKit/SwiftUI, no Xcode project, no dependencies.

## Features

- Watches the clipboard every 0.5s and records copied **text** (max 200 items, 2000 chars each, duplicates move to the top instead of piling up).
- Search-as-you-type, keyboard driven: `↑`/`↓` select, `⏎` paste, `⌘⌫` delete, `Esc` close.
- Paste-back: choosing an item returns focus to the app you were in and sends ⌘V for you.
- History persists to `~/Library/Application Support/Clip/history.json` (atomic writes; a corrupted file is moved aside as `history.corrupt-*.json` and the app starts clean).
- Menu bar icon click opens the panel. **Clear History** in the footer wipes it.

## Build & run

```sh
zsh build.sh   # universal binary → /Applications/Clip.app (or ~/Applications)
zsh test.sh    # unit tests for the pure core (store, search, time formatting)
```

## Known limitations

- Synthetic ⌘V is not accepted by some apps (notably terminals) — the text is still on the clipboard, paste manually.
- Sending ⌘V requires **Accessibility** permission (System Settings → Privacy & Security → Accessibility) the first time; without it, Clip still copies the selected item to the clipboard.
- Everything is stored unencrypted on disk — by design for this personal tool.
- Image/file/color copies are ignored; only plain text is captured.
