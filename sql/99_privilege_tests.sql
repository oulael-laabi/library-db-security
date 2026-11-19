-- =====================================================================
-- P2 - VÉRIFICATIONS RBAC (côté administrateur)
-- Responsable : Membre 2
-- À exécuter en tant qu'administrateur MySQL : sudo mysql < sql/99_privilege_tests.sql
--
-- Ce fichier montre CE QUI EST ACCORDÉ (SHOW GRANTS, rôles, vues) et
-- fait la démonstration GRANT / REVOKE.
-- Les tests « autorisé / refusé » compte par compte sont dans
-- scripts/test_privileges.sh (il faut se connecter avec chaque compte).
-- =====================================================================

USE library_db;

-- 1. Privilèges de chaque rôle
SHOW GRANTS FOR 'role_app_auth';
SHOW GRANTS FOR 'role_admin';
SHOW GRANTS FOR 'role_librarian';
SHOW GRANTS FOR 'role_accountant';
SHOW GRANTS FOR 'role_auditor';
SHOW GRANTS FOR 'role_member';

-- 2. Rôle attribué à chaque compte et rôle actif par défaut
SELECT to_user AS compte, from_user AS role_attribue
FROM mysql.role_edges
WHERE to_user LIKE 'app\_%'
ORDER BY to_user;

SELECT user AS compte, default_role_user AS role_par_defaut
FROM mysql.default_roles
WHERE user LIKE 'app\_%'
ORDER BY user;

-- 3. Comptes de l'application : présents, non verrouillés, plugin moderne
SELECT user, host, plugin, account_locked
FROM mysql.user
WHERE user LIKE 'app\_%'
ORDER BY user;

-- 4. Aucun compte de l'application n'a de privilège global (*.*)
--    Résultat attendu : 0 ligne
SELECT user, host
FROM mysql.user
WHERE user LIKE 'app\_%'
  AND (Select_priv = 'Y' OR Insert_priv = 'Y' OR Update_priv = 'Y'
       OR Delete_priv = 'Y' OR Drop_priv = 'Y' OR Grant_priv = 'Y'
       OR Super_priv = 'Y' OR File_priv = 'Y');

-- 5. Aucun rôle n'a DELETE sur la base (on désactive, on ne supprime pas)
--    Résultat attendu : 0 ligne
SELECT GRANTEE, TABLE_NAME, PRIVILEGE_TYPE
FROM information_schema.TABLE_PRIVILEGES
WHERE TABLE_SCHEMA = 'library_db' AND PRIVILEGE_TYPE = 'DELETE';

-- 6. Qui peut lire password_hash ? Résultat attendu : role_app_auth seul
SELECT GRANTEE, PRIVILEGE_TYPE
FROM information_schema.COLUMN_PRIVILEGES
WHERE TABLE_SCHEMA = 'library_db'
  AND TABLE_NAME = 'users' AND COLUMN_NAME = 'password_hash'
  AND PRIVILEGE_TYPE = 'SELECT';
-- (role_admin a INSERT sur cette colonne : il écrit le hash d'un nouveau
--  compte, fourni par password_hash() en PHP, sans pouvoir le relire.)

-- 7. Vues de moindre privilège
SELECT TABLE_NAME, SECURITY_TYPE, DEFINER
FROM information_schema.VIEWS
WHERE TABLE_SCHEMA = 'library_db'
ORDER BY TABLE_NAME;

-- 8. Démonstration GRANT / REVOKE
--    Le membre n'a aucun droit sur la table staff (salaires, téléphones).
--    On lui accorde temporairement SELECT sur staff, puis on le retire.
GRANT SELECT ON library_db.staff TO 'role_member';
SHOW GRANTS FOR 'role_member';      -- la ligne « GRANT SELECT ON staff » apparaît
REVOKE SELECT ON library_db.staff FROM 'role_member';
SHOW GRANTS FOR 'role_member';      -- elle a disparu
-- Pour voir l'effet côté compte : se connecter en app_member entre les
-- deux étapes et lancer SELECT full_name FROM staff (autorisé puis ERROR 1142).
