<h1>Comptes de l'application</h1>
<p class="muted">Lecture par la vue <code>v_admin_users</code> : aucun hash de mot de passe n'est lisible ici.</p>

<table>
    <thead><tr><th>Utilisateur</th><th>Rôle</th><th>Actif</th><th>Échecs</th><th>Verrouillé jusqu'à</th><th>Dernière connexion</th><th>Actions</th></tr></thead>
    <tbody>
    <?php foreach ($users as $u): ?>
        <tr>
            <td><?= e($u['username']) ?></td>
            <td><?= e($u['role']) ?></td>
            <td><?= $u['is_active'] ? 'oui' : '<strong>non</strong>' ?></td>
            <td><?= e($u['failed_attempts']) ?></td>
            <td><?= e($u['locked_until'] ?? '') ?></td>
            <td><?= e($u['last_login'] ?? '') ?></td>
            <td>
                <form method="post" class="inline">
                    <?= csrf_field() ?>
                    <input type="hidden" name="user_id" value="<?= e($u['user_id']) ?>">
                    <?php if ($u['is_active']): ?>
                        <button name="action" value="deactivate">Désactiver</button>
                    <?php else: ?>
                        <button name="action" value="activate">Activer</button>
                    <?php endif; ?>
                    <?php if ($u['locked_until'] !== null || $u['failed_attempts'] > 0): ?>
                        <button name="action" value="unlock">Déverrouiller</button>
                    <?php endif; ?>
                </form>
            </td>
        </tr>
    <?php endforeach; ?>
    </tbody>
</table>

<h2>Créer un compte</h2>
<form method="post" autocomplete="off" class="narrow">
    <?= csrf_field() ?>
    <input type="hidden" name="action" value="create">
    <label>Nom d'utilisateur <input type="text" name="username" maxlength="50" pattern="[a-z0-9._\-]{3,50}" required></label>
    <label>Mot de passe (12 caractères min., majuscule, minuscule, chiffre, caractère spécial)
        <input type="password" name="password" minlength="12" maxlength="72" required></label>
    <label>Rôle
        <select name="role">
            <?php foreach (USER_ROLES as $r): ?><option value="<?= e($r) ?>"><?= e($r) ?></option><?php endforeach; ?>
        </select>
    </label>
    <button type="submit">Créer</button>
</form>
