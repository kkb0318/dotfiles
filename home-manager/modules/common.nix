{ pkgs, ... }:
{
  home.stateVersion = "25.05";
  # Keep Lazy/Fisher and the existing writable config directories in charge of
  # plugins. Do not also enable Home Manager's Neovim/Fish plugin management.
  home.packages = [
    pkgs.fish
    pkgs.neovim
    pkgs.git
    pkgs.gh
    pkgs.yq-go
    pkgs.kubectl
    pkgs.curl # Fisher's pinned archive downloads
    # Required by existing Fish plugins and Neovim's picker.
    pkgs.fzf
    pkgs.ghq
    pkgs.ripgrep
    pkgs.lazygit
    pkgs.peco
  ];
  programs.home-manager.enable = true;
  # Preserve the existing direnv setup and its hook in fish/config.fish.
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
    enableBashIntegration = false;
    enableFishIntegration = false;
  };
}
