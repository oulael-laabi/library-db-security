# 17. Recommendations and Conclusion

> Responsible: Member 1 (Oula EL-LAABI), with the whole team

## 17.1 Recommendations for a production deployment

The system meets the objectives of this project. To move it toward production,
the following improvements are recommended, in rough priority order.

1. **Do not store full card numbers.** Follow PCI DSS: keep only the last four
   digits plus a token from the payment provider, instead of the full
   AES-encrypted number (Section 4.7). This removes the highest-value target.
2. **Require TLS for every connection**, application-to-database and
   client-to-application, rather than only making it available (C5).
3. **Move keys to a managed key store** (a KMS or HSM) with automated rotation,
   instead of files under `keys/`. Separate the data key, the CIN-hash pepper and
   the backup key, each with its own rotation schedule.
4. **Add a second authentication factor** for privileged roles (admin,
   accountant) and widen anti-automation beyond per-account lockout (per-IP rate
   limiting, exponential back-off).
5. **Centralise and protect the audit log.** Ship `audit_log` to an append-only,
   off-host collector so that a compromise of the database server cannot erase
   the trail; add alerting on the detection queries (Section 12).
6. **Automate and offsite the backups.** Schedule `backup.sh` (cron), keep a
   rolling encrypted history, store at least one copy off-site (3-2-1), and run
   periodic restore drills (Section 13).
7. **Implement the encrypted write paths.** Member creation and profile edits
   must encrypt on write and recompute `cin_hash`, with each decrypted read of
   sensitive data audited as `ACCESS_SENSITIVE` (Sections 11, 12).
8. **Add continuous checks**: automated dependency and configuration scanning,
   and regular penetration testing against the controlled-vulnerability baseline
   of P4/P5.

## 17.2 Lessons learned

- **Enforce security where it cannot be bypassed.** Putting authorisation in the
  database (one account per role, column grants, views) meant that an application
  bug could not leak the crown jewels — the single most valuable outcome.
- **Least privilege is testable.** Turning "the member account cannot read
  salaries" into an automated test (`ERROR 1142` expected) made the guarantee
  concrete and repeatable.
- **Encryption needs a plan for keys and uniqueness**, not just an algorithm: the
  IV format, the keyed CIN hash and key separation were as important as choosing
  AES-256.
- **Evidence matters.** Each phase produced reproducible proof (test transcripts,
  before/after screenshots, checksum comparisons), which is what turns a claim
  into an assessment.

## 17.3 Conclusion

The Library Management System demonstrates a full database-security lifecycle on a
realistic application: a classified data model, role-based access enforced by the
database, authenticated and audited access, encryption at rest, verified
encrypted backups, a hardened server, and a controlled attack that is both
contained and investigated. The project's central thesis — that **the database,
not the application, should be the last line of defence** — is validated by the
fact that a working SQL injection still cannot steal the data that matters. The
recommendations above outline the path from this solid baseline to a
production-grade deployment.
