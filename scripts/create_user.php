<?php
// =====================================================================
// P3 - Création d'un compte applicatif en ligne de commande
// Responsable : Membre 3
//
// Usage : php scripts/create_user.php <username> <admin|librarian|accountant|auditor|member>
//
// - Connexion avec le compte MySQL app_admin : il peut seulement INSERT
//   (username, password_hash, role, is_active) dans users.
// - Mot de passe saisi sans écho, jamais en argument (il finirait dans
//   l'historique du shell et dans la liste des processus).
// - Haché en bcrypt coût 12 ($2y$12$...), comme les comptes de 01_create_db.sql.
// =====================================================================
declare(strict_types=1);

if (PHP_SAPI !== 'cli') {
    http_response_code(404);
    exit;
}

require __DIR__ . '/../app/includes/bootstrap.php';   // en CLI : ni session ni en-têtes

function fail(string $msg): never
{
    fwrite(STDERR, $msg . PHP_EOL);
    exit(1);
}

/** Lecture sans écho (stty -echo) ; si le terminal ne le permet pas, on refuse. */
function read_secret(string $prompt): string
{
    fwrite(STDOUT, $prompt);
    $hidden = DIRECTORY_SEPARATOR === '/' && stream_isatty(STDIN);
    if (!$hidden) {
        fail("\nTerminal non interactif : impossible de masquer la saisie. Lancez le script dans un terminal Linux.");
    }
    shell_exec('stty -echo');
    try {
        $value = fgets(STDIN);
    } finally {
        shell_exec('stty echo');
        fwrite(STDOUT, PHP_EOL);
    }
    return $value === false ? '' : rtrim($value, "\r\n");
}

[, $username, $role] = $argv + [null, null, null];

if ($username === null || $role === null) {
    fail('Usage : php scripts/create_user.php <username> <' . implode('|', USER_ROLES) . '>');
}
if (!preg_match('/^[a-z0-9._-]{3,50}$/', $username)) {
    fail("Nom d'utilisateur invalide : 3 à 50 caractères a-z, 0-9, . _ -");
}
if (!in_array($role, USER_ROLES, true)) {
    fail('Rôle invalide. Valeurs autorisées : ' . implode(', ', USER_ROLES));
}

$password = read_secret('Mot de passe : ');
if ($errors = password_policy_errors($password)) {
    fail('Mot de passe refusé : ' . implode(', ', $errors) . '.');
}
if (!hash_equals($password, read_secret('Confirmation : '))) {
    fail('Les deux saisies sont différentes.');
}

try {
    user_create($username, $password, $role, db_connect('app_admin'));
} catch (PDOException $ex) {
    fail($ex->getCode() === '23000' ? "Le compte '$username' existe déjà." : 'Erreur MySQL : ' . $ex->getMessage());
}

auth_audit('USER_CREATE_CLI', null, "username=$username role=$role");
echo "Compte '$username' ($role) créé." . PHP_EOL;
