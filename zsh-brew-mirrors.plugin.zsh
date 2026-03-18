# zsh-brew-mirrors — manage Homebrew mirror sources
# Compatible with oh-my-zsh, zinit, zplug, and manual sourcing

# ── 1. Constants ──────────────────────────────────────────────────────────────
# Use typeset -g to ensure global scope even when sourced inside a function
# (oh-my-zsh loads plugins inside _omz_source, a function context)
(( ${+_ZBM_CONFIG_DIR} ))    || typeset -g  _ZBM_CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/zsh-brew-mirrors"
(( ${+_ZBM_CONFIG_FILE} ))   || typeset -g  _ZBM_CONFIG_FILE="$_ZBM_CONFIG_DIR/mirror"
(( ${+_ZBM_PROBE_PATH} ))    || typeset -g  _ZBM_PROBE_PATH="/api/formula.jws.json"
typeset -ga _ZBM_MIRROR_NAMES=(tuna ustc aliyun)

# ── 2. Mirror Data Tables ─────────────────────────────────────────────────────

typeset -gA _ZBM_BREW_GIT=(
  tuna   "https://mirrors.tuna.tsinghua.edu.cn/brew.git"
  ustc   "https://mirrors.ustc.edu.cn/brew.git"
  aliyun "https://mirrors.aliyun.com/homebrew/brew.git"
)

typeset -gA _ZBM_CORE_GIT=(
  tuna   "https://mirrors.tuna.tsinghua.edu.cn/homebrew-core.git"
  ustc   "https://mirrors.ustc.edu.cn/homebrew-core.git"
  aliyun "https://mirrors.aliyun.com/homebrew/homebrew-core.git"
)

typeset -gA _ZBM_BOTTLE_DOMAIN=(
  tuna   "https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles"
  ustc   "https://mirrors.ustc.edu.cn/homebrew-bottles"
  aliyun "https://mirrors.aliyun.com/homebrew/homebrew-bottles"
)

typeset -gA _ZBM_API_DOMAIN=(
  tuna   "https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles/api"
  ustc   "https://mirrors.ustc.edu.cn/homebrew-bottles/api"
  aliyun "https://mirrors.aliyun.com/homebrew/homebrew-bottles/api"
)

# ── 3. Helpers ────────────────────────────────────────────────────────────────

function _zbm_apply_mirror() {
  local name=$1
  export HOMEBREW_BREW_GIT_REMOTE="$_ZBM_BREW_GIT[$name]"
  export HOMEBREW_CORE_GIT_REMOTE="$_ZBM_CORE_GIT[$name]"
  export HOMEBREW_BOTTLE_DOMAIN="$_ZBM_BOTTLE_DOMAIN[$name]"
  export HOMEBREW_API_DOMAIN="$_ZBM_API_DOMAIN[$name]"
}

function _zbm_save_mirror() {
  local name=$1
  [[ -d "$_ZBM_CONFIG_DIR" ]] || mkdir -p "$_ZBM_CONFIG_DIR"
  echo "$name" >| "$_ZBM_CONFIG_FILE"
}

function _zbm_read_mirror() {
  [[ -f "$_ZBM_CONFIG_FILE" ]] || return 0
  local content
  content=$(<"$_ZBM_CONFIG_FILE")
  echo "${content//[[:space:]]/}"
}

function _zbm_probe_latency() {
  local api_url=$1
  local url="${api_url}${_ZBM_PROBE_PATH}"
  local result
  result=$(curl --connect-timeout 3 --max-time 5 -s -o /dev/null \
    -w "%{time_connect}" "$url" 2>/dev/null)
  if [[ $? -ne 0 || -z "$result" || "$result" == "0.000000" ]]; then
    echo "9999"
  else
    echo "$result"
  fi
}

function _zbm_check_all_latencies() {
  local tmpdir
  tmpdir=$(mktemp -d)

  # Probe all mirrors in parallel
  for name in "${_ZBM_MIRROR_NAMES[@]}"; do
    (
      local lat
      lat=$(_zbm_probe_latency "${_ZBM_API_DOMAIN[$name]}")
      echo "${name}:${lat}" > "${tmpdir}/${name}"
    ) &
  done
  wait

  # Collect results
  for name in "${_ZBM_MIRROR_NAMES[@]}"; do
    cat "${tmpdir}/${name}" 2>/dev/null || echo "${name}:9999"
  done

  rm -rf "$tmpdir"
}

# ── 4. brew-mirror Command ────────────────────────────────────────────────────

function brew-mirror() {
  local cmd=$1

  case "$cmd" in
    use)
      local name=$2
      if [[ -z "$name" ]]; then
        echo "[zsh-brew-mirrors] usage: brew-mirror use <tuna|ustc|aliyun>" >&2
        return 1
      fi
      # Validate mirror name
      local valid=0
      for m in "${_ZBM_MIRROR_NAMES[@]}"; do
        [[ "$m" == "$name" ]] && valid=1 && break
      done
      if (( !valid )); then
        echo "[zsh-brew-mirrors] unknown mirror '$name'. valid: ${_ZBM_MIRROR_NAMES[*]}" >&2
        return 1
      fi
      _zbm_apply_mirror "$name"
      _zbm_save_mirror "$name"
      echo "[zsh-brew-mirrors] switched to $name"
      ;;

    reset)
      unset HOMEBREW_BREW_GIT_REMOTE
      unset HOMEBREW_CORE_GIT_REMOTE
      unset HOMEBREW_BOTTLE_DOMAIN
      unset HOMEBREW_API_DOMAIN
      _zbm_save_mirror "official"
      echo "[zsh-brew-mirrors] reset to official Homebrew sources"
      ;;

    current)
      local saved
      saved=$(_zbm_read_mirror)
      echo "Saved mirror : ${saved:-"(none)"}"
      echo "HOMEBREW_BREW_GIT_REMOTE  = ${HOMEBREW_BREW_GIT_REMOTE:-(unset)}"
      echo "HOMEBREW_CORE_GIT_REMOTE  = ${HOMEBREW_CORE_GIT_REMOTE:-(unset)}"
      echo "HOMEBREW_BOTTLE_DOMAIN    = ${HOMEBREW_BOTTLE_DOMAIN:-(unset)}"
      echo "HOMEBREW_API_DOMAIN       = ${HOMEBREW_API_DOMAIN:-(unset)}"
      ;;

    check)
      echo "Probing mirror latencies (connect time)..."
      local results
      results=$(_zbm_check_all_latencies)
      echo ""
      printf "%-10s  %s\n" "Mirror" "Latency (s)"
      printf "%-10s  %s\n" "------" "-----------"
      while IFS=: read -r name latency; do
        if [[ "$latency" == "9999" ]]; then
          printf "%-10s  %s\n" "$name" "unreachable"
        else
          printf "%-10s  %s\n" "$name" "$latency"
        fi
      done <<< "$results"
      ;;

    auto)
      echo "Probing mirror latencies..."
      local results
      results=$(_zbm_check_all_latencies)

      local best_name="" best_int=9999999999
      while IFS=: read -r name latency; do
        # Convert float to integer for comparison: strip dot
        # e.g. "0.045266" -> "0045266", "9999" -> "9999"
        local lat_int="${latency:gs/./}"
        if (( lat_int < best_int )); then
          best_int=$lat_int
          best_name=$name
        fi
      done <<< "$results"

      if [[ -z "$best_name" || "$best_int" -ge 9999 ]]; then
        echo "[zsh-brew-mirrors] all mirrors unreachable; no change made" >&2
        return 1
      fi

      echo "[zsh-brew-mirrors] fastest mirror: $best_name"
      brew-mirror use "$best_name"
      ;;

    help|"")
      cat <<'EOF'
Usage: brew-mirror <subcommand> [args]

Subcommands:
  use <tuna|ustc|aliyun>  Switch to a specific mirror and persist the choice
  reset                   Restore official Homebrew sources
  current                 Show current mirror and active env vars
  check                   Probe and display latency for all mirrors
  auto                    Probe mirrors and switch to the fastest one
  help                    Show this help message

Config file: ~/.config/zsh-brew-mirrors/mirror
EOF
      ;;

    *)
      echo "[zsh-brew-mirrors] unknown subcommand '$cmd'. Run 'brew-mirror help'." >&2
      return 1
      ;;
  esac
}

# ── 5. Tab Completion ─────────────────────────────────────────────────────────

function _brew-mirror() {
  local state
  local -a subcommands mirror_names

  subcommands=(
    'use:switch to a named mirror'
    'reset:restore official Homebrew sources'
    'current:show active mirror and env vars'
    'check:probe latency for all mirrors'
    'auto:probe and switch to the fastest mirror'
    'help:show usage information'
  )
  mirror_names=(tuna ustc aliyun)

  _arguments -C \
    '1:subcommand:->subcmd' \
    '2:mirror:->mirror' \
    && return 0

  case "$state" in
    subcmd)
      _describe 'subcommand' subcommands
      ;;
    mirror)
      if [[ "${words[2]}" == "use" ]]; then
        _describe 'mirror' mirror_names
      fi
      ;;
  esac
}

compdef _brew-mirror brew-mirror

# ── 6. Plugin Load Hook ───────────────────────────────────────────────────────

() {
  local _saved
  _saved=$(_zbm_read_mirror)
  case "$_saved" in
    tuna|ustc|aliyun) _zbm_apply_mirror "$_saved" ;;
    official|"")      ;;
    *) echo "[zsh-brew-mirrors] unknown mirror '$_saved' in config, ignoring" >&2 ;;
  esac
}

# ── 7. Optional Startup Auto-Switch ──────────────────────────────────────────

if zstyle -t ':omz:plugins:zsh-brew-mirrors' auto-on-startup 2>/dev/null; then
  brew-mirror auto
fi
