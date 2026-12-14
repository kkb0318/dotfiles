{ lib, username, ... }:

{
  nix-homebrew = {
    enable = true;
    user = username;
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
    casks = lib.mkBefore [
      "ghostty"
      "visual-studio-code"
      "raycast"
      "contexts"
      "cleanshot"
      "rectangle"
    ];
  };
}
