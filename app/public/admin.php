<?php
// P3 – Administration des comptes (compte MySQL app_admin)
// Responsable : Membre 3
//
// app_admin écrit un hash mais ne le relit jamais (vue v_admin_users).
// On désactive un compte, on ne le supprime jamais.
require __DIR__ . '/../includes/bootstrap.php';
require_role('admin');

$errors = [];

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    csrf_verify();
    $action = $_POST['action'] ?? '';
    $me     = (int) $_SESSION['user_id'];

    if ($action === 'create') {
        $username = is_string($_POST['username'] ?? null) ? trim($_POST['username']) : '';
        $password = is_string($_POST['password'] ?? null) ? $_POST['password'] : '';
        $role     = is_string($_POST['role'] ?? null) ? $_POST['role'] : '';

        if (!preg_match('/^[a-z0-9._-]{3,50}$/', $username)) {
            $errors[] = "Nom d'utilisateur : 3 à 50 caractères a-z, 0-9, . _ -";
        }
        if (!in_array($role, USER_ROLES, true)) {
            $errors[] = 'Rôle invalide.';
        }
        foreach (password_policy_errors($password) as $e) {
            $errors[] = 'Mot de passe : ' . $e;
        }
        if (!$errors) {
            try {
                user_create($username, $password, $role);
                auth_audit('USER_CREATE', $me, "username=$username role=$role");
                $_SESSION['flash'] = "Compte '$username' ($role) créé.";
                redirect('admin.php');
            } catch (PDOException $ex) {
                if ($ex->getCode() !== '23000') {
                    throw $ex;
                }
                $errors[] = "Le compte '$username' existe déjà.";
            }
        }
    } elseif (in_array($action, ['activate', 'deactivate', 'unlock'], true)) {
        $id = filter_var($_POST['user_id'] ?? null, FILTER_VALIDATE_INT, ['options' => ['min_range' => 1]]);
        if ($id === false) {
            $errors[] = 'Compte invalide.';
        } elseif ($id === $me && $action === 'deactivate') {
            $errors[] = 'Vous ne pouvez pas désactiver votre propre compte.';
        } else {
            $ok = $action === 'unlock' ? user_unlock($id) : user_set_active($id, $action === 'activate');
            if ($ok) {
                auth_audit('USER_' . strtoupper($action), $me, "user_id=$id");
                $_SESSION['flash'] = 'Compte mis à jour.';
                redirect('admin.php');
            }
            $errors[] = 'Compte introuvable.';
        }
    } else {
        $errors[] = 'Action inconnue.';
    }
}

render('admin', ['title' => 'Administration', 'users' => users_list(), 'errors' => $errors]);
