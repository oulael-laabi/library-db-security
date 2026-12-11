<?php
// P3 – MODÈLE des comptes (table users)
// Responsable : Membre 3
//
// Fonctions du login  -> db_auth() (compte app_auth, seul à lire password_hash)
// Fonctions de l'admin -> db()      (compte app_admin : écrit un hash, ne le relit jamais)
// Toujours des requêtes préparées.
declare(strict_types=1);

const USER_ROLES = ['admin', 'librarian', 'accountant', 'auditor', 'member'];

/** bcrypt coût 12 : même format que les comptes de test de 01_create_db.sql ($2y$12$...). */
function password_hash_app(string $password): string
{
    return password_hash($password, PASSWORD_BCRYPT, ['cost' => 12]);
}

/* ---------- Login (app_auth) ---------- */

function user_find_for_login(string $username): ?array
{
    // Seules les colonnes accordées à role_app_auth (sql/02_users_roles.sql)
    $st = db_auth()->prepare(
        'SELECT user_id, username, password_hash, role, is_active,
                (locked_until IS NOT NULL AND locked_until > NOW()) AS is_locked
           FROM users
          WHERE username = ?'
    );
    $st->execute([$username]);
    $row = $st->fetch();
    return $row ?: null;
}

/**
 * Échec de connexion : compteur +1 ; verrouillage quand le seuil est atteint.
 * MySQL évalue les SET de gauche à droite : locked_until voit la NOUVELLE valeur
 * de failed_attempts. Si un ancien verrou a expiré, le compteur repart à 1.
 * LEAST(...,255) : la colonne est un TINYINT UNSIGNED.
 */
function user_register_failure(int $userId, int $maxAttempts, int $lockMinutes): void
{
    db_auth()->prepare(
        'UPDATE users
            SET failed_attempts = IF(locked_until IS NOT NULL AND locked_until <= NOW(),
                                     1, LEAST(failed_attempts + 1, 255)),
                locked_until    = IF(failed_attempts >= ?, NOW() + INTERVAL ? MINUTE, NULL)
          WHERE user_id = ?'
    )->execute([$maxAttempts, $lockMinutes, $userId]);
}

function user_register_success(int $userId): void
{
    db_auth()->prepare(
        'UPDATE users SET failed_attempts = 0, locked_until = NULL, last_login = NOW() WHERE user_id = ?'
    )->execute([$userId]);
}

/** Profil lié au compte : member_id (adhérent) ou staff_id (personnel). */
function user_profile_ids(int $userId): array
{
    $m = db_auth()->prepare('SELECT member_id FROM members WHERE user_id = ?');
    $m->execute([$userId]);
    $s = db_auth()->prepare('SELECT staff_id FROM staff WHERE user_id = ?');
    $s->execute([$userId]);
    return [
        'member_id' => ($v = $m->fetchColumn()) !== false ? (int) $v : null,
        'staff_id'  => ($v = $s->fetchColumn()) !== false ? (int) $v : null,
    ];
}

/* ---------- Administration (app_admin) ---------- */

/** Liste des comptes SANS hash, via la vue v_admin_users (sql/03). */
function users_list(): array
{
    return db()->query(
        'SELECT user_id, username, role, is_active, failed_attempts, locked_until, last_login, created_at
           FROM v_admin_users ORDER BY role, username'
    )->fetchAll();
}

/** $pdo : connexion app_admin (admin.php utilise db() ; scripts/create_user.php passe la sienne). */
function user_create(string $username, string $password, string $role, ?PDO $pdo = null): void
{
    if (!in_array($role, USER_ROLES, true)) {
        throw new InvalidArgumentException('Rôle invalide');
    }
    ($pdo ?? db())->prepare('INSERT INTO users (username, password_hash, role, is_active) VALUES (?, ?, ?, 1)')
        ->execute([$username, password_hash_app($password), $role]);
}

/** On désactive, on ne supprime jamais (aucun DELETE dans la matrice RBAC). */
function user_set_active(int $userId, bool $active): bool
{
    $st = db()->prepare('UPDATE users SET is_active = ? WHERE user_id = ?');
    $st->execute([$active ? 1 : 0, $userId]);
    return $st->rowCount() === 1;
}

function user_unlock(int $userId): bool
{
    $st = db()->prepare('UPDATE users SET failed_attempts = 0, locked_until = NULL WHERE user_id = ?');
    $st->execute([$userId]);
    return $st->rowCount() === 1;
}

/** Politique de mot de passe : 12 caractères, majuscule, minuscule, chiffre, caractère spécial. */
function password_policy_errors(string $password): array
{
    $errors = [];
    if (strlen($password) < 12)                $errors[] = 'au moins 12 caractères';
    if (strlen($password) > 72)                $errors[] = '72 octets maximum (limite de bcrypt)';
    if (!preg_match('/[A-Z]/', $password))     $errors[] = 'une majuscule';
    if (!preg_match('/[a-z]/', $password))     $errors[] = 'une minuscule';
    if (!preg_match('/\d/', $password))        $errors[] = 'un chiffre';
    if (!preg_match('/[^A-Za-z0-9]/', $password)) $errors[] = 'un caractère spécial';
    return $errors;
}
