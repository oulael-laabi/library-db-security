<?php
// Aide au rendu des VUES (templates dans app/views/).
declare(strict_types=1);

/** Échappe toute donnée affichée dans le HTML (anti-XSS). À utiliser partout. */
function e(mixed $value): string
{
    return htmlspecialchars((string) $value, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
}

/** Affiche app/views/<view>.php à l'intérieur de app/views/layout.php */
function render(string $view, array $data = []): void
{
    extract($data, EXTR_SKIP);
    ob_start();
    require APP_ROOT . '/views/' . $view . '.php';
    $content = ob_get_clean();
    require APP_ROOT . '/views/layout.php';
}

function redirect(string $path): void
{
    header('Location: ' . $path);
    exit;
}

/** Message affiché une seule fois (ex. après redirection). */
function flash_pull(): ?string
{
    $msg = $_SESSION['flash'] ?? null;
    unset($_SESSION['flash']);
    return $msg;
}
