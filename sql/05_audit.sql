-- Member 6 | P7 | MySQL 8 | Run once, after P1, P2 and any P6 migration.
-- Run with the mysql client, without --force. A second install stops at CREATE TABLE.
-- Existing logs are never dropped, truncated or replaced by this installer.
USE library_db;

CREATE TABLE audit_log (
  audit_id       BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  event_time     DATETIME(6)     NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  actor_user_id  INT UNSIGNED    NULL,
  mysql_account  VARCHAR(80)     NOT NULL,
  event_type     VARCHAR(50)     NOT NULL,
  resource_type  VARCHAR(50)     NULL,
  resource_id    BIGINT UNSIGNED NULL,
  success        TINYINT(1)      NOT NULL DEFAULT 1,
  ip_address     VARCHAR(45)     NULL,
  details        VARCHAR(255)    NULL,
  PRIMARY KEY (audit_id),
  INDEX ix_audit_time  (event_time),
  INDEX ix_audit_actor (actor_user_id),
  INDEX ix_audit_res   (resource_type, resource_id),
  INDEX ix_audit_event (event_type)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- MySQL 8: CURRENT_USER() inside a trigger identifies its DEFINER.
-- USER() identifies the login on this connection. @app_user_id is the ID
-- supplied by the application, or NULL when there is no authenticated session.
-- https://dev.mysql.com/doc/refman/8.0/en/information-functions.html#function_current-user
DELIMITER $$

-- PHP can only supply the seven columns granted at the end of this file.
-- In particular it cannot supply mysql_account. The seven business triggers
-- explicitly include it, so the database can reserve their event names.
CREATE TRIGGER p7_audit_guard BEFORE INSERT ON audit_log
FOR EACH ROW
BEGIN
  IF COALESCE(NEW.mysql_account, '') = '' THEN
    IF CAST(NEW.event_type AS BINARY) NOT IN (
      'LOGIN_OK','LOGIN_FAIL','LOGIN_FAIL_UNKNOWN_USER','LOGIN_BLOCKED',
      'LOGOUT','SESSION_TIMEOUT','ACCESS_DENIED','CSRF_FAIL','ACCESS_SENSITIVE',
      'BOOK_CREATE','MEMBER_STATUS','LOAN_CREATE','LOAN_RETURN','ADMIN_ACTION'
    ) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'P7: invalid application event';
    END IF;
    IF NEW.event_type IN ('LOGIN_OK','LOGIN_FAIL','LOGIN_FAIL_UNKNOWN_USER','LOGIN_BLOCKED')
       AND SUBSTRING_INDEX(USER(), '@', 1) <> 'app_auth' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'P7: login events require app_auth';
    END IF;
    IF NEW.event_type = 'ADMIN_ACTION' AND SUBSTRING_INDEX(USER(), '@', 1) <> 'app_admin' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'P7: admin events require app_admin';
    END IF;
    -- Enforce safe detail formats even for direct INSERT statements.
    IF NEW.details IS NOT NULL AND CAST(NEW.details AS BINARY) NOT IN (
      'locked','disabled','admin.php','members.php','books.php','loans.php',
      'dashboard.php','search.php','login.php','logout.php',
      'field=cin','field=phone','field=address','field=date_of_birth','field=salary','field=card_number',
      'USER_CREATE','USER_CREATE_CLI','USER_ACTIVATE','USER_DEACTIVATE','USER_UNLOCK','ADMIN_ACTION',
      'status=active','status=expired','status=suspended'
    ) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'P7: unsafe application detail';
    END IF;
    IF NEW.resource_type IS NOT NULL AND CAST(NEW.resource_type AS BINARY) NOT IN
       ('session','page','users','books','loans','members','staff','payments') THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'P7: invalid application resource';
    END IF;
    IF NEW.ip_address IS NOT NULL AND NOT (IS_IPV4(NEW.ip_address) OR IS_IPV6(NEW.ip_address)) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'P7: invalid application address';
    END IF;
    IF NEW.event_type = 'LOGIN_FAIL_UNKNOWN_USER' AND NEW.actor_user_id IS NOT NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'P7: unknown login must have a NULL actor';
    END IF;
    IF NEW.success <> IF(NEW.event_type IN
      ('LOGIN_FAIL','LOGIN_FAIL_UNKNOWN_USER','LOGIN_BLOCKED','ACCESS_DENIED','CSRF_FAIL'), 0, 1)
    THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'P7: invalid application outcome';
    END IF;
  ELSE
    IF CAST(NEW.event_type AS BINARY) NOT IN
      ('RECORD_INSERT','RECORD_UPDATE','RECORD_DELETE','FINE_WAIVE',
       'PAYMENT_INSERT','ACCOUNT_STATUS_CHANGE') THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'P7: invalid database event';
    END IF;
    SET NEW.ip_address = NULL, NEW.success = 1;
  END IF;
  SET NEW.mysql_account = LEFT(USER(), 80);
END$$

-- One event per affected fine. A waiver is a status transition, even if
-- waived_by is present in a later unrelated update. Staff and actor IDs differ.
CREATE TRIGGER p7_fines_ai AFTER INSERT ON fines
FOR EACH ROW
  INSERT INTO audit_log
    (actor_user_id,mysql_account,event_type,resource_type,resource_id,details)
  VALUES (@app_user_id,LEFT(USER(),80),'RECORD_INSERT','fines',NEW.fine_id,
          CONCAT('status=',NEW.status,', waived_by=',COALESCE(NEW.waived_by,'none')))$$

CREATE TRIGGER p7_fines_au AFTER UPDATE ON fines
FOR EACH ROW
  INSERT INTO audit_log
    (actor_user_id,mysql_account,event_type,resource_type,resource_id,details)
  VALUES (@app_user_id,LEFT(USER(),80),
          IF(OLD.status <> 'waived' AND NEW.status = 'waived','FINE_WAIVE','RECORD_UPDATE'),
          'fines',NEW.fine_id,
          CONCAT('status=',OLD.status,'->',NEW.status,
                 ', waived_by=',COALESCE(OLD.waived_by,'none'),'->',COALESCE(NEW.waived_by,'none'),
                 ', amount_changed=',OLD.amount <> NEW.amount))$$

CREATE TRIGGER p7_fines_ad AFTER DELETE ON fines
FOR EACH ROW
  INSERT INTO audit_log
    (actor_user_id,mysql_account,event_type,resource_type,resource_id,details)
  VALUES (@app_user_id,LEFT(USER(),80),'RECORD_DELETE','fines',OLD.fine_id,
          CONCAT('previous_status=',OLD.status))$$

-- Do not copy card data, the card holder, or encrypted contents into logs.
CREATE TRIGGER p7_payments_ai AFTER INSERT ON payments
FOR EACH ROW
  INSERT INTO audit_log
    (actor_user_id,mysql_account,event_type,resource_type,resource_id,details)
  VALUES (@app_user_id,LEFT(USER(),80),'PAYMENT_INSERT','payments',NEW.payment_id,
          CONCAT('fine_id=',NEW.fine_id,', received_by=',NEW.received_by))$$

CREATE TRIGGER p7_payments_au AFTER UPDATE ON payments
FOR EACH ROW
  INSERT INTO audit_log
    (actor_user_id,mysql_account,event_type,resource_type,resource_id,details)
  VALUES (@app_user_id,LEFT(USER(),80),'RECORD_UPDATE','payments',NEW.payment_id,
          CONCAT('fine_id=',OLD.fine_id,'->',NEW.fine_id,
                 ', amount_changed=',OLD.amount <> NEW.amount,
                 ', method_changed=',OLD.method <> NEW.method,
                 ', receiver_changed=',OLD.received_by <> NEW.received_by))$$

CREATE TRIGGER p7_payments_ad AFTER DELETE ON payments
FOR EACH ROW
  INSERT INTO audit_log
    (actor_user_id,mysql_account,event_type,resource_type,resource_id,details)
  VALUES (@app_user_id,LEFT(USER(),80),'RECORD_DELETE','payments',OLD.payment_id,
          CONCAT('fine_id=',OLD.fine_id))$$

-- The affected account is resource_id. An automatic lockout via app_auth
-- has no authenticated actor. Do not attribute it to the person targeted.
CREATE TRIGGER p7_users_au AFTER UPDATE ON users
FOR EACH ROW
BEGIN
  IF OLD.is_active <> NEW.is_active OR OLD.role <> NEW.role
     OR NOT (OLD.locked_until <=> NEW.locked_until) THEN
    INSERT INTO audit_log
      (actor_user_id,mysql_account,event_type,resource_type,resource_id,details)
    VALUES (@app_user_id,LEFT(USER(),80),'ACCOUNT_STATUS_CHANGE','users',NEW.user_id,
            CONCAT('active=',OLD.is_active,'->',NEW.is_active,
                   ', role=',OLD.role,'->',NEW.role,
                   ', locked_until=',COALESCE(CAST(OLD.locked_until AS CHAR),'none'),
                   '->',COALESCE(CAST(NEW.locked_until AS CHAR),'none')));
  END IF;
END$$
DELIMITER ;

-- P2 integration. Only app_auditor can read among the six app accounts.
-- The server controls the audit ID, timestamp and MySQL login.
GRANT SELECT ON library_db.audit_log TO 'role_auditor';
GRANT INSERT (actor_user_id,event_type,resource_type,resource_id,success,ip_address,details)
  ON library_db.audit_log TO 'role_app_auth','role_admin','role_librarian',
                              'role_accountant','role_auditor','role_member';

-- Installation check: one guard plus seven business triggers.
SELECT TRIGGER_NAME, EVENT_OBJECT_TABLE, ACTION_TIMING, EVENT_MANIPULATION
FROM information_schema.TRIGGERS
WHERE TRIGGER_SCHEMA = 'library_db' AND LEFT(TRIGGER_NAME,3) = 'p7_'
ORDER BY EVENT_OBJECT_TABLE, TRIGGER_NAME;
