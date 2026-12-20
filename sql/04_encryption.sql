-- =====================================================================
-- P6 - Chiffrement au repos des colonnes sensibles (MySQL AES-256-CBC)
-- Responsable : Membre 5
--
-- NE PAS lancer directement : utiliser scripts/encrypt_db.sh, qui fournit
-- les cles en variables de session SANS les ecrire sur disque ni en
-- argument (invisibles dans `ps`) :
--     SET @k  = UNHEX('<data key : 64 hex = 32 octets>');  -- cle AES-256
--     SET @hk = UNHEX('<cle du hash de CIN : poivre>');     -- hash a cle
-- Aucune cle n'est stockee dans ce fichier ni dans Git.
--
-- 8 colonnes chiffrees : members(cin, address, date_of_birth, phone),
-- staff(salary, phone), payments(card_number, card_holder).
-- cin_hash (hache a cle) conserve l'unicite du CIN sans stocker le CIN en clair.
--
-- A lancer une seule fois, apres 01/02/03 et AVANT 05/06.
-- Idempotent par echec : une 2e execution s'arrete a ADD COLUMN cin_hash.
-- Chaque valeur est stockee sous la forme  IV(16 o) || AES_ENCRYPT(texte, @k, IV)
-- avec un IV aleatoire par (ligne, colonne).
-- =====================================================================
USE library_db;

-- --- Garde-fou : sans cles valides, AES_ENCRYPT(..., NULL, ...) renverrait
-- NULL et detruirait les donnees. On refuse d'executer. -----------------
DROP PROCEDURE IF EXISTS p6_guard;
DELIMITER //
CREATE PROCEDURE p6_guard()
BEGIN
  IF @k IS NULL OR @hk IS NULL OR LENGTH(@k) <> 32 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'P6: cles manquantes ou @k != 32 octets - lancer via scripts/encrypt_db.sh';
  END IF;
END//
DELIMITER ;
CALL p6_guard();
DROP PROCEDURE p6_guard;

SET block_encryption_mode = 'aes-256-cbc';

-- =====================================================================
-- 1) Hash du CIN (AVANT chiffrement : on hache le CIN encore en clair)
--    Hash A CLE (poivre @hk) : un simple SHA2(cin) serait cassable par
--    force brute (un CIN ~ 10^9 valeurs). Normalisation UPPER/TRIM.
-- =====================================================================
ALTER TABLE members ADD COLUMN cin_hash CHAR(64) NULL AFTER cin;
UPDATE members SET cin_hash = SHA2(CONCAT(@hk, UPPER(TRIM(cin))), 256);

ALTER TABLE members DROP INDEX uq_members_cin;          -- l'unicite passe au hash
ALTER TABLE members
  MODIFY cin_hash CHAR(64) NOT NULL,
  ADD CONSTRAINT uq_members_cin_hash UNIQUE (cin_hash);

-- =====================================================================
-- 2) Changement de type -> VARBINARY (les octets en clair sont conserves,
--    on les chiffrera a l'etape 3). Tailles = IV(16) + texte padde (bloc 16).
-- =====================================================================
ALTER TABLE members
  MODIFY cin           VARBINARY(48)   NOT NULL,
  MODIFY phone         VARBINARY(48)   NULL,
  MODIFY address       VARBINARY(1040) NULL,
  MODIFY date_of_birth VARBINARY(32)   NULL;

ALTER TABLE staff DROP CHECK ck_staff_salary;           -- invalide sur du binaire
ALTER TABLE staff
  MODIFY salary VARBINARY(32) NOT NULL,
  MODIFY phone  VARBINARY(48) NULL;

-- ck_pay_card (carte <=> numero present) reste valide : un NULL reste NULL.
ALTER TABLE payments
  MODIFY card_number VARBINARY(48)  NULL,
  MODIFY card_holder VARBINARY(432) NULL;

-- =====================================================================
-- 3) Chiffrement des donnees existantes, IV aleatoire par (ligne, colonne).
--    Une colonne temporaire _iv est re-aleatoirisee avant chaque colonne ;
--    elle est lue comme une vraie colonne (pas de variable utilisateur dont
--    l'ordre d'evaluation serait indefini).
-- =====================================================================

-- members
ALTER TABLE members ADD COLUMN _iv VARBINARY(16) NULL;
UPDATE members SET _iv = RANDOM_BYTES(16);
UPDATE members SET cin = CONCAT(_iv, AES_ENCRYPT(cin, @k, _iv));
UPDATE members SET _iv = RANDOM_BYTES(16);
UPDATE members SET phone = CONCAT(_iv, AES_ENCRYPT(phone, @k, _iv)) WHERE phone IS NOT NULL;
UPDATE members SET _iv = RANDOM_BYTES(16);
UPDATE members SET address = CONCAT(_iv, AES_ENCRYPT(address, @k, _iv)) WHERE address IS NOT NULL;
UPDATE members SET _iv = RANDOM_BYTES(16);
UPDATE members SET date_of_birth = CONCAT(_iv, AES_ENCRYPT(date_of_birth, @k, _iv)) WHERE date_of_birth IS NOT NULL;
ALTER TABLE members DROP COLUMN _iv;

-- staff
ALTER TABLE staff ADD COLUMN _iv VARBINARY(16) NULL;
UPDATE staff SET _iv = RANDOM_BYTES(16);
UPDATE staff SET salary = CONCAT(_iv, AES_ENCRYPT(salary, @k, _iv));
UPDATE staff SET _iv = RANDOM_BYTES(16);
UPDATE staff SET phone = CONCAT(_iv, AES_ENCRYPT(phone, @k, _iv)) WHERE phone IS NOT NULL;
ALTER TABLE staff DROP COLUMN _iv;

-- payments
ALTER TABLE payments ADD COLUMN _iv VARBINARY(16) NULL;
UPDATE payments SET _iv = RANDOM_BYTES(16);
UPDATE payments SET card_number = CONCAT(_iv, AES_ENCRYPT(card_number, @k, _iv)) WHERE card_number IS NOT NULL;
UPDATE payments SET _iv = RANDOM_BYTES(16);
UPDATE payments SET card_holder = CONCAT(_iv, AES_ENCRYPT(card_holder, @k, _iv)) WHERE card_holder IS NOT NULL;
ALTER TABLE payments DROP COLUMN _iv;

-- =====================================================================
-- Verification rapide (lisible seulement avec la bonne cle) :
--   SELECT HEX(cin) FROM members LIMIT 1;                         -- illisible
--   SELECT CONVERT(AES_DECRYPT(SUBSTRING(cin,17), @k, SUBSTRING(cin,1,16))
--                  USING utf8mb4) FROM members LIMIT 1;           -- clair
-- =====================================================================
