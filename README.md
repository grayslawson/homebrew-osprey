<h1 align="center">homebrew-osprey</h1>

<p align="center">
  Homebrew tap for the Osprey diagnostics and launcher CLI.
</p>

<p align="center">
  <img alt="Platform: macOS & Linux" src="https://img.shields.io/badge/platform-macOS%20%7C%20Linux-1d4ed8?style=flat-square">
  <a href="https://github.com/grayslawson/osprey/releases"><img alt="Osprey release" src="https://img.shields.io/github/v/release/grayslawson/osprey?include_prereleases&style=flat-square"></a>
  <img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-2f6f54?style=flat-square">
</p>

---

> [!NOTE]
> This formula installs the `osprey` and `osprey-doctor.sh` read-only launcher scripts only. It does **not** run the PTZ controller itself (deploy the controller on a Linux host using Docker Compose, NixOS, Proxmox, or the Home Assistant app).

## Install

```sh
brew install grayslawson/osprey/osprey
```

Or tap once and install:

```sh
brew tap grayslawson/osprey
brew install osprey
```

## Verify

```sh
osprey --help
osprey doctor --host 192.0.2.10 --camera 192.0.2.50 --frigate http://192.0.2.20:5000
```

## Update and uninstall

```sh
# Update
brew update && brew upgrade osprey

# Uninstall
brew uninstall osprey
brew untap grayslawson/osprey
```

## Troubleshooting

- **Formula looks behind a prerelease:** the [sync workflow](.github/workflows/sync.yml) tracks the latest published release from [grayslawson/osprey](https://github.com/grayslawson/osprey). Run `brew update` to pick up new revisions.
- **Need to run the controller itself:** follow the [Osprey installation guide](https://github.com/grayslawson/osprey/blob/main/docs/installation.md). Docker Desktop on macOS cannot provide real host networking for LAN cameras.
- **Doctor reports connection errors:** check firewall rules between your host, camera, and Frigate using the [Osprey troubleshooting guide](https://github.com/grayslawson/osprey/blob/main/docs/troubleshooting.md).

## Osprey ecosystem

| Repository | Role |
| --- | --- |
| [`osprey`](https://github.com/grayslawson/osprey) | PTZ controller, RTSP/ONVIF server, browser console, and optional Assist/Survey process |
| [`pyunifiwire`](https://github.com/grayslawson/osprey/tree/main/pyunifiwire) | Zero-dependency UniFi camera wire-protocol library |
| [`raptor-vision`](https://github.com/grayslawson/raptor-vision) | Scene-understanding library and guarded Frigate config writer |
| [`kestrel`](https://github.com/grayslawson/kestrel) | AI auto-configuration sidecar for Frigate zones, masks, profiles, and event analysis |
| [`osprey-ha-apps`](https://github.com/grayslawson/osprey-ha-apps) | Home Assistant app repository for Osprey |
| [`homebrew-osprey`](https://github.com/grayslawson/homebrew-osprey) | Homebrew tap for the `osprey` diagnostics CLI |
| [`chocolatey-packages`](https://github.com/grayslawson/chocolatey-packages) | Chocolatey packages for the Windows Compose/diagnostics launcher |

The source of truth for the formula and scripts is [grayslawson/osprey](https://github.com/grayslawson/osprey).
