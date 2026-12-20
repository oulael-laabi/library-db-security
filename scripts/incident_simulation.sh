#!/usr/bin/env bash
# =====================================================================
# P10 - Simulation d'un incident de sécurité (LABO autorisé uniquement)
# Responsable : Membre 4 (volet attaque)
#
# Rejoue le scénario du brief sur NOTRE propre système :
#   1. Tentatives d'accès non autorisées (bruteforce + pages interdites)
#   2. Opération inhabituelle d'un compte privilégié (désactivation d'un compte)
# Les preuves (log serveur + audit_log de M6) permettront l'enquête (sql/06).
# Le script remet la base dans son état initial à la fin.
#
# Usage : php -S localhost:8000 -t app/public (dans un 2e terminal), puis
#   bash scripts/incident_simulation.sh | tee evidence/P10_incident/p10_attack_simulation.txt
# =====================================================================
set -uo pipefail
BASE_URL=${BASE_URL:-http://localhost:8000}; BASE_URL=${BASE_URL%/}
MYSQL_ADMIN=${MYSQL_ADMIN:-"sudo mysql"}
PW=${PW:-Library@2026}
TARGET=${TARGET:-admin.rachidi}     # compte admin visé par le bruteforce
VICTIM=${VICTIM:-s.bennani}         # compte désactivé puis réactivé
JAR="$(mktemp)"; trap 'rm -f "$JAR"' EXIT
csrf(){ curl -s -b "$JAR" -c "$JAR" "$BASE_URL/login.php" | grep -o 'name="csrf" value="[^"]*"' | head -1 | sed 's/.*value="//;s/"$//'; }
login(){ local t; t="$(csrf)"; curl -s -b "$JAR" -c "$JAR" -o /dev/null -w '%{http_code}' --data-urlencode "csrf=$t" --data-urlencode "username=$1" --data-urlencode "password=$2" "$BASE_URL/login.php"; }
sql(){ $MYSQL_ADMIN -N -B library_db -e "$1"; }

echo "== P10 simulation d'incident - $(date -Iseconds)"
echo
echo "-- 1a. Bruteforce : 6 connexions ratees sur $TARGET --"
for i in 1 2 3 4 5 6; do rm -f "$JAR"; c=$(login "$TARGET" "mauvais-$i"); echo "   essai $i -> HTTP $c"; done
sql "SELECT username, failed_attempts, locked_until FROM users WHERE username='$TARGET';"

echo
echo "-- 1b. Membre connecte qui vise des pages interdites (acces non autorise) --"
rm -f "$JAR"; login "$VICTIM" "$PW" >/dev/null
for p in admin members; do c=$(curl -s -b "$JAR" -o /dev/null -w '%{http_code}' "$BASE_URL/$p.php"); echo "   $VICTIM -> $p.php : HTTP $c (403 = refuse)"; done

echo
echo "-- 2. Operation inhabituelle d'un compte privilegie (admin desactive un compte) --"
sql "UPDATE users SET failed_attempts=0, locked_until=NULL WHERE username='$TARGET';"  # pour pouvoir se connecter
rm -f "$JAR"; login "$TARGET" "$PW" >/dev/null
t="$(csrf)"
echo "   admin desactive $VICTIM :"
curl -s -b "$JAR" -o /dev/null -w '   HTTP %{http_code}\n' --data-urlencode "csrf=$t" --data-urlencode "action=deactivate" --data-urlencode "username=$VICTIM" "$BASE_URL/admin.php"
sql "SELECT username, is_active FROM users WHERE username='$VICTIM';"

echo
echo "-- Nettoyage : on remet la base dans son etat initial --"
sql "UPDATE users SET is_active=1 WHERE username='$VICTIM';"
sql "UPDATE users SET failed_attempts=0, locked_until=NULL WHERE username IN ('$TARGET','$VICTIM');"
echo "   $VICTIM reactive, $TARGET deverrouille."
echo
echo "== Fin. Preuves a correler : log du serveur PHP + table audit_log (M6, P7)."
