{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixcord = {
      url = "github:4evy/nixcord";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
    nix-bun = {
      url = "github:ryoppippi/nix-bun";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    hex = {
      url = "github:anomalyco/hex";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
    rex = {
      url = "https://pkgs.superlogical.com/rex/nix/stable.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-on-droid = {
      url = "github:nix-community/nix-on-droid/master";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
    # No nixpkgs follows: it would miss the FlakeHub cache for Determinate Nix.
    determinate.url = "https://flakehub.com/f/DeterminateSystems/determinate/3";
  };

  outputs =
    inputs@{
      nixpkgs,
      nix-darwin,
      home-manager,
      nix-on-droid,
      nix-bun,
      determinate,
      ...
    }:
    let
      hosts = {
        slate = {
          kind = "darwin";
          user = "ava";
        };
        work = {
          kind = "darwin";
          user = "ava.silver";
          work = true;
        };
        pegasus = {
          kind = "nixos";
          user = "ava";
        };
        phoenix = {
          kind = "nixos";
          user = "ava";
        };
        phone.kind = "droid";
        tv.kind = "droid";
        # Datadog Workspace (devcontainer from ddoghq/datadog-nix); Home Manager only.
        workspace = {
          kind = "home";
          user = "bits";
          work = true;
        };
      };

      fonts = {
        sans = "Comfortaa";
        mono = "MonoLisa Nerd Font";
      };

      forAllSystems =
        f:
        nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ] (
          system: f nixpkgs.legacyPackages.${system}
        );

      overlays = [ nix-bun.overlays.default ];

      builders = {
        darwin =
          host: args:
          nix-darwin.lib.darwinSystem {
            system = "aarch64-darwin";
            specialArgs = args;
            modules = [
              ./hosts/${host.name}
              ./modules/darwin
              determinate.darwinModules.default
              home-manager.darwinModules.home-manager
              { nixpkgs.overlays = overlays; }
              { home-manager.extraSpecialArgs = args; }
            ];
          };

        nixos =
          host: args:
          nixpkgs.lib.nixosSystem {
            system = "x86_64-linux";
            specialArgs = args;
            modules = [
              ./hosts/${host.name}
              ./modules/nixos
              determinate.nixosModules.default
              home-manager.nixosModules.home-manager
              { nixpkgs.overlays = overlays; }
              { home-manager.extraSpecialArgs = args; }
            ];
          };

        # nix-on-droid rejects nixpkgs.overlays when given a pkgs, so overlays apply at import.
        # Plain Nix: Determinate has no Android support.
        droid =
          host: args:
          nix-on-droid.lib.nixOnDroidConfiguration {
            pkgs = import nixpkgs {
              system = "aarch64-linux";
              overlays = overlays ++ [ (import ./hosts/${host.name}/overlay.nix inputs) ];
            };
            extraSpecialArgs = args;
            modules = [
              ./hosts/${host.name}
              { home-manager.extraSpecialArgs = args; }
            ];
          };

        home =
          host: args:
          home-manager.lib.homeManagerConfiguration {
            pkgs = import nixpkgs {
              system = "aarch64-linux";
              inherit overlays;
            };
            extraSpecialArgs = args;
            modules = [ ./hosts/${host.name} ];
          };
      };

      mkHost =
        name: cfg:
        let
          host = {
            inherit name;
            work = false;
          }
          // cfg;
        in
        builders.${host.kind} host { inherit inputs host fonts; };

      ofKind = kind: nixpkgs.lib.filterAttrs (_: host: host.kind == kind) hosts;
    in
    {
      formatter = forAllSystems (pkgs: pkgs.nixfmt-tree);

      darwinConfigurations = builtins.mapAttrs mkHost (ofKind "darwin");
      nixosConfigurations = builtins.mapAttrs mkHost (ofKind "nixos");
      nixOnDroidConfigurations = builtins.mapAttrs mkHost (ofKind "droid");
      homeConfigurations = builtins.mapAttrs mkHost (ofKind "home");
    };
}
