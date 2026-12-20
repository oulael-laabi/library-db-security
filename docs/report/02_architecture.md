# 2. System Architecture

> Responsible: Member 1 + Member 3
> Related: section 6 (authentication), section 7 (RBAC), section 8 (least-privilege views)

## 2.1 Technology stack

| Layer | Technology |
|---|---|
| Database | MySQL 8.0 (InnoDB, `utf8mb4`), bound to `127.0.0.1` |
| Application | PHP 8, PDO with real prepared statements (`ATTR_EMULATE_PREPARES = false`) |
| Web server | Apache + `mod_php`, or the PHP built-in server for testing |
| Environment | Course lab VM, Ubuntu 24.04 |

No external framework is used; the application is a small, auditable code base so that every security control is visible.

## 2.2 Application layers

The application follows a lightweight MVC pattern (detailed in section 6.1):

| Layer | Location | Responsibility |
|---|---|---|
| Model | `app/includes/*.php` | All SQL, always through prepared statements |
| Controller | `app/public/*.php` | Session, role and CSRF checks; input validation; calls the model |
| View | `app/views/*.php` | HTML only; every value escaped with `e()` (`htmlspecialchars`) |
| Shared | `app/includes/bootstrap.php` | Configuration, security headers, error handler, session |

Only `app/public/` is served by the web server. Configuration, includes and views cannot be requested directly. Secrets (MySQL account passwords, encryption keys) live outside the web root and outside Git.

## 2.3 Security architecture: one MySQL account per role

The central architectural decision is that the application does **not** use a single all-powerful database account. It connects to MySQL in two steps (section 7.2):

1. **Login** uses the technical account `app_auth`, which can only read the login columns of `users` and update the failed-attempt counter.
2. **After login**, every page connects with the account of the user's role (`app_admin`, `app_librarian`, `app_accountant`, `app_auditor`, `app_member`).

Because of this, least privilege is enforced by the database engine, not only by PHP. If an attacker finds an SQL injection on a member page, the injected query runs with `app_member` privileges, and MySQL still refuses to read `password_hash`, `members.cin`, `staff.salary` or `payments` — as phase 4 demonstrates. This is the foundation of the defence-in-depth model used throughout the project.

## 2.4 Request flow (authenticated page)

```
Browser
  │  HTTP(S) request (session cookie: HttpOnly, SameSite=Strict, Secure in prod)
  ▼
app/public/<page>.php  ── bootstrap: security headers, session, idle timeout
  │  require_role(...)         access control (returns 403 if the role is wrong)
  │  csrf_verify()             on every POST
  │  input validation
  ▼
app/includes/<model>.php  ── prepared statements only
  │  db() → PDO as 'app_' . role ;  SET @app_user_id = <user id>  (for P7 audit)
  ▼
MySQL (library_db)  ── RBAC + least-privilege views + CHECK/UNIQUE constraints
  │  result rows
  ▼
app/views/<view>.php  ── HTML, every value escaped with e()
```

## 2.5 Defence-in-depth summary

The system does not rely on a single control. Each request passes several independent layers, so one mistake does not, on its own, expose the data:

| Layer | Control | Section |
|---|---|---|
| Transport / session | `HttpOnly`, `SameSite=Strict`, `Secure` cookies; CSRF tokens; idle timeout; session-ID regeneration | 6 |
| Application | Server-side role checks; input validation; prepared statements; output escaping | 6, 10 |
| Database access | One MySQL account per role; least-privilege grants and views; no `DELETE` | 7, 8 |
| Data | Constraints (`CHECK`, `UNIQUE`); encryption of sensitive columns at rest | 3, 11 |
| Operations | Audit logging; backup and recovery; hardening | 12, 13, 14 |

## 2.6 Repository layout

| Path | Content |
|---|---|
| `sql/` | Database creation, roles, views, encryption, audit, detection queries |
| `app/includes/` | Models, authentication, DB connection, crypto, audit helpers |
| `app/public/` | Controllers (the only web-exposed directory) |
| `app/views/` | HTML templates |
| `app/vulnerable/` | The deliberately vulnerable page (lab only, P4) |
| `scripts/` | Password setup, privilege/auth/SQLi tests, backup/restore, hardening checks |
| `config/`, `keys/` | Secrets, kept out of Git |
| `evidence/` | Proof for each phase (P01–P10) |
| `docs/` | This report and the ERD |
