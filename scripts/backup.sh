#!/usr/bin/env bash
# =====================================================================
# P8 - Sauvegarde chiffree de la base (mysqldump + openssl AES-256)
# Responsable : Membre 5
#
# La sauvegarde contient des donnees Critiques (password_hash) et
# Confidentielles (CIN, salaires, cartes, audit_log). Elle est donc :
#   - chiffree au repos (openssl AES-256, cle dans keys/, hors Git),
#   - ecrite avec des permissions restreintes (umask 077 + chmod 600),
#   - deposee dans backups/ (git-ignore).
#
# Aucun mot de passe MySQL en clair sur la ligne de commande : on passe
# par un compte a authentification locale (par defaut `sudo mysqldump`).
#
# Usage :
#   bash scripts/backup.sh
#   MYSQLDUMP="docker exec -i p4mysql mysqldump -uroot -prootpw" bash scripts/backup.sh   # test Docker
# =====================================================================
set -euo pipefail
umask 077

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DB=${DB:-library_db}
MYSQLDUMP=${MYSQLDUMP:-sudo mysqldump}
BACKUP_DIR=${BACKUP_DIR:-"$ROOT/backups"}
KEY_FILE=${KEY_FILE:-"$ROOT/keys/backup.key"}

if [ ! -r "$KEY_FILE" ]; then
  echo "Cle de sauvegarde absente : $KEY_FILE" >&2
  echo "  La creer (une seule fois) :  openssl rand -base64 48 > \"$KEY_FILE\" && chmod 600 \"$KEY_FILE\"" >&2
  echo "  A conserver SEPAREMENT de la base (jamais dans le meme support)." >&2
  exit 1
fi

mkdir -p "$BACKUP_DIR"
ts=$(date +%Y%m%d_%H%M%S)
out="$BACKUP_DIR/${DB}_${ts}.sql.enc"

# --single-transaction : dump coherent sans verrouiller (InnoDB)
# --routines --triggers : inclut les triggers d'audit de P7 (sql/05)
$MYSQLDUMP --single-transaction --routines --triggers --skip-comments "$DB" \
  | openssl enc -aes-256-cbc -pbkdf2 -salt -pass file:"$KEY_FILE" \
  > "$out"

chmod 600 "$out"
echo "Sauvegarde chiffree : $out ($(du -h "$out" | cut -f1))"
echo "Verif (doit etre illisible) : head -c 32 \"$out\" | xxd | head -1"
