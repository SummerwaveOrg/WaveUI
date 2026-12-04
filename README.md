# 🌊 WaveUI

A macOS GUI for [Summerwave](https://github.com/SummerwaveOrg/Summerwave) (`wave`), modelled on
[Homebrew BrewUI](https://github.com/Homebrew/BrewUI).

**Status: adapted to Summerwave 0.2.0.** Installed list with kind filters, a
full detail pane (receipt, dependencies, dependents, uninstall command),
Upgrades, Discover from the local catalog, Doctor, Configuration (mirrors,
index, and a button that runs `wave selfupdate`), and an install sheet that
streams `--json-progress` events.
Bilingual UI (简体中文 / English).

**Website:** <https://ui.summerwave.org> (source in `site/`, published to the
`gh-pages` branch) · **Mirror:** <https://mirror.repohub.top/waveui/> ·
**Downloads:** the mirror serves the official release disk images under
`waveui/Downloads/` (copied from the GitHub release by the mirror sync, never
from the local `dmg/` build output)

## Requirements

- macOS 26 or later
- Summerwave **0.2.0 or newer** (see `docs/CLI-CONTRACT.md` in the CLI repo):
  - `wave version --json` (protocol + capabilities)
  - `wave catalog --json` (local index snapshot)
  - `wave outdated --json`
  - `wave status --json` (kind, size, installed_at, installed_by_user, deps…)
  - `wave mirror get --json`, `wave index status --json`
  - `wave install|upgrade|reinstall … --json-progress` with `error.code`

## Run

```sh
swift run WaveUI
```

Or open `Package.swift` in Xcode and run the `WaveUI` scheme.

The app looks for the CLI at `/opt/macwave/lib/wave` — never on `PATH`, where
Wave Terminal keeps a `wave` of its own. Mirror settings live in the shell's
startup files (`~/.zshrc`, `~/.bashrc`, `config.fish`, …), which a GUI opened
from Finder does not inherit, so the app asks each installed shell for its
environment in that order and keeps the `SUMMERWAVE_*` / `MACWAVE_*` keys.

To build a double-clickable app — `scripts/make-app-bundle.sh` assembles
`Summerwave.app` (bundle id `org.summerwave.WaveUI`, so the SwiftPM target name
and the app name differ on purpose):

```sh
swift build && scripts/make-app-bundle.sh   # → .build/app/Summerwave.app
```

`scripts/make-dmg.sh` goes one step further and produces the downloadable
images (`dmg/Summerwave-<version>-<arch>.dmg`) for both architectures; they are
signed ad-hoc, so a downloaded copy needs one right-click → Open.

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

## Screens

- **Installed** — "Your packages" with an all/packages/dependencies filter, a
  hide-dependencies switch, kind badges and a green check when the unversioned
  link is live.
- **Detail** — details grid (installed, latest, installed on, reason, size,
  arch, path, commands, source), dependencies, "required by" (derived from
  every receipt's `deps`), and the `wave uninstall …` command with Copy.
  The reason names the installing user (`用户lisi安装`, or
  `用户zhangsan(你)安装` for the current user) because the tree is shared by
  every admin on the machine.
- **Discover** — the whole index, searchable.
- **Upgrades** — `wave outdated --json`, one row per package with
  installed → latest and an Upgrade button; "Upgrade all" runs
  `wave upgrade --all --yes --json-progress`.
- **Doctor** — `wave doctor --raw` findings, colour-coded by severity.
- **Configuration** — mirror table from `wave mirror get --json` (masked by the
  CLI) plus `wave index status --json` with a refresh button.
- **Install sheet (⌘I)** — package name, install/upgrade/reinstall, the common
  arguments (-C, -X, --max-time, --content-time, --connect-timeout), a free-form
  box for anything else, a command preview, then live progress and an event log.
  Dangerous arguments (`--skip-ssl`, `--force`) require a red confirmation.
  Every run passes `--yes`, since the confirmation already happened in the UI;
  failures show the localized advice for the CLI's `error.code`.

## Installing from the app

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

- **Launched from Finder, the app does not inherit `MACWAVE_*_DOMAIN`.** The CLI
  reads the user-level settings file (`wave mirror set …`) for that case; until
  the file exists, launch from a login shell or set it once.
- **Services** has no Summerwave equivalent, so it is absent rather than empty.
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
