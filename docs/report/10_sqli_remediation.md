# 10. SQL Injection Prevention and Secure Coding

> Responsible: Member 4
> Code: `app/public/search.php` (view `app/views/search.php`) · Test: `scripts/test_sqli.sh` · Evidence: `evidence/P05_remediation_sqli/`

Phase 5 secures the component that phase 4 broke. `search.php` is the same page as `search_vuln.php` — same role, same MySQL account (`app_member`), same data — but the query is now built safely. The same attacks are replayed to prove the fix.

## 10.1 The five defences

| # | Defence | How it is implemented in `search.php` |
|---|---|---|
| 1 | **Prepared statement** | The SQL text is fixed and sent to MySQL once; it is never concatenated with input. |
| 2 | **Bound parameter** | The search term is passed as a bound value (`?`), so `'%term%'` is data, never code. `PDO::ATTR_EMULATE_PREPARES` is `false` (`db.php`), so the prepare is real and server-side. |
| 3 | **Server-side validation** | The term is capped at 100 characters. The search column is chosen from a **closed list** (`title`, `author`, `category`): a column name cannot be a bound parameter, so it must be whitelisted, never taken from raw input. |
| 4 | **Secure error handling** | `PDOException` is caught locally; the user sees a generic message, while the SQL detail goes only to the server log — even in `dev` mode. |
| 5 | **Least-privileged account** | The page still runs as `app_member` (phase 2), so even a hypothetical new flaw stays bounded. |

The core of the fix:

```php
$term = '%' . strtr($q, ['\\' => '\\\\', '%' => '\\%', '_' => '\\_']) . '%'; // escape LIKE wildcards
$sql  = "SELECT book_id, title, author, category, publication_year
           FROM books WHERE $field LIKE ? ESCAPE '\\\\' ORDER BY title";       // $field from the closed list
$st = db()->prepare($sql);
$st->execute([$term]);                                                         // the term is data, not code
```

The `%` and `_` LIKE wildcards are escaped so that a search for a literal `%` does not match every row.

## 10.2 Why this prevents the injection

A prepared statement sends the query and the data to MySQL **separately**. MySQL parses and plans the fixed SQL first, then binds the user value into a placeholder. The value is never parsed as SQL. A `'`, a `UNION SELECT` or a `-- -` in the search field is therefore just text inside the `LIKE` pattern: it can change *what is searched for*, never *what the query does*. This removes the root cause of section 9.4 — code and data are no longer mixed.

## 10.3 Verification — before and after

`scripts/test_sqli.sh` logs in as the member `s.bennani` and sends each payload to both pages. Evidence: `evidence/P05_remediation_sqli/p5_sqli_tests.txt` (**13 PASS, 0 FAIL**) and the screenshots below.

| Test (same input on both pages) | Vulnerable `search_vuln.php` | Secure `search.php` |
|---|---|---|
| Normal search `the` | 1 book | 1 book (still works) |
| `zzz' OR '1'='1' -- -` | 30 books (all) | **0 results** |
| `zzz' UNION … FROM loans -- -` | 64 loans (leak) | **0 results** |
| `zzz' UNION … FROM fines -- -` | 17 fines (leak) | **0 results** |
| `zzz' UNION … FROM users -- -` | `1142` denied (by phase 2) | **0 results** |
| `'` alone | SQL error shown | no SQL error shown |

Screenshots: `01_avant_union_loans_fuite.png` (before: 64 loans) vs `02_apres_union_loans_0.png` (after: 0 results) — the same attack, no longer exploitable. `03_apres_recherche_normale.png` and `04_apres_recherche_auteur.png` show that a legitimate search still returns books, so the fix does not break the feature.

## 10.4 Summary

The attack that leaked every member's loans and fines now returns nothing, while normal searches keep working. Two layers act together: the prepared statement stops the injection at the application, and the least-privilege account (phase 2) would contain any residual flaw at the database. This is defence in depth: a single mistake in either layer does not, on its own, expose the data.
