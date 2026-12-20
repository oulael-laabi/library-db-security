<?php
// Member 6 | P7. Loaded by bootstrap.php. No secrets or connection settings here.
declare(strict_types=1);

/**
 * M3 sends metadata in several formats. Keep only known, non-secret fields.
 * In particular never persist raw usernames, request URLs, barcodes or values.
 * @return array{string,?string,?int,?string}|null event, resource, ID, detail
 */
function p7_metadata(string $event, string $detail): ?array
{
    switch ($event) {
        case 'LOGIN_OK':
        case 'LOGIN_FAIL':
        case 'LOGIN_FAIL_UNKNOWN_USER':
        case 'LOGIN_BLOCKED':
        case 'LOGOUT':
        case 'SESSION_TIMEOUT':
            $reason = $event === 'LOGIN_BLOCKED' ? match ($detail) {
                'compte verrouillé' => 'locked',
                'compte désactivé' => 'disabled',
                default => null,
            } : null;
            return [$event, 'session', null, $reason];

        case 'ACCESS_DENIED':
        case 'CSRF_FAIL':
            $page = basename(explode('?', $detail, 2)[0]);
            $safe = in_array($page, ['admin.php', 'members.php', 'books.php',
                'loans.php', 'dashboard.php', 'search.php', 'login.php', 'logout.php'], true);
            return [$event, 'page', null, $safe ? $page : null];

        case 'ACCESS_SENSITIVE':
            // M5 supplies a fixed field name and row ID only, e.g. staff.salary#5.
            if (!preg_match('/\A(members\.(?:cin|phone|address|date_of_birth)|staff\.(?:salary|phone)|payments\.card_number)#([1-9][0-9]{0,9})\z/', $detail, $m)) {
                throw new InvalidArgumentException('P7: expected table.field#id, without a value');
            }
            [$table, $field] = explode('.', $m[1]);
            return [$event, $table, (int) $m[2], 'field=' . $field];

        case 'USER_CREATE':
        case 'USER_CREATE_CLI':
        case 'USER_ACTIVATE':
        case 'USER_DEACTIVATE':
        case 'USER_UNLOCK':
        case 'ADMIN_ACTION':
            $id = preg_match('/\Auser_id=([1-9][0-9]{0,9})\z/', $detail, $m) ? (int) $m[1] : null;
            return ['ADMIN_ACTION', 'users', $id, $event];

        case 'BOOK_CREATE':
            $id = preg_match('/\Abook_id=([1-9][0-9]{0,9})\z/', $detail, $m) ? (int) $m[1] : null;
            return [$event, 'books', $id, null];

        case 'MEMBER_STATUS':
            if (preg_match('/\Amember_id=([1-9][0-9]{0,9}) status=(active|expired|suspended)\z/', $detail, $m)) {
                return [$event, 'members', (int) $m[1], 'status=' . $m[2]];
            }
            return [$event, 'members', null, null];

        case 'LOAN_CREATE':
            // M3 passes a member ID and barcode, neither is the loan ID.
            return [$event, 'loans', null, null];
        case 'LOAN_RETURN':
            $id = preg_match('/\Aloan_id=([1-9][0-9]{0,9})\z/', $detail, $m) ? (int) $m[1] : null;
            return [$event, 'loans', $id, null];
        default:
            return null;
    }
}

/** Called by auth_audit(). The database stamps the actual connection identity. */
function audit_log(string $event, ?int $userId, string $detail = ''): void
{
    $meta = p7_metadata($event, $detail);
    if ($meta === null) {
        error_log('[P7] Unsupported audit event. Review the event list.');
        return;
    }
    [$type, $resource, $recordId, $safeDetail] = $meta;
    if ($event === 'LOGIN_FAIL_UNKNOWN_USER') {
        $userId = null;
    }
    $success = in_array($event, ['LOGIN_FAIL', 'LOGIN_FAIL_UNKNOWN_USER',
        'LOGIN_BLOCKED', 'ACCESS_DENIED', 'CSRF_FAIL'], true) ? 0 : 1;

    $ip = filter_var($_SERVER['REMOTE_ADDR'] ?? '', FILTER_VALIDATE_IP) ?: null;
    try {
        // LOGIN_OK is called after the session is set. Use the actual login
        // connection explicitly even then. db() would already select a role.
        if (str_starts_with($event, 'LOGIN_')) {
            $pdo = db_auth();
        } elseif ($event === 'USER_CREATE_CLI' && PHP_SAPI === 'cli') {
            $pdo = db_connect('app_admin');
        } else {
            $pdo = db();
        }
        $sql = 'INSERT INTO audit_log
                  (actor_user_id, event_type, resource_type, resource_id, success, ip_address, details)
                VALUES (?, ?, ?, ?, ?, ?, ?)';
        $pdo->prepare($sql)->execute([$userId, $type, $resource, $recordId, $success, $ip, $safeDetail]);
    } catch (Throwable $ex) {
        // Keep security checks and logout working. No exception text, IP or raw detail.
        error_log('[P7] Audit write failed for ' . $type . ' result=' . $success);
        if ($event === 'ACCESS_SENSITIVE') {
            throw new RuntimeException('Sensitive display blocked because auditing is unavailable.');
        }
    }
}
