<?php
// P5 – Recherche de livres SÉCURISÉE (corrige la faille de app/vulnerable/search_vuln.php)
// Responsable : Membre 4
//
// Même page, même compte MySQL (app_member), mêmes données : seule la
// construction de la requête change. Les cinq défenses demandées par P5 :
//   1. Requête PRÉPARÉE : le code SQL est figé, l'entrée part à part.
//   2. Paramètre lié (?) : '%terme%' est une DONNÉE, jamais du code.
//   3. Validation serveur : longueur limitée + champ pris dans une liste fermée.
//   4. Erreurs génériques : aucun détail SQL affiché, même en mode dev.
//   5. Moindre privilège : la page tourne en app_member (défense de P2).
declare(strict_types=1);

require __DIR__ . '/../includes/bootstrap.php';
require_role('member');   // même rôle que la page vulnérable => compte app_member

// --- Défense 3a : la colonne de recherche vient d'une LISTE FERMÉE ---
// Un identifiant (nom de colonne) ne peut pas être un paramètre lié :
// on le choisit donc dans une liste connue, jamais dans l'entrée brute.
const SEARCH_FIELDS = ['title' => 'Titre', 'author' => 'Auteur', 'category' => 'Catégorie'];
$field = (string) ($_GET['field'] ?? 'title');
if (!array_key_exists($field, SEARCH_FIELDS)) {
    $field = 'title';
}

$q      = is_string($_GET['q'] ?? null) ? trim($_GET['q']) : '';
$rows   = [];
$error  = null;

if ($q !== '') {
    // --- Défense 3b : longueur bornée ---
    if (mb_strlen($q) > 100) {
        $error = 'Recherche trop longue (100 caractères maximum).';
    } else {
        try {
            // --- Défense 2 : on échappe les jokers LIKE pour qu'ils restent du texte ---
            $term = '%' . strtr($q, ['\\' => '\\\\', '%' => '\\%', '_' => '\\_']) . '%';

            // --- Défense 1 : requête préparée. $field vient de la liste fermée,
            //     le terme recherché est un paramètre lié (?). ---
            $sql = "SELECT book_id, title, author, category, publication_year
                      FROM books
                     WHERE $field LIKE ? ESCAPE '\\\\'
                     ORDER BY title";
            $st = db()->prepare($sql);
            $st->execute([$term]);
            $rows = $st->fetchAll();
        } catch (PDOException $ex) {
            // --- Défense 4 : message neutre pour l'utilisateur, détail seulement dans le log ---
            error_log('[SEARCH] ' . $ex->getMessage());
            $error = 'La recherche a échoué. Réessayez.';
        }
    }
}

render('search', [
    'title'  => 'Recherche de livres',
    'fields' => SEARCH_FIELDS,
    'field'  => $field,
    'q'      => $q,
    'rows'   => $rows,
    'error'  => $error,
]);
