<?php
// P4 – Recherche de livres VOLONTAIREMENT VULNÉRABLE à l'injection SQL
// Responsable : Membre 4
//
// LABO UNIQUEMENT. Sert à démontrer la vulnérabilité (P4), puis à rejouer
// le même test contre la version corrigée app/public/search.php (P5).
//
// Garde-fous (la page n'existe que si les trois sont vrais) :
//   1. config.php contient 'lab_vulnerable_pages' => true   (désactivé en P9)
//   2. la requête vient de la machine elle-même (127.0.0.1 / ::1)
//   3. l'utilisateur est connecté avec le rôle MEMBER
//
// Pourquoi MEMBER obligatoire : db() utilise alors le compte MySQL app_member.
// Sans session, db() prendrait app_auth, le seul compte qui lit
// users.password_hash : la démonstration du moindre privilège serait fausse.
//
// LA FAILLE (root cause) : le texte tapé est COLLÉ dans la requête SQL.
// Le serveur ne peut plus distinguer le code SQL des données.
declare(strict_types=1);

require_once __DIR__ . '/../includes/bootstrap.php';

// --- Garde-fous 1 et 2 : page invisible (404) hors du labo ---
$remote = $_SERVER['REMOTE_ADDR'] ?? '';
if (config('app.lab_vulnerable_pages') !== true || !in_array($remote, ['127.0.0.1', '::1'], true)) {
    http_response_code(404);
    exit('Not Found');
}

// --- Garde-fou 3 : connexion adhérent => compte MySQL app_member ---
require_role('member');

$q     = is_string($_GET['q'] ?? null) ? $_GET['q'] : '';
$rows  = [];
$error = null;
$sql   = null;

if ($q !== '') {
    // ❌ VULNÉRABLE : concaténation directe de l'entrée utilisateur
    $sql = "SELECT b.book_id, b.title, b.author, b.category, b.publication_year FROM books b "
         . "WHERE b.title LIKE '%" . $q . "%' ORDER BY b.title";
    try {
        $rows = db()->query($sql)->fetchAll(PDO::FETCH_NUM);
    } catch (PDOException $ex) {
        // ❌ VULNÉRABLE : le message SQL brut est montré à l'utilisateur
        $error = $ex->getMessage();
    }
}

// L'affichage est échappé (e()) : la seule faille de cette page est la SQLi.
render('search_vuln', [
    'title' => 'Recherche (VULNÉRABLE – labo)',
    'q'     => $q,
    'sql'   => $sql,
    'rows'  => $rows,
    'error' => $error,
]);
