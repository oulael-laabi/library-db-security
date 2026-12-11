<?php
// P3 – MODÈLE des emprunts (loans, copies)
// Responsable : Membre 3
//
// Une fonction par rôle, chacune limitée à ce que MySQL accorde à ce rôle :
//   bibliothécaire -> tables loans/copies/books + vue v_librarian_members
//   auditeur       -> vue v_auditor_loans uniquement
//   adhérent       -> ses lignes : filtre member_id de la SESSION, jamais du navigateur
declare(strict_types=1);

/** Bibliothécaire : emprunts en cours. */
function loans_current(): array
{
    return db()->query(
        'SELECT l.loan_id, l.member_id, m.full_name, c.barcode, b.title,
                l.loan_date, l.due_date, (l.due_date < CURDATE()) AS is_late
           FROM loans l
           JOIN copies c               ON c.copy_id   = l.copy_id
           JOIN books b                ON b.book_id   = c.book_id
           JOIN v_librarian_members m  ON m.member_id = l.member_id
          WHERE l.return_date IS NULL
          ORDER BY l.due_date'
    )->fetchAll();
}

/** Auditeur : lecture seule par la vue (aucun droit sur la table loans). */
function loans_for_auditor(int $limit = 100): array
{
    $st = db()->prepare(
        'SELECT loan_id, member_id, copy_id, processed_by, loan_date, due_date, return_date
           FROM v_auditor_loans ORDER BY loan_date DESC, loan_id DESC LIMIT ?'
    );
    $st->bindValue(1, $limit, PDO::PARAM_INT);
    $st->execute();
    return $st->fetchAll();
}

/** Adhérent : uniquement ses emprunts ($memberId vient de la session). */
function loans_for_member(int $memberId): array
{
    $st = db()->prepare(
        'SELECT l.loan_id, b.title, b.author, l.loan_date, l.due_date, l.return_date,
                (l.return_date IS NULL AND l.due_date < CURDATE()) AS is_late
           FROM loans l
           JOIN copies c ON c.copy_id = l.copy_id
           JOIN books b  ON b.book_id = c.book_id
          WHERE l.member_id = ?
          ORDER BY l.loan_date DESC'
    );
    $st->execute([$memberId]);
    return $st->fetchAll();
}

/**
 * Bibliothécaire : nouvel emprunt. Transaction :
 * exemplaire disponible (verrouillé) + adhérent actif -> INSERT loans -> copie 'on_loan'.
 * L'index unique uq_loans_one_active_per_copy (sql/01) refuse de toute façon
 * un 2e emprunt en cours sur le même exemplaire.
 * Renvoie null si tout va bien, sinon le message d'erreur.
 */
function loan_create(int $memberId, string $barcode, int $staffId, int $loanDays): ?string
{
    $pdo = db();
    $pdo->beginTransaction();
    try {
        $st = $pdo->prepare('SELECT copy_id, status FROM copies WHERE barcode = ? FOR UPDATE');
        $st->execute([$barcode]);
        $copy = $st->fetch();
        if (!$copy) {
            $pdo->rollBack();
            return 'Exemplaire introuvable.';
        }
        if ($copy['status'] !== 'available') {
            $pdo->rollBack();
            return 'Exemplaire non disponible (' . $copy['status'] . ').';
        }

        $st = $pdo->prepare('SELECT membership_status FROM v_librarian_members WHERE member_id = ?');
        $st->execute([$memberId]);
        $status = $st->fetchColumn();
        if ($status === false) {
            $pdo->rollBack();
            return 'Adhérent introuvable.';
        }
        if ($status !== 'active') {
            $pdo->rollBack();
            return 'Adhésion non active (' . $status . ').';
        }

        $pdo->prepare(
            'INSERT INTO loans (member_id, copy_id, processed_by, loan_date, due_date)
             VALUES (?, ?, ?, CURDATE(), CURDATE() + INTERVAL ? DAY)'
        )->execute([$memberId, (int) $copy['copy_id'], $staffId, $loanDays]);
        $pdo->prepare("UPDATE copies SET status = 'on_loan' WHERE copy_id = ?")
            ->execute([(int) $copy['copy_id']]);

        $pdo->commit();
        return null;
    } catch (Throwable $ex) {
        $pdo->rollBack();
        throw $ex;
    }
}

/** Bibliothécaire : retour d'un emprunt en cours. */
function loan_return(int $loanId): bool
{
    $pdo = db();
    $pdo->beginTransaction();
    try {
        $st = $pdo->prepare('SELECT copy_id FROM loans WHERE loan_id = ? AND return_date IS NULL FOR UPDATE');
        $st->execute([$loanId]);
        $copyId = $st->fetchColumn();
        if ($copyId === false) {
            $pdo->rollBack();
            return false;
        }
        $pdo->prepare('UPDATE loans SET return_date = CURDATE() WHERE loan_id = ?')->execute([$loanId]);
        $pdo->prepare("UPDATE copies SET status = 'available' WHERE copy_id = ?")->execute([(int) $copyId]);
        $pdo->commit();
        return true;
    } catch (Throwable $ex) {
        $pdo->rollBack();
        throw $ex;
    }
}
