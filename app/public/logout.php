<?php
// P3 – Logout : POST + jeton CSRF uniquement
// Responsable : Membre 3
require __DIR__ . '/../includes/bootstrap.php';

// Un simple lien ou <img src="logout.php"> sur un autre site ne doit pas déconnecter
if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    http_response_code(405);
    header('Allow: POST');
    exit('Méthode non autorisée.');
}
csrf_verify();
auth_logout();
redirect('login.php');
