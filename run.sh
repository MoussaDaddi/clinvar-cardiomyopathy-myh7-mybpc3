#!/bin/bash

# on active le mode strict pour eviter les erreurs et les variables non definies
set -euo pipefail

# les repertoires utilises par le script
DATA_DIR="data"
OUT_DIR="results"
TMP_FILE=""

# fonction pour supprimer le fichier temporaire a la fin du script
cleanup() {
  if [[ -n "$TMP_FILE" && -e "$TMP_FILE" ]]; then
    rm -f "$TMP_FILE"
  fi
}

# on execute cleanup si le script se termine ou si on l'interrompt
trap cleanup EXIT INT TERM

# afficher les options disponibles pour executer le script
usage() {
  cat <<'EOF' >&2
Usage: ./run.sh [-h] [-d DATA_DIR] [-o OUT_DIR]
  -h          Show this help message
  -d DIR      Data directory (default: data)
  -o DIR      Output directory (default: results)
EOF
}

log() {
  printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"
}

# Afficher une erreur et arreter le programme
die() {
  log "ERROR: $*" >&2
  exit 1
}

# Verifier si le fichier existe et qu'on peut le lire
check_file() {
  if [[ ! -r "$1" ]]; then
    die "Missing or unreadable file: $1"
  fi
}

# Recuperer les arguments passes lors de l'execution du script
while getopts ":hd:o:" opt; do
  case "$opt" in
    h)
      usage
      exit 0
      ;;
    d)
      # Changer le repertoire des donnees
      DATA_DIR="$OPTARG"
      ;;
    o)
      # Changer le repertoire des resultats
      OUT_DIR="$OPTARG"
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

# supprimer les options deja traitees pour garder les autres arguments
shift $((OPTIND - 1))


# fonction pour telecharger les fichiers depuis le serveur ClinVar
download_data() {
  local base_url="https://ftp.ncbi.nlm.nih.gov/pub/clinvar/tab_delimited"
  local raw_dir="$DATA_DIR/raw"
  local gz_file="$raw_dir/variant_summary.txt.gz"
  local md5_file="$raw_dir/variant_summary.txt.gz.md5"

  # creer le dossier raw s'il n'existe pas
  mkdir -p "$raw_dir"

  # Si les fichiers existent deja, pas besoin de les telecharger encore
  if [[ -s "$gz_file" ]]; then
    log "Raw file already exists ($gz_file); skipping download."
  else
    log "Downloading ClinVar variant_summary.txt.gz..."
    curl -fsSL "$base_url/variant_summary.txt.gz" -o "$gz_file"
  fi

  if [[ -s "$md5_file" ]]; then
    log "MD5 file already exists ($md5_file); skipping download."
  else
    log "Downloading ClinVar MD5 checksum..."
    curl -fsSL "$base_url/variant_summary.txt.gz.md5" -o "$md5_file"
  fi
}

# fonction pour verifier l'integrite du fichier telecharge
verify_checksum() {
  local raw_dir="$DATA_DIR/raw"
  local gz_file="$raw_dir/variant_summary.txt.gz"
  local md5_file="$raw_dir/variant_summary.txt.gz.md5"
  local expected actual

  # verifier que les deux fichiers sont disponibles
  check_file "$gz_file"
  check_file "$md5_file"

  # verifier que le fichier gzip n'est pas endommage
  gzip -t "$gz_file" || die "Gzip integrity check failed on $gz_file"

  # recuperer le checksum attendu depuis le fichier MD5
  expected="$(awk '{print $1}' "$md5_file")"

  # calculer le checksum du fichier telecharge
  # on utilise md5sum ou md5 selon la commande disponible
  if command -v md5sum >/dev/null 2>&1; then
    actual="$(md5sum "$gz_file" | awk '{print $1}')"
  elif command -v md5 >/dev/null 2>&1; then
    actual="$(md5 -r "$gz_file" | awk '{print $1}')"
  else
    die "Neither md5sum nor md5 is available to compute checksum."
  fi

  # Comparer les deux valeurs pour verifier que le fichier est correct
  if [[ -z "$expected" || "$actual" != "$expected" ]]; then
    die "Checksum mismatch: expected=$expected actual=$actual"
  fi

  # Mettre le fichier en lecture seule pour eviter sa modification
  chmod 444 "$gz_file"
  log "Checksum verified and $gz_file set to read-only (444)."
}

main() {
  mkdir -p "$OUT_DIR"
  download_data
  verify_checksum
}

main "$@"
