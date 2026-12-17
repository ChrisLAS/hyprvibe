{
  inputs = {
    # Shared client implementation; host policy remains owned by this repository.
    colony-client = {
      url = "git+https://github.com/ChrisLAS/nomad-nixos?ref=main";
      flake = false;
    };
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";
    # Baud keeps its own upstream-tested compiler and nixpkgs pins.
    baud.url = "github:baud-terminal/baud";
    # Match both backend TUI plugin store paths independently of host updates.
    opencode-plugin-nixpkgs.url = "github:NixOS/nixpkgs/e554fab72f81915600f3f449b786fd9af40439a5";
    nixpkgsPgsearch.url = "github:nixos/nixpkgs/c8c34e946ef639a0e1e7ddfc3f3aac1cfecb43a9";
    # musnix.url = "github:musnix/musnix";
    # musnix.inputs.nixpkgs.follows = "nixpkgs";
    # companion.url = "github:noblepayne/bitfocus-companion-flake";
    # companion.inputs.nixpkgs.follows = "nixpkgs";

    prettyswitch.url = "github:noblepayne/pretty-switch";
    prettyswitch.inputs.nixpkgs.follows = "nixpkgs";

    hyprland.url = "github:hyprwm/Hyprland";
    hyprland.inputs.nixpkgs.follows = "nixpkgs";

    codex-cli-nix.url = "github:sadjow/codex-cli-nix";
    codex-cli-nix.inputs.nixpkgs.follows = "nixpkgs";

    # Qwen3.8 GGUFs were produced with llama.cpp b10430. Pin the matching
    # upstream Vulkan build until support has reached the nixpkgs package.
    llama-cpp.url = "github:ggml-org/llama.cpp/b10430";
    llama-cpp.inputs.nixpkgs.follows = "nixpkgs";

    # HedgeDoc MCP tracks upstream via flake.lock; update deliberately.
    hedgedoc-mcp.url = "github:noblepayne/hedgedoc-mcp";
    hedgedoc-mcp.inputs.nixpkgs.follows = "nixpkgs";

    freshrss-mcp.url = "github:ChrisLAS/freshrss-mcp";
    freshrss-mcp.inputs.nixpkgs.follows = "nixpkgs";

    dankcalendar.url = "github:AvengeMedia/dankcalendar";
    dankcalendar.inputs.nixpkgs.follows = "nixpkgs";

    syncshell-dms.url = "github:ChrisLAS/syncshell-dms/v0.2.1";
    syncshell-dms.inputs.nixpkgs.follows = "nixpkgs";

    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";

    nixos-hardware.url = "github:NixOS/nixos-hardware";
    nixos-hardware.inputs.nixpkgs.follows = "nixpkgs";

    googleworkspace-cli.url = "github:googleworkspace/cli";
    googleworkspace-cli.inputs.nixpkgs.follows = "nixpkgs";

    # gogcli - GOG CLI tool
    # Note: pinning to v0.11.0 tag to avoid unstable main branch
    gogcli-src.url = "github:steipete/gogcli/v0.11.0";
    gogcli-src.flake = false;

    # Hermes Desktop is built during nixos-rebuild instead of at launch.
    hermes-agent = {
      url = "github:NousResearch/hermes-agent/v1.0.4";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Stable Hex release; share the host nixpkgs to match its graphics runtime.
    hex = {
      url = "github:anomalyco/hex/v3.4.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Nixstation uses the Hex 3.5.2 revision validated for its desktop session.
    hex-nixstation = {
      url = "github:anomalyco/hex/7ae9c033e251cd197f07d8503b7cc647912ef13a";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    self,
    nixpkgs,
    prettyswitch,
    hyprland,
    codex-cli-nix,
    freshrss-mcp,
    dankcalendar,
    syncshell-dms,
    sops-nix,
    nixos-hardware,
    googleworkspace-cli,
    gogcli-src,
    hermes-agent,
    hex,
    ...
  }: let
    prettySwitchModule = {pkgs, ...}: {
      environment.systemPackages = [
        prettyswitch.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];
    };
    hermesAgentOverlay = final: prev: let
      desktopVersion = "1.0.4";
      hermesMinimal =
        (builtins.getAttr prev.stdenv.hostPlatform.system hermes-agent.packages).minimal.override {
          # Preserve each owning host's reviewed Node/native dependency overlays.
          callPackage = final.callPackage;
          # Upstream's autoPatchelf'd pm Node crashes in the dynamic loader on
          # Nixstation, even for --version. Use the same release built natively
          # by nixpkgs; upstream still owns npm and Electron's native ABI.
          pmPackages = (final.callPackage (hermes-agent + "/nix/pm-packages.nix") {
            # Hermes 1.0.4 applies a header-overlap fix against patchelf 0.19.2.
            # Nixpkgs reverted to 0.15.2, which cannot take that patch.
            patchelf = final.patchelf.overrideAttrs {
              version = "0.19.2";
              src = final.fetchurl {
                url = "https://github.com/NixOS/patchelf/releases/download/0.19.2/patchelf-0.19.2.tar.bz2";
                hash = "sha256-1K2aTlxongkRnOLzCpSw6LT5jHhZASPqIWZeNMaSiAE=";
              };
            };
          }) // {
            node = final.nodejs_26;
          };
        };
      hermesLocalStub = final.writeShellScriptBin "hermes" ''
        echo "This Hermes Desktop installation is configured for a remote backend." >&2
        exit 1
      '';
      hermesDesktopIcons = final.lib.cleanSourceWith {
        name = "hermes-desktop-icons";
        src = hermes-agent;
        filter = path: _type: let
          source = toString hermes-agent;
          relative = final.lib.removePrefix "${source}/" (toString path);
        in
          toString path == source
          || builtins.elem relative ["apps" "apps/desktop" "apps/desktop/assets" "apps/desktop/assets/icon.png"]
          || relative == "apps/desktop/public"
          || final.lib.hasPrefix "apps/desktop/public/" relative;
      };
      # Desktop needs provenance, not upstream's local Python/pm runtime.
      # Mark Nix as the update owner and keep the actual locked source identity.
      hermesDesktopStamp = final.writeText "hermes-desktop-install-stamp.json" (builtins.toJSON {
        schemaVersion = 2;
        commit = hermes-agent.rev;
        commitDate = hermes-agent.lastModified;
        branch = null;
        dirty = false;
        builtAt = null;
        baseVersion = desktopVersion;
        displayVersion = desktopVersion;
        distance = 0;
        source = "nix";
        distribution = "nix";
        updateMechanism = "external";
        payload = "light";
        tag = "v${desktopVersion}";
      });
      # Use upstream's supported arguments rather than editing generated JS or
      # discarding Nix string context. This release tracks its generated icons;
      # consuming those avoids building the full agent venv just to render art.
      hermesDesktop = hermesMinimal.hermesDesktop.override {
        hermesNpmLib = hermesMinimal.hermesNpmLib // {
          buildPnpmPackage = attrs:
            hermesMinimal.hermesNpmLib.buildPnpmPackage (attrs // {version = desktopVersion;});
        };
        hermesAgent = hermesLocalStub;
        installStampFile = hermesDesktopStamp;
        generatedIcons = hermesDesktopIcons;
        python3 = final.python3;
      };
    in {
      hermes-desktop = hermesDesktop;
    };
    deterministicNixpkgs = nixpkgs.legacyPackages.x86_64-linux.applyPatches {
      name = "nixpkgs-fhs-rootfs-deterministic";
      src = nixpkgs;
      patches = [./patches/nixpkgs-fhs-rootfs-deterministic.patch];
    };
    deterministicFhsOverlay = final: prev: let
      buildFHSEnvBubblewrap = final.callPackage (deterministicNixpkgs + "/pkgs/build-support/build-fhsenv-bubblewrap") {};
    in {
      buildFHSEnv = buildFHSEnvBubblewrap;
      buildFHSEnvBubblewrap = buildFHSEnvBubblewrap;
    };
    deterministicFhsModule = {...}: {
      nixpkgs.overlays = [deterministicFhsOverlay];
    };
  in {
    # Formatter (optional)
    formatter.x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.alejandra;

    # Packages
    packages.x86_64-linux = let
      pkgs = import nixpkgs {
        system = "x86_64-linux";
        config.allowUnfree = true;
        overlays = [
          deterministicFhsOverlay
          (import ./overlays/gogcli.nix gogcli-src)
          (final: prev: {
            gws = googleworkspace-cli.packages.${prev.stdenv.hostPlatform.system}.default;
            codex-latest = codex-cli-nix.packages.${prev.stdenv.hostPlatform.system}.default;
            codex-node = codex-cli-nix.packages.${prev.stdenv.hostPlatform.system}.codex-node;
            codex-acp = final.callPackage ./pkgs/codex-acp.nix {};
          })
        ];
      };
      steamFhsRootfs = builtins.map (package: package.fhsenv)
        (builtins.filter
          (package: package ? fhsenv && builtins.match "^(steam|steam-run)-.*" package.name != null)
          self.nixosConfigurations.nixstation.config.environment.systemPackages);
      steamFhsRootfsAcceptance = pkgs.linkFarm
        "nixstation-steam-fhs-rootfs-acceptance"
        (nixpkgs.lib.lists.imap0
          (index: path: {name = "rootfs-${toString index}"; inherit path;})
          steamFhsRootfs);
    in {
      steam-fhs-rootfs-acceptance = steamFhsRootfsAcceptance;
      gogcli = pkgs.gogcli;
      hokum = pkgs.callPackage ./pkgs/hokum.nix { };
      gws = pkgs.gws;
      chatgpt-desktop = pkgs.callPackage ./pkgs/chatgpt-desktop.nix {};
      voice-pe-firmware-tools = pkgs.callPackage ./pkgs/voice-pe-firmware-tools.nix {};
      voice-pe-hermes-bridge = pkgs.callPackage ./pkgs/voice-pe-hermes-bridge.nix {};
      codexbar = pkgs.callPackage ./pkgs/codexbar.nix { };
      x32edit-buffered = pkgs.callPackage ./pkgs/x32edit-buffered.nix { };
    };

    nixosModules = {
      # New hyprvibe-prefixed exports
      hyprvibe = import ./modules/shared;
      hyprvibe-packages = import ./modules/shared/packages.nix;
      hyprvibe-desktop = import ./modules/shared/desktop.nix;
      hyprvibe-hyprland = import ./modules/shared/hyprland.nix;
      hyprvibe-waybar = import ./modules/shared/waybar.nix;
      hyprvibe-shell = import ./modules/shared/shell.nix;
      hyprvibe-services = import ./modules/shared/services.nix;
      hyprvibe-syncthing = import ./modules/shared/syncthing.nix;
    };

    nixosConfigurations = {
      review-xps14 = import ./hosts/review-xps14 { inherit self nixpkgs hyprland hermesAgentOverlay hex; };
      rvbee = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [
          deterministicFhsModule
          ./hosts/rvbee/system.nix
          ./hosts/rvbee/ai-memory-stack.nix
          # Shared overlays for custom flake packages
          (
            {...}: {
              nixpkgs.overlays = [
                (import ./overlays/gogcli.nix gogcli-src)
                (final: prev: {
                  gws = googleworkspace-cli.packages.${prev.stdenv.hostPlatform.system}.default;
                  codex-latest = codex-cli-nix.packages.${prev.stdenv.hostPlatform.system}.default;
                  codex-node = codex-cli-nix.packages.${prev.stdenv.hostPlatform.system}.codex-node;
                  codex-acp = final.callPackage ./pkgs/codex-acp.nix {};
                  codexbar = final.callPackage ./pkgs/codexbar.nix {};
                })
                hermesAgentOverlay
              ];
            }
          )
          prettySwitchModule
          freshrss-mcp.nixosModules.default
          sops-nix.nixosModules.sops
        ];
        specialArgs = {
          inherit self hyprland;
          inputs = self.inputs;
        };
      };
      nixstation = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [
          deterministicFhsModule
          ./hosts/nixstation/system.nix
          ./modules/colony-builder-client.nix
          (
            {...}: {
              nixpkgs.overlays = [
                (final: prev: {
                  gws = googleworkspace-cli.packages.${prev.stdenv.hostPlatform.system}.default;
                  codex-latest = codex-cli-nix.packages.${prev.stdenv.hostPlatform.system}.default;
                  codex-node = codex-cli-nix.packages.${prev.stdenv.hostPlatform.system}.codex-node;
                  codex-acp = final.callPackage ./pkgs/codex-acp.nix {};
                  codexbar = final.callPackage ./pkgs/codexbar.nix {};
                  chatgpt-desktop = final.callPackage ./pkgs/chatgpt-desktop.nix {};
                })
                # Match Nixvader's cache-compatible Node 26.9.0 derivation.
                # Only the environment-sensitive setuid-mode check is skipped
                # (nixpkgs #564449); the remaining test suite stays enabled.
                (final: prev: let
                  node26CheckFix = old: {
                    checkFlags = map (
                      flag:
                        if final.lib.hasPrefix "CI_SKIP_TESTS=" flag
                        then "${flag},test-fs-cp-async-file-modes"
                        else flag
                    ) (old.checkFlags or []);
                  };
                in {
                  nodejs-slim_26 = prev.nodejs-slim_26.overrideAttrs node26CheckFix;
                  nodejs_26 = prev.nodejs_26.overrideAttrs node26CheckFix;
                })
                hermesAgentOverlay
                # Keep systemd cache-identical to the pinned upstream packages.
              ];
            }
          )
          prettySwitchModule
          dankcalendar.nixosModules.default
          syncshell-dms.nixosModules.default
          sops-nix.nixosModules.sops
        ];
        specialArgs = {
          inherit hyprland;
          inherit self;
          inputs = self.inputs;
        };
      };
      nixbook = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [
          deterministicFhsModule
          ./hosts/nixbook/system.nix
          (
            {...}: {
              nixpkgs.overlays = [
                (final: prev: {
                  gws = googleworkspace-cli.packages.${prev.stdenv.hostPlatform.system}.default;
                  codex-latest = codex-cli-nix.packages.${prev.stdenv.hostPlatform.system}.default;
                  codex-node = codex-cli-nix.packages.${prev.stdenv.hostPlatform.system}.codex-node;
                  codex-acp = final.callPackage ./pkgs/codex-acp.nix {};
                  codexbar = final.callPackage ./pkgs/codexbar.nix {};
                })
                hermesAgentOverlay
              ];
            }
          )
          prettySwitchModule
          sops-nix.nixosModules.sops
        ];
        specialArgs = {
          inherit hyprland;
        };
      };
      nixvader = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [
          deterministicFhsModule
          ./hosts/nixvader/system.nix
          nixos-hardware.nixosModules.dell-latitude-7490
          (
            {...}: {
              nixpkgs.overlays = [
                (import ./overlays/gogcli.nix gogcli-src)
                (final: prev: {
                  gws = googleworkspace-cli.packages.${prev.stdenv.hostPlatform.system}.default;
                  codex-latest = codex-cli-nix.packages.${prev.stdenv.hostPlatform.system}.default;
                  codex-node = codex-cli-nix.packages.${prev.stdenv.hostPlatform.system}.codex-node;
                  codex-acp = final.callPackage ./pkgs/codex-acp.nix {};
                  codexbar = final.callPackage ./pkgs/codexbar.nix {};
                })
                # Node 26.9.0's setuid-mode test is incompatible with the
                # Colony/Nix build environment (nixpkgs issue #564449). Keep
                # the full test suite and skip only that environment-sensitive
                # check until the pinned nixpkgs includes the upstream skip.
                (final: prev: let
                  node26CheckFix = old: {
                    checkFlags = map (
                      flag:
                        if final.lib.hasPrefix "CI_SKIP_TESTS=" flag
                        then "${flag},test-fs-cp-async-file-modes"
                        else flag
                    ) (old.checkFlags or []);
                  };
                in {
                  # Keep systemd and systemdMinimal cache-identical to nixpkgs.
                  # Global builder workarounds rebuild their desktop dependents.
                  nodejs-slim_26 = prev.nodejs-slim_26.overrideAttrs node26CheckFix;
                  nodejs_26 = prev.nodejs_26.overrideAttrs node26CheckFix;
                })
                hermesAgentOverlay
              ];
            }
          )
          prettySwitchModule
          dankcalendar.nixosModules.default
          syncshell-dms.nixosModules.default
          sops-nix.nixosModules.sops
        ];
        specialArgs = {
          inherit self hyprland hex;
          inputs = self.inputs;
        };
      };
    };
  };
}
