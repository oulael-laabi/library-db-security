<?php
// P3 – Adhérents (bibliothécaire) : vue v_librarian_members, sans CIN ni adresse
// Responsable : Membre 3
// Les données chiffrées (CIN, téléphone, adresse) sont gérées par le Membre 5 (P6).
require __DIR__ . '/../includes/bootstrap.php';
require_role('librarian');

$errors = [];

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    csrf_verify();
    $memberId = filter_var($_POST['member_id'] ?? null, FILTER_VALIDATE_INT, ['options' => ['min_range' => 1]]);
    $status   = is_string($_POST['status'] ?? null) ? $_POST['status'] : '';
    if ($memberId === false || !in_array($status, MEMBERSHIP_STATUSES, true)) {
        $errors[] = 'Requête invalide.';
    } elseif (member_set_status($memberId, $status)) {
        auth_audit('MEMBER_STATUS', (int) $_SESSION['user_id'], "member_id=$memberId status=$status");
        $_SESSION['flash'] = 'Statut mis à jour.';
        redirect('members.php');
    } else {
        $errors[] = 'Adhérent introuvable.';
    }
}

render('members', ['title' => 'Adhérents', 'members' => members_list(), 'errors' => $errors]);
