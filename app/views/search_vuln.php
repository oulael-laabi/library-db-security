<h1>Recherche de livres <span class="error">(page VULNÉRABLE – labo P4)</span></h1>
<p class="muted">Page de démonstration : la requête SQL est construite par concaténation.
Compte MySQL utilisé : <code>app_member</code>.</p>

<form method="get" class="narrow">
    <label>Titre contient <input type="text" name="q" value="<?= e($q) ?>"></label>
    <button type="submit">Rechercher</button>
</form>

<?php if ($sql !== null): ?>
    <h2>Requête exécutée</h2>
    <pre class="sql"><?= e($sql) ?></pre>
<?php endif; ?>

<?php if ($error !== null): ?>
    <h2>Erreur SQL</h2>
    <pre class="error sql-error"><?= e($error) ?></pre>
<?php elseif ($sql !== null): ?>
    <p><span class="count"><?= count($rows) ?></span> ligne(s)</p>
    <table>
        <thead><tr><th>book_id</th><th>title</th><th>author</th><th>category</th><th>publication_year</th></tr></thead>
        <tbody>
        <?php foreach ($rows as $r): ?>
            <tr class="hit"><?php foreach ($r as $v): ?><td><?= e($v ?? 'NULL') ?></td><?php endforeach; ?></tr>
        <?php endforeach; ?>
        </tbody>
    </table>
<?php endif; ?>
