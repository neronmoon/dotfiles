# Mac-like shell setup (from the Mac's ~/.bashrc and ~/.alias)
export HISTFILESIZE=200000
export HISTSIZE=200000
export HISTFILE=~/.bash_history
export PROMPT_COMMAND="history -a; $PROMPT_COMMAND"
export PATH="$HOME/go/bin:$HOME/.local/bin:$PATH"

alias vim='nvim'
alias dl="docker ps -l -q"
alias dps="docker ps"
alias dpa="docker ps -a"
alias di="docker images"
alias dip="docker inspect --format '{{ .NetworkSettings.IPAddress }}'"
alias dkd="docker run -d -P"
alias dki="docker run -i -t -P"
alias dex="docker exec -i -t"
dstop() { docker stop $(docker ps -a -q); }
drm() { docker rm $(docker ps -a -q); }
alias drmf='docker stop $(docker ps -a -q) && docker rm $(docker ps -a -q)'
dri() { docker rmi $(docker images -q); }
drif() { docker rmi -f $(docker images -q); }
dbu() { docker build -t=$1 .; }
dbash() { docker exec -it $(docker ps -aqf "name=$1") bash; }
alias dc="docker-compose"

gc() {
  local branch prefix
  branch=$(git rev-parse --abbrev-ref HEAD)
  if [[ $branch == master || $branch == main || $branch == HOTFIX-* ]]; then
    prefix="[HOTFIX]"
  else
    prefix="[$branch]"
  fi
  git commit -am "$prefix $*"
}

wip() {
  if [[ $# -gt 0 ]]; then
    [[ $1 == wip ]] && shift
    git add --all && gc "$@" && git push
  else
    git add --all && gc "wip" && git push
  fi
}

alias gti="git"
alias gad="git add --all"
alias gs="git status"
alias gp="git publish"
alias gco="git checkout"
alias ta="tmux attach || tmux"
alias pc="wl-copy"
alias open="xdg-open"
alias oepn="xdg-open"
alias htop="btop"
alias art="php artisan"
alias work="cd ~/Code/work"
alias ps="ps aux | grep "
alias cat="bat --paging=never --style=plain"
alias phpdbg="php -dxdebug.mode=debug -dxdebug.client_host=127.0.0.1 -dxdebug.client_port=9003 -dxdebug.start_with_request=yes "
wire() { php artisan livewire:"$@"; }
dalias() { alias | grep 'docker' | sed "s/^\([^=]*\)=\(.*\)/\1 => \2/" | sed "s/['|\']//g" | sort; }

export CLAUDE_CODE_EXPERIMENTAL_CODE_MODE=1
ulimit -n 65535 2>/dev/null
for p in "$HOME/.opencode/bin" "$HOME/.strix/bin" "$HOME/.bun/bin" "$HOME/.cargo/bin"; do
  [[ -d $p && ":$PATH:" != *":$p:"* ]] && PATH="$p:$PATH"
done
export PATH

# The user ssh-agent (setup.sh enables ssh-agent.socket); ssh adds keys on first use.
[[ -z $SSH_AUTH_SOCK && -S $XDG_RUNTIME_DIR/ssh-agent.socket ]] && export SSH_AUTH_SOCK=$XDG_RUNTIME_DIR/ssh-agent.socket

# Work hosts and API keys stay out of this public repo (setup.sh copies private/bash.sh).
[[ -r ~/.config/omarchy-private/bash.sh ]] && source ~/.config/omarchy-private/bash.sh

__auto_python_venv() {
  local venv=""
  if [[ -f $PWD/.venv/bin/activate ]]; then
    venv="$PWD/.venv"
  elif [[ -f $PWD/venv/bin/activate ]]; then
    venv="$PWD/venv"
  fi
  if [[ -n $venv ]]; then
    if [[ $VIRTUAL_ENV != "$venv" ]]; then
      if [[ -n $VIRTUAL_ENV && -n ${__AUTO_PYTHON_VENV:-} && $(type -t deactivate) == function ]]; then
        deactivate
      fi
      source "$venv/bin/activate"
      export __AUTO_PYTHON_VENV="$venv"
    fi
    return
  fi
  if [[ -n ${__AUTO_PYTHON_VENV:-} && $VIRTUAL_ENV == "$__AUTO_PYTHON_VENV" && $(type -t deactivate) == function ]]; then
    deactivate
    unset __AUTO_PYTHON_VENV
  fi
}
starship_precmd_user_func="__auto_python_venv"

# Ghostty: a new tab, split or window starts in the English layout
if [[ $TERM_PROGRAM == ghostty && $SHLVL == 1 && -n $HYPRLAND_INSTANCE_SIGNATURE ]]; then
  (hyprctl switchxkblayout all 0 >/dev/null 2>&1 &)
fi
