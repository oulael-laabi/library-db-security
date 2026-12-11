<?php
// P3 – MODÈLE du catalogue (books, copies)
// Responsable : Membre 3
//
// Appelé avec db() : app_librarian (lecture + ajout) ou app_member (lecture).
// role_member ne lit que copies(copy_id, book_id, status) : la requête
// n'utilise pas d'autre colonne de copies.
declare(strict_types=1);

/** Catalogue avec le nombre d'exemplaires disponibles. */
function books_list(): array
{
    return db()->query(
        "SELECT b.book_id, b.isbn, b.title, b.author, b.category, b.publication_year,
                COUNT(c.copy_id)                             AS copies_total,
                COALESCE(SUM(c.status = 'available'), 0)     AS copies_available
           FROM books b
           LEFT JOIN copies c ON c.book_id = b.book_id
          GROUP BY b.book_id, b.isbn, b.title, b.author, b.category, b.publication_year
          ORDER BY b.title"
    )->fetchAll();
}

/** Contrôle des champs d'un nouveau livre ; renvoie la liste des erreurs. */
function book_validate(array $b): array
{
    $errors = [];
    if (!preg_match('/^[0-9X-]{10,17}$/', $b['isbn']))            $errors[] = 'ISBN invalide (10 à 17 caractères : chiffres, X, -)';
    if ($b['title'] === '' || mb_strlen($b['title']) > 255)      $errors[] = 'titre obligatoire (255 max)';
    if ($b['author'] === '' || mb_strlen($b['author']) > 150)    $errors[] = 'auteur obligatoire (150 max)';
    if (mb_strlen($b['publisher']) > 100)                        $errors[] = 'éditeur : 100 caractères max';
    if ($b['category'] === '' || mb_strlen($b['category']) > 50) $errors[] = 'catégorie obligatoire (50 max)';
    if ($b['year'] !== '' && (!ctype_digit($b['year']) || (int) $b['year'] < 1000 || (int) $b['year'] > 2100)) {
        $errors[] = 'année entre 1000 et 2100';
    }
    return $errors;
}

/** Ajout d'un livre (bibliothécaire). Requête préparée : aucune concaténation. */
function book_create(array $b): int
{
    $pdo = db();
    $pdo->prepare(
        'INSERT INTO books (isbn, title, author, publisher, publication_year, category)
         VALUES (?, ?, ?, ?, ?, ?)'
    )->execute([
        $b['isbn'], $b['title'], $b['author'],
        $b['publisher'] === '' ? null : $b['publisher'],
        $b['year'] === '' ? null : (int) $b['year'],
        $b['category'],
    ]);
    return (int) $pdo->lastInsertId();
}
