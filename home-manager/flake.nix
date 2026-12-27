{
  description = "Shared dotfiles with multiple environment-specific packages on macOS and WSL";

  inputs = {
    # Specify the source of Home Manager and Nixpkgs.
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    herdr.url = "github:herdrdev/herdr-nix";
    sofka = {
      url = "github:nklmilojevic/sofka";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
    # Keep nix-darwin's matching Nixpkgs while Home Manager is on an older release.
    nix-darwin.url = "github:nix-darwin/nix-darwin";
    nix-homebrew.url = "github:zhaofengli/nix-homebrew";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, home-manager, herdr, sofka, nix-darwin, nix-homebrew, ... }:
    let
      homeConfigs = {
        env1-mac = mkHome "aarch64-darwin" ./hosts/env1-mac.nix;
        env2-mac = mkHome "aarch64-darwin" ./hosts/env2-mac.nix;
        env3-wsl = mkHome "x86_64-linux" ./hosts/env3-wsl.nix;
        env4-wsl = mkHome "x86_64-linux" ./hosts/env4-wsl.nix;
      };

      darwinConfigurations = {
        env1-mac = mkDarwin "env1-mac";
        env2-mac = mkDarwin "env2-mac";
      };

      mkHome = system: host:
        home-manager.lib.homeManagerConfiguration {
          pkgs = nixpkgs.legacyPackages.${system};
          modules = [
            host
            {
              home.packages = [
                herdr.packages.${system}.default
                sofka.packages.${system}.default
              ];
            }
          ];
        };

      mkDarwin = profile:
        let
          username = homeConfigs.${profile}.config.home.username;
        in
        nix-darwin.lib.darwinSystem {
          specialArgs = { inherit username; };
          modules = [
            nix-homebrew.darwinModules.default
            ./darwin/homebrew.nix
            ./darwin/${profile}.nix
            ({ pkgs, ... }: {
              programs.fish.enable = true;
              environment.shells = [ pkgs.fish ];
              users.knownUsers = [ username ];
              users.users.${username}.shell = pkgs.fish;

              nixpkgs.hostPlatform = "aarch64-darwin";
              system.stateVersion = 7;
              system.primaryUser = username;
              nix.settings.experimental-features = [ "nix-command" "flakes" ];
            })
          ];
        };

      inherit (nixpkgs) lib;
      profilesBySystem = lib.groupBy
        (profile: homeConfigs.${profile}.pkgs.stdenv.hostPlatform.system)
        (builtins.attrNames homeConfigs);

      # Preserve the existing env1 / env1-darwin check names.
      checksForProfile = profile:
        let
          name = lib.removeSuffix "-mac" (lib.removeSuffix "-wsl" profile);
        in
        {
          ${name} = homeConfigs.${profile}.activationPackage;
        }
        // lib.optionalAttrs (darwinConfigurations ? ${profile}) {
          "${name}-darwin" = darwinConfigurations.${profile}.system;
        };
    in
    {
      # Keep the original entry point working during the migration.
      homeConfigurations = homeConfigs // { kkb = homeConfigs.env1-mac; };
      inherit darwinConfigurations;
      packages.aarch64-darwin.darwin-rebuild = nix-darwin.packages.aarch64-darwin.darwin-rebuild;
      checks = lib.mapAttrs
        (_: profiles: lib.mergeAttrsList (map checksForProfile profiles))
        profilesBySystem;
    };
}
