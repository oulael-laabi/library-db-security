<?php if ($role === 'librarian'): ?>
    <h1>Emprunts en cours</h1>
    <table>
        <thead><tr><th>N°</th><th>Adhérent</th><th>Livre</th><th>Exemplaire</th><th>Emprunté le</th><th>À rendre le</th><th></th></tr></thead>
        <tbody>
        <?php foreach ($loans as $l): ?>
            <tr class="<?= $l['is_late'] ? 'late' : '' ?>">
                <td><?= e($l['loan_id']) ?></td>
                <td><?= e($l['full_name']) ?> (#<?= e($l['member_id']) ?>)</td>
                <td><?= e($l['title']) ?></td>
                <td><?= e($l['barcode']) ?></td>
                <td><?= e($l['loan_date']) ?></td>
                <td><?= e($l['due_date']) ?><?= $l['is_late'] ? ' — en retard' : '' ?></td>
                <td>
                    <form method="post" class="inline">
                        <?= csrf_field() ?>
                        <input type="hidden" name="loan_id" value="<?= e($l['loan_id']) ?>">
                        <button name="action" value="return">Retour</button>
                    </form>
                </td>
            </tr>
        <?php endforeach; ?>
        </tbody>
    </table>

    <h2>Nouvel emprunt</h2>
    <form method="post" class="narrow">
        <?= csrf_field() ?>
        <input type="hidden" name="action" value="create">
        <label>N° d'adhérent <input type="number" name="member_id" min="1" required></label>
        <label>Code-barres de l'exemplaire <input type="text" name="barcode" maxlength="20" required></label>
        <button type="submit">Enregistrer</button>
    </form>

<?php elseif ($role === 'auditor'): ?>
    <h1>Emprunts (lecture seule)</h1>
    <p class="muted">Vue <code>v_auditor_loans</code> : 100 derniers emprunts. Le compte <code>app_auditor</code> n'a aucun droit d'écriture.</p>
    <table>
        <thead><tr><th>N°</th><th>Adhérent</th><th>Exemplaire</th><th>Traité par (staff)</th><th>Emprunté le</th><th>À rendre le</th><th>Rendu le</th></tr></thead>
        <tbody>
        <?php foreach ($loans as $l): ?>
            <tr>
                <td><?= e($l['loan_id']) ?></td>
                <td>#<?= e($l['member_id']) ?></td>
                <td>#<?= e($l['copy_id']) ?></td>
                <td>#<?= e($l['processed_by']) ?></td>
                <td><?= e($l['loan_date']) ?></td>
                <td><?= e($l['due_date']) ?></td>
                <td><?= e($l['return_date'] ?? '') ?></td>
            </tr>
        <?php endforeach; ?>
        </tbody>
    </table>

<?php else: ?>
    <h1>Mes emprunts</h1>
    <?php if (!$loans): ?>
        <p>Aucun emprunt.</p>
    <?php else: ?>
        <table>
            <thead><tr><th>Livre</th><th>Auteur</th><th>Emprunté le</th><th>À rendre le</th><th>Rendu le</th></tr></thead>
            <tbody>
            <?php foreach ($loans as $l): ?>
                <tr class="<?= $l['is_late'] ? 'late' : '' ?>">
                    <td><?= e($l['title']) ?></td>
                    <td><?= e($l['author']) ?></td>
                    <td><?= e($l['loan_date']) ?></td>
                    <td><?= e($l['due_date']) ?><?= $l['is_late'] ? ' — en retard' : '' ?></td>
                    <td><?= e($l['return_date'] ?? '') ?></td>
                </tr>
            <?php endforeach; ?>
            </tbody>
        </table>
    <?php endif; ?>
<?php endif; ?>
