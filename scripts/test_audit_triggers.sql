-- P7 | Isolated lab with the P1 seed data only. Run with mysql, without --force.
-- All writes roll back. AUTO_INCREMENT counters can still advance.
-- The DBA checks uncommitted rows within this connection. These are synthetic
-- tests of triggers, including AFTER DELETE. No application DELETE is granted.
USE library_db;
START TRANSACTION;
SET @before_id = (SELECT COALESCE(MAX(audit_id),0) FROM audit_log);
SET @actor_before = @app_user_id;
SET @app_user_id = 5;
-- Pick an existing loan without a 'damaged' fine.
SET @loan = (SELECT MIN(l.loan_id) FROM loans AS l WHERE NOT EXISTS
             (SELECT 1 FROM fines AS f WHERE f.loan_id=l.loan_id AND f.reason='damaged'));
INSERT INTO fines (loan_id, amount, reason, issued_date) VALUES (@loan,2.00,'damaged',CURDATE());
SET @fine = LAST_INSERT_ID();
UPDATE fines SET status='waived', waived_by=5 WHERE fine_id=@fine;
UPDATE fines SET status='unpaid', waived_by=NULL WHERE fine_id=@fine;
INSERT INTO payments (fine_id,amount,method,received_by) VALUES (@fine,2.00,'cash',5);
SET @payment = LAST_INSERT_ID();
UPDATE payments SET amount=1.00 WHERE payment_id=@payment;
DELETE FROM payments WHERE payment_id=@payment;
DELETE FROM fines WHERE fine_id=@fine;

SET @app_user_id = 1;
UPDATE users SET is_active=1-is_active WHERE user_id=22;
UPDATE users SET is_active=is_active WHERE user_id=22;
SET @app_user_id = NULL;
UPDATE users SET locked_until=NOW()+INTERVAL 15 MINUTE WHERE user_id=21;
SELECT audit_id,actor_user_id,mysql_account,event_type,resource_type,resource_id,success,ip_address,details
  FROM audit_log WHERE audit_id>@before_id ORDER BY audit_id;
SELECT IF(COUNT(*)=9
  AND SUM(event_type='FINE_WAIVE' AND resource_id=@fine AND actor_user_id=5)=1
  AND SUM(event_type='PAYMENT_INSERT' AND resource_id=@payment)=1
  AND SUM(event_type='RECORD_DELETE')=2
  AND SUM(event_type='RECORD_UPDATE')=2
  AND SUM(event_type='RECORD_INSERT')=1
  AND SUM(event_type='ACCOUNT_STATUS_CHANGE' AND resource_id=22 AND actor_user_id=1)=1
  AND SUM(event_type='ACCOUNT_STATUS_CHANGE' AND resource_id=21 AND actor_user_id IS NULL)=1
  AND SUM(ip_address IS NULL AND success=1 AND mysql_account=LEFT(USER(),80))=9,
  'PASS','FAIL') AS trigger_checks
FROM audit_log WHERE audit_id>@before_id;
ROLLBACK;
SET @app_user_id = @actor_before;
SELECT IF(COUNT(*)=0,'PASS','FAIL') AS rollback_check FROM audit_log WHERE audit_id>@before_id;
