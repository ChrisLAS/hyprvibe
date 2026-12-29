# Hex on nixstation

Hex is pinned in `flake.nix`, installed through its upstream NixOS module,
and started by `hosts/nixstation/hex.nix` as a systemd user service for the
primary user. It follows `nixos-fake-graphical-session.target`, after Hyprland
imports the Wayland environment, and stops with the desktop session.

Hyprland runs `hex dictation start` on F8 press and `hex dictation stop` on
release to transcribe and paste. These commands use the running service's
socket. The GlobalShortcuts portal can time out even when Hyprland lists
the action, so F8 works independently of portal registration.
The service disables Annotate, Hex's screen capture feature, at startup.

The service reapplies the declared dictation and capture settings before starting.
Other preferences, history, and downloaded models remain in
`~/.local/share/hex`. No model download happens during NixOS activation.
Use the system application launcher or `hex` to open Settings. Autostart is
owned by systemd; leave Hex's separate Launch at login setting off.
Use the system `hex`, not the old compatibility launcher `hex-nix`.
Before startup, the service archives any old Hex-managed user desktop entry
under `~/.local/share/hex/migration-backups`, so the system launcher takes
precedence. Custom entries and symlinks are left alone.

## Runtime compatibility and build time

Nixstation pins [Hex 3.9.1](https://github.com/anomalyco/hex/releases/tag/v3.9.1)
independently of the other hosts. Hex's nixpkgs follows the system's
nixpkgs. Its original pinned runtime used
glibc 2.42, which could not load nixstation's Mesa driver requiring glibc
2.44. Sharing nixpkgs fixes this without a custom loader wrapper.

Ordinary configuration changes reuse Hex when its derivation is unchanged.
Updating nixpkgs can change the compiler or native dependencies and require
a full Hex build, even while Hex's source remains pinned. A missing binary
cache entry means a local build; expect tens of minutes on this host for a
cold build. Updating Hex itself can also require a rebuild. Keep its source
pin deliberate, retain normal Nix generations, and do not disable package
tests merely to reduce build time.

The initial compatibility build passed 1,345 tests (19 ignored), initialized
the RX 570 through Vulkan, and opened the window and tray without a loader
workaround.

## Validation and deployment

```bash
nix build .#nixosConfigurations.nixstation.config.programs.hex.package
systemctl --user status hex.service
hex status --json
hex settings get capture.enabled
hyprctl -j binds | jq '.[] | select(.key == "F8") | {dispatcher, release, modmask}'
journalctl --user -b -u hex.service
hex logs --process -n 40
```

Check that `listener.running` is true, `hex settings get capture.enabled`
prints `false`, and F8 has two unmodified exec bindings, one with `release`
set to true. Hold F8 and speak in a scratch editor, then release to verify paste.
Open the launcher separately to verify the window.

Use the owning `nixstation-update` workflow for full validation and boot
staging. Do not live-switch or reboot without explicit approval.

After the first staged boot, verify a single Hex process, the tray and
window, F8 dictation and paste, and startup after logging in again.
Then retire the temporary `~/.local/bin/hex-nix` launcher. The old
Hex-managed desktop entry is archived automatically on service startup.
Preserve user data and models.
