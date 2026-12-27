{ username, ... }:
{
  users.users.${username} = {
    uid = 501;
    gid = 20;
  };

  homebrew.casks = [
    "tailscale-app"
    "chatgpt"
  ];
}
