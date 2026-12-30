<h1 align="center">homebrew-osprey</h1>

<p align="center">
  Homebrew tap for the Osprey CLI and diagnostics launcher.
</p>

<p align="center">
  <img alt="Platform: macOS & Linux" src="https://img.shields.io/badge/platform-macOS%20%7C%20Linux-1d4ed8?style=flat-square">
  <a href="https://github.com/grayslawson/osprey/releases"><img alt="Osprey release" src="https://img.shields.io/github/v/release/grayslawson/osprey?include_prereleases&style=flat-square"></a>
  <img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-2f6f54?style=flat-square">
</p>

---

> [!NOTE]
> These formulae install the `osprey` CLI (backed by `python@3.13`) and the `osprey-doctor` diagnostics launcher into Homebrew's `libexec` and `bin`. To run the PTZ controller service in production, deploy it on a Linux host using Docker Compose, NixOS, Proxmox, or the Home Assistant app.

## Release Channels & Versioning

| Channel | Formula / command | Version source |
| --- | --- | --- |
| **Stable / beta** | `brew install grayslawson/osprey/osprey` | Latest final release from `releases/latest` (falls back to the newest `vX.Y.Z[aN\|bN\|rcN]` beta/rc release while no final release exists) |
| **HEAD (`main`)** | `brew install --HEAD grayslawson/osprey/osprey` | Tracks the live `main` branch of `grayslawson/osprey` |
| **Nightly** | `brew install grayslawson/osprey/osprey-nightly` | Pinned immutable `nightly-YYYYMMDD` snapshot release (PEP 440 version such as `0.9.0b9.dev20261230`; added automatically once the first nightly release is published) |

Both `osprey` and `osprey-nightly` install the same `osprey` and `osprey-doctor` binaries, so they declare `conflicts_with` each other to avoid silently overwriting executables. To switch between channels, unlink or uninstall the current formula first:

```sh
brew uninstall osprey
brew install grayslawson/osprey/osprey-nightly
```

### How syncing & tap tags work

- The [sync workflow](.github/workflows/sync.yml) runs `scripts/sync-formula.sh` daily (`41 5 * * *` UTC), on manual `workflow_dispatch` (with optional `version` and `channel` inputs: `auto`, `stable`, or `beta`), and on `repository_dispatch` events (`osprey-release`, `osprey-nightly`).
- For `Formula/osprey.rb`, `auto` prefers `/releases/latest` and falls back to the newest non-draft `vX.Y.Z[aN|bN|rcN]` release while `/releases/latest` returns 404 (skipping `nightly-*` and `*.dev*` tags).
- Whenever `Formula/osprey.rb` advances to a new version, the sync workflow tags `homebrew-osprey` with `v<version>` (skipping if the tag already exists) so tap history stays aligned with upstream releases.
- For `Formula/osprey-nightly.rb`, the sync script picks the newest non-draft `nightly-YYYYMMDD` release, downloads its immutable tag tarball to compute its SHA256, and extracts the PEP 440 version from the release title (falling back to `0.0.0.devYYYYMMDD`). When no nightly release exists yet, the nightly step skips cleanly.
- The [test workflow](.github/workflows/test.yml) validates Ruby and shell syntax plus `brew style` and `brew audit --strict --formula` on every push and pull request.

## Install

```sh
# Stable / beta
brew install grayslawson/osprey/osprey

# Live HEAD from main
brew install --HEAD grayslawson/osprey/osprey

# Pinned nightly snapshot (once published)
brew install grayslawson/osprey/osprey-nightly
```

Or tap once and install:

```sh
brew tap grayslawson/osprey
brew install osprey
```

## Verify

```sh
osprey version
osprey --help
osprey doctor --host 192.0.2.10 --camera 192.0.2.50 --frigate http://192.0.2.20:5000
```

## Update and uninstall

```sh
# Update stable/beta
brew update && brew upgrade osprey

# Update HEAD
brew update && brew upgrade --fetch-HEAD osprey

# Update nightly
brew update && brew upgrade osprey-nightly

# Uninstall
brew uninstall osprey
brew untap grayslawson/osprey
```

## Troubleshooting

- **Formula looks behind a release:** trigger the [sync workflow](.github/workflows/sync.yml) manually (`workflow_dispatch`) or wait for the daily schedule, then run `brew update`.
- **Formula conflict between `osprey` and `osprey-nightly`:** uninstall whichever channel is currently installed before installing the other.
- **Need to run the controller itself:** follow the [Osprey installation guide](https://github.com/grayslawson/osprey/blob/main/docs/installation.md). Docker Desktop on macOS cannot provide real host networking for LAN cameras.
- **Doctor reports connection errors:** check firewall rules between your host, camera, and Frigate using the [Osprey troubleshooting guide](https://github.com/grayslawson/osprey/blob/main/docs/troubleshooting.md).

## Osprey ecosystem

| Repository | Role |
| --- | --- |
| [`osprey`](https://github.com/grayslawson/osprey) | PTZ controller, RTSP/ONVIF server, browser console, and optional Assist/Survey process |
| [`pyunifiwire`](https://github.com/grayslawson/osprey/tree/main/pyunifiwire) | Zero-dependency UniFi camera wire-protocol library |
| [`raptor-vision`](https://github.com/raptor-vision) | Scene-understanding library and guarded Frigate config writer |
| [`kestrel`](https://github.com/grayslawson/kestrel) | AI auto-configuration sidecar for Frigate zones, masks, profiles, and event analysis |
| [`osprey-ha-apps`](https://github.com/grayslawson/osprey-ha-apps) | Home Assistant app repository for Osprey |
| [`homebrew-osprey`](https://github.com/grayslawson/homebrew-osprey) | Homebrew tap for the `osprey` CLI and diagnostics launcher |
| [`chocolatey-packages`](https://github.com/grayslawson/chocolatey-packages) | Chocolatey packages for the Windows Compose/diagnostics launcher |

The source of truth for Osprey is [grayslawson/osprey](https://github.com/grayslawson/osprey).
