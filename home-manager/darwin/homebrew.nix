{ lib, identity, profile, ... }:

let
  commonCasks = [
    "ghostty"
    "visual-studio-code"
    "raycast"
  ];
  personalCasks = [
    "contexts"
    "cleanshot"
    "rectangle"
  ];
  workCasks = [ ];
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
      ++ lib.optionals (profile == "personal") personalCasks
      ++ lib.optionals (profile == "work") workCasks;
  };
}
