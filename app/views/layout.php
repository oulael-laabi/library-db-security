<?php $user = auth_user(); $flash = flash_pull(); ?>
<!DOCTYPE html>
<html lang="fr">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title><?= e($title ?? config('app.name')) ?> — <?= e(config('app.name')) ?></title>
    <link rel="stylesheet" href="assets/style.css">
</head>
<body>
<header>
    <strong><?= e(config('app.name')) ?></strong>
    <?php if ($user): ?>
        <nav>
            <a href="dashboard.php">Tableau de bord</a>
            <?php if (has_role('librarian', 'member')): ?><a href="books.php">Catalogue</a><?php endif; ?>
            <?php if (has_role('librarian', 'auditor', 'member')): ?><a href="loans.php"><?= $user['role'] === 'member' ? 'Mes emprunts' : 'Emprunts' ?></a><?php endif; ?>
            <?php if (has_role('librarian')): ?><a href="members.php">Adhérents</a><?php endif; ?>
            <?php if (has_role('admin')): ?><a href="admin.php">Comptes</a><?php endif; ?>
            <span class="who"><?= e($user['username']) ?> (<?= e($user['role']) ?>)</span>
            <form method="post" action="logout.php" class="inline">
                <?= csrf_field() ?>
                <button type="submit">Déconnexion</button>
            </form>
        </nav>
    <?php endif; ?>
</header>
<main>
    <?php if ($flash): ?><p class="flash"><?= e($flash) ?></p><?php endif; ?>
    <?php if (!empty($errors)): ?>
        <ul class="error"><?php foreach ($errors as $err): ?><li><?= e($err) ?></li><?php endforeach; ?></ul>
    <?php endif; ?>
    <?= $content ?>
</main>
</body>
</html>
