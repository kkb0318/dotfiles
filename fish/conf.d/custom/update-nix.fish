set -l __dotfiles_nix_source (path resolve (status filename))
set -l __dotfiles_nix_root (path resolve (path dirname "$__dotfiles_nix_source")/../../..)

function update-nix --inherit-variable __dotfiles_nix_root --description "Apply the existing Nix lock for this host"
    argparse -x build-only,home-only h/help b/build-only home-only -- $argv; or return 2
    if set -q _flag_help
        echo "Usage: update-nix [env1-mac|env2-mac|env3-wsl|env4-wsl] [--build-only|--home-only]"
        echo "Apply the existing lock. On macOS, also switch nix-darwin and install missing casks."
        echo "Use --home-only to apply Home Manager and config links without nix-darwin."
        echo "Use update-brew for cask upgrades and update for plugin restoration."
        return 0
    end
    if test (count $argv) -gt 1
        echo "update-nix: expected at most one host name" >&2
        return 2
    end
    set -l host $argv[1]
    if not set -q host[1]
        set -l state_home "$HOME/.local/state"
        set -q XDG_STATE_HOME; and set state_home "$XDG_STATE_HOME"
        if test -r "$state_home/dotfiles/nix-host"
            read host < "$state_home/dotfiles/nix-host"
        end
    end
    if not contains -- "$host" env1-mac env2-mac env3-wsl env4-wsl
        echo "update-nix: select a host explicitly on the first run (see --help)" >&2
        return 2
    end
    set -l mode --packages-only
    set -q _flag_home_only; and set mode --home-only
    set -q _flag_build_only; and set mode --build-only
    command bash "$__dotfiles_nix_root/scripts/setup-nix.sh" "$host" "$mode"
end
