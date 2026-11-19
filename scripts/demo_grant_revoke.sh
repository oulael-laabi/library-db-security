#!/usr/bin/env bash
# =====================================================================
# P2 - Démonstration GRANT / REVOKE, vue depuis le compte concerné
# Responsable : Membre 2
#
# Scénario : app_member (rôle role_member) n'a aucun droit sur staff
# (salaires, téléphones). On lui donne SELECT, il lit la table ;
# on retire le droit, MySQL refuse la même requête.
#   Étape 1 : avant      → refusé (ERROR 1142)
#   Étape 2 : GRANT      → autorisé
#   Étape 3 : REVOKE     → refusé de nouveau
# Le script finit toujours par le REVOKE, même en cas d'erreur.
#
# Prérequis : 01, 02, 03 exécutés + scripts/set_app_passwords.sh
# Usage : bash scripts/demo_grant_revoke.sh | tee evidence/P02_rbac/p2_grant_revoke_demo.txt
# =====================================================================
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="$ROOT/config/db_accounts.env"
MYSQL_ADMIN=${MYSQL_ADMIN:-"sudo mysql"}
HOST=${DB_HOST:-localhost}
[ -r "$ENV_FILE" ] || { echo "Manque $ENV_FILE : lancer set_app_passwords.sh"; exit 2; }
# shellcheck disable=SC1090
. "$ENV_FILE"

CNF="$(mktemp)"; chmod 600 "$CNF"
printf '[client]\nuser=app_member\npassword=%s\nhost=%s\n' "$APP_MEMBER_PASSWORD" "$HOST" > "$CNF"

revoke() { $MYSQL_ADMIN -e "REVOKE IF EXISTS SELECT ON library_db.staff FROM 'role_member';" 2>/dev/null; }
trap 'revoke; rm -f "$CNF"' EXIT

QUERY="SELECT staff_id, full_name, position FROM library_db.staff LIMIT 2"
as_member() {
  echo "  app_member> $QUERY;"
  mysql --defaults-extra-file="$CNF" -t -e "$QUERY" 2>&1 | sed 's/^/  /'
}
grants() {
  echo "  admin> SHOW GRANTS FOR 'role_member';"
  $MYSQL_ADMIN -N -e "SHOW GRANTS FOR 'role_member';" | grep -i staff | sed 's/^/  /' \
    || echo "  (aucun privilège sur staff)"
}

echo "========================================"
echo "P2 - DÉMONSTRATION GRANT / REVOKE"
echo "Compte : app_member@localhost (rôle role_member)"
echo "Date : $(date)"
echo "========================================"

echo; echo "ÉTAPE 1 - Avant : role_member n'a aucun droit sur staff"
grants
as_member

echo; echo "ÉTAPE 2 - GRANT SELECT ON library_db.staff TO 'role_member'"
$MYSQL_ADMIN -e "GRANT SELECT ON library_db.staff TO 'role_member';"
grants
as_member

echo; echo "ÉTAPE 3 - REVOKE SELECT ON library_db.staff FROM 'role_member'"
revoke
grants
as_member

echo; echo "CONCLUSION : le droit accordé par GRANT est actif immédiatement pour"
echo "le compte qui a ce rôle, et REVOKE le retire : la même requête est refusée."
