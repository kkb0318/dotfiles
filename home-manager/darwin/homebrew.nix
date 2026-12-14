{ lib, identity, profile, ... }:

let
  commonCasks = [
    "ghostty"
    "visual-studio-code"
    "raycast"
    "contexts"
    "cleanshot"
    "rectangle"
  ];
  env1Casks = [
    "tailscale-app"
    "chatgpt"
  ];
  env2Casks = [ ];
in
{
  nix-homebrew = {
    enable = true;
    user = identity.username;
    mutableTaps = true;
    autoMigrate = false;
  };

  homebrew = {
    enable = true;
    global.autoUpdate = false;
    onActivation = {
      autoUpdate = false;
      upgrade = false;
      cleanup = "none";
    };
    casks =
      commonCasks
      ++ lib.optionals (profile == "env1-mac") env1Casks
      ++ lib.optionals (profile == "env2-mac") env2Casks;
  };
}
