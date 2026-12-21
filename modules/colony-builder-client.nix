{inputs, config, lib, pkgs, ...}: let
  station = config.networking.hostName == "nixstation";
  client = inputs.colony-client;
  fleet = import (client + "/hosts/nomad/colony-builder/fleet-package.nix") {inherit pkgs;};
  branch = config.services.colony-builder-client.owningBranch;

  # The pinned desktop CLI has its own branch table, independent of the
  # stage preflight. Keep its runtime and all other host policies unchanged.
  sources = pkgs.runCommand "hyprvibe-update-sources" {} ''
    cp -r ${fleet.sources} "$out"
    chmod u+w "$out"
    substituteInPlace "$out/colony_update.py" \
      --replace-fail '"nixstation": "rollout/opencode2-nixstation"' '"nixstation": "${branch}"'
  '';
  commands = pkgs.runCommand "hyprvibe-update-commands" {} ''
    mkdir -p "$out/bin"
    for tool in colony-update colony-host-update; do
      substitute "${fleet}/bin/$tool" "$out/bin/$tool" \
        --replace-fail '${fleet.sources}/' '${sources}/'
      chmod +x "$out/bin/$tool"
    done
    cat > "$out/bin/nixstation-update" <<SCRIPT
    #!${pkgs.runtimeShell}
    exec "$out/bin/colony-host-update" --host nixstation "\$@"
    SCRIPT
    chmod +x "$out/bin/nixstation-update"
  '';
in {
  imports = [(client + "/modules/colony-builder-client.nix")];

  # Explicit submissions are planned on Nomad. Ordinary builds remain local.
  services.colony-builder-client.mode = "coordinator";
  services.colony-builder-client.owningBranch = "main";
  services.colony-builder-client.desktopBootloader =
    if station then "grub"
    else if config.networking.hostName == "nixvader" then "systemd-boot"
    else null;

  environment.systemPackages = lib.optional station (lib.hiPrio commands);
}
