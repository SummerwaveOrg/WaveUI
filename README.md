# 🌊 WaveUI

A macOS GUI for [Summerwave](../Summerwave) (`wave`), modelled on
[Homebrew BrewUI](https://github.com/Homebrew/BrewUI).

**Status: M0 (read-only UI) + M2 progress plumbing.** Browse what is installed,
browse/search the index, inspect one package, and consume the CLI's NDJSON
install stream. The UI for install/upgrade buttons is the next step.

## Requirements

- macOS 26 or later
- A Summerwave install with the `uiadapt` JSON CLI:
  - `wave list --json`
  - `wave search --all --json`
  - `wave info <name> --json` (with `bin_name`, `url`, `file`, `sha256`, `deps`)
  - `wave install|upgrade|reinstall … --json-progress` (NDJSON events)

## Run

```sh
swift run WaveUI
```

Or open `Package.swift` in Xcode and run the `WaveUI` scheme.

The app looks for the CLI at `/opt/macwave/lib/wave` (there is no `bin/wave`;
`wave shellenv` puts both `bin` and `lib` on PATH). Override it with:

```sh
WAVEUI_WAVE=/path/to/wave swift run WaveUI
```

## Architecture

```
Sources/WaveKit        CLI bridge, models, cache — no SwiftUI, unit-tested
  WaveLocator          finds the wave executable
  WaveCLI              Process wrapper + typed `--json` entry points
  WaveCLI.stream       `--json-progress` NDJSON reader (line-split, cancellable)
  WaveEvent            plan / step / progress / package / status / summary /
                       done / error — unknown types decode to `.unknown`
  Models               Codable mirrors of the CLI's JSON
  CatalogStore         actor; caches the catalog (10 min TTL) and per-package info
Sources/WaveUI         SwiftUI app (NavigationSplitView: sidebar / list / detail)
```

The GUI never reimplements version comparison, platform tags or mirror auth —
those live in the CLI, and the GUI only consumes the JSON added on the
`uiadapt` branch.

## Installing from the app (API ready, UI pending)

`WaveKit` already speaks the progress protocol:

```swift
for try await event in cli.operation(.install, packages: ["jq"]) {
    switch event {
    case .progress(_, let done, let total, let percent): // update a bar
    case .done(let package, let version, _, _):          // refresh the list
    case .error(let message, let hint):                  // show it
    default: break
    }
}
```

Contract: stdout is **only** NDJSON (the CLI redirects human output to
/dev/null), stderr stays raw for unexpected tracebacks, and the exit code is
still the authority. A non-zero exit without an `error` event surfaces as
`WaveCLIError.commandFailed`. The CLI holds its own tree lock, so runs are
already serialised across processes; the UI should still disable its button
while a run is in flight.

## Known limitations

- **The read-only UI has no install/upgrade buttons yet.**
- **Environment variables.** When launched from Finder, the app does not inherit
  the `MACWAVE_*_DOMAIN` mirror variables from your shell, so the CLI falls back
  to the default addresses. Run from a terminal for now; a Keychain-backed mirror
  setting is planned.
- **No App Sandbox.** The app must exec `/opt/macwave/...`, which App Sandbox
  forbids. Distribution will be a notarized DMG, not the Mac App Store.
- **Upgrades / Doctor / Configuration** sidebar items are not implemented yet.

## Licence

AGPL-3.0 (see `LICENSE` and `NOTICE`). The licence is deliberate: WaveUI is
intended to reuse BrewUI's SwiftUI design and components, and BrewUI is AGPL-3.0.
