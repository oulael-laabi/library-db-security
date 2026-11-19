-- =====================================================================
-- P2 - RBAC ET MOINDRE PRIVILÈGE : rôles, privilèges et comptes
-- Responsable : Membre 2
-- Base : library_db (créée par 01_create_db.sql)
-- À exécuter en tant qu'administrateur MySQL (sudo mysql), après 01.
-- Puis exécuter 03_views_least_privilege.sql.
--
-- Architecture (décision Membre 1, 19/11) : UN COMPTE MySQL PAR RÔLE.
--   1. L'application se connecte avec app_auth pour le login seulement.
--   2. Une fois l'utilisateur authentifié, db.php ouvre la connexion
--      avec le compte de SON rôle (app_librarian, app_member, ...).
--   → Une injection SQL sur une page membre n'obtient que les droits
--     du rôle membre : c'est MySQL qui bloque, pas seulement le PHP.
--
-- Règles communes (section 4 du rapport) :
--   - aucun rôle n'a SELECT sur users.password_hash, sauf le login ;
--   - aucun rôle n'a DELETE sur fines ou payments (ni ailleurs) ;
--   - l'auditeur est en lecture seule ;
--   - les colonnes confidentielles ne sont lisibles que par des vues (03).
--
-- Rappel MySQL : un UPDATE ... WHERE col = ? exige aussi SELECT sur col.
-- D'où les SELECT (id) accordés à côté de certains UPDATE.
-- =====================================================================

USE library_db;

-- ---------------------------------------------------------------------
-- 1. Rôles
-- ---------------------------------------------------------------------
CREATE ROLE IF NOT EXISTS
    'role_admin',
    'role_librarian',
    'role_accountant',
    'role_auditor',
    'role_member',
    'role_app_auth';

-- ---------------------------------------------------------------------
-- 2. role_app_auth — login uniquement (compte app_auth)
--    Seul rôle qui lit password_hash : password_verify() en a besoin.
-- ---------------------------------------------------------------------
GRANT SELECT (user_id, username, password_hash, role, is_active,
              failed_attempts, locked_until)
    ON library_db.users TO 'role_app_auth';
-- Compteur d'échecs, verrouillage temporaire, dernière connexion (P3)
GRANT UPDATE (failed_attempts, locked_until, last_login)
    ON library_db.users TO 'role_app_auth';
-- Retrouver le profil lié au compte (member_id / staff_id) après le login
GRANT SELECT (member_id, user_id) ON library_db.members TO 'role_app_auth';
GRANT SELECT (staff_id, user_id)  ON library_db.staff   TO 'role_app_auth';

-- ---------------------------------------------------------------------
-- 3. role_admin — propriétaire de users et staff (section 4.3)
--    Ne gère pas le catalogue ni les emprunts : ce n'est pas son métier.
-- ---------------------------------------------------------------------
-- Créer un compte : il écrit un hash fourni par password_hash() en PHP,
-- mais ne peut jamais le relire.
GRANT INSERT (username, password_hash, role, is_active)
    ON library_db.users TO 'role_admin';
-- Activer / désactiver / déverrouiller un compte
GRANT SELECT (user_id) ON library_db.users TO 'role_admin';
GRANT UPDATE (is_active, failed_attempts, locked_until)
    ON library_db.users TO 'role_admin';
-- Gestion du personnel (RH)
GRANT SELECT, INSERT, UPDATE ON library_db.staff TO 'role_admin';
-- Lecture des comptes sans les hash : vue v_admin_users (03)

-- ---------------------------------------------------------------------
-- 4. role_librarian — catalogue, exemplaires, emprunts, réservations,
--    inscription des membres
-- ---------------------------------------------------------------------
GRANT SELECT, INSERT, UPDATE ON library_db.books        TO 'role_librarian';
GRANT SELECT, INSERT, UPDATE ON library_db.copies       TO 'role_librarian';
GRANT SELECT, INSERT, UPDATE ON library_db.loans        TO 'role_librarian';
GRANT SELECT, INSERT, UPDATE ON library_db.reservations TO 'role_librarian';
-- Inscription : il saisit la CIN au guichet mais ne pourra plus la relire.
GRANT INSERT ON library_db.members TO 'role_librarian';
-- Mise à jour des coordonnées et du statut d'adhésion
GRANT SELECT (member_id) ON library_db.members TO 'role_librarian';
GRANT UPDATE (email, phone, address, membership_status)
    ON library_db.members TO 'role_librarian';
-- Savoir si un membre doit de l'argent (lecture seule)
GRANT SELECT ON library_db.fines TO 'role_librarian';
-- Encaisser un paiement au guichet (insertion seulement)
GRANT INSERT ON library_db.payments TO 'role_librarian';
-- Lecture des membres et des collègues : vues v_librarian_members et
-- v_staff_directory (03)

-- ---------------------------------------------------------------------
-- 5. role_accountant — propriétaire de fines et payments
-- ---------------------------------------------------------------------
GRANT SELECT, INSERT ON library_db.fines TO 'role_accountant';
-- Encaisser ou annuler (annulation toujours attribuée : ck_fines_waived)
GRANT UPDATE (status, waived_by) ON library_db.fines TO 'role_accountant';
GRANT INSERT ON library_db.payments TO 'role_accountant';
-- Émettre une amende de retard : il lui faut les dates de l'emprunt
GRANT SELECT (loan_id, member_id, due_date, return_date)
    ON library_db.loans TO 'role_accountant';
-- Lecture des paiements sans carte et des salaires : vues
-- v_accountant_payments et v_staff_salaries (03)

-- ---------------------------------------------------------------------
-- 6. role_auditor — lecture seule, aucune écriture
-- ---------------------------------------------------------------------
GRANT SELECT ON library_db.fines TO 'role_auditor';
-- Emprunts et paiements (sans carte) : vues v_auditor_loans et
-- v_accountant_payments (03). Journal d'audit : ajouté en P7 (05_audit.sql).

-- ---------------------------------------------------------------------
-- 7. role_member — catalogue + ses propres emprunts/réservations/amendes
--    LIMITE : MySQL n'a pas de sécurité par ligne. Le filtre
--    « ses propres lignes » (WHERE member_id = id de la session) est
--    appliqué par l'application, avec des requêtes préparées (P5).
--    MySQL garantit le reste : pas d'écriture sur les emprunts, aucune
--    lecture de members, staff, users ou payments.
-- ---------------------------------------------------------------------
GRANT SELECT ON library_db.books TO 'role_member';
-- Disponibilité seulement (pas l'emplacement ni la date d'acquisition)
GRANT SELECT (copy_id, book_id, status) ON library_db.copies TO 'role_member';
GRANT SELECT (loan_id, member_id, copy_id, loan_date, due_date, return_date)
    ON library_db.loans TO 'role_member';
-- Réserver un livre et annuler sa réservation
GRANT SELECT, INSERT ON library_db.reservations TO 'role_member';
GRANT UPDATE (status) ON library_db.reservations TO 'role_member';
GRANT SELECT (fine_id, loan_id, amount, reason, status, issued_date)
    ON library_db.fines TO 'role_member';

-- ---------------------------------------------------------------------
-- 8. Comptes de l'application (un par rôle)
--    Mot de passe aléatoire à la création : aucun secret dans Git.
--    Les vrais mots de passe sont fixés ensuite par
--    scripts/set_app_passwords.sh (fichier local hors Git).
--    Ces comptes servent aussi aux tests de privilèges
--    (scripts/test_privileges.sh).
-- ---------------------------------------------------------------------
CREATE USER IF NOT EXISTS 'app_auth'@'localhost'       IDENTIFIED BY RANDOM PASSWORD;
CREATE USER IF NOT EXISTS 'app_admin'@'localhost'      IDENTIFIED BY RANDOM PASSWORD;
CREATE USER IF NOT EXISTS 'app_librarian'@'localhost'  IDENTIFIED BY RANDOM PASSWORD;
CREATE USER IF NOT EXISTS 'app_accountant'@'localhost' IDENTIFIED BY RANDOM PASSWORD;
CREATE USER IF NOT EXISTS 'app_auditor'@'localhost'    IDENTIFIED BY RANDOM PASSWORD;
CREATE USER IF NOT EXISTS 'app_member'@'localhost'     IDENTIFIED BY RANDOM PASSWORD;

GRANT 'role_app_auth'   TO 'app_auth'@'localhost';
GRANT 'role_admin'      TO 'app_admin'@'localhost';
GRANT 'role_librarian'  TO 'app_librarian'@'localhost';
GRANT 'role_accountant' TO 'app_accountant'@'localhost';
GRANT 'role_auditor'    TO 'app_auditor'@'localhost';
GRANT 'role_member'     TO 'app_member'@'localhost';

-- Rôle actif dès la connexion (sinon il faudrait SET ROLE à chaque fois)
SET DEFAULT ROLE 'role_app_auth'   TO 'app_auth'@'localhost';
SET DEFAULT ROLE 'role_admin'      TO 'app_admin'@'localhost';
SET DEFAULT ROLE 'role_librarian'  TO 'app_librarian'@'localhost';
SET DEFAULT ROLE 'role_accountant' TO 'app_accountant'@'localhost';
SET DEFAULT ROLE 'role_auditor'    TO 'app_auditor'@'localhost';
SET DEFAULT ROLE 'role_member'     TO 'app_member'@'localhost';

-- ---------------------------------------------------------------------
-- 9. Vérification rapide (le détail est dans 99_privilege_tests.sql)
-- ---------------------------------------------------------------------
SELECT user, host, account_locked
FROM mysql.user
WHERE user LIKE 'app\_%'
ORDER BY user;
