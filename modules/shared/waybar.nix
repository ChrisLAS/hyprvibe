{ lib, pkgs, config, ... }:
let
  cfg = config.hyprvibe.waybar;
  user = config.hyprvibe.user;
  userHome = user.home;
  userName = user.name;
  userGroup = user.group;
in {
  options.hyprvibe.waybar = {
    enable = lib.mkEnableOption "Waybar setup and config install";
    configPath = lib.mkOption { type = lib.types.nullOr lib.types.path; default = null; };
    stylePath = lib.mkOption { type = lib.types.nullOr lib.types.path; default = null; };
    scriptsDir = lib.mkOption { type = lib.types.nullOr lib.types.path; default = null; };
    extraConfigs = lib.mkOption {
      type = with lib.types; listOf (submodule ({ ... }: {
        options = {
          source = lib.mkOption { type = lib.types.path; description = "Path to additional Waybar config variant"; };
          destName = lib.mkOption { type = lib.types.str; description = "Destination filename under ~/.config/waybar"; };
        };
      }));
      default = [];
      description = "Additional Waybar configs to install alongside main config";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ pkgs.waybar ];
    # The activation script is one shared shell for every snippet, and its
    # final `ln -sfn ... /run/current-system` is what systemd's switch_root
    # chases to find the init. A snippet that leaves errexit enabled can
    # therefore abort the whole activation script, and the machine then
    # fails to boot with "Switch root target contains no usable init" even
    # though only a desktop config file failed to be written. Keep strict
    # mode scoped to this snippet so a failure here can never take the
    # system down with it.
    system.activationScripts.waybar = lib.mkAfter ''
      (
      set -euo pipefail
      trap 'echo "[hyprvibe][waybar] ERROR at line $LINENO"' ERR
      echo "[hyprvibe][waybar] starting activation"
      install -d -m0755 -o ${userName} -g ${userGroup} \
        ${userHome}/.config/waybar/scripts \
        ${userHome}/.local/bin
      # Remove existing files/symlinks before creating new ones
      rm -f ${userHome}/.config/waybar/config
      rm -f ${userHome}/.config/waybar/style.css
      ${if cfg.configPath != null then ''ln -sf ${cfg.configPath} ${userHome}/.config/waybar/config'' else ''ln -sf ${../../configs/waybar-classic.json} ${userHome}/.config/waybar/config''}
      ${if cfg.stylePath != null then ''ln -sf ${cfg.stylePath} ${userHome}/.config/waybar/style.css'' else ''ln -sf ${../../configs/waybar-classic.css} ${userHome}/.config/waybar/style.css''}
      ${lib.optionalString (cfg.scriptsDir != null) ''
        # Copy all scripts from scriptsDir and set executable permissions
        if [ -d ${cfg.scriptsDir} ]; then
          find ${cfg.scriptsDir} -type f -exec cp -f {} ${userHome}/.config/waybar/scripts/ \;
          chmod +x ${userHome}/.config/waybar/scripts/*.sh 2>/dev/null || true
          chmod +x ${userHome}/.config/waybar/scripts/*.py 2>/dev/null || true
        fi
      ''}
      ${lib.optionalString (cfg.scriptsDir == null) ''
        # Install classic default scripts and brightness helper
        cp -f ${../../configs/waybar-scripts}/* ${userHome}/.config/waybar/scripts/ 2>/dev/null || true
        install -Dm0755 ${../../configs/waybar-scripts/rofi-brightness.sh} ${userHome}/.local/bin/rofi-brightness
      ''}
      # Install extra config variants
      ${lib.concatStringsSep "\n" (map (c: ''
        ln -sf ${c.source} ${userHome}/.config/waybar/${c.destName}
      '') cfg.extraConfigs)}
      chown -R ${userName}:${userGroup} ${userHome}/.config/waybar
      chown ${userName}:${userGroup} ${userHome}/.local ${userHome}/.local/bin
      chown ${userName}:${userGroup} ${userHome}/.local/bin/rofi-brightness 2>/dev/null || true
      echo "[hyprvibe][waybar] activation complete"
      )
      _waybar_status=$?
      if [ "$_waybar_status" -ne 0 ]; then
        _status=1
        _localstatus=$_waybar_status
        echo "[hyprvibe][waybar] activation failed (status $_waybar_status); continuing"
      fi
    '';
    # Move setup to systemd --user oneshot
    systemd.user.services.hyprvibe-setup-waybar = {
      description = "Hyprvibe: setup Waybar configs in user home";
      unitConfig.ConditionUser = userName;
      wantedBy = [ "default.target" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = pkgs.writeShellScript "hyprvibe-setup-waybar" ''
          set -euo pipefail
          echo "[hyprvibe][waybar] starting user setup"
          mkdir -p ${userHome}/.config/waybar/scripts ${userHome}/.local/bin
          rm -f ${userHome}/.config/waybar/config
          rm -f ${userHome}/.config/waybar/style.css
          ${if cfg.configPath != null then ''ln -sf ${cfg.configPath} ${userHome}/.config/waybar/config'' else ''ln -sf ${../../configs/waybar-classic.json} ${userHome}/.config/waybar/config''}
          ${if cfg.stylePath != null then ''ln -sf ${cfg.stylePath} ${userHome}/.config/waybar/style.css'' else ''ln -sf ${../../configs/waybar-classic.css} ${userHome}/.config/waybar/style.css''}
          ${lib.optionalString (cfg.scriptsDir != null) ''cp -f ${cfg.scriptsDir}/* ${userHome}/.config/waybar/scripts/ 2>/dev/null || true''}
          ${lib.optionalString (cfg.scriptsDir == null) ''
            cp -f ${../../configs/waybar-scripts}/* ${userHome}/.config/waybar/scripts/ 2>/dev/null || true
            install -Dm0755 ${../../configs/waybar-scripts/rofi-brightness.sh} ${userHome}/.local/bin/rofi-brightness
          ''}
          ${lib.concatStringsSep "\n" (map (c: ''
            ln -sf ${c.source} ${userHome}/.config/waybar/${c.destName}
          '') cfg.extraConfigs)}
          echo "[hyprvibe][waybar] user setup complete"
        '';
      };
    };
  };
}
