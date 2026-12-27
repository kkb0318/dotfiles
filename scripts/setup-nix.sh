#!/usr/bin/env bash
# No implicit lock update, channel lookup or unpinned Home Manager bootstrap.
set -euo pipefail
repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
usage() {
    echo "Usage: bash scripts/setup-nix.sh {env1-mac|env2-mac|env3-wsl|env4-wsl} [--build-only|--packages-only]"
}
if [[ ${1:-} == --help ]]; then usage; exit 0; fi
host=${1:-}
case "$host" in env1-mac|env2-mac|env3-wsl|env4-wsl) ;; *) usage >&2; exit 2 ;; esac
mode=${2:-}
case "$mode" in ''|--build-only|--packages-only) ;; *) usage >&2; exit 2 ;; esac
[[ $# -le 2 ]] || { usage >&2; exit 2; }
# Non-login shells may skip the system Nix profile.
if ! command -v nix >/dev/null; then
    for bin in /run/current-system/sw/bin /nix/var/nix/profiles/default/bin "$HOME/.nix-profile/bin"; do
        if [[ -x "$bin/nix" ]]; then
            export PATH="$bin:$PATH"
            break
        fi
    done
fi
command -v nix >/dev/null || { echo "nix not found. Check PATH or install Nix with flakes enabled." >&2; exit 1; }
# path: includes new module files even before they have been git-added.
flake="path:$repo/home-manager"
target="$flake#homeConfigurations.$host"
flags=(--no-write-lock-file --no-update-lock-file)
if [[ $mode != --build-only ]]; then
    expected_user=$(nix eval "${flags[@]}" --raw "$target.config.home.username")
    expected_home=$(nix eval "${flags[@]}" --raw "$target.config.home.homeDirectory")
    [[ $(id -un) == "$expected_user" && $HOME == "$expected_home" ]] || {
        echo "Edit home-manager/hosts/$host.nix for this account before applying ($expected_user / $expected_home)." >&2
        exit 1
    }
    # Refuse a standalone Apple Silicon install before switching the system profile.
    if [[ $host == *-mac && -d /opt/homebrew/Library/Homebrew && ! -L /opt/homebrew/Library/Homebrew ]]; then
        migrate=$(nix eval "${flags[@]}" --json "$flake#darwinConfigurations.$host.config.nix-homebrew.autoMigrate")
        if [[ $migrate != true ]]; then
            echo "Existing Homebrew detected. See home-manager/README.md before migrating." >&2
            exit 1
        fi
    fi
fi
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
nix build "${flags[@]}" "$target.activationPackage" --out-link "$scratch/result"
echo "Built $host: $(readlink "$scratch/result")"
if [[ $mode == --build-only ]]; then
    if [[ $host == *-mac ]]; then
        nix build "${flags[@]}" "$flake#darwinConfigurations.$host.system" --no-link
    fi
    exit 0
fi
export PATH="$scratch/result/home-path/bin:$PATH"
# Check config collisions before activation. Never overwrite another setup.
if [[ $mode != --packages-only ]]; then
    python3 "$repo/scripts/bootstrap-plugins.py" --check
fi
if [[ $host == *-mac ]]; then
    # Build as the user. Only darwin-rebuild's system switch needs sudo.
    nix run "${flags[@]}" "$flake#darwin-rebuild" -- switch --sudo --flake "$flake#$host" "${flags[@]}"
fi
"$scratch/result/activate"
state_dir=${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles
mkdir -p -- "$state_dir"
printf '%s\n' "$host" > "$state_dir/nix-host"
if [[ $mode != --packages-only ]]; then
    python3 "$repo/scripts/bootstrap-plugins.py"
    fish --no-config -c fish_update_completions
fi
echo "Applied $host from the existing lock. Open a new Fish session to use the Nix PATH."
