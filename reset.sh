#!/bin/bash

set -euo pipefail

DATA_DIR="data"
OUT_DIR="results"
LOGS_DIR="logs"
KEEP_RAW=0

usage() {
  cat <<'EOF' >&2
Usage: ./reset.sh [-h] [-k] [-d DATA_DIR] [-o OUT_DIR] [-l LOGS_DIR]
  -h          Show this help message
  -k          Keep data/raw files (only clean data/clean, results, and logs)
  -d DIR      Data directory (default: data)
  -o DIR      Output directory (default: results)
  -l DIR      Logs directory (default: logs)
EOF
}

log() {
  printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"
}

die() {
  log "ERROR: $*" >&2
  exit 1
}

while getopts ":hkd:o:l:" opt; do
  case "$opt" in
    h)
      usage
      exit 0
      ;;
    k)
      KEEP_RAW=1
      ;;
    d)
      DATA_DIR="$OPTARG"
      ;;
    o)
      OUT_DIR="$OPTARG"
      ;;
    l)
      LOGS_DIR="$OPTARG"
      ;;
    \?)
      usage
      die "Invalid option: -$OPTARG"
      ;;
    :)
      usage
      die "Option -$OPTARG requires an argument"
      ;;
  esac
done

clean_dir() {
  local dir="$1"
  if [[ ! -d "$dir" ]]; then
    return 0
  fi

  # Ensure read-only files (e.g. chmod 444 from verify_checksum) can be removed
  chmod -R u+w "$dir" 2>/dev/null || true
  find "$dir" -mindepth 1 ! -name '.gitkeep' -exec rm -rf {} +
  log "Cleaned $dir (preserved .gitkeep)."
}

main() {
  if [[ "$KEEP_RAW" -eq 0 ]]; then
    clean_dir "$DATA_DIR/raw"
  else
    log "Keeping $DATA_DIR/raw (-k enabled)."
  fi

  clean_dir "$DATA_DIR/clean"
  clean_dir "$OUT_DIR"
  clean_dir "$LOGS_DIR"

  log "Reset complete."
}

main "$@"
