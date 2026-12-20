<?php
// P3 – MODÈLE des adhérents (members)
// Responsable : Membre 3
//
// Le bibliothécaire lit les adhérents par la vue v_librarian_members (sql/03) :
// pas de CIN, d'adresse ni de date de naissance. Il ne peut modifier que
// email, phone, address et membership_status (sql/02).
// Les colonnes chiffrées par le Membre 5 (P6) ne passent pas par ce fichier.
declare(strict_types=1);

const MEMBERSHIP_STATUSES = ['active', 'suspended', 'expired'];

function members_list(): array
{
    // phone est chiffre au repos (P6) : on le dechiffre dans la requete, la
    // cle etant liee en parametre (jamais ecrite dans la vue). cin, adresse
    // et date de naissance ne sont PAS exposes par v_librarian_members.
    $sql = 'SELECT member_id, full_name, email, '
         . crypto_decrypt_sql('phone') . ' AS phone, '
         . 'membership_date, membership_status
           FROM v_librarian_members ORDER BY full_name';
    $st = db()->prepare($sql);
    $st->execute([':dk' => crypto_data_key()]);
    return $st->fetchAll();
}

function member_set_status(int $memberId, string $status): bool
{
    if (!in_array($status, MEMBERSHIP_STATUSES, true)) {
        throw new InvalidArgumentException('Statut invalide');
    }
    $st = db()->prepare('UPDATE members SET membership_status = ? WHERE member_id = ?');
    $st->execute([$status, $memberId]);
    return $st->rowCount() === 1;
}
