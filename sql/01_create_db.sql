-- =====================================================================
-- 01_create_db.sql — Library Management System
-- P1 : création de la base, des tables, des contraintes + données de test
-- Responsable : Membre 1 (Oula EL-LAABI)
-- Cible : MySQL 8.0.16+ (CHECK constraints appliquées), VM du labo
--
-- Exécution :  sudo mysql < sql/01_create_db.sql
--
-- ATTENTION : ce script SUPPRIME et recrée library_db (environnement de labo).
--
-- ÉTAT « AVANT » VOLONTAIRE : les données sensibles (CIN, téléphone, adresse,
-- date de naissance, salaire, numéro de carte) sont stockées EN CLAIR ici.
-- Elles sont chiffrées ensuite par 04_encryption.sql (Membre 5, P6),
-- ce qui fournit la preuve avant/après.
-- =====================================================================

DROP DATABASE IF EXISTS library_db;
CREATE DATABASE library_db
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;
USE library_db;

-- ---------------------------------------------------------------------
-- 1. users — comptes de connexion à l'application
--    Sensibilité : CRITIQUE (identifiants)
--    Séparée de members/staff pour que les rôles qui lisent un profil
--    ne puissent jamais lire un hash de mot de passe (moindre privilège).
-- ---------------------------------------------------------------------
CREATE TABLE users (
  user_id          INT UNSIGNED     NOT NULL AUTO_INCREMENT,
  username         VARCHAR(50)      NOT NULL,
  password_hash    VARCHAR(255)     NOT NULL,              -- bcrypt/argon2 via password_hash() (P3)
  role             ENUM('admin','librarian','accountant','auditor','member') NOT NULL,
  is_active        BOOLEAN          NOT NULL DEFAULT TRUE, -- on désactive, on ne supprime pas (traçabilité)
  failed_attempts  TINYINT UNSIGNED NOT NULL DEFAULT 0,    -- verrouillage après N échecs (P3)
  locked_until     DATETIME         NULL,
  last_login       DATETIME         NULL,
  created_at       DATETIME         NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (user_id),
  CONSTRAINT uq_users_username UNIQUE (username),
  CONSTRAINT ck_users_hash_len CHECK (CHAR_LENGTH(password_hash) >= 60) -- refuse un mot de passe en clair court
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 2. staff — personnel de la bibliothèque
--    Sensibilité : CONFIDENTIELLE (salaire, coordonnées)
-- ---------------------------------------------------------------------
CREATE TABLE staff (
  staff_id   INT UNSIGNED  NOT NULL AUTO_INCREMENT,
  user_id    INT UNSIGNED  NULL,
  full_name  VARCHAR(100)  NOT NULL,
  email      VARCHAR(100)  NOT NULL,
  phone      VARCHAR(20)   NULL,                 -- en clair ici, chiffré en P6
  position   ENUM('Administrateur','Bibliothécaire','Comptable','Auditeur') NOT NULL,
  salary     DECIMAL(10,2) NOT NULL,             -- en clair ici, chiffré en P6
  hire_date  DATE          NOT NULL,
  PRIMARY KEY (staff_id),
  CONSTRAINT uq_staff_user  UNIQUE (user_id),    -- un compte = une personne
  CONSTRAINT uq_staff_email UNIQUE (email),
  CONSTRAINT ck_staff_salary CHECK (salary >= 0),
  CONSTRAINT fk_staff_user FOREIGN KEY (user_id) REFERENCES users(user_id)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 3. members — adhérents
--    Sensibilité : CONFIDENTIELLE (données personnelles, loi 09-08)
--    user_id NULL = adhérent inscrit au guichet, sans compte en ligne.
-- ---------------------------------------------------------------------
CREATE TABLE members (
  member_id          INT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id            INT UNSIGNED NULL,
  full_name          VARCHAR(100) NOT NULL,
  cin                VARCHAR(20)  NOT NULL,      -- en clair ici, chiffré en P6
  email              VARCHAR(100) NOT NULL,
  phone              VARCHAR(20)  NULL,          -- en clair ici, chiffré en P6
  address            VARCHAR(255) NULL,          -- en clair ici, chiffré en P6
  date_of_birth      DATE         NULL,          -- en clair ici, chiffré en P6
  membership_date    DATE         NOT NULL,
  membership_status  ENUM('active','suspended','expired') NOT NULL DEFAULT 'active',
  PRIMARY KEY (member_id),
  CONSTRAINT uq_members_user  UNIQUE (user_id),
  CONSTRAINT uq_members_cin   UNIQUE (cin),
  CONSTRAINT uq_members_email UNIQUE (email),
  CONSTRAINT fk_members_user FOREIGN KEY (user_id) REFERENCES users(user_id)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 4. books — l'œuvre (un titre)
--    Sensibilité : PUBLIQUE
-- ---------------------------------------------------------------------
CREATE TABLE books (
  book_id           INT UNSIGNED      NOT NULL AUTO_INCREMENT,
  isbn              VARCHAR(17)       NOT NULL,
  title             VARCHAR(255)      NOT NULL,
  author            VARCHAR(150)      NOT NULL,
  publisher         VARCHAR(100)      NULL,
  publication_year  SMALLINT          NULL,
  category          VARCHAR(50)       NOT NULL,
  PRIMARY KEY (book_id),
  CONSTRAINT uq_books_isbn UNIQUE (isbn),
  CONSTRAINT ck_books_year CHECK (publication_year BETWEEN 1000 AND 2100),
  INDEX ix_books_title (title),                  -- recherche de livres (page ciblée en P4/P5)
  INDEX ix_books_author (author)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 5. copies — l'exemplaire physique d'un livre
--    Sensibilité : INTERNE
--    Un emprunt porte sur un exemplaire précis, pas sur un titre.
-- ---------------------------------------------------------------------
CREATE TABLE copies (
  copy_id           INT UNSIGNED NOT NULL AUTO_INCREMENT,
  book_id           INT UNSIGNED NOT NULL,
  barcode           VARCHAR(20)  NOT NULL,
  status            ENUM('available','on_loan','lost','withdrawn') NOT NULL DEFAULT 'available',
  location          VARCHAR(50)  NULL,
  acquisition_date  DATE         NULL,
  PRIMARY KEY (copy_id),
  CONSTRAINT uq_copies_barcode UNIQUE (barcode),
  CONSTRAINT fk_copies_book FOREIGN KEY (book_id) REFERENCES books(book_id)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 6. loans — emprunts
--    Sensibilité : CONFIDENTIELLE (l'historique de lecture révèle la vie privée)
--    processed_by = quel bibliothécaire a enregistré l'emprunt (traçabilité).
-- ---------------------------------------------------------------------
CREATE TABLE loans (
  loan_id       INT UNSIGNED NOT NULL AUTO_INCREMENT,
  member_id     INT UNSIGNED NOT NULL,
  copy_id       INT UNSIGNED NOT NULL,
  processed_by  INT UNSIGNED NOT NULL,
  loan_date     DATE         NOT NULL,
  due_date      DATE         NOT NULL,
  return_date   DATE         NULL,               -- NULL = pas encore rendu
  -- Colonne calculée : vaut copy_id tant que l'emprunt est en cours, NULL sinon.
  -- Avec l'index UNIQUE, un même exemplaire ne peut pas avoir 2 emprunts en cours.
  active_copy_id INT UNSIGNED AS (IF(return_date IS NULL, copy_id, NULL)) STORED,
  PRIMARY KEY (loan_id),
  CONSTRAINT uq_loans_one_active_per_copy UNIQUE (active_copy_id),
  CONSTRAINT ck_loans_due    CHECK (due_date > loan_date),
  CONSTRAINT ck_loans_return CHECK (return_date IS NULL OR return_date >= loan_date),
  CONSTRAINT fk_loans_member FOREIGN KEY (member_id)    REFERENCES members(member_id) ON DELETE RESTRICT,
  CONSTRAINT fk_loans_copy   FOREIGN KEY (copy_id)      REFERENCES copies(copy_id)    ON DELETE RESTRICT,
  CONSTRAINT fk_loans_staff  FOREIGN KEY (processed_by) REFERENCES staff(staff_id)    ON DELETE RESTRICT,
  INDEX ix_loans_member (member_id)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 7. reservations — un adhérent réserve un livre dont tous les exemplaires sont empruntés
--    Sensibilité : CONFIDENTIELLE (intérêts de lecture)
-- ---------------------------------------------------------------------
CREATE TABLE reservations (
  reservation_id  INT UNSIGNED NOT NULL AUTO_INCREMENT,
  member_id       INT UNSIGNED NOT NULL,
  book_id         INT UNSIGNED NOT NULL,
  reserved_at     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  status          ENUM('pending','fulfilled','cancelled','expired') NOT NULL DEFAULT 'pending',
  PRIMARY KEY (reservation_id),
  CONSTRAINT fk_res_member FOREIGN KEY (member_id) REFERENCES members(member_id) ON DELETE RESTRICT,
  CONSTRAINT fk_res_book   FOREIGN KEY (book_id)   REFERENCES books(book_id)     ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 8. fines — amendes (retard : 2 DH/jour ; perte : 150 DH)
--    Sensibilité : SENSIBLE (financier)
--    waived_by = qui a annulé l'amende : point clé de l'incident simulé (P10).
-- ---------------------------------------------------------------------
CREATE TABLE fines (
  fine_id      INT UNSIGNED  NOT NULL AUTO_INCREMENT,
  loan_id      INT UNSIGNED  NOT NULL,
  amount       DECIMAL(8,2)  NOT NULL,
  reason       ENUM('late','lost','damaged') NOT NULL,
  status       ENUM('unpaid','paid','waived') NOT NULL DEFAULT 'unpaid',
  issued_date  DATE          NOT NULL,
  waived_by    INT UNSIGNED  NULL,
  PRIMARY KEY (fine_id),
  CONSTRAINT uq_fines_loan_reason UNIQUE (loan_id, reason),        -- pas deux amendes de retard pour le même emprunt
  CONSTRAINT ck_fines_amount  CHECK (amount > 0),                  -- une amende négative = un « crédit » frauduleux
  CONSTRAINT ck_fines_waived  CHECK ((status = 'waived') = (waived_by IS NOT NULL)), -- annulation toujours attribuée
  CONSTRAINT fk_fines_loan  FOREIGN KEY (loan_id)   REFERENCES loans(loan_id)  ON DELETE RESTRICT,
  CONSTRAINT fk_fines_staff FOREIGN KEY (waived_by) REFERENCES staff(staff_id) ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 9. payments — paiements des amendes
--    Sensibilité : SENSIBLE (financier, données de carte)
-- ---------------------------------------------------------------------
CREATE TABLE payments (
  payment_id   INT UNSIGNED  NOT NULL AUTO_INCREMENT,
  fine_id      INT UNSIGNED  NOT NULL,
  amount       DECIMAL(8,2)  NOT NULL,
  method       ENUM('cash','card') NOT NULL,
  card_number  VARCHAR(19)   NULL,               -- en clair ici (mauvaise pratique volontaire), chiffré en P6
  card_holder  VARCHAR(100)  NULL,
  paid_at      DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  received_by  INT UNSIGNED  NOT NULL,
  PRIMARY KEY (payment_id),
  CONSTRAINT ck_pay_amount CHECK (amount > 0),
  CONSTRAINT ck_pay_card   CHECK ((method = 'card') = (card_number IS NOT NULL)), -- carte ⇔ numéro renseigné
  CONSTRAINT fk_pay_fine  FOREIGN KEY (fine_id)     REFERENCES fines(fine_id)  ON DELETE RESTRICT,
  CONSTRAINT fk_pay_staff FOREIGN KEY (received_by) REFERENCES staff(staff_id) ON DELETE RESTRICT
) ENGINE=InnoDB;


-- =====================================================================
-- DONNÉES DE TEST
-- Mot de passe de TOUS les comptes de test : Library@2026
-- (hash bcrypt, coût 12, compatible password_verify() en PHP)
-- Les CIN, téléphones, adresses et numéros de carte sont FICTIFS.
-- Les numéros de carte sont des numéros de test publics (Visa/Mastercard/Amex).
-- =====================================================================

INSERT INTO users (user_id, username, password_hash, role, is_active, created_at) VALUES
  (1, 'admin.rachidi', '$2y$12$sZoIZmHKZaR/tdlQIZF6lu5WqtEXk/li9LUYGnTB1fFsfMFZyCZji', 'admin', 1, '2026-09-01 08:00:00'),
  (2, 'y.alaoui', '$2y$12$YCQkYRin1N.HjQtPPkluJejrEqUoPZT13eCgLgk684CueyUIfF2I2', 'librarian', 1, '2026-09-01 08:00:00'),
  (3, 'n.tazi', '$2y$12$7YbK1QoDR1NqRAZVVT7e7eO6x9AS5yq4YBvBKeDAqQqorJLdtX0Ri', 'librarian', 1, '2026-09-01 08:00:00'),
  (4, 'h.berrada', '$2y$12$oB00SK../wcjVXxauvNALu7OmROsJ1GGjl2PParG7lf5OiV4EMmI2', 'librarian', 1, '2026-09-01 08:00:00'),
  (5, 'f.idrissi', '$2y$12$DxWFKw24gsuawVYuEtXcROFVIk7jpumQfjEGxSYG1mfRlNJLhVMO.', 'accountant', 1, '2026-09-01 08:00:00'),
  (6, 'o.chraibi', '$2y$12$AJqOTpSKGRW924cjRu5Muud8raWSInUn/6fqi9WSjnOcdtzyKsOeC', 'auditor', 1, '2026-09-01 08:00:00'),
  (7, 's.bennani', '$2y$12$4oA2PFp5/3omJRN2sKuOZ.8MDSDn0pQfNjlpOWz32XFR1kV0EOamG', 'member', 1, '2026-09-01 08:00:00'),
  (8, 'm.elamrani', '$2y$12$VduInqurqd7P/AQfIixTl.0J4jkhtiNKLawU2N6AqQB7Va801h8c2', 'member', 1, '2026-09-01 08:00:00'),
  (9, 's.fassi', '$2y$12$fAAuEgLgPSzeQdIiJkOQmO887tbPurZKWXQhuEubvvcjktZ1bXRnW', 'member', 1, '2026-09-01 08:00:00'),
  (10, 'a.ouazzani', '$2y$12$NPezSp7rozAz.g7Ry.JOfubdC0it4ikQSRRLye50QA2ZtARfdSNWO', 'member', 1, '2026-09-01 08:00:00'),
  (11, 'i.lahlou', '$2y$12$SmwhQsTp5pplbGxjyoKXh..Sa3.YGLwSPveeJbwkO7.SQYR/DBBT6', 'member', 1, '2026-09-01 08:00:00'),
  (12, 'r.benjelloun', '$2y$12$RIqAYPQlwncHF5k9Kpi7Fupe4sxcTTNyras3ztfP9dGNBWhYAdlJ.', 'member', 1, '2026-09-01 08:00:00'),
  (13, 'k.kettani', '$2y$12$ME42faYzmeaInWJnMkGKReuJ3BM9ECe1asV5/hPikQD8IgJbNXtUe', 'member', 1, '2026-09-01 08:00:00'),
  (14, 'a.sqalli', '$2y$12$5pq.i4YMmf4CvYucoAs4.e4Jr7CLuKcVMPY.4iNFFn7oJ3lA3DWSa', 'member', 1, '2026-09-01 08:00:00'),
  (15, 'm.bouzidi', '$2y$12$HdsD6p75SiVAmU0GVXqsQ.zKfLnnsZBvKZyZ/JUq5hfIonDQ2nN/u', 'member', 1, '2026-09-01 08:00:00'),
  (16, 'i.naciri', '$2y$12$S5lEd0G8SopOlQNdxEc/GeL8obHGTbLTUpMaLnDbZOxQ3P5cFrrTW', 'member', 1, '2026-09-01 08:00:00'),
  (17, 'h.cherkaoui', '$2y$12$6G6/iD8SA33x1.aGduHV4..qKTlOCSiXI5AvTJoWyzFAhwlCGLVfm', 'member', 1, '2026-09-01 08:00:00'),
  (18, 'z.elidrissi', '$2y$12$0LDWaleL0q1k8Ba6sk863Ox4srPZnbVi0C6T5VMmkUSnaTT0A4u3O', 'member', 1, '2026-09-01 08:00:00'),
  (19, 'l.mansouri', '$2y$12$BbpfhClaEld389rIdweu7eZ1fpNhNaJn85.8ZYdcT8N5vbFvQJsvO', 'member', 1, '2026-09-01 08:00:00'),
  (20, 'a.ziani', '$2y$12$A0hUtkNxa2/pj4NFP3LITOR09ARy5lGP6.LOfjX6v.UXkd91wuafe', 'member', 1, '2026-09-01 08:00:00'),
  (21, 'y.haddad', '$2y$12$rvIJzsV8PU8MdIhRu4Pg.Ot1/b/nkGa0aiC2Wx62BHsWBWBdTM6v6', 'member', 1, '2026-09-01 08:00:00'),
  (22, 'h.belkadi', '$2y$12$8eqtkVuoCxIRsBqz8MFfqO4URSsDXMZCsueh20ecMOr/MhiMOKpGu', 'member', 1, '2026-09-01 08:00:00');

INSERT INTO staff (staff_id, user_id, full_name, email, phone, position, salary, hire_date) VALUES
  (1, 1, 'Karim Rachidi', 'karim.rachidi@biblio.ma', '0537124906', 'Administrateur', 12000.00, '2019-03-01'),
  (2, 2, 'Youssef Alaoui', 'youssef.alaoui@biblio.ma', '0537335003', 'Bibliothécaire', 6500.00, '2020-09-15'),
  (3, 3, 'Nadia Tazi', 'nadia.tazi@biblio.ma', '0537526925', 'Bibliothécaire', 6800.00, '2018-01-10'),
  (4, 4, 'Hamza Berrada', 'hamza.berrada@biblio.ma', '0537997554', 'Bibliothécaire', 6200.00, '2023-02-01'),
  (5, 5, 'Fatima Idrissi', 'fatima.idrissi@biblio.ma', '0537536685', 'Comptable', 8500.00, '2021-06-01'),
  (6, 6, 'Omar Chraibi', 'omar.chraibi@biblio.ma', '0537678636', 'Auditeur', 9000.00, '2024-04-15');

INSERT INTO members (member_id, user_id, full_name, cin, email, phone, address, date_of_birth, membership_date, membership_status) VALUES
  (1, 7, 'Sara Bennani', 'BD730226', 'sara.bennani@gmail.com', '0693414184', '72 Boulevard Al Massira, Salé', '2003-04-01', '2025-10-03', 'active'),
  (2, 8, 'Mehdi El Amrani', 'BE956436', 'mehdi.elamrani@gmail.com', '0623160265', '58 Avenue Hassan II, Salé', '1995-04-13', '2025-05-12', 'active'),
  (3, 9, 'Salma Fassi', 'GG882206', 'salma.fassi@gmail.com', '0678932553', '82 Rue Ibn Sina, Meknès', '1980-09-18', '2026-09-10', 'active'),
  (4, 10, 'Ayoub Ouazzani', 'EH247732', 'ayoub.ouazzani@gmail.com', '0696542925', '91 Avenue Mohammed V, Rabat', '1998-06-15', '2025-07-03', 'active'),
  (5, 11, 'Imane Lahlou', 'HK681381', 'imane.lahlou@gmail.com', '0676901508', '112 Rue Ibn Sina, Kénitra', '2006-07-17', '2025-05-28', 'active'),
  (6, 12, 'Reda Benjelloun', 'HK602467', 'reda.benjelloun@gmail.com', '0678846905', '67 Avenue Hassan II, Marrakech', '1983-01-23', '2026-09-17', 'active'),
  (7, 13, 'Khadija Kettani', 'MB852151', 'khadija.kettani@gmail.com', '0693524993', '55 Rue Oued Sebou, Fès', '2005-04-28', '2025-02-21', 'active'),
  (8, 14, 'Anas Sqalli', 'NH807058', 'anas.sqalli@gmail.com', '0673002611', '92 Avenue Mohammed V, Kénitra', '1994-09-26', '2025-11-17', 'active'),
  (9, 15, 'Meryem Bouzidi', 'NH943992', 'meryem.bouzidi@gmail.com', '0663948553', '56 Rue Allal Ben Abdellah, Tanger', '1992-01-02', '2026-09-05', 'active'),
  (10, 16, 'Ilyas Naciri', 'MK580486', 'ilyas.naciri@gmail.com', '0680180947', '119 Rue Oued Sebou, Meknès', '1987-05-23', '2025-08-15', 'active'),
  (11, 17, 'Hiba Cherkaoui', 'KH947206', 'hiba.cherkaoui@gmail.com', '0668281295', '72 Avenue Hassan II, Tanger', '1995-08-26', '2025-02-15', 'active'),
  (12, 18, 'Zakaria El Idrissi', 'NJ371404', 'zakaria.elidrissi@gmail.com', '0670789987', '119 Boulevard Zerktouni, Kénitra', '2005-02-21', '2026-09-09', 'active'),
  (13, 19, 'Lina Mansouri', 'JF201358', 'lina.mansouri@gmail.com', '0636116972', '96 Boulevard Al Massira, Fès', '2003-01-03', '2025-01-15', 'active'),
  (14, 20, 'Amine Ziani', 'LJ976981', 'amine.ziani@gmail.com', '0621148871', '79 Rue Allal Ben Abdellah, Marrakech', '1982-10-02', '2025-09-09', 'active'),
  (15, 21, 'Yasmine Haddad', 'MF262278', 'yasmine.haddad@gmail.com', '0610688684', '41 Rue Oued Sebou, Fès', '1989-08-19', '2026-09-05', 'active'),
  (16, 22, 'Hamid Belkadi', 'LJ404800', 'hamid.belkadi@gmail.com', '0621332433', '54 Boulevard Zerktouni, Fès', '1994-09-14', '2025-07-26', 'active'),
  (17, NULL, 'Noura Tahiri', 'CJ946104', 'noura.tahiri@gmail.com', '0636400239', '49 Avenue Hassan II, Casablanca', '1999-02-02', '2025-06-21', 'active'),
  (18, NULL, 'Badr Saidi', 'GA126824', 'badr.saidi@gmail.com', '0678503096', '61 Rue de Fès, Tanger', '2003-06-04', '2026-09-16', 'active'),
  (19, NULL, 'Rania Amrani', 'JK748655', 'rania.amrani@gmail.com', '0632915476', '20 Rue Allal Ben Abdellah, Kénitra', '1996-08-20', '2025-04-22', 'suspended'),
  (20, NULL, 'Walid Zerouali', 'NB673942', 'walid.zerouali@gmail.com', '0663573955', '5 Rue Allal Ben Abdellah, Fès', '1977-11-18', '2025-01-15', 'active');

INSERT INTO books (book_id, isbn, title, author, publisher, publication_year, category) VALUES
  (1, '978-2-3530-3973-9', 'Le Petit Prince', 'Antoine de Saint-Exupéry', 'Gallimard', 1943, 'Roman'),
  (2, '978-1-1274-7414-1', 'L''Étranger', 'Albert Camus', 'Gallimard', 1942, 'Roman'),
  (3, '978-0-9665-7987-1', 'Les Misérables', 'Victor Hugo', 'Le Livre de Poche', 1862, 'Roman'),
  (4, '978-2-3935-6575-5', 'La Boîte à merveilles', 'Ahmed Sefrioui', 'Seuil', 1954, 'Littérature marocaine'),
  (5, '978-2-2848-4701-4', 'Le Pain nu', 'Mohamed Choukri', 'Seuil', 1980, 'Littérature marocaine'),
  (6, '978-0-9874-7837-5', 'La Nuit sacrée', 'Tahar Ben Jelloun', 'Seuil', 1987, 'Littérature marocaine'),
  (7, '978-0-6234-1080-6', 'Le Passé simple', 'Driss Chraïbi', 'Denoël', 1954, 'Littérature marocaine'),
  (8, '978-1-6709-0084-5', 'Germinal', 'Émile Zola', 'Le Livre de Poche', 1885, 'Roman'),
  (9, '978-2-6557-7787-2', '1984', 'George Orwell', 'Gallimard', 1949, 'Science-fiction'),
  (10, '978-0-6143-0266-0', 'Le Meilleur des mondes', 'Aldous Huxley', 'Pocket', 1932, 'Science-fiction'),
  (11, '978-1-3512-5395-6', 'Fondation', 'Isaac Asimov', 'Folio SF', 1951, 'Science-fiction'),
  (12, '978-1-3344-7159-9', 'Dune', 'Frank Herbert', 'Pocket', 1965, 'Science-fiction'),
  (13, '978-1-7226-5651-5', 'Sapiens', 'Yuval Noah Harari', 'Albin Michel', 2015, 'Histoire'),
  (14, '978-1-6579-9328-0', 'Histoire du Maroc', 'Bernard Lugan', 'Ellipses', 2011, 'Histoire'),
  (15, '978-1-7277-3682-3', 'Introduction aux bases de données', 'Chris J. Date', 'Vuibert', 2004, 'Informatique'),
  (16, '978-0-5372-6695-7', 'Database System Concepts', 'Abraham Silberschatz', 'McGraw-Hill', 2019, 'Informatique'),
  (17, '978-2-7470-0029-1', 'Security Engineering', 'Ross Anderson', 'Wiley', 2020, 'Sécurité'),
  (18, '978-1-2612-0303-4', 'The Web Application Hacker''s Handbook', 'Dafydd Stuttard', 'Wiley', 2011, 'Sécurité'),
  (19, '978-2-8042-3899-5', 'SQL Injection Attacks and Defense', 'Justin Clarke', 'Syngress', 2012, 'Sécurité'),
  (20, '978-1-2269-2439-4', 'Applied Cryptography', 'Bruce Schneier', 'Wiley', 1996, 'Sécurité'),
  (21, '978-0-4104-9233-6', 'Clean Code', 'Robert C. Martin', 'Prentice Hall', 2008, 'Informatique'),
  (22, '978-0-2249-8300-6', 'Deep Learning', 'Ian Goodfellow', 'MIT Press', 2016, 'Intelligence artificielle'),
  (23, '978-1-9666-1596-5', 'Pattern Recognition and Machine Learning', 'Christopher Bishop', 'Springer', 2006, 'Intelligence artificielle'),
  (24, '978-1-6476-1163-7', 'Python pour la data science', 'Jake VanderPlas', 'Eyrolles', 2017, 'Informatique'),
  (25, '978-2-9997-9425-2', 'L''Alchimiste', 'Paulo Coelho', 'J''ai lu', 1988, 'Roman'),
  (26, '978-0-1364-8678-7', 'Le Comte de Monte-Cristo', 'Alexandre Dumas', 'Le Livre de Poche', 1844, 'Roman'),
  (27, '978-1-3103-9853-7', 'Candide', 'Voltaire', 'Folio', 1759, 'Philosophie'),
  (28, '978-1-8543-0704-0', 'Ainsi parlait Zarathoustra', 'Friedrich Nietzsche', 'Le Livre de Poche', 1883, 'Philosophie'),
  (29, '978-2-8681-7133-7', 'La Peste', 'Albert Camus', 'Gallimard', 1947, 'Roman'),
  (30, '978-2-3906-3835-3', 'Les Mille et Une Nuits', 'Anonyme', 'Folio', 1704, 'Contes');

INSERT INTO copies (copy_id, book_id, barcode, status, location, acquisition_date) VALUES
  (1, 1, 'LIB-000001', 'available', 'Rayon A1', '2024-12-09'),
  (2, 2, 'LIB-000002', 'on_loan', 'Rayon A2', '2023-10-24'),
  (3, 3, 'LIB-000003', 'available', 'Rayon A3', '2024-05-19'),
  (4, 3, 'LIB-000004', 'available', 'Rayon A3', '2019-11-18'),
  (5, 4, 'LIB-000005', 'available', 'Rayon A4', '2016-05-04'),
  (6, 4, 'LIB-000006', 'available', 'Rayon A4', '2021-03-04'),
  (7, 5, 'LIB-000007', 'available', 'Rayon A5', '2020-12-26'),
  (8, 6, 'LIB-000008', 'available', 'Rayon A6', '2025-11-04'),
  (9, 6, 'LIB-000009', 'available', 'Rayon A6', '2023-06-09'),
  (10, 7, 'LIB-000010', 'available', 'Rayon B1', '2019-06-06'),
  (11, 8, 'LIB-000011', 'available', 'Rayon B2', '2019-02-01'),
  (12, 8, 'LIB-000012', 'available', 'Rayon B2', '2021-05-14'),
  (13, 9, 'LIB-000013', 'on_loan', 'Rayon B3', '2015-02-08'),
  (14, 10, 'LIB-000014', 'available', 'Rayon B4', '2019-02-04'),
  (15, 11, 'LIB-000015', 'available', 'Rayon B5', '2020-08-20'),
  (16, 11, 'LIB-000016', 'on_loan', 'Rayon B5', '2025-11-23'),
  (17, 12, 'LIB-000017', 'available', 'Rayon B6', '2021-06-20'),
  (18, 13, 'LIB-000018', 'available', 'Rayon C1', '2024-08-14'),
  (19, 13, 'LIB-000019', 'available', 'Rayon C1', '2025-02-22'),
  (20, 14, 'LIB-000020', 'lost', 'Rayon C2', '2023-11-09'),
  (21, 14, 'LIB-000021', 'available', 'Rayon C2', '2021-05-27'),
  (22, 15, 'LIB-000022', 'available', 'Rayon C3', '2015-12-23'),
  (23, 15, 'LIB-000023', 'available', 'Rayon C3', '2021-01-10'),
  (24, 16, 'LIB-000024', 'on_loan', 'Rayon C4', '2019-12-25'),
  (25, 16, 'LIB-000025', 'available', 'Rayon C4', '2016-05-25'),
  (26, 17, 'LIB-000026', 'available', 'Rayon C5', '2020-10-01'),
  (27, 17, 'LIB-000027', 'available', 'Rayon C5', '2023-06-07'),
  (28, 17, 'LIB-000028', 'available', 'Rayon C5', '2023-01-24'),
  (29, 18, 'LIB-000029', 'on_loan', 'Rayon C6', '2016-03-20'),
  (30, 19, 'LIB-000030', 'on_loan', 'Rayon D1', '2016-01-05'),
  (31, 20, 'LIB-000031', 'available', 'Rayon D2', '2024-11-21'),
  (32, 20, 'LIB-000032', 'available', 'Rayon D2', '2019-01-14'),
  (33, 21, 'LIB-000033', 'on_loan', 'Rayon D3', '2020-07-13'),
  (34, 21, 'LIB-000034', 'available', 'Rayon D3', '2021-04-25'),
  (35, 22, 'LIB-000035', 'available', 'Rayon D4', '2025-04-25'),
  (36, 22, 'LIB-000036', 'available', 'Rayon D4', '2017-03-18'),
  (37, 22, 'LIB-000037', 'on_loan', 'Rayon D4', '2015-11-23'),
  (38, 23, 'LIB-000038', 'available', 'Rayon D5', '2019-03-08'),
  (39, 23, 'LIB-000039', 'available', 'Rayon D5', '2015-01-09'),
  (40, 23, 'LIB-000040', 'available', 'Rayon D5', '2023-08-14'),
  (41, 24, 'LIB-000041', 'available', 'Rayon D6', '2020-03-21'),
  (42, 24, 'LIB-000042', 'on_loan', 'Rayon D6', '2024-02-27'),
  (43, 25, 'LIB-000043', 'available', 'Rayon E1', '2023-01-21'),
  (44, 25, 'LIB-000044', 'available', 'Rayon E1', '2023-05-11'),
  (45, 26, 'LIB-000045', 'on_loan', 'Rayon E2', '2015-11-27'),
  (46, 26, 'LIB-000046', 'available', 'Rayon E2', '2015-11-08'),
  (47, 27, 'LIB-000047', 'on_loan', 'Rayon E3', '2015-04-22'),
  (48, 27, 'LIB-000048', 'available', 'Rayon E3', '2023-03-24'),
  (49, 27, 'LIB-000049', 'available', 'Rayon E3', '2021-12-12'),
  (50, 28, 'LIB-000050', 'available', 'Rayon E4', '2023-05-11'),
  (51, 28, 'LIB-000051', 'available', 'Rayon E4', '2018-06-12'),
  (52, 29, 'LIB-000052', 'available', 'Rayon E5', '2025-08-18'),
  (53, 29, 'LIB-000053', 'available', 'Rayon E5', '2022-11-19'),
  (54, 29, 'LIB-000054', 'available', 'Rayon E5', '2019-04-06'),
  (55, 30, 'LIB-000055', 'available', 'Rayon E6', '2017-08-01'),
  (56, 30, 'LIB-000056', 'on_loan', 'Rayon E6', '2020-09-23'),
  (57, 30, 'LIB-000057', 'withdrawn', 'Rayon E6', '2021-01-21');

INSERT INTO loans (loan_id, member_id, copy_id, processed_by, loan_date, due_date, return_date) VALUES
  (1, 18, 24, 2, '2026-09-03', '2026-09-17', '2026-09-17'),
  (2, 20, 14, 4, '2026-09-06', '2026-09-20', '2026-09-20'),
  (3, 13, 3, 4, '2026-09-06', '2026-09-20', '2026-09-25'),
  (4, 6, 55, 2, '2026-09-07', '2026-09-21', '2026-09-16'),
  (5, 13, 11, 4, '2026-09-07', '2026-09-21', '2026-09-23'),
  (6, 2, 23, 2, '2026-09-08', '2026-09-22', '2026-09-21'),
  (7, 18, 22, 3, '2026-09-09', '2026-09-23', '2026-09-23'),
  (8, 1, 16, 3, '2026-09-11', '2026-09-25', '2026-10-05'),
  (9, 6, 42, 2, '2026-09-12', '2026-09-26', '2026-09-18'),
  (10, 5, 43, 2, '2026-09-13', '2026-09-27', '2026-09-25'),
  (11, 1, 52, 2, '2026-09-15', '2026-09-29', '2026-10-01'),
  (12, 10, 31, 4, '2026-09-15', '2026-09-29', '2026-09-28'),
  (13, 8, 50, 2, '2026-09-17', '2026-10-01', '2026-09-29'),
  (14, 16, 28, 4, '2026-09-17', '2026-10-01', '2026-09-26'),
  (15, 10, 21, 3, '2026-09-19', '2026-10-03', '2026-09-28'),
  (16, 4, 41, 3, '2026-09-20', '2026-10-04', '2026-10-03'),
  (17, 12, 48, 2, '2026-09-21', '2026-10-05', '2026-09-30'),
  (18, 9, 25, 2, '2026-09-23', '2026-10-07', '2026-10-06'),
  (19, 17, 34, 3, '2026-09-24', '2026-10-08', '2026-10-10'),
  (20, 11, 32, 2, '2026-09-25', '2026-10-09', '2026-10-07'),
  (21, 12, 15, 3, '2026-09-26', '2026-10-10', '2026-10-12'),
  (22, 7, 29, 3, '2026-09-27', '2026-10-11', '2026-10-09'),
  (23, 5, 46, 3, '2026-09-27', '2026-10-11', '2026-10-16'),
  (24, 11, 8, 3, '2026-09-28', '2026-10-12', '2026-10-12'),
  (25, 18, 11, 2, '2026-09-29', '2026-10-13', '2026-10-13'),
  (26, 18, 12, 3, '2026-09-30', '2026-10-14', '2026-10-09'),
  (27, 15, 48, 3, '2026-10-01', '2026-10-15', '2026-10-20'),
  (28, 14, 28, 2, '2026-10-03', '2026-10-17', '2026-10-19'),
  (29, 16, 57, 3, '2026-10-03', '2026-10-17', '2026-10-16'),
  (30, 11, 54, 3, '2026-10-04', '2026-10-18', '2026-10-10'),
  (31, 9, 44, 3, '2026-10-07', '2026-10-21', '2026-10-19'),
  (32, 14, 52, 3, '2026-10-08', '2026-10-22', '2026-11-01'),
  (33, 1, 26, 2, '2026-10-08', '2026-10-22', '2026-10-14'),
  (34, 1, 24, 3, '2026-10-10', '2026-10-24', '2026-10-23'),
  (35, 12, 21, 4, '2026-10-11', '2026-10-25', '2026-10-20'),
  (36, 7, 56, 2, '2026-10-11', '2026-10-25', '2026-10-17'),
  (37, 15, 16, 4, '2026-10-13', '2026-10-27', '2026-10-26'),
  (38, 20, 6, 4, '2026-10-15', '2026-10-29', '2026-11-03'),
  (39, 20, 53, 2, '2026-10-16', '2026-10-30', '2026-10-28'),
  (40, 9, 2, 2, '2026-10-16', '2026-10-30', '2026-11-04'),
  (41, 17, 57, 3, '2026-10-18', '2026-11-01', '2026-10-31'),
  (42, 11, 51, 3, '2026-10-18', '2026-11-01', '2026-11-03'),
  (43, 16, 46, 3, '2026-10-19', '2026-11-02', '2026-11-02'),
  (44, 2, 20, 2, '2026-10-20', '2026-11-03', NULL),
  (45, 9, 29, 2, '2026-10-22', '2026-11-05', NULL),
  (46, 17, 22, 3, '2026-10-23', '2026-11-06', '2026-11-11'),
  (47, 14, 5, 4, '2026-10-25', '2026-11-08', '2026-11-03'),
  (48, 17, 50, 3, '2026-10-25', '2026-11-08', '2026-11-08'),
  (49, 17, 9, 3, '2026-10-26', '2026-11-09', '2026-11-11'),
  (50, 11, 28, 2, '2026-10-26', '2026-11-09', '2026-11-11'),
  (51, 9, 16, 4, '2026-10-28', '2026-11-11', NULL),
  (52, 7, 11, 3, '2026-10-28', '2026-11-11', '2026-11-03'),
  (53, 17, 43, 4, '2026-10-31', '2026-11-14', '2026-11-12'),
  (54, 5, 42, 3, '2026-11-02', '2026-11-16', NULL),
  (55, 18, 47, 2, '2026-11-03', '2026-11-17', NULL),
  (56, 5, 45, 2, '2026-11-04', '2026-11-18', NULL),
  (57, 20, 55, 4, '2026-11-04', '2026-11-18', '2026-11-10'),
  (58, 6, 24, 3, '2026-11-06', '2026-11-20', NULL),
  (59, 5, 30, 2, '2026-11-07', '2026-11-21', NULL),
  (60, 2, 13, 4, '2026-11-07', '2026-11-21', NULL),
  (61, 16, 56, 3, '2026-11-09', '2026-11-23', NULL),
  (62, 18, 33, 3, '2026-11-11', '2026-11-25', NULL),
  (63, 5, 37, 2, '2026-11-11', '2026-11-25', NULL),
  (64, 1, 2, 2, '2026-11-08', '2026-11-22', NULL);

INSERT INTO reservations (reservation_id, member_id, book_id, reserved_at, status) VALUES
  (1, 16, 2, '2026-11-10 10:30:00', 'pending'),
  (2, 17, 2, '2026-11-11 10:30:00', 'pending'),
  (3, 3, 18, '2026-11-12 10:30:00', 'pending'),
  (4, 8, 18, '2026-11-13 10:30:00', 'pending'),
  (5, 7, 4, '2026-10-03 14:00:00', 'fulfilled'),
  (6, 12, 23, '2026-10-20 14:00:00', 'cancelled'),
  (7, 6, 4, '2026-10-06 14:00:00', 'expired');

INSERT INTO fines (fine_id, loan_id, amount, reason, status, issued_date, waived_by) VALUES
  (1, 3, 10.00, 'late', 'waived', '2026-09-25', 3),
  (2, 5, 4.00, 'late', 'paid', '2026-09-23', NULL),
  (3, 8, 20.00, 'late', 'paid', '2026-10-05', NULL),
  (4, 11, 4.00, 'late', 'unpaid', '2026-10-01', NULL),
  (5, 19, 4.00, 'late', 'paid', '2026-10-10', NULL),
  (6, 21, 4.00, 'late', 'unpaid', '2026-10-12', NULL),
  (7, 23, 10.00, 'late', 'paid', '2026-10-16', NULL),
  (8, 27, 10.00, 'late', 'paid', '2026-10-20', NULL),
  (9, 28, 4.00, 'late', 'unpaid', '2026-10-19', NULL),
  (10, 32, 20.00, 'late', 'paid', '2026-11-01', NULL),
  (11, 38, 10.00, 'late', 'unpaid', '2026-11-03', NULL),
  (12, 40, 10.00, 'late', 'paid', '2026-11-04', NULL),
  (13, 42, 4.00, 'late', 'paid', '2026-11-03', NULL),
  (14, 46, 10.00, 'late', 'unpaid', '2026-11-11', NULL),
  (15, 49, 4.00, 'late', 'paid', '2026-11-11', NULL),
  (16, 50, 4.00, 'late', 'unpaid', '2026-11-11', NULL),
  (17, 44, 150.00, 'lost', 'unpaid', '2026-11-12', NULL);

INSERT INTO payments (payment_id, fine_id, amount, method, card_number, card_holder, paid_at, received_by) VALUES
  (1, 2, 4.00, 'cash', NULL, NULL, '2026-09-28 17:02:00', 3),
  (2, 3, 20.00, 'card', '4000056655665556', 'Sara Bennani', '2026-10-05 09:06:00', 4),
  (3, 5, 4.00, 'card', '4111111111111111', 'Noura Tahiri', '2026-10-16 13:21:00', 2),
  (4, 7, 10.00, 'card', '4111111111111111', 'Imane Lahlou', '2026-10-20 12:55:00', 3),
  (5, 8, 10.00, 'cash', NULL, NULL, '2026-10-25 15:12:00', 2),
  (6, 10, 20.00, 'cash', NULL, NULL, '2026-11-02 12:42:00', 3),
  (7, 12, 10.00, 'cash', NULL, NULL, '2026-11-05 14:10:00', 4),
  (8, 13, 4.00, 'card', '378282246310005', 'Hiba Cherkaoui', '2026-11-09 15:46:00', 3),
  (9, 15, 4.00, 'card', '5555555555554444', 'Noura Tahiri', '2026-11-12 15:00:00', 3);
