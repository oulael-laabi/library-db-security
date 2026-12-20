<?php
// =====================================================================
// P6 - Chiffrement/dechiffrement des colonnes sensibles
// Responsable : Membre 5
//
// Les donnees sont chiffrees DANS MySQL (AES-256-CBC, IV aleatoire) par
// sql/04_encryption.sql. Chaque valeur est stockee sous la forme :
//     IV (16 octets)  ||  AES_ENCRYPT(texte, cle, IV)
//
// Ce fichier ne contient AUCUNE cle : il lit keys/data.key (git-ignore)
// et fournit soit l'expression SQL de dechiffrement (chemin privilegie,
// la cle est liee en parametre et ne passe jamais dans une vue), soit un
// dechiffrement cote PHP (openssl, interoperable car la cle fait 32 octets).
// =====================================================================
declare(strict_types=1);

/** Chemin du fichier de cle (hex), hors Git. */
function crypto_key_file(): string
{
    return APP_ROOT . '/../keys/data.key';
}

/** Cle AES-256 en binaire (32 octets). Levee si absente/mal formee. */
function crypto_data_key(): string
{
    static $key = null;
    if ($key !== null) {
        return $key;
    }
    $file = crypto_key_file();
    if (!is_readable($file)) {
        throw new RuntimeException('keys/data.key illisible : la cle de chiffrement P6 est absente.');
    }
    $hex = trim((string) file_get_contents($file));
    if (!preg_match('/\A[0-9A-Fa-f]{64}\z/', $hex)) {
        throw new RuntimeException('keys/data.key doit contenir 64 caracteres hex (openssl rand -hex 32).');
    }
    return $key = hex2bin($hex);
}

/**
 * Expression SQL qui dechiffre une colonne IV||ciphertext en texte UTF-8.
 * La cle est liee via le parametre nomme $param (jamais ecrite dans la requete
 * ni dans une vue). A utiliser dans un SELECT, puis lier crypto_data_key().
 *
 *   $sql = 'SELECT ' . crypto_decrypt_sql('phone') . ' AS phone FROM ...';
 *   $st = db()->prepare($sql); $st->execute([':dk' => crypto_data_key()]);
 */
function crypto_decrypt_sql(string $column, string $param = ':dk'): string
{
    // $column est un nom de colonne cote serveur (jamais une entree utilisateur).
    return sprintf(
        'CONVERT(AES_DECRYPT(SUBSTRING(%1$s,17), %2$s, SUBSTRING(%1$s,1,16)) USING utf8mb4)',
        $column,
        $param
    );
}

/** Dechiffrement cote PHP d'une valeur IV||ciphertext (ou null). */
function crypto_decrypt(?string $blob): ?string
{
    if ($blob === null) {
        return null;
    }
    if (strlen($blob) <= 16) {
        return '';
    }
    $iv = substr($blob, 0, 16);
    $ct = substr($blob, 16);
    $pt = openssl_decrypt($ct, 'aes-256-cbc', crypto_data_key(), OPENSSL_RAW_DATA, $iv);
    return $pt === false ? null : $pt;
}

/** Chiffrement cote PHP : renvoie IV(16) || ciphertext, compatible MySQL AES_DECRYPT. */
function crypto_encrypt(string $plain): string
{
    $iv = random_bytes(16);
    $ct = openssl_encrypt($plain, 'aes-256-cbc', crypto_data_key(), OPENSSL_RAW_DATA, $iv);
    if ($ct === false) {
        throw new RuntimeException('Echec du chiffrement P6.');
    }
    return $iv . $ct;
}
