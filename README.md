# Hyprvibe

My NixOS and Hyprland configuration for a studio workstation and three laptops.
The machines share a desktop configuration, but each host owns its hardware,
display layout and applications.

![Hyprvibe desktop with Hyprland](screenshotv4.jpg)

## Active hosts

| Flake output | Where to start |
| --- | --- |
| [nixstation](hosts/nixstation/) | Multi-monitor studio workstation · [Display recovery](docs/NIXSTATION_DISPLAY_RECOVERY.md) |
| [nixbook](hosts/nixbook/) | Waybar laptop · [Monitor layout](configs/hyprland-monitors-nixbook.lua) |
| [nixvader](hosts/nixvader/) | Dell Latitude · [Setup and handoff](docs/NIXVADER_HANDOFF.md) |
| [review-xps14](hosts/review-xps14/) | Dell XPS 14 review machine · [Hardware notes](hosts/review-xps14/HARDWARE-IMPROVEMENTS.md) |

RVBee is retired. To inspect its last configuration without changing your checkout,
run `git show archive/rvbee:hosts/rvbee/system.nix`.

## Explore the configuration

With Nix and flakes enabled, list the hosts and evaluate a system without
activating it. Evaluation can download inputs and build helper derivations.

```sh
nix eval --json .#nixosConfigurations --apply builtins.attrNames
nix eval --no-write-lock-file .#nixosConfigurations.nixbook.config.system.build.toplevel.drvPath
```

Start with [flake.nix](flake.nix) to see how each machine is assembled.
[Shared modules](modules/shared/) define desktop behavior, [configs](configs/)
holds Lua layouts and scripts, and [pkgs](pkgs/) contains custom packages.
See the [Hyprland guide](docs/CONFIGURATION_GUIDE.md) for host overrides
and the [desktop reference](docs/README.md) for Waybar and keybindings.

## Adapt it to your machine

Create a separate host under `hosts/` with your own hardware configuration
and filesystem mounts. Register it in the flake, then review the user,
SSH keys, sudo policy, firewall, Syncthing peers and monitor names before
deploying. The existing hosts include personal paths and machine-specific
activation scripts.

Keep private keys and local inventories outside Git. The Syncthing files in
[secrets](secrets/syncthing/) are encrypted with SOPS. Use your own age
recipients and provision the matching private keys outside the Nix store.

## Maintenance

Follow the [guided update procedure](docs/GUIDED_UPDATES.md) for Nixstation
and Nixvader. Read the [Colony builder notes](docs/COLONY_REMOTE_BUILDER.md)
before selecting a remote build. Boot staging and rebooting are separate steps.

GitHub Actions runs Gitleaks and `scripts/check-fleet.sh --public`. This
evaluates Nixbook and the XPS, checks Nixstation and Nixvader module syntax,
and tests desktop migration and Codex cleanup.

Run `scripts/check-fleet.sh` before publishing fleet changes. It evaluates all
four systems and checks migration, activation and the Nixstation staging
branch. Nixstation and Nixvader import the private `nomad-nixos` repository,
so the full check requires read access.

On Nixstation and review-xps14, the weekly user timer
`hyprvibe-codex-cleanup.timer` removes stale `openai-bundled.staging-<uuid>`
copies under `~/.codex/.tmp/bundled-marketplaces`. The whole copy must be
unchanged for 14 days. The cleaner skips links, unexpected layouts and
copies it sees in use. Preview with `python3 scripts/clean-codex-staging.py`
or check the last run with `journalctl --user -u hyprvibe-codex-cleanup.service`.

PipeWire JACK support is scoped to the applications listed in each host's
`hyprvibe.services.jackClients`. Use `pw-jack <command>` for other JACK clients.
