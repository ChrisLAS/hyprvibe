{
  config,
  lib,
  pkgs,
  ...
}:

let
  desktopScripts = pkgs.callPackage ../../pkgs/desktop-scripts.nix { hostScripts = ./scripts; openRouter = true; };
  # Hyprvibe user options (from modules/shared/user.nix)
  userName = config.hyprvibe.user.name;
  userGroup = config.hyprvibe.user.group;
  homeDir = config.hyprvibe.user.home;
  companionSatellite = pkgs.stdenvNoCC.mkDerivation {
    pname = "companion-satellite";
    version = "3.3.1";
    src = pkgs.fetchurl {
      url = "https://cf-pub.bitfocus.io/companion/companion-satellite/companion-satellite-x64-701-effd351.tar.gz";
      hash = "sha256-58KqOETiCCefNsLUj3xq0SeJ1XyNrxo+6NMMg21Jjwo=";
    };
    sourceRoot = "companion-satellite-x64";
    nativeBuildInputs = [
      pkgs.asar
      pkgs.autoPatchelfHook
    ];
    buildInputs = with pkgs; [
      alsa-lib
      at-spi2-atk
      at-spi2-core
      atk
      cairo
      cups
      dbus
      expat
      glib
      gtk3
      libX11
      libXcomposite
      libXdamage
      libXext
      libXfixes
      libXrandr
      libgbm
      libusb1
      libxcb
      libxkbcommon
      nspr
      nss
      pango
      systemd
    ];
    autoPatchelfIgnoreMissingDeps = [ "libc.musl-x86_64.so.1" ];
    unpackPhase = ''
      tar -xzf "$src"
    '';
    installPhase = ''
      mkdir -p "$out/libexec"
      cp -a . "$out/libexec/companion-satellite"
      asar extract resources/app.asar "$out/libexec/companion-satellite/app"
      cp -a resources/webui "$out/libexec/companion-satellite/webui"
      cp -a resources/assets "$out/libexec/companion-satellite/assets"
      cp -a resources/modules "$out/libexec/companion-satellite/modules"
      cp -a resources/node-runtimes "$out/libexec/companion-satellite/node-runtimes"
      rm -f "$out/libexec/companion-satellite/resources/node-runtimes/node22/bin/npm"
      rm -f "$out/libexec/companion-satellite/resources/node-runtimes/node22/bin/npx"
      rm -f "$out/libexec/companion-satellite/node-runtimes/node22/bin/npm"
      rm -f "$out/libexec/companion-satellite/node-runtimes/node22/bin/npx"
    '';
  };
  companionSatelliteInitialConfig = pkgs.writeText "companion-satellite-config.json" (
    builtins.toJSON {
      remoteProtocol = "tcp";
      remoteIp = "100.86.227.66";
      remotePort = 16622;
      installationName = "nixbook Stream Deck XL";
      restEnabled = true;
      restPort = 9999;
      mdnsEnabled = false;
      surfacePluginsEnabled = {
        elgato-stream-deck = true;
      };
    }
  );
  # Package groups
  devTools = with pkgs; [
    git
    gcc
    cmake
    python3
    go
    gh
    gitui
    patchelf
    binutils
    nixfmt
    zed-editor
    opencode
    # Additional development tools from Omarchy
    cargo
    clang
    llvm
    mise
    imagemagick
    mariadb
    postgresql
    github-cli
    lazygit
    kitty
    lazydocker
  ];

  multimedia = with pkgs; [
    mpv
    vlc
    ffmpeg-full
    # haruna
    reaper
    (pkgs.writeShellScriptBin "reaper-x11" ''
      # Ensure an X11 DISPLAY is set; avoid Nix interpolation issues
      if [ -z "$DISPLAY" ]; then
        export DISPLAY=:0
      fi
      exec env -u WAYLAND_DISPLAY -u QT_QPA_PLATFORM -u GDK_BACKEND -u XDG_SESSION_TYPE \
        QT_QPA_PLATFORM=xcb \
        GDK_BACKEND=x11 \
        XDG_SESSION_TYPE=x11 \
        reaper -newinst "$@"
    '')
    (pkgs.makeDesktopItem {
      name = "reaper-x11";
      desktopName = "REAPER (X11)";
      comment = "Launch REAPER using X11/XWayland for Wayland compositors";
      exec = "reaper-x11 %F";
      terminal = false;
      categories = [
        "AudioVideo"
        "Audio"
        "Midi"
      ];
      icon = "reaper";
      type = "Application";
    })
    lame
    # carla
    qjackctl
    qpwgraph
    # sonobus
    # krita
    # pwvucontrol
    easyeffects
    wayfarer
    # OBS configured via programs.obs-studio with plugins
    # obs-studio-plugins.waveform
    libepoxy
    audacity
    # Additional multimedia tools from Omarchy
    # yabridge
    # yabridgectl
    lsp-plugins
    ffmpegthumbnailer
    gnome.gvfs
    imv
  ];

  utilities = with pkgs; [
    ghostty
    htop
    btop
    socat
    nmap
    mosh
    yt-dlp
    zip
    unzip
    gnupg
    restic
    autorestic
    restique
    cool-retro-term
    #    ventoy
    hddtemp
    smartmontools
    iotop
    lm_sensors
    tree
    lsof
    lshw
    # rustdesk-flutter
    tor-browser
    # lmstudio
    # vdhcoapp - removed: VDH >= 10 doesn't require companion app and repo is archived
    ulauncher
    #    python312Packages.todoist-api-python
    wmctrl
    # Hyprland utilities
    waybar
    wl-clipboard
    grim
    slurp
    swappy
    wf-recorder
    wlroots
    xdg-desktop-portal-hyprland
    xdg-desktop-portal-gtk
    desktop-file-utils
    kdePackages.polkit-kde-agent-1
    qt6.qtbase
    qt6.qtwayland
    # Additional Hyprland utilities
    wofi
    cliphist
    brightnessctl
    playerctl
    kdePackages.kwallet
    kdePackages.kwallet-pam
    kdePackages.kate
    # Additional terminal utilities from Omarchy
    fd
    eza
    fzf
    ripgrep
    zoxide
    bat
    jq
    xmlstarlet
    tldr
    plocate
    # man  # removed since manpages are disabled
    less
    whois
    bash-completion
    # Additional desktop utilities from Omarchy
    pamixer
    wiremix
    fcitx5
    fcitx5-gtk
    kdePackages.fcitx5-qt
    nautilus
    sushi
    # Additional Hyprland utilities from Omarchy
    # polkit_gnome  # removed to avoid duplicate agents; using KDE polkit agent
    libqalculate
    swaybg
    swayosd
    qt6Packages.qt6ct
    pavucontrol
    networkmanagerapplet
    # Shell history replacement
    atuin
    oh-my-posh
    ddcutil
    curl
    v4l-utils
    openssh
    glib-networking
    rclone
    android-tools
  ];

  systemTools = with pkgs; [
    btrfs-progs
    btrfs-snap
    pciutils
    cifs-utils
    samba
    fuse
    fuse3
    docker-compose
  ];

  applications = with pkgs; [
    firefox
    brave
    google-chrome
    slack
    # telegram-desktop (moved to Flatpak)
    element-desktop
    nextcloud-client
    trayscale
    maestral-gui
    qownnotes
    libation
    audible-cli
    # Additional applications from Omarchy
    chromium
    gnome-calculator
    gnome-keyring
    signal-desktop
    libreoffice
    kdePackages.kdenlive
    xournalpp
    localsend
    # Note: Some packages like pinta, typora, spotify, zoom may need to be installed via other means
    # or may have different names in Nix
    _1password-gui
    _1password-cli
    hyprpicker
    hyprshot
    wl-clip-persist
    hyprpaper
    hypridle
    hyprlock
    hyprsunset
    yazi
    starship
    # zoxide  # deduped; present in utilities
    rclone-browser
    code-cursor
    cursor-cli

  ];

  gaming = with pkgs; [
    # steam - now managed by programs.steam
    steam-run
    moonlight-qt
    # sunshine  # Temporarily disabled - build fails fetching Boost dependencies
    adwaita-icon-theme
    # lutris
    # playonlinux
    # wineWowPackages.staging
    # winetricks
    vulkan-tools
  ];

  # GTK applications (replacing GNOME apps)
  gtkApps = with pkgs; [
    # File manager
    kdePackages.dolphin
    kdePackages.kio-extras
    kdePackages.kio-fuse
    kdePackages.kio-admin
    kdePackages.kdenetwork-filesharing
    kdePackages.ffmpegthumbs
    kdePackages.kdegraphics-thumbnailers
    kdePackages.kimageformats
    kdePackages.ark
    kdePackages.konsole
    # Also include Thunar alongside Dolphin
    thunar
    tumbler
    gvfs
    # Theming packages
    papirus-icon-theme
    bibata-cursors
    # Document viewer
    evince
    # Image viewer
    eog
    # Calculator
    gnome-calculator
    # Archive manager
    file-roller
    # Video player
    celluloid
    # Torrent client
    fragments
    # Ebook reader (moved to Flatpak)
    # Background sounds
    blanket
    # Translation app (moved to Flatpak)
    # Drawing app
    drawing
  ];
  # Centralized wallpaper path used by hyprpaper and hyprlock (standardized repo path)
  wallpaperPath = ../../wallpapers/aishot-2602.jpg;

  # Script to import GITHUB_TOKEN into systemd --user environment
  setGithubTokenScript = pkgs.writeShellScript "set-github-token" ''
    if [ -r "$HOME/.config/secrets/github_token" ]; then
      value="$(tr -d '\n' < "$HOME/.config/secrets/github_token")"
      systemctl --user set-environment GITHUB_TOKEN="$value"
    fi
  '';
in
{
  imports = [
    # Import your hardware configuration
    ./hardware-configuration.nix
    # Shared scaffolding (non-host-specific)
    ../../modules/shared
  ];

  # Enable shared module toggles
  hyprvibe.desktop = {
    enable = true;
    fonts.enable = true;
  };
  # GDM 50 currently fails to start its own Wayland greeter on nixbook
  # ("gdm-wayland-session gnome-session" exits before registering).
  services.displayManager.gdm.enable = lib.mkForce false;
  services.displayManager.sddm = {
    enable = true;
    wayland.enable = true;
  };
  services.displayManager.defaultSession = "hyprland";

  hyprvibe.hyprland.enable = true;
  # Provide per-host monitors and wallpaper paths to shared module
  hyprvibe.hyprland.monitorsFile = ../../configs/hyprland-monitors-nixbook.lua;
  hyprvibe.hyprland.mainConfig = ./hyprland.lua;
  hyprvibe.hyprland.wallpaper = wallpaperPath;
  hyprvibe.hyprland.hyprpaperTemplate = ./hyprpaper.conf;
  hyprvibe.hyprland.hyprlockTemplate = ./hyprlock.conf;
  hyprvibe.hyprland.hypridleConfig = ./hypridle.conf;
  hyprvibe.hyprland.scriptsDir = desktopScripts;
  hyprvibe.hyprland.wallpaperBackend = "swaybg"; # switch from hyprpaper (crashes with SIGSEGV on nixbook)
  # Intel GPU - no AMD-specific configuration needed
  hyprvibe.waybar.enable = true;
  hyprvibe.waybar.configPath = ./waybar.json;
  hyprvibe.waybar.stylePath = ./waybar.css;
  hyprvibe.waybar.scriptsDir = desktopScripts;
  hyprvibe.system.enable = true;
  hyprvibe.opencode.enable = true;
  # Power management: Performance-biased with manual low-power mode
  hyprvibe.power = {
    enable = true;
    autoSleepOnBatteryMinutes = 30;
    performanceMode = {
      cpuGovernor = "performance";
      wifiPowerSave = false;
      diskPowerSave = false;
    };
    powerSaverMode = {
      cpuGovernor = "powersave";
      wifiPowerSave = true;
      diskPowerSave = true;
    };
  };
  # Kernel selection: Try Zen kernel for better desktop performance
  # Previous issues with Zen 6.18, but newer versions (6.12+) are more stable
  # Fallback options: pkgs.linuxPackages (regular), pkgs.linuxPackages_latest, pkgs.linuxPackages_6_1
  # If Zen causes issues, change to: pkgs.linuxPackages_latest
  hyprvibe.system.kernelPackages = pkgs.linuxPackages_zen;
  hyprvibe.shell = {
    enable = true;
    kittyAsDefault = true;
    atuin.enable = true;
    githubToken.enable = true;
    kittyIntegration.enable = true;
    kittyConfig.enable = true;
  };
  # Explicit shared user options including host-specific groups
  hyprvibe.user = {
    name = "chrisf";
    group = "users";
    home = "/home/chrisf";
    description = "Chris Fisher";
    extraGroups = [
      "plugdev"
      "dialout"
    ];
  };

  # Define custom groups referenced by udev rules
  users.groups.plugdev = { };
  users.users.chrisf.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPQuXMFFm4a8Pb7yiw6l/ihc6QoemXOJNseSuzra1UZA chrisf@nixstation"
  ];
  # Services configuration
  hyprvibe.services = {
    jackClients = {
      inherit (pkgs) reaper qjackctl audacity;
      obs = config.programs.obs-studio.finalPackage;
    };
    enable = true; # Enable baseline services (pipewire, flatpak, polkit, etc.)
    tailscale.enable = true; # Enable Tailscale via shared module (configures useRoutingFeatures = "both")
    virt.enable = true;
    docker.enable = true;
    syncthing = {
      enable = true;
      agentConfigs.enable = true;
    };
  };
  hyprvibe.agentConfigs = {
    enable = true;
    codex.enable = true;
  };

  # Keep declared system Flatpaks reconciled after the network is online.  This
  # is intentionally a service, not an activation script: failure is visible in
  # `systemctl status nixbook-flatpak-declared-apps` and journalctl without
  # turning a NixOS rebuild into a partially-applied failure.
  systemd.services.nixbook-flatpak-declared-apps = {
    description = "Reconcile nixbook declared Flatpak applications";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" "flatpak-system-helper.service" ];
    unitConfig = {
      StartLimitIntervalSec = "1h";
      StartLimitBurst = 3;
    };
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      Restart = "on-failure";
      RestartSec = "5min";
    };
    path = [ pkgs.flatpak pkgs.gnugrep ];
    script = ''
      set -euo pipefail

      flatpak remote-add --if-not-exists --system flathub \
        https://dl.flathub.org/repo/flathub.flatpakrepo
      flatpak update --appstream --system flathub

      flatpaks=(
        "flathub:org.telegram.desktop"
        "flathub:org.kde.haruna"
        "flathub:com.github.tchx84.Flatseal"
        "flathub:md.obsidian.Obsidian"
        "flathub:app.zen_browser.zen"
        "flathub:com.github.wwmm.easyeffects"
        "flathub:com.rustdesk.RustDesk"
        "flathub:org.flameshot.Flameshot"
        "flathub:org.filezillaproject.Filezilla"
        "flathub:com.slack.Slack"
        "flathub:org.gnome.baobab"
        "flathub:com.transmissionbt.Transmission"
        "flathub:io.github.giantpinkrobots.flatsweep"
        "flathub:dev.fredol.open-tv"
        "flathub:im.riot.Riot"
        "flathub:io.gitlab.adhami3310.Converter"
        "flathub:io.github.xyproto.zsnes"
      )

      for flatpak_ref in "''${flatpaks[@]}"; do
        remote="''${flatpak_ref%%:*}"
        app_id="''${flatpak_ref#*:}"
        if ! flatpak list --system --columns=application | grep -qx "''${app_id}"; then
          echo "Installing declared Flatpak: ''${app_id}" >&2
          flatpak install --system --noninteractive --assumeyes "''${remote}" "''${app_id}"
        fi
      done
    '';
  };

  # Android ADB udev support now handled automatically by systemd 258+ uaccess rules
  services.udev.packages = [ pkgs.brightnessctl ];
  services.udev.extraRules = ''
    # Note: Android ADB rules now handled automatically by systemd 258+
    # Google (Pixel/Nexus) generic USB (MTP/ADB) - keeping for backwards compatibility
    SUBSYSTEM=="usb", ATTR{idVendor}=="18d1", MODE="0666", GROUP="adbusers"
    # Elgato Stream Deck (USB + hidraw)
    SUBSYSTEM=="usb", ATTR{idVendor}=="0fd9", MODE="0660", GROUP="plugdev"
    KERNEL=="hidraw*", SUBSYSTEM=="hidraw", ATTRS{idVendor}=="0fd9", MODE="0660", GROUP="plugdev"

    # Prevent wakeup from USB devices (mice, keyboards, etc.) - critical for preventing unexpected wakeups
    # Disable wakeup for USB HID devices (keyboards, mice)
    ACTION=="add", SUBSYSTEM=="usb", DRIVERS=="usb", ATTR{power/wakeup}="disabled"
    ACTION=="add", SUBSYSTEM=="input", KERNEL=="event*", ATTR{power/wakeup}="disabled"

    # Disable wakeup for network interfaces (prevent Wake-on-LAN from waking laptop)
    ACTION=="add", SUBSYSTEM=="net", KERNEL=="wlan*", ATTR{power/wakeup}="disabled"
    ACTION=="add", SUBSYSTEM=="net", KERNEL=="eth*", RUN+="${pkgs.bash}/bin/bash -c 'echo disabled > /sys$devpath/power/wakeup'"

    # Note: Lid switch wakeup is intentionally left enabled (we need it to detect lid open/close)
    # But other input devices are disabled to prevent accidental wakeups
  '';
  hyprvibe.packages = {
    enable = true;
    base.enable = true;
    desktop.enable = true;
    dev.enable = true;
    gaming.enable = true;
  };

  # Boot loader configuration (kernel package provided by shared module)
  boot = {
    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
    };
    # v4l2loopback for virtual webcam support (OBS, conferencing apps)
    # Load v4l2loopback via systemd instead of early boot to avoid kernel panic
    # The module will be loaded on-demand when needed
    extraModulePackages = with config.boot.kernelPackages; [ v4l2loopback ];
    extraModprobeConfig = ''
      # Dedicated virtual camera for OBS capture, fixed at /dev/video10
      options v4l2loopback video_nr=10 exclusive_caps=1 card_label=OBS-VirtualCam
    '';
    # Kernel parameters for Intel Core i7-10810U (Comet Lake) + Intel UHD Graphics
    # Performance optimizations while maintaining stability
    #
    # Stability fixes (Priority 1-3 - keep these):
    # Priority 1: C-state limiting prevents kernel panics on Dell Latitude 5410
    # Priority 2: Intel graphics driver fixes (i915)
    # Priority 3: ACPI compatibility fixes
    #
    # Performance optimizations (Priority 4-7):
    # Priority 4: CPU performance (RCU, NOHZ for 6-core/12-thread CPU)
    # Priority 5: Intel GPU performance (FBC, PSR, DC)
    # Priority 6: I/O scheduler (NVMe optimization)
    # Priority 7: Memory (transparent hugepages)
    kernelParams = [
      # Stability fixes (Priority 1-3)
      "intel_idle.max_cstate=1" # Reduce C-state depth (prevents deep sleep panics)
      "processor.max_cstate=1" # Limit processor C-states system-wide
      "i915.enable_guc=0" # Disable Intel GPU GuC firmware loading (stability)
      "i915.enable_huc=0" # Disable Intel GPU HuC firmware loading (stability)
      "acpi_osi=Linux" # Tell ACPI we're Linux (better compatibility)

      # Performance optimizations (Priority 4-7)
      # CPU: RCU and NOHZ tuning for 6-core/12-thread CPU (i7-10810U)
      "rcu_nocbs=0-11" # Offload RCU callbacks from all 12 threads
      "nohz_full=0-11" # Enable full dynticks (reduce timer interrupts)
      # Intel GPU: Performance features (safe to enable)
      "i915.enable_fbc=1" # Enable frame buffer compression (saves power, improves performance)
      "i915.enable_psr=1" # Enable panel self-refresh (saves power)
      "i915.enable_dc=1" # Enable display C-states (power saving)
      "i915.modeset=1" # Force modesetting (explicit, already default)
      # I/O: NVMe optimization (assuming NVMe drive)
      "elevator=none" # No-op scheduler for NVMe (best performance)
      # Memory: Transparent hugepages for better memory performance
      "transparent_hugepage=always" # Always use hugepages when possible
    ];

    # Kernel sysctl tuning for performance
    kernel.sysctl = {
      # Memory management optimizations
      "vm.swappiness" = 10; # Reduce swapping aggressiveness (default: 60)
      "vm.vfs_cache_pressure" = 50; # Balance between inode and dentry caches
      "vm.dirty_background_ratio" = 5; # Flush dirty pages more aggressively (default: 10)
      "vm.dirty_ratio" = 10; # Hard limit for dirty pages (default: 20)
      "vm.dirty_expire_centisecs" = 3000; # How long dirty pages can stay (30s, default: 3000)
      "vm.dirty_writeback_centisecs" = 500; # How often writeback happens (5s, default: 500)
      "vm.overcommit_memory" = 1; # Allow overcommit (better for desktop, default: 0)
      "vm.overcommit_ratio" = 50; # Allow 50% overcommit (default: 50)
      "vm.min_free_kbytes" = 65536; # Ensure minimum free memory (default varies)
      "vm.zone_reclaim_mode" = 0; # Disable zone reclaim (better for UMA systems)

      # Network TCP tuning for better throughput
      "net.core.rmem_max" = 67108864; # 64MB max receive buffer
      "net.core.wmem_max" = 67108864; # 64MB max send buffer
      "net.core.rmem_default" = 87380; # Default receive buffer
      "net.core.wmem_default" = 65536; # Default send buffer
      "net.ipv4.tcp_rmem" = "4096 87380 67108864"; # TCP receive buffer (min default max)
      "net.ipv4.tcp_wmem" = "4096 65536 67108864"; # TCP send buffer (min default max)
      "net.ipv4.tcp_fastopen" = 3; # Enable TCP Fast Open (client + server)
      "net.core.netdev_max_backlog" = 5000; # Increase network device backlog
      "net.ipv4.tcp_slow_start_after_idle" = 0; # Disable slow start after idle (better for persistent connections)

      # Kernel memory management
      "kernel.panic_on_oom" = 0; # Don't panic on OOM (let systemd-oomd handle it)
      "vm.oom_dump_tasks" = 1; # Dump tasks on OOM for debugging
    };
  };

  # Filesystem performance optimizations
  fileSystems."/".options = [
    "noatime"
    "nodiratime"
    "discard"
  ];
  fileSystems."/home".options = [
    "noatime"
    "nodiratime"
    "discard"
  ];

  # Systemd performance optimizations
  systemd.settings.Manager = {
    # Increase default service limits for better performance
    DefaultLimitNOFILE = "65535";
    DefaultLimitNPROC = "32768";
  };

  # Journald performance tuning
  services.journald = {
    settings.Journal = {
      RateLimitBurst = 1000;
      RateLimitIntervalSec = "30s";
      Storage = "auto";
      SystemMaxUse = "200M";
      RuntimeMaxUse = "50M";
    };
  };

  # ZRAM configuration (override shared module defaults for this system)
  # 6-core CPU with 12 threads benefits from more ZRAM
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 50; # Use 50% of RAM for ZRAM (good for 16GB+ systems)
  };

  # Automatic system updates (use flake to avoid channel-based reverts)
  system.autoUpgrade = {
    enable = true;
    flake = "github:ChrisLAS/hyprvibe#nixbook";
    operation = "boot";
    randomizedDelaySec = "45min";
    allowReboot = false;
    dates = "02:00";
  };

  # Power management optimizations
  # Note: Dynamic power management is handled by hyprvibe.power module
  powerManagement = {
    enable = true;
    cpuFreqGovernor = "performance"; # Default to performance (hyprvibe.power can override)
    powertop.enable = true; # Enable powertop for power tuning
  };

  # logind configuration for laptop lid handling and sleep management
  # Prevents unexpected wakeups that drain battery
  services.logind = {
    # Additional sleep configuration - ensure proper sleep behavior
    settings = {
      Login = {
        # Suspend when lid is closed (both on battery and AC power)
        HandleLidSwitch = "suspend";
        HandleLidSwitchExternalPower = "suspend"; # Also suspend when plugged in
        HandleLidSwitchDocked = "ignore"; # Don't suspend if docked/external displays

        # Power button behavior
        HandlePowerKey = "suspend";
        HandlePowerKeyLongPress = "poweroff";

        # Ensure system enters sleep state properly
        HandleSuspendKey = "suspend";
        HandleHibernateKey = "suspend";
      };
    };
  };

  # CPU microcode updates (critical for Intel CPUs)
  hardware.cpu.intel.updateMicrocode = true;

  # OOM configuration
  systemd = {
    slices."nix-daemon".sliceConfig = {
      ManagedOOMMemoryPressure = "kill";
      ManagedOOMMemoryPressureLimit = "95%";
    };
    services."nix-daemon" = {
      serviceConfig = {
        Slice = "nix-daemon.slice";
        OOMScoreAdjust = 1000;
      };
    };
    # Keep Netdata unit installed but do not enable it at boot
    services.netdata.wantedBy = pkgs.lib.mkForce [ ];
    services.netdata.restartIfChanged = false;
    # Load v4l2loopback module after system is ready (not during early boot)
    # This avoids kernel panic during early boot if module has compatibility issues
    services.load-v4l2loopback = {
      description = "Load v4l2loopback kernel module";
      wantedBy = [ "multi-user.target" ];
      after = [ "systemd-modules-load.service" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = "${pkgs.kmod}/bin/modprobe v4l2loopback";
      };
    };
    user.services.kwalletd = {
      description = "KWallet user daemon";
      after = [ "graphical-session.target" ];
      wantedBy = [ "graphical-session.target" ];
      serviceConfig = {
        Environment = [
          "QT_QPA_PLATFORM=wayland"
          "XDG_RUNTIME_DIR=%t"
        ];
        ExecStart = "${pkgs.kdePackages.kwallet}/bin/kwalletd6";
        Restart = "on-failure";
      };
    };

    # Load GITHUB_TOKEN into the systemd user manager environment from a local secret file
    user.services.set-github-token = {
      description = "Set GITHUB_TOKEN in systemd --user environment from ~/.config/secrets/github_token";
      unitConfig.ConditionUser = userName;
      after = [ "default.target" ];
      wantedBy = [ "default.target" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = "${setGithubTokenScript}";
      };
    };

  };

  # Networking
  networking = {
    hostName = "nixbook";
    networkmanager.enable = true;
    networkmanager.dns = "systemd-resolved";
    firewall = {
      enable = false;
    };
  };

  # Time zone
  time.timeZone = "America/Los_Angeles";

  # Hardware configuration
  hardware = {
    bluetooth = {
      enable = true;
      powerOnBoot = true;
      # Enable experimental features (battery, LC3, etc.)
      settings = {
        General = {
          Experimental = true;
          Enable = "Source,Sink,Media,Socket";
        };
      };
    };
    graphics = {
      enable = true;
      enable32Bit = true;
      # Intel GPU optimizations for Comet Lake UHD Graphics
      extraPackages = with pkgs; [
        intel-media-driver # VAAPI video acceleration for Intel GPUs (modern)
        intel-vaapi-driver # Legacy VAAPI driver (fallback, renamed from vaapiIntel)
        libva-vdpau-driver # VDPAU wrapper for VAAPI (renamed from vaapiVdpau)
        libvdpau-va-gl # VDPAU driver with VAAPI backend
      ];
    };
    i2c.enable = true;
    steam-hardware.enable = true;
  };

  # Services
  services = {
    resolved.enable = true;
    # Desktop support services moved to shared module (udisks2, gvfs, tumbler, blueman, avahi, davfs2, gnome-keyring, gdm)
    printing.enable = true;

    openssh.enable = true;
    # Tailscale is configured via hyprvibe.services.tailscale.enable (see above)
    # The shared module sets useRoutingFeatures = "both" by default
    # Override here if you need "client" mode (use routes but don't advertise):
    # tailscale.useRoutingFeatures = "client";
    netdata = {
      enable = true;
      # Drop-in config to disable the Postgres collector (go.d plugin)
      configDir = {
        "go.d.conf" = pkgs.writeText "go.d.conf" ''
          modules:
            postgres: no
        '';
        "go.d/postgres.conf" = pkgs.writeText "postgres.conf" ''
          enabled: no
        '';
      };
      config = {
        plugins = {
          "logs-management" = "no";
          "ioping" = "no";
          "perf" = "no";
          "freeipmi" = "no";
          "charts.d" = "no";
        };
      };
    };

    # Atuin shell history service
    atuin = {
      enable = true;
      # Optional: Configure a server for sync (uncomment and configure if needed)
      # server = {
      #   enable = true;
      #   host = "0.0.0.0";
      #   port = 8888;
      # };
    };
  };

  # Auto Tune
  services.bpftune.enable = true;
  programs.bcc.enable = true;

  # Security
  security = {
    rtkit.enable = true;
    polkit.enable = true;
    sudo.wheelNeedsPassword = false;
    # Increase file descriptor limits for better performance
    pam.loginLimits = [
      {
        domain = "*";
        type = "soft";
        item = "nofile";
        value = "65535";
      }
      {
        domain = "*";
        type = "hard";
        item = "nofile";
        value = "65535";
      }
    ];
    pam.services = {
      login.kwallet.enable = true;
      gdm.kwallet.enable = true;
      gdm-password.kwallet.enable = true;
      hyprlock = { };
      # Unlock GNOME Keyring on login for GVFS credentials
      login.enableGnomeKeyring = true;
      gdm-password.enableGnomeKeyring = true;
    };
  };

  # Virtualization
  virtualisation = {
    libvirtd.enable = true;
    docker = {
      enable = true;
      autoPrune = {
        enable = true;
        dates = "weekly";
      };
    };
  };

  # No man pages handled by shared module

  # User configuration handled by hyprvibe.user

  # Podman remains available for other local workloads.
  virtualisation.podman.enable = true;
  users.groups.companion-satellite = { };
  users.users.companion-satellite = {
    isSystemUser = true;
    group = "companion-satellite";
    extraGroups = [ "plugdev" ];
  };

  # A local USB surface connects to the Companion server's satellite API, rather
  # than running a second Companion server on nixbook.
  systemd.services.companion-satellite = {
    description = "Bitfocus Companion Satellite for nixbook Stream Deck XL";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    environment = {
      HOME = "/var/lib/companion-satellite";
      XDG_CONFIG_HOME = "/var/lib/companion-satellite";
    };
    preStart = ''
      if [ ! -e /var/lib/companion-satellite/config.json ]; then
        install -m 0640 -o companion-satellite -g companion-satellite \
          ${companionSatelliteInitialConfig} /var/lib/companion-satellite/config.json
      fi
      chmod 0640 /var/lib/companion-satellite/config.json
    '';
    serviceConfig = {
      User = "companion-satellite";
      Group = "companion-satellite";
      WorkingDirectory = "/var/lib/companion-satellite";
      StateDirectory = "companion-satellite";
      StateDirectoryMode = "0750";
      UMask = "0027";
      ExecStart = "${companionSatellite}/libexec/companion-satellite/resources/node-runtimes/node22/bin/node ${companionSatellite}/libexec/companion-satellite/app/dist/main.js /var/lib/companion-satellite/config.json";
      Restart = "on-failure";
      RestartSec = "5s";
      NoNewPrivileges = true;
    };
  };

  # Removed stale nixbook-specific activation script body.
  # Shared hyprvibe modules now manage Hyprland, shell, and related desktop files.
  # Programs
  programs = {
    virt-manager.enable = true;
    dconf.enable = true;
    gamemode.enable = true;
    # Enable nix-ld to allow dynamically linked executables (like cursor-agent) to run
    nix-ld.enable = true;
    thunar = {
      enable = true;
      plugins = with pkgs; [
        thunar-archive-plugin
        thunar-volman
      ];
    };
    steam = {
      enable = true;
      gamescopeSession.enable = true;
      remotePlay.openFirewall = true;
      dedicatedServer.openFirewall = true;
    };
    # Hyprland configuration provided by shared module
    obs-studio = {
      enable = true;
      plugins = [
        pkgs.obs-studio-plugins.obs-pipewire-audio-capture
        pkgs.obs-studio-plugins.wlrobs
        pkgs.obs-studio-plugins.waveform
        pkgs.obs-studio-plugins.obs-stroke-glow-shadow
        pkgs.obs-studio-plugins.obs-source-record
        pkgs.obs-studio-plugins.obs-dir-watch-media
        pkgs.obs-studio-plugins.obs-backgroundremoval
        pkgs.obs-studio-plugins.obs-advanced-masks
      ];
    };
  };

  # Fonts
  fonts.packages = with pkgs; [
    noto-fonts
    ubuntu-classic
    noto-fonts-color-emoji
    noto-fonts-color-emoji
    liberation_ttf
    fira-code
    fira-code-symbols
    nerd-fonts.fira-code
    nerd-fonts.hack
    nerd-fonts.ubuntu
    mplus-outline-fonts.githubRelease
    dina-font
    fira
  ];

  # Environment
  environment = {
    sessionVariables = {
      # Cursor theme for consistency across apps
      XCURSOR_THEME = "Bibata-Modern-Ice";
      # Audio plugin discovery paths for REAPER and other hosts
      VST_PATH = "/run/current-system/sw/lib/vst";
      VST3_PATH = "/run/current-system/sw/lib/vst3";
      LADSPA_PATH = "/run/current-system/sw/lib/ladspa";
      LV2_PATH = "/run/current-system/sw/lib/lv2";
      CLAP_PATH = "/run/current-system/sw/lib/clap";
    };
    systemPackages =
      devTools ++ multimedia ++ utilities ++ systemTools ++ applications ++ gaming ++ gtkApps;

    # Disable Orca in GDM greeter to silence missing TryExec logs
    etc = {
      "xdg/autostart/orca-autostart.desktop".text = ''
        [Desktop Entry]
        Hidden=true
      '';
    };
  };

  # Prefer Hyprland XDG portal
  xdg.portal = {
    enable = true;
    xdgOpenUsePortal = true;
    # Hyprland module provides its own portal; include only GTK here to avoid duplicate units
    extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
    config = {
      common = {
        default = [
          "hyprland"
          "gtk"
        ];
        "org.freedesktop.impl.portal.ScreenCast" = [ "hyprland" ];
      };
    };
  };

  # Make Qt apps follow GNOME/GTK settings for closer match to GTK theme
  qt = {
    enable = true;
    platformTheme = null;
    style = "adwaita-dark";
  };

  # Nix settings
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
  nixpkgs.config.allowUnfree = true;
  nixpkgs.config.permittedInsecurePackages = [
    "libsoup-2.74.3"
    "jitsi-meet-1.0.8792"
  ];
  # Workaround: upstream mat2 test regression (breaks metadata-cleaner)
  nixpkgs.overlays = [
    (final: prev: {
      python3Packages = prev.python3Packages.override {
        overrides = self: super: {
          mat2 = super.mat2.overridePythonAttrs (old: {
            doCheck = false;
          });
        };
      };
      python313Packages = prev.python313Packages.override {
        overrides = self: super: {
          mat2 = super.mat2.overridePythonAttrs (old: {
            doCheck = false;
          });
        };
      };
    })
  ];

  # System version
  system.stateVersion = "25.11";
}
