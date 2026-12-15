{ pkgs, ... }:
{
  home.packages = [
    pkgs.mise
    pkgs.delta
    pkgs.jq
    pkgs.python3
    pkgs.tree
  ];
}
