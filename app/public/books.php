<?php
// P3 – Catalogue : lecture (bibliothécaire, adhérent), ajout (bibliothécaire)
// Responsable : Membre 3
require __DIR__ . '/../includes/bootstrap.php';
require_role('librarian', 'member');

$errors = [];
$form = ['isbn' => '', 'title' => '', 'author' => '', 'publisher' => '', 'year' => '', 'category' => ''];

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    require_role('librarian');   // l'écriture est vérifiée côté serveur, pas seulement en cachant le formulaire
    csrf_verify();
    foreach ($form as $k => $_) {
        $form[$k] = is_string($_POST[$k] ?? null) ? trim($_POST[$k]) : '';
    }
    $errors = book_validate($form);
    if (!$errors) {
        try {
            $id = book_create($form);
            auth_audit('BOOK_CREATE', (int) $_SESSION['user_id'], "book_id=$id");
            $_SESSION['flash'] = 'Livre ajouté.';
            redirect('books.php');
        } catch (PDOException $ex) {
            if ($ex->getCode() !== '23000') {
                throw $ex;
            }
            $errors[] = 'Un livre avec cet ISBN existe déjà.';
        }
    }
}

render('books', [
    'title'   => 'Catalogue',
    'books'   => books_list(),
    'canEdit' => has_role('librarian'),
    'errors'  => $errors,
    'form'    => $form,
]);
