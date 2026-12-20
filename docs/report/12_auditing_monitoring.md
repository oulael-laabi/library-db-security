# 12. Auditing and Monitoring

> Responsible: Member 6

## 12.1 Objective

The auditing system provides accountability,
traceability and security monitoring for the
Library Database Security project.

## 12.2 Audit architecture

The audit_log table records:

- Event identifier and timestamp.
- Application user identifier.
- MySQL account.
- Event and resource types.
- Resource identifier.
- Success or failure status.
- IP address.
- Controlled event details.

Application-level logging is combined with
database triggers to monitor security events
and important database modifications.

## 12.3 Monitored operations

The implemented auditing mechanisms cover:

- Successful and failed authentication.
- Unknown usernames and blocked logins.
- User logout.
- Fine creation, modification and deletion.
- Fine waivers.
- Payment creation, modification and deletion.
- Account status and role changes.

## 12.4 Audit log protection

The audit system follows the principle of
least privilege.

Application accounts can append authorized
application events. Audit-log reading follows
an auditor-only policy.

Application accounts cannot update or delete
audit records, impersonate another MySQL
account or submit database-only events.

Sensitive information is restricted through
controlled event metadata and redaction.

## 12.5 Suspicious activity detection

The file sql/06_detection_queries.sql
implements six monitoring queries:

1. Repeated authentication failures.
2. Unknown username attempts.
3. Potential brute-force activity.
4. Successful login after repeated failures.
5. Failed non-session operations.
6. Event statistics by MySQL account.

Laboratory detection thresholds include
three failures from the same IP within five
minutes and two failures preceding a
successful login within ten minutes.

These thresholds are demonstration settings,
not definitive proof of malicious activity.

## 12.6 Validation results

Environment:
- MySQL 8.0.46.
- PHP 8.3.6.
- Ubuntu 24.04.

The recorded automated PHP test suite
completed with 49 passed tests and zero
failures.

Database trigger and rollback checks passed.

Browser testing confirmed five authentication
events: one unknown username attempt, two
failed logins, one successful login and one
logout.

All six detection queries executed successfully.
Q5 initially returned no matching events.
A subsequent synthetic ACCESS_DENIED test
confirmed the detection conditions.
The test transaction was rolled back.

## 12.7 Limitations

Sensitive-read metadata handling passed a
synthetic test. End-to-end auditing of actual
decrypted-data access remains dependent on
Member 5's integration.

Audit protection against application accounts
does not imply protection against a fully
privileged database administrator.

## 12.8 Evidence

- evidence/P07_audit/vm_install.txt
- evidence/P07_audit/vm_triggers.txt
- evidence/P07_audit/vm_roles_php.txt
- evidence/P07_audit/vm_browser.txt
- evidence/P07_audit/vm_detection.txt
- evidence/P07_audit/vm_q5_positive.txt

## 12.9 Conclusion

The implemented auditing system provides
security event traceability, restricted audit
access and suspicious activity detection.

The verified tests demonstrate effective
application-level audit protection and
monitoring within the laboratory environment.
