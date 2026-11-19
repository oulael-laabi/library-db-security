-- P2 – Tests de privilèges (accès autorisés / refusés par rôle)
-- ============================================
-- P2 - TESTS DE PRIVILEGES RBAC
-- Responsable : Membre 2
-- Base : library_db
-- ============================================

USE library_db;

-- Verification des roles
SELECT CURRENT_ROLE();

-- Verification des permissions
SHOW GRANTS FOR 'role_librarian';
SHOW GRANTS FOR 'role_accountant';
SHOW GRANTS FOR 'role_auditor';
SHOW GRANTS FOR 'role_member';
SHOW GRANTS FOR 'role_admin';
SHOW GRANTS FOR 'role_app';

-- Verification de l'existence des vues
SELECT
    TABLE_NAME,
    SECURITY_TYPE
FROM information_schema.VIEWS
WHERE TABLE_SCHEMA = 'library_db'
ORDER BY TABLE_NAME;

-- Verification des comptes de test
SELECT
    user,
    host,
    account_locked
FROM mysql.user
WHERE user LIKE 'test_%';
-- Responsable : Membre 2

