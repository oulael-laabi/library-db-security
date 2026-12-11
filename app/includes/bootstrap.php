<?php
// P3 – Point d'entrée commun : chaque page de public/ commence par
//   require __DIR__ . '/../includes/bootstrap.php';
// Responsable : Membre 3
//
// Charge la configuration, les modules, les en-têtes de sécurité,
// le gestionnaire d'erreurs et la session.
declare(strict_types=1);

define('APP_ROOT', dirname(__DIR__));   // .../app

/** Lit une valeur de config.php : config('db'), config('app.loan_days') ... */
function config(?string $path = null): mixed
{
    static $cfg = null;
    if ($cfg === null) {
        $file = APP_ROOT . '/config/config.php';
        if (!is_file($file)) {
            http_response_code(500);
            exit('config.php manquant : copier app/config/config.example.php en app/config/config.php' . PHP_EOL);
        }
        $cfg = require $file;
    }
    if ($path === null) {
        return $cfg;
    }
    $value = $cfg;
    foreach (explode('.', $path) as $key) {
        if (!is_array($value) || !array_key_exists($key, $value)) {
            return null;
        }
        $value = $value[$key];
    }
    return $value;
}

$isDev = config('app.env') === 'dev';
error_reporting(E_ALL);
ini_set('display_errors', $isDev ? '1' : '0');   // jamais de détails d'erreur en prod
ini_set('log_errors', '1');

require_once __DIR__ . '/user.php';      // modèle des comptes (USER_ROLES)
require_once __DIR__ . '/db.php';        // un compte MySQL par rôle
require_once __DIR__ . '/view.php';      // rendu des vues, e(), redirect()
require_once __DIR__ . '/auth.php';      // sessions, login, rôles, CSRF
require_once __DIR__ . '/books.php';     // modèle catalogue
require_once __DIR__ . '/loans.php';     // modèle emprunts
require_once __DIR__ . '/members.php';   // modèle adhérents
require_once __DIR__ . '/audit.php';     // audit_log() – Membre 6 (P7)
require_once __DIR__ . '/crypto.php';    // chiffrement – Membre 5 (P6)

if (PHP_SAPI !== 'cli') {
    // Erreur inattendue : message neutre pour l'utilisateur, détails (SQL,
    // chemins) uniquement dans le journal du serveur.
    set_exception_handler(function (Throwable $ex) use ($isDev): void {
        error_log('[APP] ' . get_class($ex) . ': ' . $ex->getMessage() . ' @ ' . $ex->getFile() . ':' . $ex->getLine());
        if (!headers_sent()) {
            http_response_code(500);
        }
        echo $isDev
            ? '<pre>' . htmlspecialchars((string) $ex, ENT_QUOTES, 'UTF-8') . '</pre>'
            : 'Une erreur est survenue. Réessayez plus tard.';
    });

    // En-têtes de sécurité HTTP
    header('X-Frame-Options: DENY');
    header('X-Content-Type-Options: nosniff');
    header("Content-Security-Policy: default-src 'self'; frame-ancestors 'none'; form-action 'self'");
    header('Referrer-Policy: same-origin');
    header('Cache-Control: no-store');   // pas de page de données dans le cache du navigateur

    auth_start_session();
}
