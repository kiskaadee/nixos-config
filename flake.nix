{
  description = "Kiskaadee's Declarative NixOS Workstation Configurations (laptop & desktop)";

  # --- External Repositories & Flake Inputs ---
  inputs = {
    # NixOS Unstable channel - official project-hosted zstd tarball
    nixpkgs.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.zst";

    # Home Manager - manages user-space configurations, dotfiles, and shell environments
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # DankMaterialShell (DMS) - core custom desktop shell environment and panel
    dms = {
      url = "github:AvengeMedia/DankMaterialShell";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # dgop - companion system monitoring / daemon utility for DankMaterialShell
    dgop = {
      url = "github:AvengeMedia/dgop";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # dank-greeter - greetd login screen with Dank Material aesthetic
    dank-greeter = {
      url = "github:AvengeMedia/dank-greeter";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # DankCalendar - calendar daemon and UI for DMS
    dankcalendar = {
      url = "github:AvengeMedia/dankcalendar";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # DankSearch - fast indexed filesystem search for DMS
    danksearch = {
      url = "github:AvengeMedia/danksearch";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Antigravity Suite (CLI, Desktop GUI, IDE) - community flake providing automated updates
    antigravity = {
      url = "github:jacopone/antigravity-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # new-repo - Automated repository provisioning CLI across Gitea and GitHub
    new-repo = {
      url = "github:kiskaadee/new-repo";
      flake = false;
    };

    # ddns-monitor - Automated WAN IP monitor and Cloudflare DNS updater (desktop only)
    ddns-monitor = {
      url = "github:kiskaadee/ddns-monitor";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  # --- System Outputs ---
  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      dms,
      dgop,
      dank-greeter,
      dankcalendar,
      danksearch,
      antigravity,
      ...
    }@inputs:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      lib = nixpkgs.lib;

      mkWorkstation =
        { hostName, systemModule }:
        lib.nixosSystem {
          inherit system;
          specialArgs = { inherit inputs; };
          modules = [
            systemModule
            inputs.dank-greeter.nixosModules.default
            inputs.dankcalendar.nixosModules.default

            home-manager.nixosModules.home-manager
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.backupFileExtension = "backup";
              # ~/.ssh/config is kept as a user-owned regular file (see the
              # de-symlink workaround), so HM hits an occupied .backup path.
              home-manager.overwriteBackup = true;
              home-manager.extraSpecialArgs = { inherit inputs hostName; };
              home-manager.users.kiskaadee = {
                imports = [
                  ./home
                  inputs.danksearch.homeModules.default
                ];
              };
            }
          ];
        };

      nixosConfigurations = {
        # 💻 LAPTOP HOST (Mobile Workstation)
        laptop = mkWorkstation {
          hostName = "laptop";
          systemModule = ./system/hosts/laptop;
        };

        # 🖥️ DESKTOP HOST (Main Workstation — AMD Radeon 780M + LVM)
        desktop = mkWorkstation {
          hostName = "desktop";
          systemModule = ./system/hosts/desktop;
        };
      };
    in
    {
      # --- Linting, Formatting & Static Analysis Checks ---
      # Executed via `nix flake check` or `nix build .#checks.<system>.<check>`
      checks.${system} = import ./checks.nix {
        inherit
          self
          pkgs
          lib
          nixosConfigurations
          ;
      };

      # Official Nix formatter (`nix fmt`), excluding generated hardware scans
      formatter.${system} = pkgs.nixfmt-tree.override {
        settings.formatter.nixfmt.excludes = [ "system/hosts/*/hardware-configuration.nix" ];
      };

      # Declarative dev shell for editing the configuration repository
      devShells.${system} = {
        default = pkgs.mkShell {
          packages = with pkgs; [
            nixfmt
            shellcheck
            luaPackages.luacheck
            ruff
            pyright
          ];
        };
      };

      inherit nixosConfigurations;
    };
}
