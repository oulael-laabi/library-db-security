#!/usr/bin/env bash
# =====================================================================
# P6 - Applique le chiffrement sql/04_encryption.sql
# Responsable : Membre 5
#
# Fournit les deux cles au script SQL via STDIN (jamais en argument, donc
# invisibles dans `ps`). Les cles vivent dans keys/ (git-ignore) :
#   keys/data.key      : 64 caracteres hex  (= cle AES-256 de 32 octets)
#   keys/cin_hash.key  : hex (poivre du hash de CIN)
# Les creer une seule fois :
#   openssl rand -hex 32 > keys/data.key     && chmod 600 keys/data.key
#   openssl rand -hex 32 > keys/cin_hash.key && chmod 600 keys/cin_hash.key
#
# Usage :
#   bash scripts/encrypt_db.sh
#   MYSQL="docker exec -i p4mysql mysql -uroot -prootpw" bash scripts/encrypt_db.sh   # test Docker
# =====================================================================
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MYSQL=${MYSQL:-sudo mysql}
DATA_KEY=${DATA_KEY:-"$ROOT/keys/data.key"}
HASH_KEY=${HASH_KEY:-"$ROOT/keys/cin_hash.key"}
SQL="$ROOT/sql/04_encryption.sql"

for f in "$DATA_KEY" "$HASH_KEY"; do
  if [ ! -r "$f" ]; then
    echo "Cle absente : $f" >&2
    echo "  openssl rand -hex 32 > \"$f\" && chmod 600 \"$f\"" >&2
    exit 1
  fi
done

k=$(tr -d ' \r\n' < "$DATA_KEY")
hk=$(tr -d ' \r\n' < "$HASH_KEY")
if ! [[ "$k" =~ ^[0-9A-Fa-f]{64}$ ]]; then
  echo "keys/data.key doit etre 64 caracteres hex (openssl rand -hex 32)." >&2
  exit 1
fi

# Cles injectees en tete du flux SQL, puis le fichier de migration.
{
  printf "SET @k = UNHEX('%s');\n"  "$k"
  printf "SET @hk = UNHEX('%s');\n" "$hk"
  cat "$SQL"
} | $MYSQL

echo "Chiffrement P6 applique sur la base."
