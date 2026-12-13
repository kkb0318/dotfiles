# A login Fish started directly may not inherit nix-darwin's shell environment.
if test -x /opt/homebrew/bin/brew
    set -gx HOMEBREW_NO_AUTO_UPDATE 1
end

function update-brew --description "Update Homebrew casks"
    argparse --max-args=0 h/help n/dry-run -- $argv; or return 2
    if set -q _flag_help
        echo "Usage: update-brew [--dry-run]"
        echo "Update taps and upgrade eligible casks, including manually installed casks."
        return 0
    end
    if not command -q brew
        echo "Homebrew is not installed." >&2
        return 1
    end

    set -lx HOMEBREW_NO_AUTO_UPDATE 1
    if set -q _flag_dry_run
        command brew outdated --cask
        return $status
    end

    command brew update; or return $status
    command brew upgrade --cask
end
