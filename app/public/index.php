<?php
// P3 – Page d'accueil : redirige vers le tableau de bord ou le login
// Responsable : Membre 3
require __DIR__ . '/../includes/bootstrap.php';
redirect(auth_check() ? 'dashboard.php' : 'login.php');
