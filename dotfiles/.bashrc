# Bash config file
# Includes the base configuration for my shell
# While I mainly use ZSH this file will contain the base configuration
# I want to have for both shells. Zsh will source this and expand it with
# zsh-only features.
# Author: Ricardo Madriz
#
# shellcheck disable=SC2033

# Exports ----------------------------------------------------------- {{{
function path_ladd() {
  # Takes 1 argument and adds it to the beginning of the PATH
  if [ -d "$1" ] && [[ ":$PATH:" != *":$1:"* ]]; then
    PATH="$1${PATH:+":$PATH"}"
  fi
}

function path_radd() {
  # Takes 1 argument and adds it to the end of the PATH
  if [ -d "$1" ] && [[ ":$PATH:" != *":$1:"* ]]; then
    PATH="${PATH:+"$PATH:"}$1"
  fi
}

function include() {
  # shellcheck disable=SC1090
  [[ -f "$1" ]] && source "$1"
}

# Sensitive information (shared across shells)
_include_sensitive="$XDG_CONFIG_HOME/shell/sensitive.sh"
if [ -f "$_include_sensitive" ]; then
  include "$_include_sensitive"
  alias sensitive="$EDITOR $_include_sensitive"
fi
unset _include_sensitive

function clip-copy() {
  printf '\033]52;c;%s\a' "$(base64 | tr -d '\n')" > /dev/tty
}

function clip-paste() (
  saved=$(stty -g < /dev/tty)
  trap 'stty "$saved" < /dev/tty' EXIT
  trap 'exit 130' INT
  stty -echo -icanon < /dev/tty
  printf '\033]52;c;?\033\\' > /dev/tty
  IFS= read -r -d '\' -t 30 reply < /dev/tty
  if [[ "$reply" != *52\;* ]]; then
    echo "clip-paste: no clipboard reply from the terminal" >&2
    exit 1
  fi
  reply=${reply%$'\033'}
  printf '%s' "${reply##*;}" | base64 -d
)

export SHELL=bash
export PAGER="less"
export LESS='FRSX~' #: Global less options
## History file configuration
if [ -n "$BASH_VERSION" ]; then
  export HISTFILE="$HOME/.bash_history"
  export HISTSIZE=50000
  export HISTFILESIZE=10000
fi

#: colored GCC warnings and errors (for when we install from source)
export GCC_COLORS='error=01;31:warning=01;35:note=01;36:caret=01;32:locus=01:quote=01'

# XDG Base directory
export XDG_CONFIG_HOME=$HOME/.config
export XDG_CACHE_HOME=$HOME/.cache
export XDG_DATA_HOME=$HOME/.local/share

DISTRO=$(grep '^ID' /etc/os-release | cut -d '=' -f 2 | head -n1)
if [[ $DISTRO = "pop" ]];then
  DISTRO=ubuntu
fi
export DISTRO

export REPOS_FOLDER="$HOME/src"
export DOCS_FOLDER="$XDG_CONFIG_HOME/docs"
export FORTUNES_FOLDER="$XDG_CONFIG_HOME/fortunes"
export DOTFILES="$HOME/dotfiles"
export DARK_THEME="dracula"
export LIGHT_THEME="rose-pine-dawn"

CARGO_BINS="$HOME/.cargo/bin"
if [ -d "$CARGO_BINS" ]; then
  path_ladd "$CARGO_BINS"
fi

COMPOSER_BINS="$HOME/.config/composer/vendor/bin"
if [ -d "$COMPOSER_BINS" ]; then
  path_ladd "$COMPOSER_BINS"
fi

export ANDROID_SDK_ROOT="$HOME/.config/Android/Sdk"
export ANDROID_HOME=$ANDROID_SDK_ROOT
if [ -d "$ANDROID_SDK_ROOT" ]; then
  path_ladd "$ANDROID_SDK_ROOT/platform-tools"
  path_ladd "$ANDROID_SDK_ROOT/emulator"
  path_ladd "$ANDROID_SDK_ROOT/cmdline-tools/latest/bin"
fi

LOCAL_BINS="$HOME/.local/bin"
if [ -d "$LOCAL_BINS" ]; then
  path_ladd "$LOCAL_BINS"
fi

LMSTUDIO_BINS="$HOME/.lmstudio/bin"
if [ -d "$LMSTUDIO_BINS" ]; then
  path_ladd "$LMSTUDIO_BINS"
fi

# EXPORT THE FINAL, MODIFIED PATH
export PATH

#: Setup mise
if [ -x "$(command -v mise)" ] && [ -n "$BASH_VERSION" ]; then
  eval "$(~/.local/bin/mise activate bash)"
fi

if [ -x "$(command -v nvim)" ]; then
  export EDITOR=nvim
  export VISUAL=nvim
  export MANPAGER='nvim +Man!' #: Use nvim as pager for man pages
else
  export EDITOR=vim
  export VISUAL=vim
fi

[[ -x "$(command -v vivid)" ]] && export LS_COLORS="$(vivid generate dracula)"

if [ -x "$(command -v zoxide)" ]; then
  if [ -n "$BASH_VERSION" ]; then
    eval "$(zoxide init --cmd cd bash)"
  fi
fi

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

function bold() {
  echo -e "${BOLD}$*${NC}"
}
function red() {
  echo -e "${RED}$*${NC}"
}
function cyan() {
  echo -e "${CYAN}$*${NC}"
}
function green() {
  echo -e "${GREEN}$*${NC}"
}
function yellow() {
  echo -e "${YELLOW}$*${NC}"
}

# If on arch linux, setup the SSH_AUTH_SOCK and run ssh-add
if [ "$DISTRO" = "arch" ]; then
  export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/ssh-agent.socket"
  ssh-add >/dev/null 2>&1
fi

#: Fix flameshot on wayland
if [ "$DISTRO" = "arch" ]; then
  export QT_QPA_PLATFORM=xcb
fi

export DEFAULT_PYTHON_VENV_DIR=.venv

# }}}
# Functions --------------------------------------------------------- {{{
function mkcd() { #: Combine mkdir and cd
  mkdir -p "$@" && cd "$_" || return 1
}

# credits: Evan Hahn -- https://evanhahn.com/scripts-i-wrote-that-i-use-all-the-time/
function tmpd () {
  cd "$(mktemp -d)"
  chmod -R 0700 .
  if [[ $# -eq 1 ]]; then
    \mkdir -p "$1"
    cd "$1"
    chmod -R 0700 .
  fi
}

function sandd () { #: Create and enter ~/src/local-sandbox/<project>
  if [[ $# -ne 1 || -z "$1" || "$1" == */* || "$1" == "." || "$1" == ".." ]]; then
    echo "usage: sandd <project-name> (single folder name, no slashes)" >&2
    return 1
  fi
  local dir="$HOME/src/local-sandbox/$1"
  \mkdir -p "$dir" && cd "$dir"
}

# ---------------------------------------------------------------------------
#  dc – Docker Compose shorthand wrapper
# ---------------------------------------------------------------------------
function dc() {
  declare -A cmd_map=(
    [b]=build
    [u]=up
    [x]=exec
    [r]=run
    [l]=logs
    [d]=down
    [rs]=restart
  )
  declare -A default_flags=(
    [down]="--remove-orphans"
    [logs]="--follow"
    [run]="--rm"
  )

  if (( $# == 0 )); then
    cat <<'HELP'
dc – Docker Compose shorthand

Usage: dc <cmd> [args …]

Shortcuts                         Full form
  b  | build   ................   docker compose build
  u  | up      ................   docker compose up
  x  | exec    ................   docker compose exec
  r  | run     ................   docker compose run
  l  | logs    ................   docker compose logs
  d  | down    ................   docker compose down
  rs | restart ................   docker compose restart

Anything else is forwarded verbatim to `docker compose`.
HELP
    return 0
  fi

  local subcmd="$1"; shift
  subcmd="${cmd_map[$subcmd]:-$subcmd}"

  docker --log-level error compose "$subcmd" ${default_flags[$subcmd]:+${default_flags[$subcmd]}} "$@"
}

if [ -n "$BASH_VERSION" ]; then
  # ---------------------------------------------------------------------------
  #  Bash completion for dc
  # ---------------------------------------------------------------------------
  _dc() {
    local cur words cword
    _init_completion || return

    declare -A cmd_map=(
      [b]=build [u]=up [x]=exec [r]=run
      [l]=logs  [d]=down [rs]=restart
    )

    # Multi-service commands: complete services at every position
    declare -A multi_svc=(
      [build]=1 [up]=1 [logs]=1 [restart]=1 [down]=1
    )
    # Single-service commands: complete a service only once, then fall back
    declare -A single_svc=( [exec]=1 [run]=1 )

    # ── Position 1: complete the subcommand / alias ─────────────────────────
    if (( cword == 1 )); then
      local -a cmds=( b build u up x exec r run l logs d down rs restart )
      COMPREPLY=( $(compgen -W "${cmds[*]}" -- "$cur") )
      return
    fi

    # ── Position 2+: contextual completion ──────────────────────────────────
    local subcmd="${words[1]}"
    local resolved="${cmd_map[$subcmd]:-$subcmd}"

    local want_services=0
    if [[ -n "${multi_svc[$resolved]}" ]]; then
      want_services=1
    elif [[ -n "${single_svc[$resolved]}" ]] && (( cword == 2 )); then
      want_services=1
    fi

    if (( want_services )); then
      local services
      services="$(docker compose config --services 2>/dev/null)"
      COMPREPLY=( $(compgen -W "$services" -- "$cur") )
    else
      # exec/run past the service name → fall back to file completion
      _filedir
    fi
  }

  complete -F _dc dc
fi

function sa() { #: Search aliases
  alias | grep "${*}"
}

function ignore() { #: Generate a gitignore file
  curl -L -s "https://gitignore.io/api/$*"
}

function wttr() { #: Check the weather
  if [[ $# -ge 1 ]]; then
    curl "wttr.in/$1?format=1"
    return
  fi
  curl "wttr.in/${WTTR_DEFAULT_CITY:"?0"}?format=1"
}

function exclude() {
  if [ ${#} -ne 1 ]; then
    red "Missing expression"
    bold "Usage: $0 <expression>"
    return 1
  fi

  if [ -f .git/info/exclude ]; then
    echo "$1" >>.git/info/exclude
    return
  fi
  # if .git is a file, we're in a submodule
  if [ -f .git ]; then
    echo "$1" >>"$(dirname "$(pwd)")/.git/info/exclude"
    return
  fi
  red "Not a git repository"
  return 1
}

function rndpw() {
  tr </dev/urandom -dc 'A-Za-z0-9!"#$%&'\''()*+,-./:;<=>?@[\]^_`{|}~' | head -c 14
  echo
}

function repos() { #: Navigate to the repos folder
  if [ -z "$REPOS_FOLDER" ]; then
    red "REPOS_FOLDER is not set"
    return 1
  fi
  cd "$REPOS_FOLDER/$1" || return 1
}

function cloneme() { #: Clone a repo from my github
  if [[ $# -ne 1 ]]; then
    red "Need to specify a repo to clone."
    return 1
  fi

  gcl "git@github.com:richin13/$1.git"
}

function docs() { #: Serve documentation directory
  if [[ $# -lt 1 ]]; then
    bold "Available documentations:"
    ls "$DOCS_FOLDER"
  else
    pushd "$DOCS_FOLDER/$1" >/dev/null || return 1
    shift
    python -m http.server "$*"
    popd >/dev/null || return 1
  fi
}

function despace() {
  local in="$*"
  if [ -z "$in" ]; then
    while read -r in; do
      mv "$in" "$(printf "%s" "$in" | tr -s ' ' '_')"
    done
  else
    for filename in $in; do
      mv "$filename" "$(printf "%s" "$filename" | tr -s ' ' '_')"
    done
  fi
}

function bsfd() { #: Base64 Decode a string
  if [[ $# -lt 1 ]]; then
    red "Please specify the string to decode using base64 -d"
    return 1
  fi

  echo "$1" | base64 -d
}

function bsfe() { #: Base64 Encode a string
  if [[ $# -lt 1 ]]; then
    red "Please specify the string to encode using base64"
    return 1
  fi

  echo "$1" | base64
}

function wnip() { #: Open what's new in python web page
  xdg-open "https://docs.python.org/3/whatsnew/$1.html"
}

function dmp3() { #: Download a yt as mp3
  yt-dlp -x --audio-format mp3 --audio-quality 0 --embed-metadata "$@"
}

function d() {
  if [[ -n $1 ]]; then
    cd "-$1" || return 1
  else
    dirs -v | head -n 10
  fi
}

function va() { #: Create a virtualenv
  local venv_name=$DEFAULT_PYTHON_VENV_DIR
  if [ ${#} -eq 1 ]; then
    venv_name=$1
  fi

  if [[ -d $venv_name ]]; then
    if [[ -z "$VIRTUAL_ENV" ]]; then
      yellow "Virtualenv exists but it's not activated"
    else
      yellow "Virtualenv already activated"
    fi
    return 1
  fi

  python -m venv "$venv_name"

  # shellcheck disable=SC1091
  source "$venv_name/bin/activate"
}
function vd() {
  local venv_name=$DEFAULT_PYTHON_VENV_DIR
  if [ ${#} -eq 1 ]; then
    venv_name=$1
  fi

  [[ -n "$VIRTUAL_ENV" ]] && deactivate

  [[ -d $venv_name ]] &&
    rm -rf "$venv_name" >/dev/null &&
    green "Deleted ./$venv_name/"
}

function pyclean() {
  find "${@:-.}" -type f -name "*.py[co]" -delete
  find "${@:-.}" -type d -name "__pycache__" -delete
  find "${@:-.}" -depth -type d -name ".mypy_cache" -exec sh -c 'rm -r $1' shell {} \;
  find "${@:-.}" -depth -type d -name ".pytest_cache" -exec sh -c 'rm -r $1' shell {} \;
  find "${@:-.}" -depth -type d -name ".ruff_cache" -exec sh -c 'rm -r $1' shell {} \;
  find "${@:-.}" -depth -type d -name ".tox" -exec sh -c 'rm -r $1' shell {} \;
}

function ,,() { #: Go to the root of the git repository
  if [ "$(git rev-parse --is-inside-work-tree 2>/dev/null)" ]; then
    cd "$(git rev-parse --show-toplevel)" || return 1
  else
    echo "'$PWD' is not inside a git repository"
    return 1
  fi
}

function gccd() { #: Clone and cd into a repo
  command git clone --recurse-submodules "$@"
  local lastarg=$_
  [[ -d $lastarg ]] && cd "$lastarg" && return
  lastarg=${lastarg##*/}
  cd "${lastarg%.git}" || return 1
}

function printcolors() {
  curl -s https://gist.githubusercontent.com/HaleTom/89ffe32783f89f403bba96bd7bcd1263/raw/e50a28ec54188d2413518788de6c6367ffcea4f7/print256colours.sh | bash
}

# Ubuntu-only functions
if [ "$DISTRO" = "ubuntu" ]; then
  function upgrade() { #: Do a full system upgrade
    sudo apt update
    sudo apt upgrade -y
    sudo apt autoremove -y
    sudo snap refresh
    pushd . >/dev/null
    cd ~/dotfiles || return 1
    #: check if repo is clean
    if ! git diff-index --quiet HEAD --; then
      red "Dotfiles repo is dirty, please update manually"
    else
      git pull --rebase
    fi
    popd >/dev/null || return 1
    mise upgrade -y
    mise install --force neovim@nightly
    nvim -c 'PackUpdate'
    uv self update
  }
fi

function relwords() { #: Fetch related words from relatedwords.org
  local url="https://relatedwords.org/api/related?"
  local term=$1
  echo "$term"
  curl -s "$url" -G --data-urlencode "term=$term" | jq -r '.[] | .word'
}

function restart-plasma() { #: Restart plasma
  kquitapp5 plasmashell && kstart5 plasmashell
}

function p() { #: Runs a python REPL (on batteries, if installed)
  if [ -x "$(command -v ipython)" ]; then
    ipython --no-confirm-exit
  elif [ -x "$(command -v bpython)" ]; then
    bpython
  else
    python
  fi
}

function install-language-servers() {
  if [ "$DISTRO" = "ubuntu" ]; then
    # https://rust-analyzer.github.io/manual.html#rust-analyzer-language-server-binary
    echo "Installing rust-analyzer"
    curl -sL https://github.com/rust-lang/rust-analyzer/releases/latest/download/rust-analyzer-x86_64-unknown-linux-gnu.gz |
      gunzip -c - >~/.local/bin/rust-analyzer &&
      chmod +x ~/.local/bin/rust-analyzer
  fi
}

function comp-openai() {
  local user_prompt="$1"
  local system_prompt="${2:-You are a helpful assistant}"
  local model="${OPENAI_MODEL:-"gpt-4.1"}"
  local base_url="${OPENAI_BASE_URL:-https://api.openai.com/v1}"
  local api_key="${OPENAI_API_KEY:-}"

  if [[ -z "$user_prompt" ]]; then
    echo "Usage: openai \"user prompt\" [\"system prompt\"]"
    return 1
  fi
  req_body=$(jq -n \
    --arg model "$model" \
    --arg system_prompt "$system_prompt" \
    --arg user_prompt "$user_prompt" \
    '{
      model: $model,
      messages: [
        {role: "system", content: $system_prompt},
        {role: "user", content: $user_prompt}
      ]
    }')
  curl -s "$base_url/chat/completions" \
    -H "Authorization: Bearer $api_key" \
    -H "Content-Type: application/json" \
    -d "$req_body" | jq -r '.choices[0].message.content'
}

function comp-gemini() {
  # https://ai.google.dev/gemini-api/docs/openai#rest
  OPENAI_MODEL=gemini-2.5-flash-lite-preview-06-17 \
    OPENAI_BASE_URL=https://generativelanguage.googleapis.com/v1beta/openai \
    OPENAI_API_KEY=$GEMINI_API_KEY \
    openai "$1" "$2"
}

rgq() {
    local tmpfile="/tmp/rg-vim-$$.out"
    rg --vimgrep "$@" > "$tmpfile"
    if [[ -s "$tmpfile" ]]; then
        nvim -q "$tmpfile"
    else
        echo "No matches found."
    fi
    rm "$tmpfile"
}

cf() { #: Copy the contents of a file to the clipboard
  if [[ $# -ne 1 ]]; then
    red "Please specify a file to copy"
    return 1
  fi

  if [ -f "$1" ]; then
    readlink -f "$1" | clip-copy
  else
    red "'$1' is not a file"
    return 1
  fi
}
alias pf='cp "$(clip-paste)" .'

function cc() {
  local model="${ANTHROPIC_DEFAULT_SONNET_MODEL:+${ANTHROPIC_DEFAULT_SONNET_MODEL}[1m]}"
  model="${model:-sonnet}"
  local skip_permissions=false
  local args=()

  if [[ $# -gt 0 && "$1" != -* ]]; then
    if   [[ "opus"   == "$1"* ]]; then model="${ANTHROPIC_DEFAULT_OPUS_MODEL:+${ANTHROPIC_DEFAULT_OPUS_MODEL}[1m]}"; model="${model:-opus}";     shift
    elif [[ "sonnet" == "$1"* ]]; then model="${ANTHROPIC_DEFAULT_SONNET_MODEL:+${ANTHROPIC_DEFAULT_SONNET_MODEL}[1m]}"; model="${model:-sonnet}"; shift
    elif [[ "haiku"  == "$1"* ]]; then model="${ANTHROPIC_DEFAULT_HAIKU_MODEL:-haiku}";  shift
    fi
  fi

  for arg in "$@"; do
    if [[ "$arg" == "yolo" ]]; then
      skip_permissions=true
    else
      args+=("$arg")
    fi
  done

  local cmd=(claude --model="$model")
  $skip_permissions && cmd+=(--dangerously-skip-permissions)
  cmd+=("${args[@]}")

  export AWS_PROFILE=default
  export CLAUDE_CODE_NO_FLICKER=1
  "${cmd[@]}"
}

function cx() {
  local model="us.openai.gpt-6.2-sol"
  local yolo=false
  local cmd

  if (( $# > 2 )); then
    printf 'Usage: cx [a|s|t|l] [yolo]\n' >&2
    return 2
  fi

  case "${1:-s}" in
    a|astra) model="us.openai.gpt-6.2-astra" ;;
    s|sol)   model="us.openai.gpt-6.2-sol" ;;
    t|terra) model="us.openai.gpt-6.1-terra" ;;
    l|luna)  model="us.openai.gpt-6-luna" ;;
    yolo)    yolo=true ;;
    *)
      printf 'Invalid model: %s\nUsage: cx [a|s|t|l] [yolo]\n' "$1" >&2
      return 2
      ;;
  esac

  if (( $# == 2 )); then
    if [[ "$2" != "yolo" ]]; then
      printf 'Invalid argument: %s; expected yolo\n' "$2" >&2
      return 2
    fi
    yolo=true
  fi

  cmd=(codex --model="$model")
  $yolo && cmd+=(--dangerously-bypass-approvals-and-sandbox)

  AWS_PROFILE=${AWS_PROFILE_AI:-default} "${cmd[@]}"
}

function pi() { #: run pi with the default AWS profile, ignoring per-project AWS_PROFILE (e.g. mise.toml); drops forced Bedrock cache points, which Amazon Ergo rejects
  env -u AWS_BEDROCK_FORCE_CACHE AWS_PROFILE=default pi "$@"
}

eg() { #: env | grep with a pattern, ignoring case and showing results in color
  local pattern="${1:?usage: envg <pattern>}"
  local results
  results=$(
    env \
      | awk -F= -v pat="$pattern" 'tolower($1) ~ tolower(pat)' \
      | sort
  )
  if [[ -z "$results" ]]; then
    echo "envg: no matches for '$pattern'" >&2
    return 1
  fi
  echo "$results" | grep -i --color=always "$pattern"
}

whoport() {
  local port="${1:?usage: whoport <port>}"
  local sock container
  sock=$(ss -H -ltnup "sport = :$port" 2>/dev/null)
  container=$(docker ps --filter "publish=$port" --format '{{.Names}} ({{.Image}}, {{.ID}})' 2>/dev/null)

  [[ -n "$sock" ]] && echo "$sock"
  [[ -n "$container" ]] && echo "docker container: $container"
  [[ -z "$sock" && -z "$container" ]] && echo "nothing listening on port $port" >&2
  return 0
}

# }}}
# Aliases ----------------------------------------------------------- {{{
#: General aliases
alias cat!="/usr/bin/cat"
alias cp!="/usr/bin/cp -f"
alias cp="cp -iv"
alias cpwd="pwd | clip-copy" #: Copy the current working directory to the clipboard
alias ff="grep -rnw . -e"
alias fixm="autorandr --change"
alias jk="fc -e -" #: Execute the previous command
alias l!="/usr/bin/ls"
alias lsa='ls -lah'
alias l='ls -lah'
alias ll='ls -lh'
alias la='ls -lAh'
alias m="make"
alias mkdir="mkdir -pv"
alias mv="mv -iv"
alias o=xdg-open
alias ppwd="cd \`clip-paste\`" #: cd to the directory in the clipboard
alias rf="rm -rf"
alias rm!="/usr/bin/rm -rf"
alias rm="rm -Iv"
alias servedir="python -m http.server"
alias srm="shred -n 100 -z -u" #: Securely delete a file
alias tks="tmux kill-server"
alias tree="lsd --tree -I __pycache__ -I .venv -I node_modules -I .git"
alias tree1="tree --depth=1"
alias zzz="systemctl suspend"
alias vplug="cd ~/.config/nvim/pack/packager/start"
alias gor="go run *.go"
alias gog="go get -v"

if [ -n "$BASH_VERSION" ]; then
  alias ..="cd .." #: No auto_cd in bash :(
  alias ...="cd ../.."
  alias ....="cd ../../.."
  alias .....="cd ../../../.."
  alias ......="cd ../../../../.."
else
  alias -g ...='../..'
  alias -g ....='../../..'
  alias -g .....='../../../..'
  alias -g ......='../../../../..'
fi

if [ -x "$(command -v mise)" ]; then
  [[ -x "$(mise -q --silent which nvim)" ]] && alias vim="nvim"
  [[ -x "$(mise -q --silent which bat)" ]] && alias cat="bat --style='numbers,changes'"
  [[ -x "$(mise -q --silent which lsd)" ]] && alias ls="lsd"
  [[ -x "$(mise -q --silent which rg)" ]] || alias rg="red 'rg is not installed' && grep -rnw . -e"
  [[ -x "$(mise -q --silent which fd)" ]] || alias fd="red 'fd is not installed' && find . -type f -iname"
fi

#: Config files aliases
alias bashrc='nvim $HOME/.bashrc'
alias zshrc='nvim $HOME/.zshrc'
alias vimrc='nvim $XDG_CONFIG_HOME/nvim/init.lua'
alias tmuxconf='nvim $XDG_CONFIG_HOME/tmux/tmux.conf'

if [ -z "$DOTFILES" ] && [ -d "$DOTFILES" ]; then
  alias dotfiles='cd $DOTFILES'
fi

#: Arch Linux-only aliases
if [ "$DISTRO" = "arch" ]; then
  alias pacss="pacman -Ss"
  alias pacs="sudo pacman -S --noconfirm --needed"
  alias pacsy="sudo pacman -Sy"
  alias pacsu="sudo pacman -Syu"
  alias pacsu!="sudo pacman -Syyu"
  alias pacrs="sudo pacman -Rs"
  alias pkg="makepkg -cris"
fi

#: Ubuntu-only aliases
if [ -x "$(command -v apt)" ]; then
  alias apti="sudo apt install -y"
  alias apts="apt search"
  alias aptu="sudo apt remove -y"
  alias aptup="sudo apt update && sudo apt upgrade -y && sudo apt autoremove -y"
  alias aptar="sudo apt autoremove -y"
fi

#: Python aliases
alias py="python"
alias pipi="pip install"
alias pipu="pip uninstall -y"
alias pipf="pip freeze"
alias django="python manage.py"
alias rr="ruff rule"
alias uva="uv add"
alias uvad="uv add --dev"
alias uvu="uv remove"
alias uvr="uv run"
alias uvs="uv sync"

#: Js aliases
alias npx="npx -y"

#: Git aliases
alias g="git"
alias ga="git add"
alias gaa="git add --all"
alias gapa="git add --patch"
alias gb="git branch"
alias gba="git branch --all"
alias gbd="git branch --delete"
alias gbD="git branch --delete --force"
alias gbd!="git branch --delete --force"
alias gco="git checkout"
alias gcf="git clean -fd"
alias gcl="git clone --recurse-submodules"
alias gcam="git commit --all --message"
alias gcmsg="git commit --message"
alias gcsmg="git commit --message"
alias gc!="git commit -v --amend --no-edit"
alias gcc!="git commit -v --amend"
alias gcnv="git commit --no-verify -m"
alias gd="git diff"
alias gd!="GIT_PAGER=less git diff"
alias gds="git diff --staged"
alias gds!="GIT_PAGER=less git diff --staged"
alias gdw="git diff --word-diff"
alias gdlc="git diff HEAD~1..HEAD"
alias gf="git fetch"
alias gfa="git fetch --all --prune"
alias glog="git log --oneline --decorate --graph"
alias gloga="git log --oneline --decorate --graph --all"
alias gm="git merge"
alias gup="git pull --rebase"
alias gp="git push"
alias gpf!="git push --force-with-lease"
alias grb="git rebase"
alias grba="git rebase --abort"
alias grbc="git rebase --continue"
alias grbi="git rebase --interactive"
alias grv="git remote --verbose"
alias gra="git remote add"
alias grrm="git remote remove"
alias grh="git reset"
alias grhh!="git reset --hard"
alias grs="git restore"
alias grss="git restore --staged"
alias gsta="git stash push"
alias gstp="git stash pop"
alias gstd="git stash drop"
alias gstl="git stash list"
alias gst="git status"
alias gsts="git status --short"
alias gsw="git switch"
alias gcb="git switch -c"
alias gcd="git switch develop"
alias gcm="git switch main 2>/dev/null || git switch master 2>/dev/null || echo 'No main or master branch found'"
# Edit modified files
alias vemd="vim \$(git status --porcelain=v2 | grep -P '\.M' | cut -d ' ' -f 9)"
alias wip='git add -A; command git rm $(git ls-files --deleted) 2> /dev/null; command git commit --no-verify --no-gpg-sign --message "--wip-- [skip ci]"'
alias unwip="git rev-list --max-count=1 --format=\"%s\" HEAD | grep -q \"\--wip--\" && git reset HEAD~1"

#: Docker aliases
alias dctx="docker context use"
alias dctxd="docker context use default"
alias xx-psql="docker compose exec db psql -U postgres"

#: Kubernetes aliases
alias k="kubectl"
alias kaf="kubectl apply -f"
alias kaf!="kubectl apply -f --force"
alias kd="kubectl describe"
alias kdp="kubectl describe pod"
alias kga="kubectl get pods --all-namespaces"

#: Mise
alias mif="mise install -f"

#: PHP / Laravel aliases
alias sail="bash vendor/bin/sail"
alias artisan="sail artisan"

# Pentesting / Bug Bounting
alias nmap="sudo nmap"
alias nmapq="nmap -T4 -F "                         #: Quick
alias nmapqp="nmap -sV -T4 -O -F --version-light " #: Quick plus
alias nmapatcp="nmap -p- -T4 -A -sC -Pn "          #: All TCP, no ping
alias nmapa!="nmap -sS -sU -T4 -A -v -Pn "         #: All TCP and UDP, no ping
alias gobusterz='gobuster dir -w /usr/share/dirbuster/wordlists/directory-list-lowercase-2.3-medium.txt -u '
# }}}
# Prompt config ----------------------------------------------------- {{{
if [ -x "$(command -v starship)" ] && [ -n "$BASH_VERSION" ]; then
  eval "$(starship init bash)"
fi

# }}}
if [ -d "$FORTUNES_FOLDER" ] && [ -x "$(command -v fortune)" ]; then
  fortune_=$(fortune -a -e "$FORTUNES_FOLDER")

  if [ -x "$(command -v cowsay)" ]; then
    cowsay "$fortune_"
  else
    echo "$fortune_"
  fi
fi
