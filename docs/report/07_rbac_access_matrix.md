# RBAC Access Matrix

> Responsable : Membre 2

# P2 — Role-Based Access Control (RBAC)

## Objectif

Mettre en place un contrôle d'accès basé sur les rôles
afin de respecter le principe du moindre privilège.

## Matrice des permissions

| Rôle | Ressource | Permissions |
|---|---|---|
| role_admin | books | SELECT, INSERT, UPDATE |
| role_admin | copies | SELECT, INSERT, UPDATE |
| role_admin | loans | SELECT, INSERT, UPDATE |
| role_admin | reservations | SELECT, INSERT, UPDATE |
| role_admin | users.is_active | UPDATE |
| role_admin | v_admin_users | SELECT |
| role_librarian | books | SELECT, INSERT, UPDATE |
| role_librarian | copies | SELECT, INSERT, UPDATE |
| role_librarian | loans | SELECT, INSERT, UPDATE |
| role_librarian | v_librarian_members | SELECT |
| role_accountant | v_accountant_payments | SELECT |
| role_auditor | v_auditor_loans | SELECT |
| role_member | books | SELECT |
| role_app | books, copies | SELECT |
| role_app | users (user_id, username, password_hash, role, is_active, failed_attempts, locked_until) | SELECT |
| role_app | users (failed_attempts, locked_until, last_login) | UPDATE |

## Protection des données sensibles

Les vues sécurisées limitent l'exposition des colonnes sensibles :

- v_admin_users : exclut password_hash.
- v_librarian_members : exclut cin, address et date_of_birth.
- v_accountant_payments : exclut card_number et card_holder.
- v_auditor_loans : autorise uniquement la consultation des emprunts.

## Tests de sécurité

Compte : test_admin@localhost

1. CURRENT_ROLE() : role_admin actif — PASS.
2. SELECT sur v_admin_users : autorisé — PASS.
3. SELECT password_hash FROM users : refusé (ERROR 1142) — PASS.
4. SELECT role FROM users : refusé (ERROR 1142) — PASS.

## Limites et travaux restants

- Les permissions de role_app pour le login PHP sont configurées ; leur intégration dans l'application PHP reste à valider.
- Les droits métier du comptable restent à préciser.
- La restriction d'accès aux données personnelles d'un membre
  nécessite une logique d'autorisation applicative.
- Les anciens privilèges doivent être révoqués séparément
  lors d'une migration depuis une configuration moins restrictive.
- Les tests de refus doivent être complétés pour les autres rôles.

## Conclusion

Le contrôle d'accès RBAC est opérationnel pour les permissions
configurées. Les tests administrateur démontrent que l'accès
direct aux données sensibles est refusé, tandis que les vues
autorisées restent accessibles.
