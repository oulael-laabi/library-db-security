#!/usr/bin/env bash
# =====================================================================
# P2 - Mots de passe des comptes MySQL de l'application
# Responsable : Membre 2
#
# Génère un mot de passe fort par compte app_*, l'applique dans MySQL
# et l'écrit dans config/db_accounts.env (droits 600, ignoré par Git).
# Ce fichier est lu par l'application PHP (P3) et par
# scripts/test_privileges.sh.
#
# Usage (dans la VM, depuis la racine du projet) :
#   bash scripts/set_app_passwords.sh
# Relancer le script = changer tous les mots de passe (rotation).
# =====================================================================
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="$ROOT/config/db_accounts.env"
MYSQL_ADMIN=${MYSQL_ADMIN:-"sudo mysql"}   # administrateur MySQL
ACCOUNTS="app_auth app_admin app_librarian app_accountant app_auditor app_member"

umask 077
TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT

echo "# Généré par scripts/set_app_passwords.sh le $(date -Iseconds)" > "$TMP"
echo "# NE PAS COMMITER. Un mot de passe par compte MySQL de l'application." >> "$TMP"

for acc in $ACCOUNTS; do
  # 24 caractères alphanumériques (pas de caractère à échapper en SQL)
  pw="$(openssl rand -base64 48 | tr -dc 'A-Za-z0-9' | head -c 24)"
  $MYSQL_ADMIN -e "ALTER USER '${acc}'@'localhost' IDENTIFIED BY '${pw}';"
  var="$(echo "$acc" | tr '[:lower:]' '[:upper:]')_PASSWORD"
  echo "${var}=${pw}" >> "$TMP"
  echo "OK  ${acc}"
done

mv "$TMP" "$ENV_FILE"
chmod 600 "$ENV_FILE"
trap - EXIT
echo "Mots de passe écrits dans config/db_accounts.env (600)."
