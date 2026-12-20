#!/usr/bin/env bash
# =====================================================================
# P10 - Simulation d'un incident de securite (LABO autorise uniquement)
# Responsable : Membre 4 (volet attaque)
#   1. Tentatives d'acces non autorisees (bruteforce + pages interdites)
#   2. Operation inhabituelle d'un compte privilegie (desactivation d'un compte)
# Preuves pour l'enquete (M6, sql/06). Le script restaure l'etat initial.
# Usage : php -S localhost:8000 -t app/public (2e terminal), puis
#   bash scripts/incident_simulation.sh | tee evidence/P10_incident/p10_attack_simulation.txt
# =====================================================================
set -uo pipefail
BASE_URL=${BASE_URL:-http://localhost:8000}; BASE_URL=${BASE_URL%/}
MYSQL_ADMIN=${MYSQL_ADMIN:-"sudo mysql"}
PW=${PW:-Library@2026}
TARGET=${TARGET:-admin.rachidi}
VICTIM=${VICTIM:-s.bennani}
JAR="$(mktemp)"; trap 'rm -f "$JAR"' EXIT
csrf(){ curl -s -b "$JAR" -c "$JAR" "$BASE_URL/${1:-login.php}" | grep -o 'name="csrf" value="[^"]*"' | head -1 | sed 's/.*value="//;s/"$//'; }
login(){ local t; t="$(csrf login.php)"; curl -s -b "$JAR" -c "$JAR" -o /dev/null -w '%{http_code}' --data-urlencode "csrf=$t" --data-urlencode "username=$1" --data-urlencode "password=$2" "$BASE_URL/login.php"; }
sql(){ $MYSQL_ADMIN -N -B library_db -e "$1"; }

echo "== P10 simulation d'incident - $(date -Iseconds)"
echo
echo "-- 1a. Bruteforce : 6 connexions ratees sur $TARGET --"
for i in 1 2 3 4 5 6; do rm -f "$JAR"; c=$(login "$TARGET" "mauvais-$i"); echo "   essai $i -> HTTP $c"; done
sql "SELECT username, failed_attempts, locked_until FROM users WHERE username='$TARGET';"

echo
echo "-- 1b. Membre connecte qui vise des pages interdites --"
rm -f "$JAR"; login "$VICTIM" "$PW" >/dev/null
for p in admin members; do c=$(curl -s -b "$JAR" -o /dev/null -w '%{http_code}' "$BASE_URL/$p.php"); echo "   $VICTIM -> $p.php : HTTP $c (403 = refuse)"; done

echo
echo "-- 2. Operation inhabituelle d'un admin (desactivation d'un compte) --"
sql "UPDATE users SET failed_attempts=0, locked_until=NULL WHERE username='$TARGET';"
rm -f "$JAR"; login "$TARGET" "$PW" >/dev/null
VID=$(sql "SELECT user_id FROM users WHERE username='$VICTIM';")
t="$(csrf admin.php)"
echo "   admin desactive $VICTIM (user_id=$VID) :"
curl -s -b "$JAR" -o /dev/null -w '   HTTP %{http_code}\n' --data-urlencode "csrf=$t" --data-urlencode "action=deactivate" --data-urlencode "user_id=$VID" "$BASE_URL/admin.php"
sql "SELECT username, is_active FROM users WHERE username='$VICTIM';"

echo
echo "-- Nettoyage : etat initial restaure --"
sql "UPDATE users SET is_active=1 WHERE username='$VICTIM';"
sql "UPDATE users SET failed_attempts=0, locked_until=NULL WHERE username IN ('$TARGET','$VICTIM');"
echo "   $VICTIM reactive, $TARGET deverrouille."
echo
echo "== Fin. Preuves a correler : log serveur PHP + table audit_log (M6, P7)."
