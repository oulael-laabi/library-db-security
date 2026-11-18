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

-- 2. Permissions du bibliothecaire
-- Permissions du membre
-- Consultation du catalogue uniquement
-- Administrateur fonctionnel de la bibliotheque
-- Gestion des utilisateurs et des operations courantes


-- Autoriser uniquement la modification du statut des comptes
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

-- 3. Verification des privileges

-- Responsable : Membre 2
