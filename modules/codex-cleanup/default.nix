{config, pkgs, ...}: {
  systemd.user.units = {
    "hyprvibe-codex-cleanup.service".text = builtins.replaceStrings
      ["@user@" "@python@" "@script@"]
      [config.hyprvibe.user.name "${pkgs.python3}/bin/python3" "${../../scripts/clean-codex-staging.py}"]
      (builtins.readFile ./cleanup.service);
    "hyprvibe-codex-cleanup.timer" = {
      text = builtins.readFile ./cleanup.timer;
      wantedBy = ["timers.target"];
    };
  };
}
