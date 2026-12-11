<h1>Catalogue</h1>

<table>
    <thead><tr><th>Titre</th><th>Auteur</th><th>Catégorie</th><th>Année</th><th>ISBN</th><th>Disponibles</th></tr></thead>
    <tbody>
    <?php foreach ($books as $b): ?>
        <tr>
            <td><?= e($b['title']) ?></td>
            <td><?= e($b['author']) ?></td>
            <td><?= e($b['category']) ?></td>
            <td><?= e($b['publication_year'] ?? '') ?></td>
            <td><?= e($b['isbn']) ?></td>
            <td><?= e($b['copies_available']) ?> / <?= e($b['copies_total']) ?></td>
        </tr>
    <?php endforeach; ?>
    </tbody>
</table>

<?php if ($canEdit): ?>
    <h2>Ajouter un livre</h2>
    <form method="post" class="narrow">
        <?= csrf_field() ?>
        <label>ISBN <input type="text" name="isbn" value="<?= e($form['isbn']) ?>" maxlength="17" required></label>
        <label>Titre <input type="text" name="title" value="<?= e($form['title']) ?>" maxlength="255" required></label>
        <label>Auteur <input type="text" name="author" value="<?= e($form['author']) ?>" maxlength="150" required></label>
        <label>Éditeur <input type="text" name="publisher" value="<?= e($form['publisher']) ?>" maxlength="100"></label>
        <label>Année <input type="number" name="year" value="<?= e($form['year']) ?>" min="1000" max="2100"></label>
        <label>Catégorie <input type="text" name="category" value="<?= e($form['category']) ?>" maxlength="50" required></label>
        <button type="submit">Ajouter</button>
    </form>
<?php endif; ?>
