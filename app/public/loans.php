<?php
// P3 – Emprunts
// Responsable : Membre 3
//   bibliothécaire : emprunts en cours, nouvel emprunt, retour
//   auditeur       : lecture seule (vue v_auditor_loans)
//   adhérent       : SES emprunts (member_id de la session)
require __DIR__ . '/../includes/bootstrap.php';
require_role('librarian', 'auditor', 'member');

$role   = $_SESSION['role'];
$errors = [];

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    require_role('librarian');
    csrf_verify();
    $action = $_POST['action'] ?? '';
    $me     = (int) $_SESSION['user_id'];

    if ($action === 'create') {
        $memberId = filter_var($_POST['member_id'] ?? null, FILTER_VALIDATE_INT, ['options' => ['min_range' => 1]]);
        $barcode  = is_string($_POST['barcode'] ?? null) ? trim($_POST['barcode']) : '';
        $staffId  = $_SESSION['staff_id'] ?? null;
        if ($memberId === false || !preg_match('/^[A-Za-z0-9-]{1,20}$/', $barcode)) {
            $errors[] = "Numéro d'adhérent ou code-barres invalide.";
        } elseif ($staffId === null) {
            $errors[] = 'Votre compte n\'est lié à aucune fiche du personnel.';
        } elseif ($err = loan_create($memberId, $barcode, (int) $staffId, (int) config('app.loan_days'))) {
            $errors[] = $err;
        } else {
            auth_audit('LOAN_CREATE', $me, "member_id=$memberId barcode=$barcode");
            $_SESSION['flash'] = 'Emprunt enregistré.';
            redirect('loans.php');
        }
    } elseif ($action === 'return') {
        $loanId = filter_var($_POST['loan_id'] ?? null, FILTER_VALIDATE_INT, ['options' => ['min_range' => 1]]);
        if ($loanId !== false && loan_return($loanId)) {
            auth_audit('LOAN_RETURN', $me, "loan_id=$loanId");
            $_SESSION['flash'] = 'Retour enregistré.';
            redirect('loans.php');
        }
        $errors[] = 'Emprunt introuvable ou déjà rendu.';
    } else {
        $errors[] = 'Action inconnue.';
    }
}

$loans = match ($role) {
    'librarian' => loans_current(),
    'auditor'   => loans_for_auditor(),
    'member'    => isset($_SESSION['member_id']) ? loans_for_member((int) $_SESSION['member_id']) : [],
};

render('loans', ['title' => 'Emprunts', 'role' => $role, 'loans' => $loans, 'errors' => $errors]);
