<?php
// P3 – Sessions, login/logout, contrôle de rôle, CSRF, verrouillage après échecs
// Responsable : Membre 3
//
// Le login passe par user.php -> db_auth() (compte MySQL app_auth).
// Après le login, la session contient user_id, role, member_id / staff_id :
// db() choisit alors le compte MySQL 'app_' . role (db.php).
declare(strict_types=1);

/* ---------- Session ---------- */

function auth_start_session(): void
{
    if (session_status() === PHP_SESSION_ACTIVE) {
        return;
    }
    $https  = !empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off';
    $secure = $https || config('app.env') === 'prod';

    ini_set('session.use_strict_mode', '1');   // refuse un identifiant de session inventé par le client
    ini_set('session.use_only_cookies', '1');  // jamais d'identifiant dans l'URL
    session_name((string) config('app.session_name'));
    session_set_cookie_params([
        'lifetime' => 0,
        'path'     => '/',
        'secure'   => $secure,   // cookie envoyé seulement en HTTPS (prod)
        'httponly' => true,      // illisible par JavaScript (vol par XSS)
        'samesite' => 'Strict',  // pas envoyé depuis un autre site (CSRF)
    ]);
    session_start();

    // Déconnexion après inactivité
    $timeout = (int) config('app.session_idle_timeout');
    if (isset($_SESSION['last_activity']) && time() - $_SESSION['last_activity'] > $timeout) {
        $uid = $_SESSION['user_id'] ?? null;
        $_SESSION = [];
        session_regenerate_id(true);
        if ($uid !== null) {
            auth_audit('SESSION_TIMEOUT', (int) $uid);
            $_SESSION['flash'] = 'Session expirée, veuillez vous reconnecter.';
        }
    }
    $_SESSION['last_activity'] = time();
}

/* ---------- Connexion / déconnexion ---------- */

/**
 * Vérifie les identifiants. L'appelant affiche le même message pour tous
 * les échecs (compte inconnu, désactivé, verrouillé, mauvais mot de passe).
 */
function auth_attempt(string $username, string $password): bool
{
    $username = trim($username);
    $user = user_find_for_login($username);

    if ($user === null) {
        // Vérification factice : même durée de réponse que pour un vrai compte
        password_verify($password, auth_dummy_hash());
        auth_audit('LOGIN_FAIL_UNKNOWN_USER', null, 'username=' . mb_substr($username, 0, 50));
        return false;
    }

    $id = (int) $user['user_id'];

    if (!$user['is_active'] || $user['is_locked']) {
        password_verify($password, auth_dummy_hash());   // même durée
        auth_audit('LOGIN_BLOCKED', $id, $user['is_locked'] ? 'compte verrouillé' : 'compte désactivé');
        return false;
    }

    if (!password_verify($password, $user['password_hash'])) {
        user_register_failure($id, (int) config('app.max_login_attempts'), (int) config('app.lockout_minutes'));
        auth_audit('LOGIN_FAIL', $id);
        return false;
    }

    // Pas de re-hash automatique : app_auth n'a pas UPDATE sur password_hash (rapport 6.3).
    user_register_success($id);
    $profile = user_profile_ids($id);

    session_regenerate_id(true);   // anti fixation de session
    unset($_SESSION['csrf']);      // nouveau jeton CSRF après le login
    $_SESSION['user_id']   = $id;
    $_SESSION['username']  = $user['username'];
    $_SESSION['role']      = $user['role'];
    $_SESSION['member_id'] = $profile['member_id'];   // filtre « mes emprunts » (adhérent)
    $_SESSION['staff_id']  = $profile['staff_id'];    // processed_by des emprunts (bibliothécaire)
    $_SESSION['login_at']  = time();
    auth_audit('LOGIN_OK', $id);
    return true;
}

function auth_logout(): void
{
    $uid = $_SESSION['user_id'] ?? null;
    if ($uid !== null) {
        auth_audit('LOGOUT', (int) $uid);
    }
    $_SESSION = [];
    $p = session_get_cookie_params();
    setcookie(session_name(), '', [
        'expires' => time() - 3600, 'path' => $p['path'], 'secure' => $p['secure'],
        'httponly' => $p['httponly'], 'samesite' => $p['samesite'],
    ]);
    session_destroy();
}

/* ---------- Contrôle d'accès aux pages ---------- */

function auth_check(): bool
{
    return isset($_SESSION['user_id'], $_SESSION['role']);
}

function auth_user(): ?array
{
    return auth_check()
        ? [
            'id'        => (int) $_SESSION['user_id'],
            'username'  => $_SESSION['username'],
            'role'      => $_SESSION['role'],
            'member_id' => $_SESSION['member_id'] ?? null,
            'staff_id'  => $_SESSION['staff_id'] ?? null,
        ]
        : null;
}

/** À appeler en haut de toute page protégée. */
function require_login(): void
{
    if (!auth_check()) {
        redirect('login.php');
    }
}

/** Ex. : require_role('admin') ou require_role('librarian', 'member') */
function require_role(string ...$roles): void
{
    require_login();
    if (!in_array($_SESSION['role'], $roles, true)) {
        auth_audit('ACCESS_DENIED', (int) $_SESSION['user_id'], $_SERVER['REQUEST_URI'] ?? '');
        http_response_code(403);
        render('403', ['title' => 'Accès refusé']);
        exit;
    }
}

function has_role(string ...$roles): bool
{
    return auth_check() && in_array($_SESSION['role'], $roles, true);
}

/* ---------- CSRF ---------- */

function csrf_token(): string
{
    if (empty($_SESSION['csrf'])) {
        $_SESSION['csrf'] = bin2hex(random_bytes(32));   // 256 bits
    }
    return $_SESSION['csrf'];
}

/** À mettre dans chaque <form method="post"> */
function csrf_field(): string
{
    return '<input type="hidden" name="csrf" value="' . e(csrf_token()) . '">';
}

/** À appeler au début du traitement de chaque POST. */
function csrf_verify(): void
{
    $sent = $_POST['csrf'] ?? '';
    if (!is_string($sent) || empty($_SESSION['csrf']) || !hash_equals($_SESSION['csrf'], $sent)) {
        auth_audit('CSRF_FAIL', isset($_SESSION['user_id']) ? (int) $_SESSION['user_id'] : null);
        http_response_code(400);
        exit('Requête invalide (jeton CSRF).');
    }
}

/* ---------- Utilitaires ---------- */

function auth_dummy_hash(): string
{
    static $h = null;
    return $h ??= password_hash_app('dummy-password-for-timing');
}

/**
 * Pont vers le module d'audit du Membre 6 (P7).
 * Signature attendue : audit_log(string $event, ?int $userId, string $detail).
 * Tant qu'il n'existe pas : journal d'erreurs PHP.
 * Jamais de mot de passe ni de CIN dans $detail.
 */
function auth_audit(string $event, ?int $userId, string $detail = ''): void
{
    if (function_exists('audit_log')) {
        audit_log($event, $userId, $detail);
        return;
    }
    $ip = $_SERVER['REMOTE_ADDR'] ?? 'cli';
    error_log(sprintf('[AUTH] %s user=%s ip=%s %s', $event, $userId ?? '-', $ip, $detail));
}
