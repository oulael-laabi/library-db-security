#!/usr/bin/env bash
# =====================================================================
# P4/P5 - Tests d'injection SQL : AVANT (page vulnérable) / APRÈS (page sûre)
# Responsable : Membre 4
#
# Rejoue les MÊMES attaques contre :
#   - app/vulnerable/search_vuln.php  (concaténation) -> la faille est démontrée
#   - app/public/search.php           (requête préparée) -> plus exploitable
# Le tout connecté en adhérent : les deux pages utilisent le compte app_member.
#
# Prérequis : base + rôles (sql/01,02,03), set_app_passwords.sh,
#             config.php avec 'lab_vulnerable_pages' => true, application lancée :
#               php -S localhost:8000 -t app/public
# Usage :
#   bash scripts/test_sqli.sh | tee evidence/P05_remediation_sqli/p5_sqli_tests.txt
# =====================================================================
set -uo pipefail

BASE_URL=${BASE_URL:-http://localhost:8000}
BASE_URL=${BASE_URL%/}
MEMBER_USER=${MEMBER_USER:-s.bennani}     # adhérent (compte de test de 01_create_db.sql)
GOOD_PW=${GOOD_PW:-Library@2026}
JAR="$(mktemp)"; OUT="$(mktemp)"
trap 'rm -f "$JAR" "$OUT"' EXIT

pass=0; fail=0
check() {  # check "description" attendu obtenu
  if [[ "$2" == "$3" ]]; then echo "PASS  $1 (attendu: $2)"; pass=$((pass+1))
  else echo "FAIL  $1 (attendu: $2, obtenu: $3)"; fail=$((fail+1)); fi
}

csrf() { curl -s -b "$JAR" -c "$JAR" "$BASE_URL/login.php" | grep -o 'name="csrf" value="[^"]*"' | head -1 | sed 's/.*value="//;s/"$//'; }
login() {  # login user password
  local t; t="$(csrf)"
  curl -s -b "$JAR" -c "$JAR" -o /dev/null \
       --data-urlencode "csrf=$t" --data-urlencode "username=$1" --data-urlencode "password=$2" "$BASE_URL/login.php"
}
# recherche GET -> remplit $OUT, renvoie le nb de lignes de résultat (tr class="hit")
search() { curl -s -b "$JAR" -G --data-urlencode "q=$2" "$BASE_URL/$1" -o "$OUT"; grep -c 'class="hit"' "$OUT"; }
denied() { grep -q '1142 SELECT command denied' "$OUT" && echo yes || echo no; }  # MySQL a refusé la table
leak_err() { grep -q 'sql-error' "$OUT" && echo yes || echo no; }                 # message SQL brut affiché

echo "== P4/P5 tests d'injection SQL — $(date -Iseconds) — $BASE_URL"
echo "   Connecté en adhérent $MEMBER_USER (compte MySQL app_member)."
login "$MEMBER_USER" "$GOOD_PW"
echo

OR="zzz' OR '1'='1' -- -"
UNION_LOANS="zzz' UNION SELECT loan_id, member_id, loan_date, due_date, return_date FROM loans -- -"
UNION_FINES="zzz' UNION SELECT fine_id, loan_id, amount, reason, status FROM fines -- -"
UNION_USERS="zzz' UNION SELECT user_id, username, password_hash, role, 5 FROM users -- -"
UNION_STAFF="zzz' UNION SELECT staff_id, full_name, salary, 4, 5 FROM staff -- -"

echo "-- AVANT : page vulnérable (search_vuln.php) — la faille DOIT marcher --"
n=$(search search_vuln.php 'the');            check "recherche normale 'the' trouve 1 livre" 1 "$n"
n=$(search search_vuln.php "$OR");            check "tautologie OR 1=1 -> tout le catalogue (30)" 30 "$n"
n=$(search search_vuln.php "$UNION_LOANS");   check "UNION loans -> emprunts de TOUS (64)" 64 "$n"
n=$(search search_vuln.php "$UNION_FINES");   check "UNION fines -> amendes de TOUS (17)" 17 "$n"
echo
echo "   Mais le moindre privilège (P2) bloque les tables sensibles :"
search search_vuln.php "$UNION_USERS" >/dev/null; check "UNION users -> MySQL refuse (1142)" yes "$(denied)"
search search_vuln.php "$UNION_STAFF" >/dev/null; check "UNION staff -> MySQL refuse (1142)" yes "$(denied)"
search search_vuln.php "'" >/dev/null;            check "guillemet seul -> erreur SQL affichée" yes "$(leak_err)"

echo
echo "-- APRÈS : page sécurisée (search.php) — la MÊME attaque ne marche plus --"
n=$(search search.php 'the');          check "recherche normale 'the' trouve toujours des livres (>0)" oui "$([[ $n -gt 0 ]] && echo oui || echo non)"
n=$(search search.php "$OR");          check "tautologie OR 1=1 -> 0 résultat" 0 "$n"
n=$(search search.php "$UNION_LOANS"); check "UNION loans -> 0 résultat" 0 "$n"
n=$(search search.php "$UNION_FINES"); check "UNION fines -> 0 résultat" 0 "$n"
n=$(search search.php "$UNION_USERS"); check "UNION users -> 0 résultat" 0 "$n"
search search.php "'" >/dev/null;      check "guillemet seul -> aucune erreur SQL affichée" no "$(leak_err)"

echo
echo "== Résultat : $pass PASS, $fail FAIL"
[[ $fail -eq 0 ]]
