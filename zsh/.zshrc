# --- PATH & Homebrew (keep this at the top) ---
typeset -U path PATH                                # unique PATH entries, safe to re-source
eval "$(/opt/homebrew/bin/brew shellenv)"           # sets HOMEBREW_PREFIX, adds brew to PATH
path=("$HOME/.local/bin" $path)

# --- History ---
HISTFILE=~/.zsh_history
HISTSIZE=50000
SAVEHIST=50000
setopt SHARE_HISTORY            # share across sessions (implies incremental append)
setopt EXTENDED_HISTORY         # store timestamp and duration for each command
setopt HIST_IGNORE_ALL_DUPS
setopt HIST_IGNORE_SPACE
setopt HIST_REDUCE_BLANKS       # trim extra whitespace before saving
setopt HIST_VERIFY              # `!!` / `!$` expand into the buffer before running

# --- Shell behavior ---
setopt AUTO_CD
setopt INTERACTIVE_COMMENTS

# --- Environment ---
export EDITOR=nvim

# --- General aliases ---
alias v='$EDITOR'
alias ls='ls -G'
alias ll='ls -lAh'
alias la='ls -A'

# --- Completion ---
fpath=("$HOMEBREW_PREFIX/share/zsh-completions" $fpath)
autoload -Uz compinit && compinit
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
zstyle ':completion:*' menu select

# --- Prompt (custom, Pure-style with async git) ---
# dir [branch*] [⇣⇡] $   -> `$` turns red if the last command failed
# Right side shows duration for commands that took 5s+; user@host only over SSH.
autoload -Uz add-zsh-hook
setopt PROMPT_SUBST

typeset -g  _git_info=''
typeset -g  _git_fd=''
typeset -gi _cmd_start=-1

# git worker (runs in a background subshell)
_git_worker() {
  local branch dirty='' arrows='' counts ahead behind
  branch=$(git symbolic-ref --short HEAD 2>/dev/null \
        || git rev-parse --short HEAD 2>/dev/null) || return
  [[ -n $(git status --porcelain --ignore-submodules -unormal 2>/dev/null | head -n1) ]] && dirty='*'
  counts=$(git rev-list --left-right --count HEAD...@{upstream} 2>/dev/null)
  if [[ -n $counts ]]; then
    ahead=${counts%%[[:space:]]*}
    behind=${counts##*[[:space:]]}
    (( behind > 0 )) && arrows+='⇣'
    (( ahead  > 0 )) && arrows+='⇡'
  fi
  print -r -- "${branch}"$'\t'"${dirty}"$'\t'"${arrows}"
}

# async plumbing
_git_async_start() {
  if [[ -n $_git_fd ]]; then          # cancel any in-flight job
    zle -F $_git_fd 2>/dev/null
    exec {_git_fd}<&-
    _git_fd=''
  fi
  exec {_git_fd}< <(_git_worker)
  zle -F $_git_fd _git_async_done
}

_git_async_done() {
  local fd=$1 line new=''
  IFS= read -r -u $fd line
  zle -F $fd
  exec {fd}<&-
  _git_fd=''

  if [[ -n $line ]]; then
    local -a p=("${(@ps:\t:)line}")
    new=" %F{242}${p[1]//\%/%%}%f"
    [[ -n ${p[2]} ]] && new+="%F{242}${p[2]}%f"
    [[ -n ${p[3]} ]] && new+=" %F{cyan}${p[3]}%f"
  fi

  if [[ $new != $_git_info ]]; then
    _git_info=$new
    zle && zle reset-prompt
  fi
}

# hooks
_prompt_preexec() { _cmd_start=$SECONDS }

_prompt_precmd() {
  RPROMPT=''
  if (( _cmd_start >= 0 )); then
    local e=$(( SECONDS - _cmd_start )) s=''
    _cmd_start=-1
    if (( e >= 5 )); then
      (( e >= 3600 )) && s+="$(( e / 3600 ))h"
      (( e >= 60 ))   && s+="$(( e % 3600 / 60 ))m"
      s+="$(( e % 60 ))s"
      RPROMPT="%F{yellow}${s}%f"
    fi
  fi
  _git_async_start
}

_prompt_chpwd() { _git_info='' }      # don't show the old repo's info in a new dir

add-zsh-hook preexec _prompt_preexec
add-zsh-hook precmd  _prompt_precmd
add-zsh-hook chpwd   _prompt_chpwd

# user@host only over SSH (set once at shell start, so no braces inside ${...:+...})
[[ -n $SSH_CONNECTION ]] && _prompt_host='%F{242}%n@%m%f ' || _prompt_host=''

PROMPT='${_prompt_host}%F{green}%1~%f${_git_info} %(?.\$.%F{red}\$%f) '

# --- Tools ---
eval "$(zoxide init zsh)"
source <(fzf --zsh)

# --- Aliases: git ---
# status / diff / log
alias gst='git status -sb'
alias gd='git diff'
alias gds='git diff --staged'
alias glog='git log --oneline --decorate --graph'
alias gloga='git log --oneline --decorate --graph --all'
# branches
alias gb='git branch'
alias gbd='git branch -d'
alias gsw='git switch'
alias gswc='git switch -c'
alias gco='git checkout'
alias gcb='git checkout -b'
alias grs='git restore'
alias grss='git restore --staged'
# add / commit
alias ga='git add'
alias gaa='git add --all'
alias gc='git commit -v'
alias gcmsg='git commit -m'
alias gca='git commit -v --amend'
alias gcan='git commit -v --amend --no-edit'
alias gundo='git reset --soft HEAD~1'
# remote
alias gf='git fetch --all --prune'
alias gl='git pull --ff-only'
alias gp='git push'
alias gpf='git push --force-with-lease'
alias grb='git rebase'
# stash
alias gsta='git stash push'
alias gstp='git stash pop'
alias gstl='git stash list'

# --- Plugins (Homebrew) ---
# Keep this last so autosuggestions can wrap widgets defined above.
source "$HOMEBREW_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
