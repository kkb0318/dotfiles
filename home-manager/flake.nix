{
  description = "Shared dotfiles with optional work/personal packages on macOS and WSL";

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
        work-mac = mkHome "aarch64-darwin" ./hosts/work-mac.nix;
        personal-mac = mkHome "aarch64-darwin" ./hosts/personal-mac.nix;
        work-wsl = mkHome "x86_64-linux" ./hosts/work-wsl.nix;
        personal-wsl = mkHome "x86_64-linux" ./hosts/personal-wsl.nix;
      };
      mkDarwin = profile:
        let
          identity = configurations."${profile}-mac".config.home;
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
        work-mac = mkDarwin "work";
        personal-mac = mkDarwin "personal";
      };
    in
    {
      # Keep the original entry point working during the migration.
      homeConfigurations = configurations // { kkb = configurations.personal-mac; };
      inherit darwinConfigurations;
      packages.aarch64-darwin.darwin-rebuild = nix-darwin.packages.aarch64-darwin.darwin-rebuild;
      checks = {
        aarch64-darwin = {
          work = configurations.work-mac.activationPackage;
          personal = configurations.personal-mac.activationPackage;
          work-darwin = darwinConfigurations.work-mac.system;
          personal-darwin = darwinConfigurations.personal-mac.system;
        };
        x86_64-linux = {
          work = configurations.work-wsl.activationPackage;
          personal = configurations.personal-wsl.activationPackage;
        };
      };
    };
}
