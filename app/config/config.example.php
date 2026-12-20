<?php
// P3 – Modèle de configuration
// Responsable : Membre 3
//
// Copier en config.php (jamais commité) :
//     cp app/config/config.example.php app/config/config.php
//
// AUCUN mot de passe ici : ceux des comptes MySQL app_* sont lus dans
// config/db_accounts.env, généré par scripts/set_app_passwords.sh (P2).
return [
    'db' => [
        'host'    => 'localhost',   // comme scripts/test_privileges.sh (comptes @'localhost')
        'port'    => 3306,
        'name'    => 'library_db',
        'charset' => 'utf8mb4',
        // Pas de 'user' ni de 'pass' : un compte MySQL par rôle, mots de passe lus
        // par app/includes/db.php dans APP_ROOT . '/../config/db_accounts.env'.
    ],
    'app' => [
        'name'                 => 'Bibliothèque',
        'env'                  => 'dev',    // 'prod' : erreurs masquées + cookie Secure
        'session_name'         => 'LIBSESSID',
        'session_idle_timeout' => 900,      // 15 min d'inactivité => déconnexion
        'max_login_attempts'   => 5,        // échecs avant verrouillage
        'lockout_minutes'      => 15,
        'loan_days'            => 14,       // durée d'un emprunt
        // P4 : active la page VULNÉRABLE search_vuln.php (labo, accès local
        // seulement). P9 : passer à false. Absent = false (désactivé).
        'lab_vulnerable_pages' => true,
    ],
];
