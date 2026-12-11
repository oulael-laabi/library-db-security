<h1>Connexion</h1>

<?php if (!empty($error)): ?>
    <p class="error"><?= e($error) ?></p>
<?php endif; ?>

<form method="post" action="login.php" autocomplete="off" class="narrow">
    <?= csrf_field() ?>
    <label>Nom d'utilisateur
        <input type="text" name="username" value="<?= e($username ?? '') ?>" maxlength="50" required autofocus>
    </label>
    <label>Mot de passe
        <input type="password" name="password" maxlength="256" required>
    </label>
    <button type="submit">Se connecter</button>
</form>
