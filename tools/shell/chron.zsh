#  ChronAda shell helper for zsh scripts (source this file).
typeset -g CHRON_LOG_BIN="${CHRON_LOG_BIN:-$(command -v chron-log 2>/dev/null || echo ./tools/bin/chron-log)}"
typeset -g CHRON_LOG_DIR="${CHRON_LOG_DIR:-logs}"
typeset -g CHRON_LOG_PREFIX="${CHRON_LOG_PREFIX:-shell}"
typeset -g CHRON_LOG_LOGGER="${CHRON_LOG_LOGGER:-Shell}"

_chron_emit() {
   local lvl="$1"
   shift
   "$CHRON_LOG_BIN" "$lvl" --dir "$CHRON_LOG_DIR" --prefix "$CHRON_LOG_PREFIX" --logger "$CHRON_LOG_LOGGER" "$@"
}

chron_debug()    { _chron_emit debug "$@"; }
chron_info()     { _chron_emit info "$@"; }
chron_warn()     { _chron_emit warn "$@"; }
chron_error()    { _chron_emit error "$@"; }
chron_critical() { _chron_emit critical "$@"; }
