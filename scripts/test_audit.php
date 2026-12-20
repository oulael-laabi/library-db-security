<?php
// Run only against the private P1 lab database. Uses M3's existing config.
// No real login attempts, decryption or incidents. Every write rolls back.
// The application accounts use their normal permissions throughout.
declare(strict_types=1);
if (PHP_SAPI !== 'cli') {
    exit(1);
}
require __DIR__ . '/../app/includes/bootstrap.php';

$passed = 0;
function p7_check(bool $ok, string $label): void
{
    global $passed;
    if (!$ok) {
        throw new RuntimeException($label);
    }
    echo "PASS  $label\n";
    ++$passed;
}

function p7_rejected(PDO $pdo, string $sql, array $expected = [1142, 1143]): bool
{
    try {
        $pdo->query($sql);
    } catch (PDOException $err) {
        return in_array((int) ($err->errorInfo[1] ?? 0), $expected, true);
    }
    return false;
}

try {
    $reader = db_connect('app_auditor');
    echo 'P7 lab | MySQL ' . $reader->getAttribute(PDO::ATTR_SERVER_VERSION) . ' | PHP ' . PHP_VERSION . "\n";
    $before = (int) $reader->query('SELECT COUNT(*) FROM audit_log')->fetchColumn();
    foreach (['auth', 'admin', 'librarian', 'accountant', 'auditor', 'member'] as $role) {
        $account = 'app_' . $role;
        $pdo = db_connect($account);
        $pdo->beginTransaction();
        try {
            $pdo->exec("INSERT INTO audit_log (event_type,success) VALUES ('CSRF_FAIL',0)");
            p7_check((int) $pdo->lastInsertId() > 0, "$account can append an application event");
            $canRead = $role === 'auditor'
                ? $pdo->query('SELECT audit_id FROM audit_log LIMIT 1')->fetchColumn() !== false
                : p7_rejected($pdo, 'SELECT audit_id FROM audit_log LIMIT 1');
            p7_check($canRead, "$account SELECT follows auditor-only policy");
            p7_check(p7_rejected($pdo, "UPDATE audit_log SET success=1 WHERE 1=0"), "$account UPDATE denied");
            p7_check(p7_rejected($pdo, 'DELETE FROM audit_log WHERE 1=0'), "$account DELETE denied");
            p7_check(p7_rejected($pdo, "INSERT INTO audit_log (event_type,mysql_account) VALUES ('RECORD_DELETE','fake')"),
                "$account cannot set mysql_account");
            p7_check(p7_rejected($pdo, "INSERT INTO audit_log (event_type) VALUES ('FINE_WAIVE')", [1644]),
                "$account cannot submit a database-only event");
        } finally {
            $pdo->rollBack();
        }
    }

    $anon = db_auth();
    $anon->beginTransaction();
    try {
        $_SERVER['REMOTE_ADDR'] = '192.0.2.6';
        $_SESSION = [];
        foreach (['LOGIN_FAIL_UNKNOWN_USER', 'LOGIN_FAIL', 'LOGIN_BLOCKED', 'LOGIN_OK'] as $event) {
            if ($event === 'LOGIN_OK') {
                $_SESSION = ['role' => 'auditor', 'user_id' => 6];
            }
            $arg = $event === 'LOGIN_FAIL_UNKNOWN_USER' ? null : 6;
            auth_audit($event, $arg, 'username=discard_this');
            $affected = (int) $anon->query('SELECT ROW_COUNT()')->fetchColumn();
            p7_check($affected === 1, "$event uses the M3 login connection");
        }
        p7_check(p7_rejected($anon, "INSERT INTO audit_log (event_type,success) VALUES ('LOGIN_FAIL',1)", [1644]),
            'inconsistent login outcome rejected');
    } finally {
        $anon->rollBack();
    }

    // As the auditor we can check our own uncommitted events directly.
    $_SESSION = ['user_id' => 6, 'role' => 'auditor'];
    $audit = db();
    $audit->beginTransaction();
    try {
        $_SERVER['REMOTE_ADDR'] = '2001:db8::6';
        p7_check((int)$audit->query('SELECT @app_user_id')->fetchColumn() === 6, 'M3 sets the session actor');
        auth_audit('ACCESS_DENIED', 6, '/admin.php?private=discard_this');
        $row = $audit->query('SELECT * FROM audit_log WHERE audit_id=LAST_INSERT_ID()')->fetch();
        p7_check($row && $row['details']==='admin.php' && $row['event_type']==='ACCESS_DENIED'
            && (int)$row['success']===0 && $row['ip_address']==='2001:db8::6'
            && str_starts_with($row['mysql_account'],'app_auditor@'), 'IPv6, failure outcome and query redaction');
        // Synthetic metadata only. No field values or actual decryptions.
        auth_audit('ACCESS_SENSITIVE', 6, 'staff.salary#5');
        $row = $audit->query('SELECT * FROM audit_log WHERE audit_id=LAST_INSERT_ID()')->fetch();
        p7_check($row && $row['details']==='field=salary' && $row['resource_type']==='staff'
            && (int)$row['resource_id']===5 && (int)$row['actor_user_id']===6
            && $row['event_type']==='ACCESS_SENSITIVE', 'synthetic sensitive-read metadata');
        $rejected = false;
        try {
            auth_audit('ACCESS_SENSITIVE', 6, 'staff.salary#5=discard_this');
        } catch (InvalidArgumentException $err) {
            $rejected = true;
        }
        p7_check($rejected, 'free-form sensitive detail rejected');
        p7_check(p7_metadata('LOGIN_FAIL_UNKNOWN_USER','username=discard_this')[3] === null,
            'unknown username discarded');
        p7_check(p7_metadata('BOOK_CREATE','book_id=3') === ['BOOK_CREATE','books',3,null],
            'M3 book event mapped');
        p7_check(p7_metadata('USER_DEACTIVATE','user_id=22') === ['ADMIN_ACTION','users',22,'USER_DEACTIVATE'],
            'M3 admin event mapped');
    } finally {
        $audit->rollBack();
    }
    p7_check((int)$reader->query('SELECT COUNT(*) FROM audit_log')->fetchColumn() === $before,
        'no additional committed audit rows');
    echo "RESULT  $passed PASS, 0 FAIL\n";
} catch (Throwable $err) {
    $why = $err instanceof PDOException ? 'MySQL ' . ($err->errorInfo[1] ?? $err->getCode())
         : (get_class($err) === RuntimeException ? $err->getMessage() : get_class($err));
    fwrite(STDERR, "FAIL after $passed passes. Check the lab setup. $why\n");
    exit(1);
}
