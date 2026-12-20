# Library Management System — Database Security Project

**Course:** Database Security — IA-4A, Semester 7
**Institution:** Université Internationale de Rabat (UIR)
**Date:** December 2026
**Repository:** `github.com/oulael-laabi/library-db-security` (private)

## Team and responsibilities

| Member | Role | Phases |
|---|---|---|
| Oula EL-LAABI (Member 1) | Database architect & integration | P1, report coordination |
| Adam MEZZAT (Member 2) | RBAC & hardening | P2, P9 |
| Othman KARAM (Member 3) | Authentication & application skeleton | P3 |
| Dina EL KETTANI (Member 4) | Application security & attacker | P4, P5, P10 (attack) |
| Saad KADDOUM (Member 5) | Encryption & backup | P6, P8 |
| Anas GUIRI (Member 6) | Auditing & incident investigation | P7, P10 (investigation) |

---

# Executive Summary

This project applies a complete database-security process to a realistic
**Library Management System** (PHP 8 + MySQL 8): the system is designed, built,
deliberately attacked, secured, monitored, backed up, hardened and investigated.
The emphasis is the database and its protection, not application features.

## Approach

Security is enforced **in the database**, not only in the application code. The
guiding decision is **one MySQL account per role**: the login page uses a minimal
`app_auth` account, and once a user is authenticated the application connects as
`app_admin`, `app_librarian`, `app_accountant`, `app_auditor` or `app_member`.
Each account holds only the privileges its role needs, granted column by column
and through least-privilege views. A flaw in the PHP layer is therefore contained
by MySQL itself.

## Headline results

- **Least privilege proven under attack.** A deliberate SQL-injection point
  (P4) run as `app_member` leaks that role's own data (loans, fines) but is
  stopped by MySQL with `ERROR 1142` when it reaches `users`, `members`, `staff`
  or `payments`: the password hashes cannot be stolen even with a working
  injection. The same page rewritten with prepared statements (P5) blocks the
  injection outright (13/13 tests pass).
- **Defence in depth.** Passwords are bcrypt-hashed and unreadable (P3);
  eight sensitive columns (CIN, address, salary, card data…) are **encrypted at
  rest** with AES-256 and a keyed CIN hash (P6); every sensitive change is
  written to an **append-only audit log** with database triggers (P7); the
  database is **backed up encrypted** and the restore is verified by checksum
  (P8); the server is hardened (P9).
- **Accountability and recovery.** An incident is simulated and investigated
  from the audit trail (P10), and a full restore is proven byte-for-byte
  identical to the source (P8).

## Document structure

Sections 1–2 describe the system and architecture; 3–4 the design and data
classification; 5 the threat model; 6–8 authentication, RBAC and least privilege;
9–10 the controlled vulnerability and its remediation; 11–13 encryption, auditing
and backup; 14 hardening; 15 the incident investigation; 16–18 the assessment,
recommendations and references.
