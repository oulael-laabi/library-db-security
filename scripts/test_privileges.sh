#!/usr/bin/env bash
# =====================================================================
# P2 - Tests du moindre privilège (autorisé / refusé) pour chaque compte
# Responsable : Membre 2
#
# Chaque test se connecte avec un compte app_* et exécute une requête :
#   ALLOW = la requête doit réussir
#   DENY  = MySQL doit la refuser (ERROR 1142/1143 : privilège manquant)
# Les écritures autorisées sont faites dans une transaction annulée
# (ROLLBACK) : les données de test ne changent pas.
#
# Prérequis : 01, 02, 03 exécutés + scripts/set_app_passwords.sh
# Usage : bash scripts/test_privileges.sh | tee evidence/P02_rbac/p2_privilege_tests.txt
# =====================================================================
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="$ROOT/config/db_accounts.env"
HOST=${DB_HOST:-localhost}   # localhost = socket, comme PHP
[ -r "$ENV_FILE" ] || { echo "Manque $ENV_FILE : lancer set_app_passwords.sh"; exit 2; }
# shellcheck disable=SC1090
. "$ENV_FILE"

PASS=0; FAIL=0
CNF="$(mktemp)"; trap 'rm -f "$CNF"' EXIT; chmod 600 "$CNF"

run() {  # run <compte> <ALLOW|DENY> <description> <sql>
  local acc=$1 expect=$2 desc=$3 sql=$4 var out rc
  var="$(echo "$acc" | tr '[:lower:]' '[:upper:]')_PASSWORD"
  # mot de passe dans un fichier temporaire, jamais sur la ligne de commande
  printf '[client]\nuser=%s\npassword=%s\nhost=%s\n' "$acc" "${!var}" "$HOST" > "$CNF"
  out="$(mysql --defaults-extra-file="$CNF" -N -B library_db -e "$sql" 2>&1)"; rc=$?
  if [ "$expect" = ALLOW ] && [ $rc -eq 0 ]; then
    res="PASS"; PASS=$((PASS+1))
  elif [ "$expect" = DENY ] && echo "$out" | grep -qE 'ERROR (1142|1143|1227|1044)'; then
    res="PASS"; PASS=$((PASS+1))
  else
    res="FAIL"; FAIL=$((FAIL+1))
  fi
  printf '%-4s %-15s %-5s %s\n' "$res" "$acc" "$expect" "$desc"
  if [ "$res" = FAIL ] || [ "$expect" = DENY ]; then
    printf '       -> %s\n' "$(echo "$out" | head -1)"
  fi
}

echo "========================================"
echo "P2 - TESTS DU MOINDRE PRIVILÈGE"
echo "Date : $(date)"
echo "Serveur : $(mysql --version | awk '{print $1, $2, $3}')"
echo "========================================"

echo "--- app_auth (login seulement)"
run app_auth ALLOW "lire le hash pour password_verify()" "SELECT password_hash FROM users WHERE username='y.alaoui'"
run app_auth ALLOW "incrémenter les échecs de connexion" "START TRANSACTION; UPDATE users SET failed_attempts=failed_attempts+1 WHERE user_id=2; ROLLBACK"
run app_auth DENY  "lire le catalogue" "SELECT title FROM books LIMIT 1"
run app_auth DENY  "lire la CIN des membres" "SELECT cin FROM members LIMIT 1"
run app_auth DENY  "changer le rôle d'un compte" "UPDATE users SET role='admin' WHERE user_id=7"

echo "--- app_admin"
run app_admin ALLOW "lister les comptes (vue sans hash)" "SELECT username, role FROM v_admin_users LIMIT 1"
run app_admin ALLOW "désactiver un compte" "START TRANSACTION; UPDATE users SET is_active=0 WHERE user_id=22; ROLLBACK"
run app_admin ALLOW "lire le personnel" "SELECT full_name, salary FROM staff LIMIT 1"
run app_admin DENY  "lire password_hash" "SELECT password_hash FROM users LIMIT 1"
run app_admin DENY  "modifier un emprunt (pas son métier)" "UPDATE loans SET return_date=CURDATE() WHERE loan_id=1"
run app_admin DENY  "supprimer un compte (on désactive)" "DELETE FROM users WHERE user_id=22"

echo "--- app_librarian"
run app_librarian ALLOW "enregistrer un retour" "START TRANSACTION; UPDATE loans SET return_date=due_date WHERE loan_id=1; ROLLBACK"
run app_librarian ALLOW "lire les membres (vue)" "SELECT full_name, email FROM v_librarian_members LIMIT 1"
run app_librarian ALLOW "mettre à jour un téléphone" "START TRANSACTION; UPDATE members SET phone='0600000000' WHERE member_id=1; ROLLBACK"
run app_librarian DENY  "lire la CIN" "SELECT cin FROM members LIMIT 1"
run app_librarian DENY  "lire les salaires" "SELECT salary FROM staff LIMIT 1"
run app_librarian DENY  "lire les numéros de carte" "SELECT card_number FROM payments LIMIT 1"
run app_librarian DENY  "annuler une amende" "UPDATE fines SET status='waived', waived_by=2 WHERE fine_id=1"
run app_librarian DENY  "supprimer un emprunt" "DELETE FROM loans WHERE loan_id=1"

echo "--- app_accountant"
run app_accountant ALLOW "lire les amendes" "SELECT fine_id, amount FROM fines LIMIT 1"
run app_accountant ALLOW "lire les paiements (vue sans carte)" "SELECT amount, method FROM v_accountant_payments LIMIT 1"
run app_accountant ALLOW "lire les salaires (vue)" "SELECT salary FROM v_staff_salaries LIMIT 1"
run app_accountant DENY  "lire les numéros de carte" "SELECT card_number FROM payments LIMIT 1"
run app_accountant DENY  "modifier le montant d'une amende" "UPDATE fines SET amount=1 WHERE fine_id=1"
run app_accountant DENY  "supprimer une amende" "DELETE FROM fines WHERE fine_id=1"
run app_accountant DENY  "supprimer un paiement" "DELETE FROM payments WHERE payment_id=1"

echo "--- app_auditor (lecture seule)"
run app_auditor ALLOW "lire les emprunts (vue)" "SELECT loan_id FROM v_auditor_loans LIMIT 1"
run app_auditor ALLOW "lire les amendes" "SELECT fine_id FROM fines LIMIT 1"
run app_auditor DENY  "modifier une amende" "UPDATE fines SET status='paid' WHERE fine_id=1"
run app_auditor DENY  "lire la table loans directement" "SELECT * FROM loans LIMIT 1"
run app_auditor DENY  "lire les numéros de carte" "SELECT card_number FROM payments LIMIT 1"

echo "--- app_member"
run app_member ALLOW "chercher dans le catalogue" "SELECT title FROM books WHERE author LIKE '%a%' LIMIT 1"
run app_member ALLOW "voir la disponibilité" "SELECT status FROM copies WHERE book_id=1"
run app_member ALLOW "voir ses emprunts" "SELECT loan_id, due_date FROM loans WHERE member_id=1"
run app_member DENY  "lire les membres" "SELECT full_name FROM members LIMIT 1"
run app_member DENY  "lire les comptes" "SELECT username FROM users LIMIT 1"
run app_member DENY  "lire les paiements" "SELECT amount FROM payments LIMIT 1"
run app_member DENY  "prolonger son emprunt" "UPDATE loans SET due_date='2030-01-01' WHERE loan_id=1"
run app_member DENY  "effacer ses amendes" "DELETE FROM fines WHERE fine_id=1"

echo "========================================"
echo "RÉSULTAT : $PASS PASS, $FAIL FAIL"
[ $FAIL -eq 0 ]
