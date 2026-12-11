<?php
$links = [
    'admin'      => ['admin.php' => 'Gérer les comptes (créer, désactiver, déverrouiller)'],
    'librarian'  => ['books.php' => 'Catalogue', 'loans.php' => 'Emprunts et retours', 'members.php' => 'Adhérents'],
    'accountant' => [],
    'auditor'    => ['loans.php' => 'Emprunts (lecture seule)'],
    'member'     => ['books.php' => 'Catalogue', 'loans.php' => 'Mes emprunts'],
];
$mine = $links[$user['role']] ?? [];
?>
<h1>Bienvenue, <?= e($user['username']) ?></h1>
<p>Rôle : <strong><?= e($user['role']) ?></strong> — compte MySQL utilisé pour vos pages : <code>app_<?= e($user['role']) ?></code></p>

<?php if ($mine): ?>
    <ul>
        <?php foreach ($mine as $href => $label): ?>
            <li><a href="<?= e($href) ?>"><?= e($label) ?></a></li>
        <?php endforeach; ?>
    </ul>
<?php else: ?>
    <p>Les pages amendes et paiements arrivent avec les phases suivantes.</p>
<?php endif; ?>
