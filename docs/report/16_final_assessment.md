# 16. Final Security Assessment

> Responsible: Member 1 (Oula EL-LAABI)

This section assesses the security posture reached at the end of the project:
what each control achieves, how the CIA objectives of Section 4 are met, and the
residual risks that remain.

## 16.1 Phase status

| Phase | Deliverable | Status |
|---|---|---|
| P1 | Schema, ERD, data classification | Done |
| P2 | RBAC: one account per role, least-privilege views | Done |
| P3 | Authentication: bcrypt, lockout, sessions, CSRF | Done |
| P4 | Controlled SQL-injection vulnerability | Done |
| P5 | Remediation: prepared statements, whitelisting | Done |
| P6 | Encryption at rest (8 columns, AES-256, keyed CIN hash) | Done |
| P7 | Append-only audit log with triggers | Done |
| P8 | Encrypted backup + verified restore | Done |
| P9 | MySQL hardening | Done |
| P10 | Incident simulation and investigation | Done |

## 16.2 How the CIA objectives are met

**Confidentiality.** Passwords are bcrypt hashes that no role can read (C1).
Personal identifiers are encrypted at rest, so a stolen database file or backup
yields only ciphertext (C2). Each role sees only the columns it needs, through
least-privilege views (C3); a member sees only their own data (C4); the server
listens on `127.0.0.1` with TLS available (C5).

**Integrity.** Foreign keys, `CHECK` constraints and `ENUM`s enforce valid data
(P1). Prepared statements stop SQL injection (P5). No role may `DELETE` from
`fines` or `payments`, and every sensitive change is attributed and recorded in
an append-only audit log (P7).

**Availability.** A consistent, encrypted backup can be restored into a separate
database, and the restore is verified byte-for-byte by checksum (P8).

## 16.3 The central result

The project's strongest evidence is that **least privilege holds even when the
application is compromised**. With a real SQL-injection foothold running as
`app_member`, the attacker reads only that role's own rows; MySQL refuses
(`ERROR 1142`) every attempt to reach password hashes, member identities, staff
salaries or card data. Security does not depend on the PHP code being
flawless — the database enforces it.

## 16.4 Threat-to-control mapping

| Threat | Primary control |
|---|---|
| Stolen credentials from the DB | Bcrypt hashing + no `SELECT` on `password_hash` (P3/P2) |
| SQL injection | Prepared statements + per-role account (P5/P2) |
| Privilege escalation via the app | One MySQL account per role, least privilege (P2) |
| Stolen database file or backup | AES-256 encryption at rest + encrypted backups (P6/P8) |
| Brute-force login | Account lockout after 5 failures (P3) |
| Repudiation / insider change | Append-only audit log with triggers (P7) |
| Data loss | Verified encrypted backup and restore (P8) |

## 16.5 Residual risks

- **Key management is manual.** Encryption and backup keys are files under
  `keys/` (git-ignored); there is no HSM or automated rotation. Loss of a key
  makes the affected data unrecoverable.
- **Full card numbers are retained** to demonstrate encryption; a real system
  should tokenise them (see Section 17 and 4.7).
- **No transport encryption is enforced by default** (TLS is available, not
  required) and there is no rate limiting beyond per-account lockout.
- **The audit log and backups are only as trustworthy as the host**: a root-level
  compromise of the database server is outside the model.
- **Write paths for encrypted fields** (creating a member, editing a phone) are
  not yet implemented in the application and would need to encrypt on write.

## 16.6 Conclusion of the assessment

Every planned control is implemented and tested, and the core security
property — containment of an application compromise by the database — is
demonstrated rather than merely claimed. The residual risks above are understood
and are addressed by the recommendations in Section 17.
