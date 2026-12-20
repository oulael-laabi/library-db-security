#!/usr/bin/env bash
# =====================================================================
# P8 - Restauration d'une sauvegarde chiffree
# Responsable : Membre 5
#
# On restaure dans une base DEDIEE (library_db_restore par defaut),
# JAMAIS dans la base de production : le dump ne contient pas de
# CREATE DATABASE, et 01_create_db.sql ferait un DROP DATABASE.
# On verifie ensuite avec scripts/verify_restore.sh.
#
# Usage :
#   bash scripts/restore.sh backups/library_db_AAAAMMJJ_HHMMSS.sql.enc
#   MYSQL="docker exec -i p4mysql mysql -uroot -prootpw" bash scripts/restore.sh <fichier>   # test Docker
# =====================================================================
set -euo pipefail
umask 077

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC=${1:-}
TARGET=${TARGET:-library_db_restore}
MYSQL=${MYSQL:-sudo mysql}
KEY_FILE=${KEY_FILE:-"$ROOT/keys/backup.key"}

if [ -z "$SRC" ] || [ ! -r "$SRC" ]; then
  echo "Usage : [TARGET=base] bash scripts/restore.sh <fichier.sql.enc>" >&2
  exit 1
fi
if [ ! -r "$KEY_FILE" ]; then
  echo "Cle de sauvegarde absente : $KEY_FILE" >&2
  exit 1
fi

# Base cible dediee, recreee a neuf
$MYSQL -e "DROP DATABASE IF EXISTS \`$TARGET\`; CREATE DATABASE \`$TARGET\` CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;"

# Dechiffrement -> flux SQL -> base cible
openssl enc -d -aes-256-cbc -pbkdf2 -pass file:"$KEY_FILE" -in "$SRC" | $MYSQL "$TARGET"

echo "Restauration terminee dans la base : $TARGET"
echo "Verifier : DST_DB=$TARGET bash scripts/verify_restore.sh"
