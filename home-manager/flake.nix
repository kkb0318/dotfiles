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
      mkHome = system: host:
        home-manager.lib.homeManagerConfiguration {
          pkgs = import nixpkgs { inherit system; };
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
      configurations = {
        env2-mac = mkHome "aarch64-darwin" ./hosts/env2-mac.nix;
        env1-mac = mkHome "aarch64-darwin" ./hosts/env1-mac.nix;
        env4-wsl = mkHome "x86_64-linux" ./hosts/env4-wsl.nix;
        env3-wsl = mkHome "x86_64-linux" ./hosts/env3-wsl.nix;
      };
      mkDarwin = profile:
        let
          identity = configurations."${profile}".config.home;
        in
        nix-darwin.lib.darwinSystem {
          specialArgs = { inherit identity profile; };
          modules = [
            nix-homebrew.darwinModules.default
            ./darwin/homebrew.nix
            {
              nixpkgs.hostPlatform = "aarch64-darwin";
              system.stateVersion = 7;
              system.primaryUser = identity.username;
              nix.settings.experimental-features = [ "nix-command" "flakes" ];
            }
          ];
        };
      darwinConfigurations = {
        env1-mac = mkDarwin "env1-mac";
        env2-mac = mkDarwin "env2-mac";
      };
    in
    {
      # Keep the original entry point working during the migration.
      homeConfigurations = configurations // { kkb = configurations.env1-mac; };
      inherit darwinConfigurations;
      packages.aarch64-darwin.darwin-rebuild = nix-darwin.packages.aarch64-darwin.darwin-rebuild;
      checks = {
        aarch64-darwin = {
          env1 = configurations.env1-mac.activationPackage;
          env2 = configurations.env2-mac.activationPackage;
          env1-darwin = darwinConfigurations.env1-mac.system;
          env2-darwin = darwinConfigurations.env2-mac.system;
        };
        x86_64-linux = {
          env3 = configurations.env3-wsl.activationPackage;
          env4 = configurations.env4-wsl.activationPackage;
        };
      };
    };
}
