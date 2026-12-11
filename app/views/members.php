<h1>Adhérents</h1>
<p class="muted">Vue <code>v_librarian_members</code> : la CIN, l'adresse et la date de naissance ne sont pas lisibles par le bibliothécaire.</p>

<table>
    <thead><tr><th>N°</th><th>Nom</th><th>E-mail</th><th>Téléphone</th><th>Inscrit le</th><th>Statut</th></tr></thead>
    <tbody>
    <?php foreach ($members as $m): ?>
        <tr>
            <td><?= e($m['member_id']) ?></td>
            <td><?= e($m['full_name']) ?></td>
            <td><?= e($m['email']) ?></td>
            <td><?= e($m['phone'] ?? '') ?></td>
            <td><?= e($m['membership_date']) ?></td>
            <td>
                <form method="post" class="inline">
                    <?= csrf_field() ?>
                    <input type="hidden" name="member_id" value="<?= e($m['member_id']) ?>">
                    <select name="status">
                        <?php foreach (MEMBERSHIP_STATUSES as $s): ?>
                            <option value="<?= e($s) ?>" <?= $s === $m['membership_status'] ? 'selected' : '' ?>><?= e($s) ?></option>
                        <?php endforeach; ?>
                    </select>
                    <button type="submit">OK</button>
                </form>
            </td>
        </tr>
    <?php endforeach; ?>
    </tbody>
</table>
