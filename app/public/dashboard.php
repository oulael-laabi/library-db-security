<?php
// P3 – Tableau de bord selon le rôle
// Responsable : Membre 3
require __DIR__ . '/../includes/bootstrap.php';
require_login();

render('dashboard', ['title' => 'Tableau de bord', 'user' => auth_user()]);
