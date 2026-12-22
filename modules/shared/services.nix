{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.hyprvibe.services;
  jack = config.services.pipewire.package.jack;
  # Preserve existing desktop entries and plugin-enabled packages. Only the
  # JACK clients need PipeWire's libjack in their runtime library path.
  wrapJack = name: package: lib.hiPrio (pkgs.writeShellScriptBin name ''
    exec ${jack}/bin/pw-jack ${package}/bin/${name} "$@"
  '');
in
{
  options.hyprvibe.services = {
    enable = lib.mkEnableOption "Shared baseline services (pipewire, flatpak, polkit, sudo)";
    jackClients = lib.mkOption {
      type = lib.types.attrsOf lib.types.package;
      default = {};
      description = "JACK client executable names and their installed packages.";
    };
    openssh.enable = lib.mkEnableOption "OpenSSH server";
    tailscale.enable = lib.mkEnableOption "Tailscale";
    virt.enable = lib.mkEnableOption "Virtualization (libvirtd)";
    docker.enable = lib.mkEnableOption "Docker";
  };

  config = lib.mkIf cfg.enable {
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
    };
    environment.systemPackages = [jack] ++ lib.mapAttrsToList wrapJack cfg.jackClients;
    services.flatpak.enable = true;
    security.polkit.enable = true;
    security.rtkit.enable = true;
    security.sudo.wheelNeedsPassword = false;

    # Desktop support services common to both hosts
    services.udisks2.enable = true;
    services.gvfs.enable = true;
    services.tumbler.enable = true;
    services.blueman.enable = true;
    services.avahi = {
      enable = true;
      nssmdns4 = true;
    };
    services.gnome.gnome-keyring.enable = true;

    services.openssh.enable = lib.mkIf cfg.openssh.enable true;
    services.tailscale = lib.mkIf cfg.tailscale.enable {
      enable = true;
      useRoutingFeatures = "both";
    };
    virtualisation.libvirtd.enable = lib.mkIf cfg.virt.enable true;
    virtualisation.docker.enable = lib.mkIf cfg.docker.enable true;
  };
}
