<?php
// P3 – Login (CONTRÔLEUR) : compte MySQL app_auth uniquement
// Responsable : Membre 3
require __DIR__ . '/../includes/bootstrap.php';

if (auth_check()) {
    redirect('dashboard.php');
}

$error = null;
$username = '';

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    csrf_verify();

    $username = is_string($_POST['username'] ?? null) ? $_POST['username'] : '';
    $password = is_string($_POST['password'] ?? null) ? $_POST['password'] : '';

    // Validation des entrées, puis message volontairement générique :
    // on ne dit jamais si c'est le compte ou le mot de passe qui est faux.
    if ($username === '' || $password === '' || mb_strlen($username) > 50 || strlen($password) > 256) {
        $error = 'Identifiants invalides.';
    } elseif (auth_attempt($username, $password)) {
        redirect('dashboard.php');
    } else {
        $error = 'Identifiants invalides.';
    }
}

render('login', ['title' => 'Connexion', 'error' => $error, 'username' => $username]);
