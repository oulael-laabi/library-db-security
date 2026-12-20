# 5. Threat Model

> Responsible: Member 4
> Related: section 4 (assets, CIA), section 7 (RBAC), sections 9–10 (the SQL injection this model predicts)

This section describes who might attack the Library Management System, what they are after, and where they could get in. It is deliberately scoped to the database and the application in front of it, which is what the project secures.

## 5.1 Assets at stake

The high-value assets are those of section 4.2, ranked here by what an attacker gains from them:

| Asset | What the attacker gains |
|---|---|
| `users.password_hash` | Account takeover; offline cracking of every account, including the administrator. |
| `members.cin`, `address`, `date_of_birth`, `phone` | Identity theft; privacy breach under Moroccan Law 09-08 (CNDP). |
| `payments.card_number`, `card_holder` | Payment-card fraud. |
| `staff.salary` | Confidential HR disclosure. |
| `loans`, `reservations` | Behavioural profiling: what each member reads. |
| `fines` | Financial fraud by waiving or deleting receivables (the P10 scenario). |

## 5.2 Threat actors

| Actor | Motivation | Assumed capability |
|---|---|---|
| **External attacker** (no account) | Steal data, deface, pivot | Can reach the login page and any public endpoint; no credentials. |
| **Malicious member** (`role_member`) | Read other members' data, erase own fines | A valid low-privilege session; can send crafted input to every member page. |
| **Malicious / careless staff** (librarian, accountant) | Abuse of legitimate access, data exfiltration | A valid business session with wider privileges. |
| **Compromised privileged account** (admin) | Mass disclosure, tampering | Full administrative rights; the subject of the P10 investigation. |
| **Insider with DB access** | Read data at rest | Can read raw table files or backups. |

The primary actor for phases 4 and 5 is the **malicious member**: the lowest-privileged account that can still reach a data-driven page.

## 5.3 Attack surfaces

| Surface | Exposure | Main risk |
|---|---|---|
| Login form (`login.php`) | Anonymous | Credential stuffing, brute force, SQL injection in the username. |
| Authenticated pages (catalogue, loans, search) | Any logged-in user | **SQL injection** through search and filter parameters; broken access control. |
| Session cookie | Any logged-in user | Session hijacking / fixation; CSRF on state-changing actions. |
| MySQL accounts | Application only | A single over-privileged account would turn any injection into full compromise. |
| Data at rest (table files, backups) | Infrastructure | Disclosure of plaintext sensitive columns. |
| Error messages and logs | Depends on configuration | Information leak (SQL structure, file paths) that helps an attacker. |

## 5.4 Trust boundaries and a key consequence

The main trust boundary is between the browser (untrusted input) and the database. The application sits on it and must treat every value from the browser as hostile.

A second boundary is inside the application itself, created by the "one MySQL account per role" design (section 7.2): each page talks to MySQL with the account of its role.

This design has a consequence that the threat model must state explicitly:

- **After login**, a page runs as `app_member` (or the user's role). An SQL injection there is contained by least privilege: it reaches only what that role may read (demonstrated in section 9).
- **Before login**, every page runs as `app_auth`, the only account that can read `users.password_hash`. An SQL injection on an *anonymous* page would therefore not be contained — it could reach the password hashes. The deliberately vulnerable page of phase 4 is for this reason gated behind a member session, a lab-only configuration flag, and loopback-only access, so that the demonstration always runs as `app_member` and never as `app_auth`.

## 5.5 Mitigations mapped to threats

| Threat | Mitigation | Phase |
|---|---|---|
| SQL injection | Prepared statements, bound parameters, input validation; least-privilege accounts limit the blast radius | 5, 2 |
| Credential theft | Bcrypt (cost 12); no role reads `password_hash`; lockout after 5 failed attempts | 3 |
| Broken access control | RBAC with one MySQL account per role; least-privilege views; server-side role checks | 2 |
| Session hijacking / CSRF | `HttpOnly`, `SameSite=Strict`, `Secure` (prod) cookies; CSRF tokens; session-ID regeneration | 3 |
| Data disclosure at rest | AES-256 encryption of the most sensitive columns; key management | 6 |
| Financial fraud / tampering | No `DELETE` for any role; mandatory attribution (`waived_by`, `received_by`); audit trail | 1, 2, 7 |
| Information leak via errors | Generic error pages in production; SQL details only in the server log | 5, 6 |
| Incident response | Audit log + web-server log support investigation | 7, 10 |
