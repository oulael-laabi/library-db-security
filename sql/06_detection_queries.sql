-- P7/P10 - Requetes de detection d'activite suspecte
-- Responsable : Membre 6

-- Q1 : Echecs de connexion repetes par utilisateur
SELECT actor_user_id, COUNT(*) AS failed_attempts
FROM audit_log
WHERE event_type = 'LOGIN_FAIL'
GROUP BY actor_user_id
HAVING COUNT(*) >= 2;

-- Q2 : Tentatives avec un utilisateur inconnu
SELECT event_time, ip_address, mysql_account
FROM audit_log
WHERE event_type = 'LOGIN_FAIL_UNKNOWN_USER'
ORDER BY event_time DESC;

-- Q3 : Suspicion de brute force sur une periode de 5 minutes
SELECT a.ip_address, a.event_time,
       COUNT(*) AS failed_attempts
FROM audit_log a
JOIN audit_log b
    ON a.ip_address = b.ip_address
    AND b.event_time BETWEEN
        a.event_time - INTERVAL 5 MINUTE
        AND a.event_time
WHERE a.event_type IN
    ('LOGIN_FAIL', 'LOGIN_FAIL_UNKNOWN_USER')
AND b.event_type IN
    ('LOGIN_FAIL', 'LOGIN_FAIL_UNKNOWN_USER')
GROUP BY a.audit_id, a.ip_address, a.event_time
HAVING COUNT(*) >= 3;

-- Q4 : Connexion reussie apres plusieurs echecs
SELECT a.actor_user_id, a.event_time,
       a.ip_address, COUNT(*) AS previous_failures
FROM audit_log a
JOIN audit_log b
    ON a.actor_user_id = b.actor_user_id
    AND b.event_time >= a.event_time - INTERVAL 10 MINUTE
    AND b.event_time < a.event_time
WHERE a.event_type = 'LOGIN_OK'
AND b.event_type = 'LOGIN_FAIL'
GROUP BY a.audit_id, a.actor_user_id,
         a.event_time, a.ip_address
HAVING COUNT(*) >= 2;

-- Q5 : Operations non liees aux sessions ayant echoue
SELECT event_time, actor_user_id, event_type,
       resource_type, mysql_account, ip_address
FROM audit_log
WHERE success = 0
AND resource_type <> 'session'
ORDER BY event_time DESC;

-- Q6 : Synthese des evenements par compte MySQL
SELECT mysql_account, event_type, success,
       COUNT(*) AS total
FROM audit_log
GROUP BY mysql_account, event_type, success
ORDER BY total DESC;
