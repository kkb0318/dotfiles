{ pkgs, ... }:
{
  imports = [ ../modules/common.nix ../modules/platforms/darwin.nix ../modules/env1-mac.nix ];
  home.packages = [ pkgs.codex ];
  home.username = "kkb";
  home.homeDirectory = "/Users/kkb";
}
