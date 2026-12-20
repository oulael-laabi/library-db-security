<h1>Recherche de livres</h1>
<p class="muted">Version sécurisée (P5) : requête préparée, paramètre lié.
Compte MySQL utilisé : <code>app_member</code>.</p>

<form method="get" class="narrow">
    <label>Rechercher dans
        <select name="field">
            <?php foreach ($fields as $key => $libelle): ?>
                <option value="<?= e($key) ?>"<?= $field === $key ? ' selected' : '' ?>><?= e($libelle) ?></option>
            <?php endforeach; ?>
        </select>
    </label>
    <label>Contient <input type="text" name="q" value="<?= e($q) ?>" maxlength="100"></label>
    <button type="submit">Rechercher</button>
</form>

<?php if ($error !== null): ?>
    <p class="error"><?= e($error) ?></p>
<?php elseif ($q !== ''): ?>
    <p><span class="count"><?= count($rows) ?></span> résultat(s)</p>
    <table>
        <thead><tr><th>Titre</th><th>Auteur</th><th>Catégorie</th><th>Année</th></tr></thead>
        <tbody>
        <?php foreach ($rows as $r): ?>
            <tr class="hit">
                <td><?= e($r['title']) ?></td>
                <td><?= e($r['author']) ?></td>
                <td><?= e($r['category']) ?></td>
                <td><?= e($r['publication_year'] ?? '') ?></td>
            </tr>
        <?php endforeach; ?>
        </tbody>
    </table>
<?php endif; ?>
