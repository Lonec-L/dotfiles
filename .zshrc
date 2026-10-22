# Shared between the Ubuntu work PC and the Arch home PC. Anything that only
# exists on one machine is guarded, so a missing tool never breaks the shell.
# Machine-specific or private settings go in ~/.zshrc.local (not in this repo).

# --- PATH ---------------------------------------------------------------------
fpath+=${ZDOTDIR:-~}/.zsh_functions
export PATH="$HOME/.local/bin:$PATH"
[[ -d /opt/nvim ]] && export PATH="$PATH:/opt/nvim"
[[ -f "$HOME/.cargo/env" ]] && . "$HOME/.cargo/env"
[[ -d /usr/local/go/bin ]] && export PATH="/usr/local/go/bin:$PATH"
[[ -d "$HOME/go/bin" ]] && export PATH="$PATH:$HOME/go/bin"
# Gem.user_dir/bin, found by glob: starting ruby to ask costs ~50 ms.
for d in ~/.local/share/gem/ruby/*/bin(N/) ~/.gem/ruby/*/bin(N/); do export PATH="$d:$PATH"; done
unset d

# --- Aliases ------------------------------------------------------------------
alias ls='ls --color=auto'
alias grep='grep --color=auto'
alias sl="ls"
alias python="python3"
alias pip="pip3"
alias vimdiff='nvim -d'
alias f="fvm flutter"
alias d="fvm dart"
# Ubuntu ships fd as fdfind
command -v fd >/dev/null || { command -v fdfind >/dev/null && alias fd='fdfind'; }

# --- Oh My Zsh ----------------------------------------------------------------
export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="robbyrussell"
# Third-party plugins are cloned into $ZSH_CUSTOM by scripts/zsh-plugins.sh.
# Only load the ones present, so a machine without them still starts cleanly.
# zsh-syntax-highlighting must stay last.
plugins=()
for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
    [[ -d ${ZSH_CUSTOM:-$ZSH/custom}/plugins/$plugin ]] && plugins+=($plugin)
done
unset plugin
[[ -f $ZSH/oh-my-zsh.sh ]] && source $ZSH/oh-my-zsh.sh

# Over SSH, put user@host in front of the prompt so it is clear which machine
# this shell is on.
if [[ -n $SSH_CONNECTION || -n $SSH_TTY ]]; then
    PROMPT="%F{yellow}%n@%m%f $PROMPT"
fi

unsetopt share_history      # don't pull other shells' commands into this one live
setopt inc_append_history   # still write every command to ~/.histfile right away
setopt hist_ignore_all_dups hist_reduce_blanks

# Preferred editor for local and remote sessions
if [[ -n $SSH_CONNECTION ]]; then
    export EDITOR='vim'
else
    export EDITOR="nvim"
    export VISUAL="nvim"
    export SUDO_EDITOR="nvim"
fi

# --- eza: ls with colors, git status, tree view -------------------------------
# After Oh My Zsh, which defines its own ll and la. Installed by 30-dev on
# Ubuntu and 00-base on macOS; without it the aliases above stay in place.
# The real ls is still there as: command ls
if command -v eza >/dev/null; then
    alias ls='eza --group-directories-first'
    alias ll='eza -l --git --group-directories-first'
    alias la='eza -la --git --group-directories-first'
    alias lt='eza --tree --level=2'
fi

# --- History / keys -----------------------------------------------------------
HISTFILE=~/.histfile
HISTSIZE=10000
SAVEHIST=10000
bindkey -v

# --- Language version managers ------------------------------------------------
# Loading nvm.sh costs ~250 ms per shell, so put the default node on PATH by
# following nvm's alias files (default -> lts/* -> lts/<name> -> vX.Y.Z), and
# load nvm itself only when `nvm` is first run.
export NVM_DIR="$HOME/.nvm"
if [[ -s $NVM_DIR/nvm.sh ]]; then
    () {
        local v=default i
        for i in {1..5}; do [[ -f $NVM_DIR/alias/$v ]] || break; v=$(<$NVM_DIR/alias/$v); done
        v=${v#v}
        local dirs=($NVM_DIR/versions/node/v$v(N/) $NVM_DIR/versions/node/v$v.*(Nn/))
        (( $#dirs )) && export PATH="${dirs[-1]}/bin:$PATH"
    }
    nvm() {
        unfunction nvm
        . "$NVM_DIR/nvm.sh"
        [[ -s $NVM_DIR/bash_completion ]] && . "$NVM_DIR/bash_completion"
        nvm "$@"
    }
fi

# --no-rehash saves ~55 ms; pyenv still rehashes after pip install.
export PYENV_ROOT="$HOME/.pyenv"
[[ -d $PYENV_ROOT/bin ]] && export PATH="$PYENV_ROOT/bin:$PATH"
command -v pyenv >/dev/null && eval "$(pyenv init - --no-rehash zsh)"

# --- ssh-agent ----------------------------------------------------------------
# Use the desktop's agent (GNOME's gcr-ssh-agent) when it is reachable.
# Otherwise reuse the one we started earlier, or start one that keeps keys 1h.
if [[ ! -S "$SSH_AUTH_SOCK" && -n "$XDG_RUNTIME_DIR" ]]; then
    [[ -f "$XDG_RUNTIME_DIR/ssh-agent.env" ]] && . "$XDG_RUNTIME_DIR/ssh-agent.env" >/dev/null
    if [[ ! -S "$SSH_AUTH_SOCK" ]]; then
        ssh-agent -t 1h >"$XDG_RUNTIME_DIR/ssh-agent.env"
        . "$XDG_RUNTIME_DIR/ssh-agent.env" >/dev/null
    fi
fi

# --- fzf ----------------------------------------------------------------------
[ -f ~/.fzf.zsh ] && source ~/.fzf.zsh
command -v fzf >/dev/null && source <(fzf --zsh)

# Ctrl+F runs tmux-sessionizer in vi insert and normal mode. A half-typed
# line is set aside and comes back afterwards.
tmux-sessionizer-widget() { zle push-line; BUFFER=tmux-sessionizer; zle accept-line }
zle -N tmux-sessionizer-widget
bindkey -M viins '^F' tmux-sessionizer-widget
bindkey -M vicmd '^F' tmux-sessionizer-widget

# --- ROS 2 (Ubuntu work PC) ---------------------------------------------------
if [[ -f /opt/ros/jazzy/setup.zsh ]]; then
    source /opt/ros/jazzy/setup.zsh
    if command -v register-python-argcomplete >/dev/null; then
        eval "$(register-python-argcomplete ros2)"
        eval "$(register-python-argcomplete colcon)"
    fi
    alias ugv-rviz='rviz2 -d ~/.config/ugv/ugv.rviz'
    alias ugv-nav='rviz2 -d ~/.config/ugv/ugv_nav.rviz'
fi

# --- Local overrides (not tracked) --------------------------------------------
[[ -f ~/.zshrc.local ]] && source ~/.zshrc.local

# --- zoxide: smart cd ---------------------------------------------------------
# `cd dotf` jumps to the best-ranked visited folder matching "dotf", `cdi` picks
# one with fzf; real paths work as before. zoxide wants to be initialised last.
command -v zoxide >/dev/null && eval "$(zoxide init zsh --cmd cd)"

export LIBVIRT_DEFAULT_URI=qemu:///system
alias winup='virsh start win11 && virt-viewer --attach win11 &'
alias windown='virsh shutdown win11'
alias winview='virt-viewer --attach win11 &'
