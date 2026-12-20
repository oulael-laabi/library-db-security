# 15. Incident Investigation

> Responsible: Member 6

## 15.1 Objective

The objective is to demonstrate how audit logs
and detection queries support the investigation
of suspicious authentication activity.

## 15.2 Incident scenario

A controlled authentication incident was
simulated on 20 December 2026 in the VMware
laboratory environment.

The scenario involved an unknown username,
repeated failed logins, a successful login
and a subsequent logout.

## 15.3 Incident timeline

| Time | Audit ID | Event | User ID |
|---|---|---|---|
| 09:46:40 | 22 | Unknown username | NULL |
| 09:47:11 | 23 | Failed login | 6 |
| 09:47:36 | 24 | Failed login | 6 |
| 09:48:58 | 25 | Successful login | 6 |
| 09:57:01 | 26 | Logout | 6 |

All five events originated from 127.0.0.1.

## 15.4 Detection and analysis

The detection queries identified:

- Two failed login attempts for user 6.
- One unknown username attempt.
- Three authentication failures from the
  same IP address within five minutes.
- A successful login following two failures.

These findings triggered the laboratory
threshold for potential brute-force activity.

The authentication events used app_auth,
while the logout event used app_auditor.

## 15.5 Impact assessment

The successful authentication represents
a potential account-compromise indicator
in a real security incident.

However, this was a controlled simulation.
The evidence does not establish unauthorized
access, data theft or database modification.

The source IP is a loopback address and
does not identify an external attacker.

## 15.6 Recommended incident response

1. Preserve relevant audit records.
2. Investigate the affected account.
3. Review subsequent database activity.
4. Revoke suspicious sessions if necessary.
5. Reset compromised credentials if confirmed.
6. Apply authentication rate limiting.
7. Review account lockout policies.
8. Continue monitoring for repeated activity.

These are recommended response actions,
not actions performed during the simulation.

## 15.7 Evidence

- evidence/P10_incident/incident_timeline.txt
- evidence/P10_incident/incident_detection.txt
- sql/06_detection_queries.sql

## 15.8 Conclusion

The investigation demonstrates that the
implemented auditing system can reconstruct
authentication activity, correlate suspicious
events and support incident response.

Detection thresholds must be adapted to
production requirements to reduce false
positives and improve detection accuracy.
