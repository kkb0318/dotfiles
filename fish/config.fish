if status is-interactive
    # Commands to run in interactive sessions can go here
end

# define XDG paths
set -q XDG_CONFIG_HOME || set -gx XDG_CONFIG_HOME $HOME/.config
set -q XDG_DATA_HOME || set -gx XDG_DATA_HOME $HOME/.local/share
set -q XDG_CACHE_HOME || set -gx XDG_CACHE_HOME $HOME/.cache

set -gx VOLTA_HOME "$HOME/.volta"
fish_add_path "$VOLTA_HOME/bin"
fish_add_path $HOME/.config/yarn/global/node_modules/.bin
fish_add_path $HOME/go/bin
fish_add_path /opt/homebrew/bin

# for openjdk
fish_add_path /opt/homebrew/opt/openjdk@17/bin
set -gx CPPFLAGS "-I/opt/homebrew/opt/openjdk@17/include"

# set --universal nvm_default_version v18.7.0


export RIPGREP_CONFIG_PATH="$HOME/.config/.ripgreprc"

# VS Code
fish_add_path "/Applications/Visual Studio Code.app/Contents/Resources/app/bin"

# direnv hook (managed by nix home-manager)
if type -q direnv
    direnv hook fish | source
end

# import custom config in conf.d/
for file in ~/.config/fish/conf.d/custom/*.fish
    source $file
end

abbr -a tree 'tree -a -I "\.DS_Store|\.git|node_modules|vendor\/bundle" -N'

abbr -a dsstore "find . -name '.DS_Store' -type f -ls -delete"

abbr -a g git
abbr -a gs 'git stash'
abbr -a nv nvim

export GOPATH="$HOME/go"

# for kubernetes
abbr -a k kubectl
abbr -a kg 'kubectl get'
abbr -a kd 'kubectl describe'
abbr -a ka 'kubectl apply'
## kubernetes krew setting
fish_add_path $HOME/.krew/bin

export PYENV_ROOT="$HOME/.pyenv"
fish_add_path $PYENV_ROOT/bin

function pyenv_run
    eval "$(command pyenv init - | source)"
end

# update function moved to fish/functions/update.fish

# Added by Antigravity
fish_add_path /Users/kkb/.antigravity/antigravity/bin

fish_add_path $HOME/.local/bin

# The next line updates PATH for the Google Cloud SDK.
if [ -f '/Users/kkb/Downloads/google-cloud-sdk/path.fish.inc' ]; . '/Users/kkb/Downloads/google-cloud-sdk/path.fish.inc'; end

# Prefer the selected Home Manager generation over the legacy managers above.
# direnv may still select a project environment at the prompt.
for profile in "$HOME/.nix-profile" "$HOME/.local/state/nix/profiles/profile" "/etc/profiles/per-user/$USER"
    if test -d "$profile/bin"
        fish_add_path --path --prepend --move "$profile/bin"
        break
    end
end
