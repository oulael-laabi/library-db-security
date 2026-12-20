<?php
// P3 – Connexion à MySQL : UN COMPTE MySQL PAR RÔLE (rapport 7.2)
// Responsable : Membre 3
//
//   Pas de session (page de login) -> compte app_auth
//                                     (seul compte qui lit users.password_hash).
//   Utilisateur connecté           -> compte 'app_' . role (app_librarian, app_member, ...)
//                                     + SET @app_user_id pour les triggers d'audit (P7).
//
// Une injection SQL sur une page n'obtient donc que les droits de ce rôle :
// c'est MySQL qui bloque, pas seulement le PHP.
declare(strict_types=1);

/** Fichier généré par scripts/set_app_passwords.sh (P2), jamais dans Git. */
function db_accounts_file(): string
{
    return APP_ROOT . '/../config/db_accounts.env';
}

/** Lit le mot de passe d'un compte : app_member => APP_MEMBER_PASSWORD. */
function db_password(string $account): string
{
    static $env = null;
    if ($env === null) {
        $file = db_accounts_file();
        if (!is_readable($file)) {
            throw new RuntimeException('config/db_accounts.env illisible : lancer scripts/set_app_passwords.sh');
        }
        $env = [];
        foreach (file($file, FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES) as $line) {
            $line = trim($line);
            if ($line === '' || $line[0] === '#' || !str_contains($line, '=')) {
                continue;
            }
            [$key, $value] = explode('=', $line, 2);
            $env[trim($key)] = trim(trim($value), "\"'");
        }
    }
    $key = strtoupper($account) . '_PASSWORD';
    if (!isset($env[$key])) {
        throw new RuntimeException("Mot de passe manquant dans db_accounts.env : $key");
    }
    return $env[$key];
}

function db_connect(string $account): PDO
{
    $c = config('db');
    $dsn = sprintf('mysql:host=%s;port=%d;dbname=%s;charset=%s',
        $c['host'], $c['port'], $c['name'], $c['charset']);

    return new PDO($dsn, $account, db_password($account), [
        PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
        PDO::ATTR_EMULATE_PREPARES   => false,   // vraies requêtes préparées (anti-injection)
        PDO::MYSQL_ATTR_FOUND_ROWS   => true,    // rowCount() = lignes trouvées (UPDATE sans changement => 1, pas 0)
        // P6 (Membre 5) : AES-256 pour AES_DECRYPT. Par défaut MySQL utilise
        // aes-128-ecb, où AES_DECRYPT renverrait NULL en silence. On le fixe
        // sur CHAQUE connexion applicative, pas seulement pendant la migration.
        PDO::MYSQL_ATTR_INIT_COMMAND => "SET block_encryption_mode='aes-256-cbc'",
    ]);
}

/** Connexion du login (app_auth). */
function db_auth(): PDO
{
    static $pdo = null;
    return $pdo ??= db_connect('app_auth');
}

/**
 * Connexion de la page :
 *   - pas d'utilisateur connecté -> app_auth ;
 *   - utilisateur connecté       -> 'app_' . role, puis SET @app_user_id.
 */
function db(): PDO
{
    static $pdo = null;
    if ($pdo !== null) {
        return $pdo;
    }
    if (!isset($_SESSION['user_id'], $_SESSION['role'])) {
        return db_auth();
    }

    $role = $_SESSION['role'];
    if (!in_array($role, USER_ROLES, true)) {          // liste fermée : jamais un nom de compte arbitraire
        throw new RuntimeException('Rôle de session invalide');
    }
    $pdo = db_connect('app_' . $role);

    // Variable de session MySQL lue par les triggers d'audit de sql/05_audit.sql (Membre 6) :
    // elle indique QUEL utilisateur de l'application a fait la modification.
    $pdo->prepare('SET @app_user_id = ?')->execute([(int) $_SESSION['user_id']]);

    return $pdo;
}
