{ username, ... }:
{
  users.users.${username} = {
    uid = 501;
    gid = 20;
  };

  # Add env2-mac-specific Homebrew casks here.
  homebrew.casks = [ ];
}
