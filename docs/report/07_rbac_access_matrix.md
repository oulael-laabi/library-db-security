# 7. RBAC and Access-Control Matrix

> Responsible: Member 2 (Mohammed Adam MEZZAT) · Architecture decision (one account per role): Member 1 (Oula EL-LAABI)
> Scripts: `sql/02_users_roles.sql`, `sql/03_views_least_privilege.sql` · Evidence: `evidence/P02_rbac/`

## 7.1 Roles

The system has five business roles, plus one technical role for the login step. Each role matches a real job in the library and the data it owns (section 4.3).

| Role | Who | Business need |
|---|---|---|
| `role_admin` | System administrator | Create, deactivate and unlock accounts; manage staff records (HR) |
| `role_librarian` | Librarians at the desk | Catalogue, copies, loans, returns, reservations, member registration |
| `role_accountant` | Accountant | Issue, collect and waive fines; record payments; read salaries |
| `role_auditor` | Internal auditor | Read-only control of loans, fines and payments |
| `role_member` | Library members | Search the catalogue; see their own loans, reservations and fines; reserve a book |
| `role_app_auth` | Login process only | Check a password and update the failed-attempt counter |

## 7.2 One MySQL account per role

The PHP application does not use a single all-powerful account. It connects to MySQL in two steps:

1. **Login.** The application connects as `app_auth`. This account can only read the columns needed by `password_verify()` and update the failed-attempt counter. It cannot read the catalogue, members or payments.
2. **After login.** `db.php` opens the connection with the account of the user's role: `app_librarian`, `app_accountant`, `app_auditor`, `app_member` or `app_admin`. Each account has exactly one role, set as its default role.

**Why.** Least privilege is then enforced by the database itself, not only by the PHP code. If an attacker finds an SQL injection on a member page, the injected query runs with `app_member` privileges: MySQL still refuses to read `members.cin`, `payments.card_number` or `staff.salary`. With a single application account, the same injection would reach everything the application can reach. The SQL injection tests of phases 4 and 5 use this property.

**Limit.** MySQL has no row-level security. `app_member` can read the `loans` table, so the filter "only my own loans" (`WHERE member_id = ?`, with the member ID taken from the session) is applied by the application, with prepared statements (section 10). MySQL guarantees everything else: a member account cannot write to `loans`, cannot read `members`, `staff`, `users` or `payments`, and cannot delete anything.

## 7.3 Access-control matrix

S = SELECT, I = INSERT, U = UPDATE. Columns in brackets mean the privilege is limited to those columns. "view" means the role reads the data only through a least-privilege view (section 8). An empty cell means no access.

| Table | admin | librarian | accountant | auditor | member | app_auth |
|---|---|---|---|---|---|---|
| `users` | I (username, password_hash, role, is_active); U (is_active, failed_attempts, locked_until); S via `v_admin_users` | | | | | S (login columns, incl. password_hash); U (failed_attempts, locked_until, last_login) |
| `staff` | S, I, U | S via `v_staff_directory` (name, position) | S via `v_staff_salaries` | S via `v_staff_directory` | | S (staff_id, user_id) |
| `members` | | I; U (email, phone, address, membership_status); S via `v_librarian_members` | | | | S (member_id, user_id) |
| `books` | | S, I, U | | | S | |
| `copies` | | S, I, U | | | S (copy_id, book_id, status) | |
| `loans` | | S, I, U | S (loan_id, member_id, due_date, return_date) | S via `v_auditor_loans` | S (own loans, filtered by the app) | |
| `reservations` | | S, I, U | | | S, I; U (status) | |
| `fines` | | S | S, I; U (status, waived_by) | S | S (own fines, without waived_by) | |
| `payments` | | I | I; S via `v_accountant_payments` | S via `v_accountant_payments` | | |

Rules that hold for the whole matrix:

- **No `DELETE` for any role.** Accounts are deactivated, loans are closed, fines are waived with attribution: history is never erased (integrity requirements, section 4).
- **Nobody reads `password_hash` except `app_auth`.** The administrator can write a hash when creating an account, but cannot read it back.
- **Card numbers, CIN numbers and salaries** are never granted directly. Only the accountant reads salaries, through `v_staff_salaries`.
- **The auditor cannot write anything.**
- **No global privilege.** No application account has a privilege on `*.*`.

A detail of MySQL explains some grants: an `UPDATE ... WHERE user_id = ?` also needs `SELECT` on `user_id`. This is why the administrator has `SELECT (user_id)` on `users`, and the librarian has `SELECT (member_id)` on `members`, next to their `UPDATE` privileges. Without it, deactivating an account fails with `ERROR 1143`.

## 7.4 Implementation

| File | Content |
|---|---|
| `sql/02_users_roles.sql` | `CREATE ROLE`, `GRANT` per role, `CREATE USER` for the six application accounts, role assignment, `SET DEFAULT ROLE` |
| `sql/03_views_least_privilege.sql` | Six least-privilege views and their grants (section 8) |
| `sql/98_reset_roles.sql` | Clean reset (`DROP USER`, `DROP ROLE`), lab VM only |
| `scripts/set_app_passwords.sh` | Generates a strong password per account and writes it to `config/db_accounts.env` (mode 600, ignored by Git) |
| `sql/99_privilege_tests.sql` | `SHOW GRANTS`, role assignments, control queries (no `DELETE`, no global privilege, who reads `password_hash`); evidence: `evidence/P02_rbac/p2_grants_overview.txt` |
| `scripts/demo_grant_revoke.sh` | `GRANT` / `REVOKE` demonstration seen from the account |
| `scripts/test_privileges.sh` | 39 allowed/denied tests, one connection per account |

Accounts are created with `IDENTIFIED BY RANDOM PASSWORD`, so no password is ever stored in the repository.

## 7.5 Privilege testing

`scripts/test_privileges.sh` connects with each account and runs queries that must succeed (ALLOW) or be refused by MySQL (DENY, `ERROR 1142` for a table or `ERROR 1143` for a column). Allowed writes run inside a transaction that is rolled back, so the test data does not change.

Result: **39 PASS, 0 FAIL** (evidence: `evidence/P02_rbac/p2_privilege_tests.txt`). Examples:

| Account | Query | Expected | Result |
|---|---|---|---|
| `app_admin` | `UPDATE users SET is_active=0 WHERE user_id=22` | ALLOW | Success |
| `app_admin` | `SELECT password_hash FROM users` | DENY | `ERROR 1143 … for column 'password_hash'` |
| `app_librarian` | `SELECT cin FROM members` | DENY | `ERROR 1143 … for column 'cin'` |
| `app_accountant` | `UPDATE fines SET amount=1` | DENY | `ERROR 1143 … for column 'amount'` |
| `app_auditor` | `UPDATE fines SET status='paid'` | DENY | `ERROR 1142 … for table 'fines'` |
| `app_member` | `UPDATE loans SET due_date='2030-01-01'` | DENY | `ERROR 1142 … for table 'loans'` |
| `app_auth` | `SELECT title FROM books` | DENY | `ERROR 1142 … for table 'books'` |

### GRANT / REVOKE demonstration

`scripts/demo_grant_revoke.sh` shows that a privilege change takes effect on the account immediately (evidence: `evidence/P02_rbac/p2_grant_revoke_demo.txt`). The member account has no right on `staff`, which holds salaries and phone numbers.

| Step | Administrator | `app_member` runs `SELECT … FROM staff` |
|---|---|---|
| 1. Before | `SHOW GRANTS`: no privilege on `staff` | `ERROR 1142 … for table 'staff'` |
| 2. GRANT | `GRANT SELECT ON library_db.staff TO 'role_member'` | 2 rows returned |
| 3. REVOKE | `REVOKE SELECT ON library_db.staff FROM 'role_member'` | `ERROR 1142` again |

The privilege is granted to the **role**, not to the account: every account holding `role_member` gains and loses it at the same time. This is the main advantage of RBAC: changing what a job may do is one statement, not one per user. The script always ends with the `REVOKE`, even if a step fails, so the demonstration cannot leave an excessive privilege behind.
