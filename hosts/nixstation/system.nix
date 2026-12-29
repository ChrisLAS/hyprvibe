{
  config,
  lib,
  pkgs,
  ...
}: let
  desktopScripts = pkgs.callPackage ../../pkgs/desktop-scripts.nix { hostScripts = ./scripts; };
  # Hyprvibe user options (from modules/shared/user.nix)
  userName = config.hyprvibe.user.name;
  userGroup = config.hyprvibe.user.group;
  homeDir = config.hyprvibe.user.home;

  # Remote-only Hermes Desktop launcher + .desktop entry. Shared helper at
  # pkgs/hermes-desktop-nomad.nix; reused by hosts/nixvader/system.nix.
  hermesDesktopRemoteHelper = pkgs.callPackage ../../pkgs/hermes-desktop-nomad.nix {hermes-desktop = pkgs.hermes-desktop;};
  hermesDesktopRemote = hermesDesktopRemoteHelper.wrapper;
  hermesDesktopRemoteEntry = hermesDesktopRemoteHelper.entry;

  basiliskII =
    pkgs.runCommand "basiliskii-wrapped-${pkgs.basiliskii.version}"
    {
      nativeBuildInputs = [pkgs.makeWrapper];
    }
    ''
      mkdir -p "$out/bin" "$out/share"
      ln -s ${pkgs.basiliskii}/share/* "$out/share/"

      makeWrapper ${lib.getExe pkgs.basiliskii} "$out/bin/BasiliskII" \
        --prefix XDG_DATA_DIRS : "${pkgs.gtk3}/share/gsettings-schemas/${pkgs.gtk3.name}" \
        --prefix XDG_DATA_DIRS : "${pkgs.gsettings-desktop-schemas}/share/gsettings-schemas/${pkgs.gsettings-desktop-schemas.name}" \
        --prefix XDG_DATA_DIRS : "${pkgs.adwaita-icon-theme}/share" \
        --prefix XDG_DATA_DIRS : "${pkgs.hicolor-icon-theme}/share" \
        --prefix XDG_DATA_DIRS : "${pkgs.shared-mime-info}/share" \
        --set GDK_PIXBUF_MODULE_FILE "${pkgs.librsvg}/lib/gdk-pixbuf-2.0/2.10.0/loaders.cache"
    '';

  voicePeFirmwareTools = pkgs.callPackage ../../pkgs/voice-pe-firmware-tools.nix {};
  voicePeHermesBridge = pkgs.callPackage ../../pkgs/voice-pe-hermes-bridge.nix {};

  basiliskIIBridgeTap = pkgs.writeShellScriptBin "basilisk-ii-bridge-tap" ''
    set -euo pipefail

    if [ "$#" -ne 2 ]; then
      echo "Usage: $0 IFACE up|down" >&2
      exit 2
    fi

    iface="$1"
    action="$2"
    bridge="br0"
    ip="${pkgs.iproute2}/bin/ip"
    sudo="/run/wrappers/bin/sudo"
    log_dir="''${XDG_CACHE_HOME:-$HOME/.cache}/basiliskii"
    log_file="$log_dir/bridge-tap.log"

    ${pkgs.coreutils}/bin/mkdir -p "$log_dir"

    log() {
      ${pkgs.coreutils}/bin/printf '[%s] %s\n' "$(${pkgs.coreutils}/bin/date --iso-8601=seconds)" "$*" >>"$log_file"
    }

    run() {
      if [ "$(${pkgs.coreutils}/bin/id -u)" -eq 0 ]; then
        log "run as root: $*"
        "$@" >>"$log_file" 2>&1
      else
        log "run direct: $*"
        "$@" >>"$log_file" 2>&1 || {
          log "direct failed; retry with sudo: $*"
          "$sudo" "$@" >>"$log_file" 2>&1
        }
      fi
    }

    case "$action" in
      up)
        log "up $iface -> $bridge"
        "$ip" link show dev "$bridge" >/dev/null
        run "$ip" link set dev "$iface" up
        run "$ip" link set dev "$iface" master "$bridge"
        ;;
      down)
        log "down $iface"
        run "$ip" link set dev "$iface" nomaster 2>/dev/null || true
        run "$ip" link set dev "$iface" down 2>/dev/null || true
        ;;
      *)
        echo "Unknown action: $action" >&2
        exit 2
        ;;
    esac
  '';

  packages = with pkgs; [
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
    code-cursor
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
    oh-my-posh
    hermesDesktopRemote
    hermesDesktopRemoteEntry
    hermes-desktop
    voicePeFirmwareTools
    voicePeHermesBridge
    lazydocker
    android-tools
    yarn
    qemu
    speechd
    roboto
    roboto-serif
    quickemu
    junction
    distrobox
    ispell
    basiliskII
    basiliskIIBridgeTap
    gnumake
    mesa-demos
    roc-toolkit
    dool
    file
    iotop
    pciutils
    zellij
    tree
    lsof
    lshw
    jack2
    obs-studio
    (callPackage ../../pkgs/obs-replay-clips.nix {})
    obs-studio-plugins.wlrobs
    obs-studio-plugins.waveform
    obs-studio-plugins.obs-pipewire-audio-capture
    brave
    simplex-chat-desktop
    xrdp
    caffeine-ng
    filezilla
    lutris
    adwaita-icon-theme

    mpv
    vlc
    ffmpeg-full
    lame
    reaper
    (pkgs.writeShellScriptBin "reaper-x11" ''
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
    qjackctl
    qpwgraph
    (callPackage ../../pkgs/x32edit-buffered.nix {})
    easyeffects
    wayfarer
    libepoxy
    audacity
    ffmpegthumbnailer
    gnome.gvfs
    imv
    v4l-utils
    v4l2-relayd
    libv4l
    libarchive
    libzip
    unrar
    lrzip
    kdePackages.ark

    ghostty
    htop
    btop
    nmap
    mosh
    yt-dlp
    zip
    unzip
    gnupg
    restic
    autorestic
    restique
    hddtemp
    smartmontools
    lm_sensors
    tor-browser
    wmctrl
    codex
    codexbar
    waybar
    wl-clipboard
    grim
    slurp
    swappy
    wf-recorder
    wlroots
    xdg-desktop-portal-hyprland
    xdg-desktop-portal-gtk
    xdg-utils
    kdePackages.polkit-kde-agent-1
    polkit_gnome
    qt6.qtbase
    qt6.qtwayland
    cliphist
    brightnessctl
    playerctl
    kdePackages.kwallet
    kdePackages.kwallet-pam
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
    less
    whois
    bash-completion
    pamixer
    wiremix
    fcitx5
    fcitx5-gtk
    kdePackages.fcitx5-qt
    nautilus
    libqalculate
    swaybg
    swayosd
    rofi
    pavucontrol
    networkmanagerapplet
    atuin
    ddcutil
    curl
    openssh
    glib-networking
    rclone
    # rclone-ui  # Disabled: build fails due to tao-macros crate unavailable
    librclone
    syncrclone
    git-annex-remote-rclone
    usbmuxd
    magic-wormhole
    # Match the wheel metadata name checked by nixpkgs 27.05.
    (better-adb-sync.overrideAttrs { pname = "betteradbsync"; })
    nextcloud-client
    gnome-firmware
    usbutils
    parted
    gparted
    libisoburn
    dvdplusrwtools
    wayland-protocols
    wayland-scanner
    wayland
    avahi
    mesa
    libffi
    libevdev
    libcap
    libdrm
    libxrandr
    libxcb
    libpulseaudio
    libx11
    libxfixes
    libva
    libvdpau
    moonlight-qt
    sunshine
    virt-manager
    fuse
    fuse3
    appimage-run
    cool-retro-term
    vscode-fhs
    logitech-udev-rules
    ltunify
    solaar
    gtop
    wine-wayland
    pwvucontrol
    wireplumber
    qownnotes

    btrfs-progs
    btrfs-snap
    cifs-utils
    samba
    docker-compose

    firefox
    google-chrome
    trayscale
    libation
    audible-cli
    chromium
    chatgpt-desktop
    gnome-calculator
    gnome-keyring
    xournalpp
    localsend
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
    maestral
    steam-run
    steam

    steam-run
    moonlight-qt
    sunshine
    vulkan-tools
    playonlinux

    shared-mime-info
    desktop-file-utils
    thunar
    tumbler
    gvfs
    papirus-icon-theme
    bibata-cursors
    evince
    eog
    file-roller
    celluloid
    # Rust 1.100 no longer infers the unit reply for ashpd's SetSelection.
    (fragments.overrideAttrs (old: {
      prePatch = (old.prePatch or "") + ''
        substituteInPlace "$cargoDepsCopy"/source-registry-*/ashpd-0.8.1/src/desktop/clipboard.rs \
          --replace-fail 'self.0.call("SetSelection",' 'let _: () = self.0.call("SetSelection",'
      '';
    }))
    blanket
    metadata-cleaner
    dialect
    drawing
  ];
  # Centralized wallpaper path (standardized repo path; ensure the file exists in wallpapers/)
  wallpaperPath = ../../wallpapers/aishot-2602.jpg;

  # Script to import GITHUB_TOKEN into systemd --user environment
  setGithubTokenScript = pkgs.writeShellScript "set-github-token" ''
    if [ -r "$HOME/.config/secrets/github_token" ]; then
      value="$(tr -d '\n' < "$HOME/.config/secrets/github_token")"
      systemctl --user set-environment GITHUB_TOKEN="$value"
    fi
  '';
  # Script to setup R2 credentials template
  setupR2CredentialsScript = pkgs.writeShellScript "setup-r2-credentials" ''
        set -euo pipefail

        SECRETS_DIR="${homeDir}/.config/secrets"
        TEMPLATE_FILE="$SECRETS_DIR/r2-credentials.template"

        # Ensure secrets directory exists with proper permissions
        mkdir -p "$SECRETS_DIR"
        chmod 700 "$SECRETS_DIR"
        chown ${userName}:${userGroup} "$SECRETS_DIR"

        # Create template file
        cat > "$TEMPLATE_FILE" << 'EOF'
    # R2 Credentials for Cloudflare R2 Storage
    # Copy this file to 'r2-credentials' (without .template) and fill in your actual values
    # This file is gitignored and will NOT be committed to GitHub

    # From Cloudflare R2 Dashboard → Manage R2 API Tokens
    R2_ACCESS_KEY_ID="your-access-key-id-here"
    R2_SECRET_ACCESS_KEY="your-secret-access-key-here"
    R2_ENDPOINT="https://your-account-id.r2.cloudflarestorage.com"
    R2_BUCKET="feeds"
    R2_SUBPATH="video"

    # Public URL format (for reference):
    # https://feeds.jupiterbroadcasting.com/video/<filename>
    EOF

        chmod 600 "$TEMPLATE_FILE"
        chown ${userName}:${userGroup} "$TEMPLATE_FILE"
  '';

  # Script to generate rclone config from R2 credentials
  generateRcloneConfigScript = pkgs.writeShellScript "generate-rclone-config" ''
        set -euo pipefail

        SECRETS_FILE="${homeDir}/.config/secrets/r2-credentials"
        RCLONE_DIR="${homeDir}/.config/rclone"
        RCLONE_CONF="$RCLONE_DIR/rclone.conf"

        # Skip if credentials file doesn't exist
        if [ ! -f "$SECRETS_FILE" ]; then
          echo "R2 credentials not found at $SECRETS_FILE - skipping rclone config generation"
          exit 0
        fi

        # Source credentials
        source "$SECRETS_FILE"

        # Validate required variables
        if [ -z "''${R2_ACCESS_KEY_ID:-}" ] || [ -z "''${R2_SECRET_ACCESS_KEY:-}" ] || [ -z "''${R2_ENDPOINT:-}" ]; then
          echo "ERROR: Missing required R2 credentials in $SECRETS_FILE"
          exit 1
        fi

        # Create rclone config directory
        mkdir -p "$RCLONE_DIR"
        chmod 700 "$RCLONE_DIR"

        # Generate rclone configuration
        cat > "$RCLONE_CONF" << EOF
    [r2-feeds]
    type = s3
    provider = Cloudflare
    access_key_id = $R2_ACCESS_KEY_ID
    secret_access_key = $R2_SECRET_ACCESS_KEY
    endpoint = $R2_ENDPOINT
    region = auto
    acl = public-read
    bucket_acl = public-read
    no_check_bucket = true
    EOF

        chmod 600 "$RCLONE_CONF"
        chown ${userName}:${userGroup} "$RCLONE_CONF"

        echo "Rclone configuration generated successfully"
  '';

  # Script to mount R2 storage
  mountR2Script = pkgs.writeShellScript "r2-mount" ''
    set -e

    MOUNT_POINT="${homeDir}/r2-feeds"
    LOG_FILE="${homeDir}/.local/share/rclone/r2-feeds.log"

    # Create directories
    mkdir -p "$MOUNT_POINT" "${homeDir}/.cache/rclone" "${homeDir}/.local/share/rclone"

    # Check if already mounted
    if ${pkgs.util-linux}/bin/mountpoint -q "$MOUNT_POINT"; then
        echo "R2 already mounted at $MOUNT_POINT"
        exit 0
    fi

    # Mount R2
    ${pkgs.rclone}/bin/rclone mount r2-feeds:feeds/video "$MOUNT_POINT" \
        --daemon \
        --vfs-cache-mode=writes \
        --vfs-write-back=30s \
        --vfs-cache-max-size=10G \
        --vfs-cache-max-age=1h \
        --cache-dir="${homeDir}/.cache/rclone" \
        --buffer-size=256M \
        --dir-cache-time=5m \
        --poll-interval=0 \
        --daemon-timeout=10m \
        --log-level=INFO \
        --log-file="$LOG_FILE" \
        --use-mmap \
        --transfers=4 \
        --checkers=8

    # Check if mount succeeded
    if [ $? -eq 0 ] && ${pkgs.util-linux}/bin/mountpoint -q "$MOUNT_POINT"; then
        echo "R2 successfully mounted at $MOUNT_POINT"
    else
        echo "Failed to mount R2. Check log: $LOG_FILE"
        exit 1
    fi
  '';

  # Script to mount the Nextcloud WebDAV share at /mnt/horse.  The secret is
  # deliberately read at runtime so it never enters the Nix store or unit
  # definition.
  mountHorseScript = pkgs.writeShellScript "horse-mount" ''
    set -euo pipefail

    credentialsFile="${homeDir}/.config/secrets/files.horse"
    cacheDir="${homeDir}/.cache/rclone/horse"
    logDir="${homeDir}/.local/share/rclone"

    if [ ! -r "$credentialsFile" ]; then
      echo "Nextcloud credentials not found at $credentialsFile" >&2
      exit 1
    fi

    mapfile -t horseCredentials < "$credentialsFile"
    if [ "''${#horseCredentials[@]}" -ne 2 ] || \
       [ -z "''${horseCredentials[0]}" ] || [ -z "''${horseCredentials[1]}" ]; then
      echo "Expected username and password on two non-empty lines in $credentialsFile" >&2
      exit 1
    fi

    mkdir -p /mnt/horse "$cacheDir" "$logDir"

    # rclone's environment-backed password must be in its obscured form.
    horsePasswordObscured="$(${pkgs.rclone}/bin/rclone obscure "''${horseCredentials[1]}")"
    export RCLONE_CONFIG_HORSE_TYPE=webdav
    export RCLONE_CONFIG_HORSE_URL="https://files.horse/remote.php/dav/files/''${horseCredentials[0]}/"
    export RCLONE_CONFIG_HORSE_VENDOR=nextcloud
    export RCLONE_CONFIG_HORSE_USER="''${horseCredentials[0]}"
    export RCLONE_CONFIG_HORSE_PASS="$horsePasswordObscured"

    exec ${pkgs.rclone}/bin/rclone mount horse: /mnt/horse \
      --vfs-cache-mode=full \
      --vfs-write-back=30s \
      --vfs-cache-max-size=10G \
      --vfs-cache-max-age=1h \
      --cache-dir="$cacheDir" \
      --buffer-size=64M \
      --dir-cache-time=1m \
      --poll-interval=0 \
      --umask=0002 \
      --dir-perms=0775 \
      --file-perms=0664 \
      --log-level=INFO \
      --log-file="$logDir/horse.log" \
      --transfers=4 \
      --checkers=8
  '';
in {
  hyprvibe.opencode2Client.enable = true;
  hyprvibe.hypruse.enable = true;
  hyprvibe.herdr = {
    enable = true;
    ghostty.primaryFont = "Fira Code";
  };

  imports = [
    ../../modules/codex-cleanup
    # Import your hardware configuration
    ./hardware-configuration.nix
    ../../modules/sunshine-tailscale.nix
    # Shared scaffolding (non-host-specific)
    ../../modules/shared
    # DankMaterialShell profile and four-monitor bar layout
    ./dms.nix
    # Local dictation and Annotate, supervised with the desktop session
    ./hex.nix
    # AI/LLM stack (Ollama + Open WebUI)
    ./ai-memory-stack.nix
    # Tailnet-only OpenAI-compatible Qwen3.8 GGUF server
    ./qwen38-server.nix
  ];

  # Enable hyprvibe module toggles
  hyprvibe.desktop = {
    enable = true;
    fonts.enable = true;
  };
  hyprvibe.hyprland.enable = true;
  hyprvibe.hyprland.shellBackend = "dms";
  # Provide per-host monitors and wallpaper paths to hyprvibe module
  hyprvibe.hyprland.monitorsFile = ../../configs/hyprland-monitors-nixstation.lua;
  hyprvibe.hyprland.mainConfig = ./hyprland.lua;
  hyprvibe.hyprland.wallpaper = wallpaperPath;
  hyprvibe.hyprland.hyprpaperTemplate = ./hyprpaper.conf;
  hyprvibe.hyprland.hyprlockTemplate = ./hyprlock.conf;
  hyprvibe.hyprland.hypridleConfig = ./hypridle.conf;
  hyprvibe.hyprland.scriptsDir = desktopScripts;
  hyprvibe.waybar.enable = true;
  hyprvibe.waybar.configPath = ./waybar.json;
  hyprvibe.waybar.stylePath = ./waybar.css;
  hyprvibe.waybar.scriptsDir = desktopScripts;
  hyprvibe.waybar.extraConfigs = [
    {
      source = ./waybar-simple.json;
      destName = "waybar-simple.json";
    }
    {
      source = ./waybar-simple-dp1.json;
      destName = "waybar-simple-dp1.json";
    }
    {
      source = ./waybar-simple-dp2.json;
      destName = "waybar-simple-dp2.json";
    }
    {
      source = ./waybar-simple-hdmi.json;
      destName = "waybar-simple-hdmi.json";
    }
  ];
  hyprvibe.shell = {
    enable = true;
    kittyAsDefault = true;
  };
  hyprvibe.services = {
    jackClients = { inherit (pkgs) reaper qjackctl audacity; obs = pkgs.obs-studio; };
    enable = true;
    openssh.enable = true;
    tailscale.enable = true;
    virt.enable = true;
    docker.enable = true;
    syncthing = {
      enable = true;
      agentConfigs.enable = true;
      dropbox = {
        enable = true;
        root = "/scary/Dropbox/Chris Fisher";
      };
    };
    nebula = {
      enable = false;
      nebulaIp = "192.168.100.11/24";
    };
  };
  services.syncthing.settings.folders."100-uplink" = {
    id = "100-uplink";
    label = "100 Uplink";
    path = "/scary/Dropbox/Chris Fisher/100-uplink";
    type = "receiveonly";
    devices = ["aurora" "showfactory" "nixvader"];
  };
  hyprvibe.sunshine.enable = true;
  hyprvibe.agentConfigs = {
    enable = true;
    codex.enable = true;
  };
  hyprvibe.packages = {
    enable = true;
    base.enable = true;
    desktop.enable = true;
    dev.enable = true;
    gaming.enable = true;
    # Add NIXSTATION-specific packages as extra packages
    extraPackages = packages;
  };

  # Boot configuration - BIOS/legacy boot (not EFI)
  boot = {
    # GRUB for BIOS/legacy boot
    loader.grub.enable = true;
    loader.grub.device = "/dev/nvme0n1";
    # Note: This is a BIOS/legacy boot system (MBR partition table, not GPT/EFI)
    # No EFI settings needed - GRUB installs to the MBR

    # Kernel provided by shared module
  };

  # Performance settings moved to shared module

  # Improve disk performance - PRESERVING YOUR EXISTING CONFIG
  fileSystems."/".options = [
    "noatime"
    "nodiratime"
    "discard"
  ];

  # Increase file descriptors limit - PRESERVING YOUR EXISTING CONFIG
  security.pam.loginLimits = [
    {
      domain = "*";
      type = "soft";
      item = "nofile";
      value = "65535";
    }
  ];

  # zram provided by shared module
  # Batch 1: Configure ZRAM size (50% of RAM for 6-core system)
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 50; # Use 50% of RAM for ZRAM
  };

  # Enable OOM - PRESERVING YOUR EXISTING CONFIG
  systemd.oomd.enable = true;

  # Enable CPU performance governor - PRESERVING YOUR EXISTING CONFIG
  powerManagement = {
    cpuFreqGovernor = "performance";
    powertop.enable = true;
  };

  # Nix settings - PRESERVING YOUR EXISTING CONFIG
  nix.settings = {
    download-buffer-size = 512000000;
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    auto-optimise-store = true;
  };

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  # Less Journal Flushes - PRESERVING YOUR EXISTING CONFIG
  services.journald = {
    settings.Journal = {
      RateLimitBurst = 1000;
      RateLimitIntervalSec = "30s";
      Storage = "auto";
      SystemMaxUse = "200M";
      RuntimeMaxUse = "50M";
    };
  };

  # Batch 1: Systemd performance optimizations
  systemd.settings.Manager = {
    # Increase default service limits for better performance
    DefaultLimitNOFILE = "65535";
    DefaultLimitNPROC = "32768";
  };

  # Networking - PRESERVING YOUR EXISTING CONFIG
  networking = {
    hostName = "nixstation";
    networkmanager.enable = true;
    firewall.enable = false;
    # NetworkManager owns the br0 LAN bridge for VM attachment. Do not let
    # scripted networking/dhcpcd request a second lease on the eno1 bridge slave.
    useDHCP = false;
    dhcpcd.enable = false;
  };

  # Batch 1: TCP performance tuning via sysctl (added to hardware-configuration.nix sysctl)

  # Time zone - PRESERVING YOUR EXISTING CONFIG
  time.timeZone = "America/Los_Angeles";

  # Some Flatpak runtimes currently expose UTC as /etc/localtime even though
  # the host timezone is correct.  Export the host zone to desktop apps so
  # Telegram and similar applications format timestamps in local time.
  environment.sessionVariables.TZ = config.time.timeZone;

  # Internationalization - PRESERVING YOUR EXISTING CONFIG
  i18n = {
    defaultLocale = "en_US.UTF-8";
    supportedLocales = [
      "en_US.UTF-8/UTF-8"
      "C.UTF-8/UTF-8"
    ];
  };

  # Hardware configuration - PRESERVING YOUR EXISTING CONFIG
  hardware = {
    bluetooth = {
      enable = true;
      powerOnBoot = true;
      # Enhanced settings for Logitech mice
      settings = {
        General = {
          # Enable experimental features for better HID support
          Experimental = true;
        };
        Policy = {
          # Auto-enable Bluetooth on boot
          AutoEnable = true;
          # Allow pairing without PIN for trusted devices
          ReconnectAttempts = 7;
          ReconnectIntervals = "1,2,4,8,16,32,64";
        };
      };
      # Additional packages for Logitech support
      package = pkgs.bluez5-experimental;
    };
    graphics = {
      enable = true;
      enable32Bit = true;
      extraPackages = with pkgs; [
        libva-vdpau-driver
        libvdpau-va-gl
      ];
      extraPackages32 = with pkgs.pkgsi686Linux; [libva-vdpau-driver];
    };
    # Batch 2: GPU optimizations are handled via kernel parameters (amdgpu.powerplay=1)
    i2c.enable = true;
    steam-hardware.enable = true;
  };

  # Services - PRESERVING YOUR EXISTING CONFIG
  services = {
    # Enable CUPS to print documents
    printing.enable = true;

    # Enable touchpad support
    libinput.enable = true;

    # Enable Flatpak - PRESERVING YOUR EXISTING CONFIG
    flatpak.enable = true;

    # Enable Tor - PRESERVING YOUR EXISTING CONFIG
    tor.client.enable = true;
    tor.enable = true;

    # Enable Sunshine Streaming Server - PRESERVING YOUR EXISTING CONFIG
    xserver.config = ''
      Section "Device"
        Identifier "sw-mouse"
        Driver     "amdgpu"
        Option "SWCursor" "true"
      EndSection
    '';

    # Enable Tailscale Service - PRESERVING YOUR EXISTING CONFIG
    # useRoutingFeatures = "client" allows nixstation to accept and use subnet routes
    # advertised by other devices, without acting as a subnet router itself
    # This should automatically set --accept-routes=true when the service starts
    tailscale = {
      enable = true;
      useRoutingFeatures = lib.mkForce "client";
    };

    # Podcast clip downloads on the tailnet use nixstation's residential egress.
    # Bind only to the Tailscale address; never expose the proxy on the LAN.
    tinyproxy = {
      enable = true;
      settings = {
        Listen = "100.75.168.43";
        Port = 8888;
        Allow = ["100.64.0.0/10"];
        ConnectPort = [443];
      };
    };

    # Enable the OpenSSH daemon - PRESERVING YOUR EXISTING CONFIG
    openssh.enable = true;

    # Enable locate - PRESERVING YOUR EXISTING CONFIG
    locate.enable = true;

    # GDM moved to shared module

    # Additional services from GitHub config
    udev.packages = [
      pkgs.brightnessctl
      pkgs.logitech-udev-rules
      # Additional udev rules for better HID support
      pkgs.bluez5-experimental
    ];
    # Additional udev rules for USB storage device access
    udev.extraRules = ''
      # Allow users in disk group to access USB storage devices
      SUBSYSTEM=="block", KERNEL=="sd*", GROUP="disk", MODE="0660"
      # Allow users in disk group to access USB devices
      SUBSYSTEM=="usb", GROUP="disk", MODE="0664"
      # Allow users in disk group to access all block devices
      SUBSYSTEM=="block", GROUP="disk", MODE="0660"
      # Allow users in disk group to access SCSI devices
      SUBSYSTEM=="scsi", GROUP="disk", MODE="0664"
      # Allow users in disk group to access SCSI generic devices
      SUBSYSTEM=="scsi_generic", GROUP="disk", MODE="0664"
      # Allow users in disk group to access SCSI disk devices
      SUBSYSTEM=="scsi_disk", GROUP="disk", MODE="0664"
      # Disable power management for network interface to prevent link drops
      SUBSYSTEM=="net", KERNEL=="eno1", ATTR{power/control}="on"
      # The RTL8761BU adapter fails to recover from long-idle USB autosuspend.
      ACTION=="add|change", SUBSYSTEM=="usb", ATTR{idVendor}=="2357", ATTR{idProduct}=="0604", TEST=="power/control", ATTR{power/control}="on"

      # Batch 1: I/O scheduler and queue depth optimizations
      # Set I/O scheduler for SATA drives (rotational)
      ACTION=="add|change", KERNEL=="sd[a-z]", ATTR{queue/rotational}=="1", ATTR{queue/scheduler}="mq-deadline"
      # Increase I/O queue depth for better performance (NVMe and SATA)
      ACTION=="add|change", KERNEL=="sd[a-z]|nvme[0-9]*n[0-9]*", ATTR{queue/nr_requests}="1024"
      # Allow OBS and conferencing applications to use the virtual camera
      KERNEL=="video10", GROUP="video", MODE="0660"
    '';
    # Desktop support services moved to shared module (udisks2, gvfs, tumbler, blueman, avahi, davfs2, gnome-keyring)
    atuin = {
      enable = true;
    };
  };

  # Auto Tune
  services.bpftune.enable = true;
  programs.bcc.enable = true;

  # Security - PRESERVING YOUR EXISTING CONFIG
  security = {
    rtkit.enable = true;
    polkit.enable = true;
    polkit.extraConfig = ''
      polkit.addRule(function(action, subject) {
          if (action.id == "org.freedesktop.udisks2.filesystem-mount-system" ||
              action.id == "org.freedesktop.udisks2.filesystem-unmount" ||
              action.id == "org.freedesktop.udisks2.filesystem-mount" ||
              action.id == "org.freedesktop.udisks2.encrypted-unlock" ||
              action.id == "org.freedesktop.udisks2.eject-media" ||
              action.id == "org.freedesktop.udisks2.power-off-drive" ||
              action.id == "org.freedesktop.udisks2.modify-device") {
              if (subject.isInGroup("disk") || subject.isInGroup("wheel")) {
                  return polkit.Result.YES;
              }
          }
      });
    '';
    sudo.wheelNeedsPassword = false;
    pam.services = {
      login.kwallet.enable = true;
      gdm.kwallet.enable = true;
      gdm-password.kwallet.enable = true;
      hyprlock = {};
      login.enableGnomeKeyring = true;
      gdm-password.enableGnomeKeyring = true;
    };
    # Sunshine wrapper - DISABLED - build fails fetching Boost dependencies
    # wrappers.sunshine = {
    #   owner = "root";
    #   group = "root";
    #   capabilities = "cap_sys_admin+p";
    #   source = "${pkgs.sunshine}/bin/sunshine";
    # };
  };

  # Virtualization - PRESERVING YOUR EXISTING CONFIG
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

  # Boot kernel modules - Intel CPU (i7-5820K) specific
  boot.kernelModules = [
    "kvm-intel" # Intel CPU virtualization (kvm-amd removed - this is an Intel system)
    # Additional modules for better Bluetooth HID support
    "hid_logitech"
    "hid_logitech_dj"
    "hid_logitech_hidpp"
    "btusb"
    "bluetooth"
    "hid_generic"
    "uhid"
  ];

  # Provide OBS and conferencing applications with a V4L2 virtual camera.
  # Load it after the normal module-loading phase to avoid early-boot issues.
  boot.extraModulePackages = with config.boot.kernelPackages; [v4l2loopback];
  boot.extraModprobeConfig = ''
    options v4l2loopback video_nr=10 exclusive_caps=1 card_label=OBS-VirtualCam
  '';

  # A wedged adapter can leave a soft rfkill block that systemd restores on the
  # next boot, preventing BlueZ's normal power-on policy from taking effect.
  systemd.services.bluetooth-unblock = {
    description = "Clear stale Bluetooth rfkill state";
    wantedBy = ["bluetooth.target"];
    before = ["bluetooth.service"];
    after = ["systemd-rfkill.service"];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.util-linux}/bin/rfkill unblock bluetooth";
    };
  };

  # Powertop runs after udev during boot and otherwise changes the adapter back
  # to autosuspend. Apply the exception inside Powertop's start transaction:
  # a separate multi-user.target service ordered after Powertop creates a cycle.
  systemd.services.powertop.postStart = ''
    for device in /sys/bus/usb/devices/*; do
      if [ -r "$device/idVendor" ] && [ -r "$device/idProduct" ] \
        && [ "$(< "$device/idVendor")" = "2357" ] \
        && [ "$(< "$device/idProduct")" = "0604" ] \
        && [ -w "$device/power/control" ]; then
        echo on > "$device/power/control"
      fi
    done
  '';

  systemd.services.load-v4l2loopback = {
    description = "Load v4l2loopback kernel module";
    wantedBy = ["multi-user.target"];
    after = ["systemd-modules-load.service"];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.kmod}/bin/modprobe v4l2loopback";
    };
  };

  # No man pages
  documentation.man.enable = false;

  # User configuration handled by hyprvibe.user
  hyprvibe.user.extraGroups = ["disk" "dialout"];

  # Removed stale nixstation-specific activation script body.
  # Shared hyprvibe modules now manage Hyprland, shell, and related desktop files.

  # Programs - PRESERVING YOUR EXISTING CONFIG
  programs = {
    fish.enable = true;
    virt-manager.enable = true;
    dconf.enable = true;
    gamemode.enable = true;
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
    # Hyprland configuration
    hyprland = {
      enable = true;
      xwayland.enable = true;
    };
  };

  # Fonts - PRESERVING YOUR EXISTING CONFIG
  fonts.packages = with pkgs; [
    noto-fonts
    ubuntu-classic
    noto-fonts-color-emoji
    noto-fonts-color-emoji
    liberation_ttf
    fira-code
    fira-code-symbols
    mplus-outline-fonts.githubRelease
    dina-font
    fira
    corefonts
    hack-font
    twemoji-color-font
    nerd-fonts.fira-code
    nerd-fonts.hack
    nerd-fonts.ubuntu
  ];

  # Font configuration for better emoji support
  fonts.fontconfig = {
    enable = true;
    defaultFonts = {
      monospace = [
        "Fira Code"
        "Noto Color Emoji"
      ];
      sansSerif = [
        "Ubuntu"
        "Noto Color Emoji"
      ];
      serif = [
        "Noto Serif"
        "Noto Color Emoji"
      ];
      emoji = [
        "Noto Color Emoji"
        "Twemoji"
      ];
    };
    localConf = builtins.readFile ./fonts.conf;
  };

  # Environment - PRESERVING YOUR EXISTING CONFIG
  environment = {
    sessionVariables = {
      NIXOS_OZONE_WL = "1";
      MOZ_ENABLE_WAYLAND = "1";
      QT_QPA_PLATFORM = "wayland";
      GDK_BACKEND = "wayland";
      # Preserve your existing environment variables
      MUTTER_DEBUG_DISABLE_HW_CURSORS = "1";
      WLR_NO_HARDWARE_CURSORS = "1";
      # Atuin environment variables
      ATUIN_SESSION = "";
      # Cursor theme for consistency across apps
      XCURSOR_THEME = "Bibata-Modern-Ice";
      # Bluetooth HID support
      BLUETOOTH_HID_DEBUG = "1";
      # Logitech device support
      LOGITECH_DEVICE_DEBUG = "1";
      # XDG integration for proper file associations
      # Set Kitty as default terminal
      TERMINAL = "kitty";
      # Additional terminal-related environment variables
      KITTY_CONFIG_DIRECTORY = "~/.config/kitty";
      KITTY_SHELL_INTEGRATION = "enabled";
    };
  };

  # Prefer Hyprland XDG portal
  xdg.portal = {
    enable = true;
    xdgOpenUsePortal = true;
    extraPortals = [pkgs.xdg-desktop-portal-gtk];
    config = {
      common = {
        default = [
          "hyprland"
          "gtk"
        ];
        "org.freedesktop.impl.portal.ScreenCast" = ["hyprland"];
      };
    };
  };

  # Make Qt apps follow GNOME/GTK settings
  qt = {
    enable = true;
    # platformTheme = "gnome";  # Temporarily disabled - pulls in adwaita-qt packages which depend on qgnomeplatform
    style = "adwaita-dark";
  };

  # Nix settings
  nixpkgs.config.allowUnfree = true;
  nixpkgs.config.permittedInsecurePackages = [
    "libsoup-2.74.3"
  ];

  # Override maestral to skip tests (test failure is environment-related, not code issue)
  # TODO: Remove this overlay when maestral test_help test is fixed upstream
  # To check if fixed: Try building without this override and check for test failures
  # Issue: maestral test_help assertion failure in nixpkgs 6a08e6b (Oct 2025)
  nixpkgs.overlays = [
    (final: prev: {
      python3Packages = prev.python3Packages.override {
        overrides = self: super: {
          maestral = super.maestral.overridePythonAttrs (old: {
            doCheck = false;
            checkPhase = "true";
            pytestCheckPhase = "true";
          });
        };
      };
      python313Packages = prev.python313Packages.override {
        overrides = self: super: {
          maestral = super.maestral.overridePythonAttrs (old: {
            doCheck = false;
            checkPhase = "true";
            pytestCheckPhase = "true";
          });
        };
      };
      # Export the overridden maestral at top level - maestral uses python313Packages
      maestral = final.python313Packages.maestral;
      openldap = prev.openldap.overrideAttrs (_: {
        doCheck = false;
      });
      # Normalize Flatpak build paths so split-debug build IDs match across hosts.
      flatpak = prev.flatpak.overrideAttrs (old: {
        preConfigure = (old.preConfigure or "") + ''
          export NIX_CFLAGS_COMPILE="''${NIX_CFLAGS_COMPILE-} -ffile-prefix-map=$NIX_BUILD_TOP=/build"
          export NIX_CXXFLAGS_COMPILE="''${NIX_CXXFLAGS_COMPILE-} -ffile-prefix-map=$NIX_BUILD_TOP=/build"
        '';
      });
    })
  ];

  # Systemd user services - DISABLED - build fails fetching Boost dependencies
  # systemd.user.services.sunshine = {
  #   description = "sunshine";
  #   wantedBy = [ "graphical-session.target" ];
  #   serviceConfig = {
  #     ExecStart = "${config.security.wrapperDir}/sunshine";
  #     Restart = "always";
  #   };
  #   environment = {
  #     WAYLAND_DISPLAY = "wayland-0";
  #     XDG_RUNTIME_DIR = "/home/chrisf/tmp";
  #     XDG_SESSION_TYPE = "wayland";
  #     WLR_BACKENDS = "headless";
  #     PULSE_SERVER = "/run/user/1000/pulse/native";
  #   };
  # };

  systemd.user.services.set-github-token = {
    description = "Set GITHUB_TOKEN in systemd --user environment from ~/.config/secrets/github_token";
    after = ["default.target"];
    wantedBy = ["default.target"];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${setGithubTokenScript}";
    };
  };

  # Solaar service for Logitech device management
  systemd.user.services.solaar = {
    description = "Solaar - Logitech device manager";
    after = ["graphical-session.target"];
    wantedBy = ["graphical-session.target"];
    serviceConfig = {
      Type = "simple";
      ExecStart = "${pkgs.solaar}/bin/solaar --window=hide";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };

  # Polkit authentication agent for GUI applications
  systemd.user.services.polkit-gnome-authentication-agent-1 = {
    description = "Polkit Authentication Agent";
    after = ["graphical-session.target"];
    wantedBy = ["graphical-session.target"];
    serviceConfig = {
      Type = "simple";
      ExecStart = "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
      Restart = "on-failure";
      RestartSec = 1;
      TimeoutStopSec = 10;
    };
  };

  # Keep the offline voice models in persistent user data. Both downloads
  # require approval and cannot be repopulated by the offline service.
  # The venv uses a user-owned Python 3.13 GC root alongside it.
  systemd.user.services.voice-pe-neutts = {
    description = "Local NeuTTS Lore voice server";
    after = ["network-online.target"];
    wants = ["network-online.target"];
    wantedBy = ["default.target"];
    serviceConfig = {
      Type = "simple";
      ExecStart = "${voicePeHermesBridge}/bin/voice-pe-neutts-server";
      WorkingDirectory = homeDir;
      Restart = "on-failure";
      RestartSec = "5s";
      UMask = "0077";
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "strict";
      ProtectHome = false;
      ReadWritePaths = [
        "${homeDir}/.cache"
        "${homeDir}/.local/state"
      ];
    };
    environment = {
      VOICE_PE_NEUTTS_PYTHON = "${homeDir}/.local/share/voice-pe/neutts-venv/bin/python";
      VOICE_PE_NEUTTS_BACKBONE = "${homeDir}/.local/share/voice-pe/models/8ae1694877fdf9d7c4a7bee2cc9775ba7eab3923/neutts-nano-Q4_0.gguf";
      VOICE_PE_NEUTTS_CODEC = "${homeDir}/.local/share/voice-pe/models/706f4bd5fcc39b039c333d5407f58b0075dcee07/model.onnx";
      VOICE_PE_NEUTTS_REFERENCE_CODES = "${homeDir}/.local/state/voice-pe/voice-reference/lore-data-log-2-0-12s-neutts-codes.pt";
      VOICE_PE_NEUTTS_REFERENCE_TEXT = "${homeDir}/.local/state/voice-pe/voice-reference/lore-data-log-2-0-12s.txt";
      VOICE_PE_NEUTTS_LANGUAGE = "en-us";
      VOICE_PE_NEUTTS_BIND = "127.0.0.1";
      VOICE_PE_NEUTTS_PORT = "8799";
      HF_HOME = "${homeDir}/.cache/huggingface";
      HF_HUB_OFFLINE = "1";
    };
  };

  # Tailscale accepts a 192.168.7.0/24 subnet route from the RV's Home
  # Assistant subnet router.  nixstation also owns that subnet locally on
  # br0, so prefer the local LAN before Tailscale's policy-table rule.  This
  # keeps the Voice PE and its studio announcement URL on the same LAN.
  systemd.services.voice-pe-local-lan-route = {
    description = "Prefer nixstation LAN for the local Voice PE subnet";
    wantedBy = ["multi-user.target"];
    wants = ["NetworkManager.service" "tailscaled.service"];
    after = ["NetworkManager.service" "tailscaled.service"];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStop = "${pkgs.iproute2}/bin/ip rule del priority 5200 to 192.168.7.0/24 lookup main";
    };
    script = ''
      if ! ${pkgs.iproute2}/bin/ip rule show | ${pkgs.gnugrep}/bin/grep -q '5200:.*to 192\.168\.7\.0/24 lookup main'; then
        ${pkgs.iproute2}/bin/ip rule add priority 5200 to 192.168.7.0/24 lookup main
      fi
    '';
  };

  # Studio Voice PE -> local STT/TTS -> Lore on Nomad.  The service reads
  # bearer/API keys from the existing per-user secret files at runtime; no
  # credential is copied into the Nix store or unit definition.
  systemd.user.services.voice-pe-hermes-bridge = {
    description = "Home Assistant Voice PE bridge for Hermes Lore";
    after = ["network-online.target" "tailscaled.service" "voice-pe-neutts.service"];
    wants = ["network-online.target"];
    requires = ["voice-pe-neutts.service"];
    wantedBy = ["default.target"];
    serviceConfig = {
      Type = "simple";
      ExecStart = "${voicePeHermesBridge}/bin/voice-pe-hermes-bridge";
      WorkingDirectory = homeDir;
      Restart = "on-failure";
      RestartSec = "5s";
      UMask = "0077";
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "strict";
      ProtectHome = false;
      ReadWritePaths = [
        "${homeDir}/.cache"
        "${homeDir}/.local/state"
      ];
    };
    environment = {
      VOICE_PE_DEVICE = "lore-voice-pe.local";
      VOICE_PE_KEY_FILE = "${homeDir}/.config/secrets/home-assistant-voice-pe-noise-key";
      VOICE_PE_HERMES_URL = "http://nomad.coin-noodlefish.ts.net:8643";
      VOICE_PE_HERMES_KEY_FILE = "${homeDir}/.config/secrets/hermes_lore_api_server_key";
      VOICE_PE_WHISPER_MODEL = "base";
      VOICE_PE_TTS_COMMAND = "${voicePeHermesBridge}/bin/voice-pe-neutts-tts";
      VOICE_PE_HTTP_BIND = "0.0.0.0";
      VOICE_PE_HTTP_PORT = "8798";
      VOICE_PE_HTTP_BASE = "http://192.168.7.29:8798";
    };
  };

  # R2 Storage: Setup credentials template
  systemd.user.services.setup-r2-credentials-template = {
    description = "Setup R2 credentials template";
    after = ["default.target"];
    wantedBy = ["default.target"];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${setupR2CredentialsScript}";
    };
  };

  # R2 Storage: Generate rclone config from secrets
  systemd.user.services.setup-rclone-r2-config = {
    description = "Generate rclone R2 configuration from secrets";
    after = ["setup-r2-credentials-template.service"];
    wantedBy = ["default.target"];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${generateRcloneConfigScript}";
    };
  };

  # Nextcloud Storage: mount files.horse as the chrisf-owned /mnt/horse FUSE
  # filesystem.  The user has linger enabled, so this is started at boot and
  # does not depend on an interactive shell being opened.
  systemd.tmpfiles.rules = [
    # Create before the user mounts FUSE. Periodic root cleanup cannot traverse it.
    "d! /mnt/horse 0755 ${userName} ${userGroup} -"
    "d /scary/Dropbox/Chris\\x20Fisher/100-uplink 0750 ${userName} ${userGroup} -"
  ];

  systemd.user.services.rclone-horse-mount = {
    description = "Mount files.horse Nextcloud storage at /mnt/horse";
    after = ["network-online.target"];
    wants = ["network-online.target"];
    wantedBy = ["default.target"];
    serviceConfig = {
      Type = "simple";
      ExecStartPre = "${pkgs.coreutils}/bin/mkdir -p /mnt/horse ${homeDir}/.cache/rclone/horse ${homeDir}/.local/share/rclone";
      ExecStart = "${mountHorseScript}";
      ExecStop = "/run/wrappers/bin/fusermount3 -uz /mnt/horse";
      Restart = "on-failure";
      RestartSec = "15s";
      TimeoutStopSec = "30s";
      ProtectSystem = "off";
      ProtectHome = false;
      PrivateMounts = false;
    };
    # rclone discovers fusermount3 through PATH.  NixOS's setuid wrapper must
    # precede the ordinary package symlink for mounts from systemd services.
    environment = {
      PATH = lib.mkForce "/run/wrappers/bin:${lib.makeBinPath [pkgs.coreutils pkgs.rclone pkgs.fuse3]}";
    };
  };

  # R2 Storage: Mount Cloudflare R2 feeds/video bucket
  # NOTE: Disabled due to systemd FUSE restrictions
  # Using Hyprland exec-once with r2-mount script instead
  systemd.user.services.rclone-r2-feeds-mount = {
    description = "Mount Cloudflare R2 feeds/video to ~/r2-feeds (DISABLED)";
    after = [
      "setup-rclone-r2-config.service"
      "network-online.target"
    ];
    requires = ["setup-rclone-r2-config.service"];
    # Disabled: wantedBy = [ "default.target" ];

    serviceConfig = {
      Type = "forking";
      ExecStartPre = "${pkgs.coreutils}/bin/mkdir -p ${homeDir}/r2-feeds ${homeDir}/.cache/rclone ${homeDir}/.local/share/rclone";
      ExecStart = "${pkgs.writeShellScript "r2-mount" ''
        ${pkgs.rclone}/bin/rclone mount r2-feeds:feeds/video ${homeDir}/r2-feeds \
          --daemon \
          --vfs-cache-mode=writes \
          --vfs-write-back=30s \
          --vfs-cache-max-size=10G \
          --vfs-cache-max-age=1h \
          --cache-dir=${homeDir}/.cache/rclone \
          --buffer-size=256M \
          --dir-cache-time=5m \
          --poll-interval=0 \
          --daemon-timeout=10m \
          --log-level=INFO \
          --log-file=${homeDir}/.local/share/rclone/r2-feeds.log \
          --use-mmap \
          --transfers=4 \
          --checkers=8
      ''}";
      ExecStop = "${pkgs.fuse}/bin/fusermount -uz ${homeDir}/r2-feeds";
      Restart = "on-failure";
      RestartSec = "10s";
      # Disable systemd restrictions that prevent FUSE mounts
      ProtectSystem = "off";
      ProtectHome = "no";
      PrivateDevices = false;
      PrivateMounts = false;
      DevicePolicy = "auto";
    };
  };

  # R2 Storage: Log rotation service
  systemd.user.services.rclone-r2-log-rotate = {
    description = "Rotate rclone R2 logs";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.writeShellScript "rclone-log-rotate" ''
        set -euo pipefail

        LOG_DIR="${homeDir}/.local/share/rclone"
        LOG_FILE="$LOG_DIR/r2-feeds.log"

        # Create log directory if it doesn't exist
        mkdir -p "$LOG_DIR"

        # Rotate if log exists and is older than 7 days or larger than 100MB
        if [ -f "$LOG_FILE" ]; then
          SIZE=$(stat -c %s "$LOG_FILE" 2>/dev/null || echo 0)
          AGE=$(find "$LOG_FILE" -mtime +7 2>/dev/null | wc -l)

          if [ "$SIZE" -gt 104857600 ] || [ "$AGE" -gt 0 ]; then
            mv "$LOG_FILE" "$LOG_FILE.$(date +%Y%m%d-%H%M%S)"
            touch "$LOG_FILE"
            chmod 600 "$LOG_FILE"
            chown ${userName}:${userGroup} "$LOG_FILE"
          fi

          # Delete logs older than 14 days
          find "$LOG_DIR" -name "r2-feeds.log.*" -mtime +14 -delete
        fi
      ''}";
    };
  };

  # R2 Storage: Log rotation timer
  systemd.user.timers.rclone-r2-log-rotate = {
    description = "Timer for rclone R2 log rotation";
    wantedBy = ["timers.target"];
    timerConfig = {
      OnCalendar = "daily";
      Persistent = true;
    };
  };

  # Enable/Disable automatic login for the user - PRESERVING YOUR EXISTING CONFIG
  services.displayManager.autoLogin.enable = true;
  services.displayManager.autoLogin.user = "chrisf";
  services.displayManager.defaultSession = "hyprland";

  system.activationScripts.nixstationAccountsServiceSession = lib.mkAfter ''
    accounts_file=/var/lib/AccountsService/users/chrisf
    mkdir -p /var/lib/AccountsService/users

    if [ ! -f "$accounts_file" ]; then
      printf '[User]\n' > "$accounts_file"
    elif ! grep -q '^\[User\]' "$accounts_file"; then
      tmp_file="$(mktemp)"
      {
        printf '[User]\n'
        cat "$accounts_file"
      } > "$tmp_file"
      cat "$tmp_file" > "$accounts_file"
      rm -f "$tmp_file"
    fi

    if grep -q '^Session=' "$accounts_file"; then
      ${pkgs.gnused}/bin/sed -i 's/^Session=.*/Session=hyprland/' "$accounts_file"
    else
      printf 'Session=hyprland\n' >> "$accounts_file"
    fi

    if grep -q '^SessionType=' "$accounts_file"; then
      ${pkgs.gnused}/bin/sed -i 's/^SessionType=.*/SessionType=wayland/' "$accounts_file"
    else
      printf 'SessionType=wayland\n' >> "$accounts_file"
    fi
  '';

  system.activationScripts.nixstationLauncherEntries = lib.mkAfter ''
    install -Dm0755 ${./scripts/hyprvibe-launch-chrome.sh} ${homeDir}/.local/bin/hyprvibe-launch-chrome
    install -Dm0755 ${./scripts/hyprvibe-launch-zen.sh} ${homeDir}/.local/bin/hyprvibe-launch-zen
    install -Dm0755 ${./scripts/hyprvibe-launch-obsidian.sh} ${homeDir}/.local/bin/hyprvibe-launch-obsidian
    install -Dm0755 ${./scripts/vicinae-launch.sh} ${homeDir}/.local/bin/vicinae-safe
    install -Dm0644 ${./desktop-entries/com.google.Chrome.desktop} ${homeDir}/.local/share/applications/com.google.Chrome.desktop
    install -Dm0644 ${./desktop-entries/app.zen_browser.zen.desktop} ${homeDir}/.local/share/applications/app.zen_browser.zen.desktop
    install -Dm0644 ${./desktop-entries/md.obsidian.Obsidian.desktop} ${homeDir}/.local/share/applications/md.obsidian.Obsidian.desktop
    chown ${userName}:${userGroup} \
      ${homeDir}/.local/bin/hyprvibe-launch-chrome \
      ${homeDir}/.local/bin/hyprvibe-launch-zen \
      ${homeDir}/.local/bin/hyprvibe-launch-obsidian \
      ${homeDir}/.local/bin/vicinae-safe \
      ${homeDir}/.local/share/applications/com.google.Chrome.desktop \
      ${homeDir}/.local/share/applications/app.zen_browser.zen.desktop \
      ${homeDir}/.local/share/applications/md.obsidian.Obsidian.desktop
  '';

  system.activationScripts.nixstationDisableMaestralAutostart = lib.mkAfter ''
    rm -f ${homeDir}/.config/autostart/maestral-maestral.desktop
  '';

  # Workaround for GNOME autologin - PRESERVING YOUR EXISTING CONFIG
  systemd.services."getty@tty1".enable = false;
  systemd.services."autovt@tty1".enable = false;

  # Fix Tailscale shutdown hang - reduce timeout and allow faster termination
  # This prevents Tailscale from blocking shutdown/reboot for extended periods
  systemd.services.tailscaled = {
    serviceConfig = {
      # Reduce shutdown timeout from default (often 90s) to 10 seconds
      TimeoutStopSec = 10;
      # Allow systemd to kill the process group if it doesn't stop gracefully
      KillMode = "mixed";
      # Send SIGTERM first, then SIGKILL after timeout
      KillSignal = "SIGTERM";
      # Final kill signal if SIGTERM doesn't work
      FinalKillSignal = "SIGKILL";
      # Send KILL signal if service doesn't stop in time
      SendSIGKILL = true;
    };
  };

  # The proxy cannot bind until tailscaled has brought up its address.
  systemd.services.tinyproxy = {
    requires = ["tailscaled.service"];
    after = ["tailscaled.service"];
    serviceConfig.RestartSec = "5s";
  };

  # System version
  system.stateVersion = "24.05";
}
