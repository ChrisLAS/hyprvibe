{ self, nixpkgs, hyprland, hermesAgentOverlay, hex }:
let
  installed = nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";
    specialArgs = { inherit self; inputs = self.inputs; };
    modules = [
      {
        programs.hyprland = {
          package = hyprland.packages.x86_64-linux.hyprland;
          portalPackage = hyprland.packages.x86_64-linux.xdg-desktop-portal-hyprland;
        };
      }
      hex.nixosModules.hex
      self.inputs.sops-nix.nixosModules.sops
      self.inputs.dankcalendar.nixosModules.default
      self.inputs.syncshell-dms.nixosModules.default
      { nixpkgs.overlays = [ hermesAgentOverlay ]; }
      ./system.nix
      {
        # The entire built client is carried in the RAM installer. No build,
        # source download, or connection to another builder is needed after wiping.
        system.build.reviewInstaller = installer.config.system.build.kexecTree;
      }
    ];
  };
  installer = nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";
    specialArgs = {
      targetSystem = installed.config.system.build.toplevel;
      sourceTree = self.outPath;
    };
    modules = [ ./installer.nix ];
  };
in
installed
