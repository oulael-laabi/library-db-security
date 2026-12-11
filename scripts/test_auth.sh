#!/usr/bin/env bash
# =====================================================================
# P3 - Tests de l'authentification (sortie = preuve evidence/P03_authentification)
# Responsable : Membre 3
#
# Prérequis : base + rôles en place (sql/01, 02, 03), set_app_passwords.sh lancé,
#             application démarrée, par exemple :
#               php -S localhost:8000 -t app/public
# Usage :
#   bash scripts/test_auth.sh | tee evidence/P03_authentification/p3_auth_tests.txt
#   BASE_URL=http://localhost/ bash scripts/test_auth.sh      (Apache)
#
# Le test de verrouillage utilise le compte de test o.chraibi et le
# déverrouille à la fin (sudo mysql).
# =====================================================================
set -uo pipefail

BASE_URL=${BASE_URL:-http://localhost:8000}
BASE_URL=${BASE_URL%/}
MYSQL_ADMIN=${MYSQL_ADMIN:-"sudo mysql"}
TEST_USER=${TEST_USER:-o.chraibi}          # auditor (compte de test de 01_create_db.sql)
GOOD_PW=${GOOD_PW:-Library@2026}
MEMBER_USER=${MEMBER_USER:-s.bennani}       # member
JAR="$(mktemp)"; OUT="$(mktemp)"
trap 'rm -f "$JAR" "$OUT"' EXIT

pass=0; fail=0
check() {  # check "description" attendu obtenu
  if [[ "$2" == "$3" ]]; then echo "PASS  $1 (attendu: $2)"; pass=$((pass+1))
  else echo "FAIL  $1 (attendu: $2, obtenu: $3)"; fail=$((fail+1)); fi
}
new_session() { rm -f "$JAR"; touch "$JAR"; }
csrf() {  # récupère le jeton CSRF d'une page (et le cookie de session)
  curl -s -b "$JAR" -c "$JAR" "$BASE_URL/$1" | grep -o 'name="csrf" value="[^"]*"' | head -1 | sed 's/.*value="//;s/"$//'
}
login() {  # login user password -> code HTTP ; corps dans $OUT
  local t; t="$(csrf login.php)"
  curl -s -b "$JAR" -c "$JAR" -o "$OUT" -w '%{http_code}' \
       --data-urlencode "csrf=$t" --data-urlencode "username=$1" --data-urlencode "password=$2" \
       "$BASE_URL/login.php"
}
sql() { $MYSQL_ADMIN -N -B library_db -e "$1"; }

echo "== P3 tests d'authentification — $(date -Iseconds) — $BASE_URL"
echo

echo "-- 1. Pages protégées sans session (redirection vers login.php)"
new_session
for p in dashboard books loans members admin; do
  code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE_URL/$p.php")
  check "$p.php sans session" 302 "$code"
done

echo; echo "-- 2. En-têtes de sécurité et cookie de session"
H="$(curl -s -D - -o /dev/null "$BASE_URL/login.php")"
echo "$H" | grep -i -E '^(set-cookie|content-security-policy|x-frame-options|x-content-type-options|referrer-policy):' | sed 's/^/      /'
check "cookie HttpOnly"        1 "$(echo "$H" | grep -i '^set-cookie' | grep -ci 'httponly')"
check "cookie SameSite=Strict" 1 "$(echo "$H" | grep -i '^set-cookie' | grep -ci 'samesite=strict')"
check "CSP présente"           1 "$(echo "$H" | grep -ci '^content-security-policy')"
check "X-Frame-Options DENY"   1 "$(echo "$H" | grep -ci '^x-frame-options: deny')"

echo; echo "-- 3. CSRF"
new_session
code=$(curl -s -o /dev/null -w '%{http_code}' -d "username=$TEST_USER&password=$GOOD_PW" "$BASE_URL/login.php")
check "POST login sans jeton CSRF" 400 "$code"
code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE_URL/logout.php")
check "GET logout.php refusé" 405 "$code"

echo; echo "-- 4. Énumération de comptes : même message"
new_session; login "$TEST_USER" 'mauvais-mdp' >/dev/null; m1=$(grep -o 'Identifiants invalides\.' "$OUT" | head -1)
new_session; login 'compte.inexistant' 'mauvais-mdp' >/dev/null; m2=$(grep -o 'Identifiants invalides\.' "$OUT" | head -1)
check "message compte existant = compte inexistant" "Identifiants invalides.|Identifiants invalides." "$m1|$m2"
sql "UPDATE users SET failed_attempts=0, locked_until=NULL WHERE username='$TEST_USER';"

echo; echo "-- 5. Injection SQL dans le login"
new_session
code=$(login "' OR '1'='1' -- " 'x')
check "login avec ' OR '1'='1 refusé (page de login réaffichée)" 200 "$code"

echo; echo "-- 6. Connexion réussie + régénération de l'identifiant de session"
new_session; csrf login.php >/dev/null
before=$(grep LIBSESSID "$JAR" | awk '{print $7}')
code=$(login "$TEST_USER" "$GOOD_PW")
after=$(grep LIBSESSID "$JAR" | awk '{print $7}')
check "bon mot de passe -> redirection" 302 "$code"
check "identifiant de session changé après login" yes "$([[ -n "$before" && "$before" != "$after" ]] && echo yes || echo no)"

echo; echo "-- 7. Contrôle des rôles (connecté en auditor)"
code=$(curl -s -b "$JAR" -o /dev/null -w '%{http_code}' "$BASE_URL/admin.php");   check "auditor -> admin.php"   403 "$code"
code=$(curl -s -b "$JAR" -o /dev/null -w '%{http_code}' "$BASE_URL/members.php"); check "auditor -> members.php" 403 "$code"
code=$(curl -s -b "$JAR" -o /dev/null -w '%{http_code}' "$BASE_URL/loans.php");   check "auditor -> loans.php (lecture)" 200 "$code"

echo; echo "-- 8. Déconnexion"
t="$(csrf dashboard.php)"
curl -s -b "$JAR" -c "$JAR" -o /dev/null --data-urlencode "csrf=$t" "$BASE_URL/logout.php"
code=$(curl -s -b "$JAR" -o /dev/null -w '%{http_code}' "$BASE_URL/dashboard.php")
check "dashboard après logout" 302 "$code"

echo; echo "-- 9. Adhérent : voit le catalogue, pas les adhérents"
new_session; login "$MEMBER_USER" "$GOOD_PW" >/dev/null
code=$(curl -s -b "$JAR" -o /dev/null -w '%{http_code}' "$BASE_URL/books.php");   check "member -> books.php"   200 "$code"
code=$(curl -s -b "$JAR" -o /dev/null -w '%{http_code}' "$BASE_URL/members.php"); check "member -> members.php" 403 "$code"

echo; echo "-- 9b. Comptable : pas d'accès au catalogue"
new_session; login "${ACCOUNTANT_USER:-f.idrissi}" "$GOOD_PW" >/dev/null
code=$(curl -s -b "$JAR" -o /dev/null -w '%{http_code}' "$BASE_URL/books.php"); check "accountant -> books.php" 403 "$code"

echo; echo "-- 10. Verrouillage après 5 échecs"
sql "UPDATE users SET failed_attempts=0, locked_until=NULL WHERE username='$TEST_USER';"
for i in 1 2 3 4 5; do new_session; login "$TEST_USER" "faux-$i" >/dev/null; done
sql "SELECT username, failed_attempts, locked_until FROM users WHERE username='$TEST_USER';" | sed 's/^/      /'
check "failed_attempts = 5" 5 "$(sql "SELECT failed_attempts FROM users WHERE username='$TEST_USER';")"
new_session; code=$(login "$TEST_USER" "$GOOD_PW")
check "bon mot de passe refusé pendant le verrouillage" 200 "$code"
sql "UPDATE users SET failed_attempts=0, locked_until=NULL WHERE username='$TEST_USER';"
echo "      (compte $TEST_USER déverrouillé)"

echo; echo "-- 11. Stockage des mots de passe (aucun en clair)"
sql "SELECT username, LEFT(password_hash, 7) AS prefixe, CHAR_LENGTH(password_hash) AS longueur FROM users ORDER BY user_id LIMIT 5;" | sed 's/^/      /'
check "comptes dont le hash n'est pas bcrypt/argon2" 0 \
      "$(sql "SELECT COUNT(*) FROM users WHERE password_hash NOT LIKE '\$2y\$%' AND password_hash NOT LIKE '\$argon2id\$%';")"

echo
echo "== Résultat : $pass PASS, $fail FAIL"
[[ $fail -eq 0 ]]
