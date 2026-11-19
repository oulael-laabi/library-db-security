-- ============================================
-- P2 - RBAC ET MOINDRE PRIVILEGE
-- Responsable : Membre 2
-- Base de donnees : library_db
-- ============================================

-- 1. Creation des roles

CREATE ROLE IF NOT EXISTS
    'role_admin',
    'role_librarian',
    'role_accountant',
    'role_member',
    'role_auditor',
    'role_app';

-- 2. Permissions de l'administrateur
-- Gestion fonctionnelle de la bibliotheque
-- Modification limitee du statut des comptes utilisateurs
GRANT UPDATE (is_active)
ON library_db.users
TO 'role_admin';

GRANT SELECT, INSERT, UPDATE
ON library_db.books
TO 'role_admin';

GRANT SELECT, INSERT, UPDATE
ON library_db.copies
TO 'role_admin';

GRANT SELECT, INSERT, UPDATE
ON library_db.loans
TO 'role_admin';

GRANT SELECT, INSERT, UPDATE
ON library_db.reservations
TO 'role_admin';

GRANT SELECT
ON library_db.books
TO 'role_member';

GRANT SELECT, INSERT, UPDATE
ON library_db.books
TO 'role_librarian';

GRANT SELECT, INSERT, UPDATE
ON library_db.copies
TO 'role_librarian';

GRANT SELECT, INSERT, UPDATE
ON library_db.loans
TO 'role_librarian';

-- Permissions minimales de l'application PHP
-- Consultation du catalogue et des exemplaires

GRANT SELECT
ON library_db.books
TO 'role_app';

GRANT SELECT
ON library_db.copies
TO 'role_app';

-- Permissions du login PHP
-- Lecture limitee aux colonnes necessaires a l'authentification
GRANT SELECT (user_id, username, password_hash, role, is_active, failed_attempts, locked_until)
ON library_db.users TO 'role_app';

-- Mise a jour limitee au suivi des connexions et au verrouillage
GRANT UPDATE (failed_attempts, locked_until, last_login)
ON library_db.users TO 'role_app';

-- 3. Verification des privileges

-- Responsable : Membre 2

-- ============================================
-- Compte applicatif PHP
-- ============================================

-- Création du compte sans mot de passe en clair dans Git.
-- Le mot de passe doit être configuré localement
-- par l'administrateur MySQL avant utilisation.

CREATE USER IF NOT EXISTS 'app_library'@'localhost'
IDENTIFIED WITH caching_sha2_password
BY RANDOM PASSWORD;

GRANT 'role_app' TO 'app_library'@'localhost';

SET DEFAULT ROLE 'role_app'
TO 'app_library'@'localhost';

-- ============================================
-- Comptes de test RBAC
-- ============================================

CREATE USER IF NOT EXISTS 'test_admin'@'localhost'
IDENTIFIED BY RANDOM PASSWORD;
CREATE USER IF NOT EXISTS 'test_librarian'@'localhost'
IDENTIFIED BY RANDOM PASSWORD;
CREATE USER IF NOT EXISTS 'test_accountant'@'localhost'
IDENTIFIED BY RANDOM PASSWORD;
CREATE USER IF NOT EXISTS 'test_auditor'@'localhost'
IDENTIFIED BY RANDOM PASSWORD;
CREATE USER IF NOT EXISTS 'test_member'@'localhost'
IDENTIFIED BY RANDOM PASSWORD;

GRANT 'role_admin' TO 'test_admin'@'localhost';
GRANT 'role_librarian' TO 'test_librarian'@'localhost';
GRANT 'role_accountant' TO 'test_accountant'@'localhost';
GRANT 'role_auditor' TO 'test_auditor'@'localhost';
GRANT 'role_member' TO 'test_member'@'localhost';

SET DEFAULT ROLE 'role_admin' TO 'test_admin'@'localhost';
SET DEFAULT ROLE 'role_librarian' TO 'test_librarian'@'localhost';
SET DEFAULT ROLE 'role_accountant' TO 'test_accountant'@'localhost';
SET DEFAULT ROLE 'role_auditor' TO 'test_auditor'@'localhost';
SET DEFAULT ROLE 'role_member' TO 'test_member'@'localhost';
