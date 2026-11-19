# MySQL Hardening

> Responsable : Membre 2

# P9 — MySQL Hardening

**Projet :** Library Database Security
**Responsable :** Membre 2
**SGBD :** MySQL 8.0.46
**Environnement :** Ubuntu 24.04

## 1. Objectif

L'objectif de cette partie est d'évaluer la configuration de sécurité
du serveur MySQL hébergeant la base library_db.

Les contrôles portent sur :
- la sécurité réseau ;
- les paramètres MySQL ;
- les permissions des répertoires ;
- le chiffrement TLS ;
- les comptes et leurs privilèges.

## 2. Sécurité réseau

Paramètres observés :

- bind_address = 127.0.0.1
- mysqlx_bind_address = 127.0.0.1

Les services MySQL écoutent uniquement sur l'interface locale :

- 127.0.0.1:3306
- 127.0.0.1:33060

Cette configuration réduit l'exposition réseau du serveur.

Preuve : evidence/P09_durcissement/p9_network_ports.txt

## 3. Paramètres de sécurité MySQL

Paramètres vérifiés :

| Paramètre | Valeur | Observation |
|---|---|---|
| bind_address | 127.0.0.1 | Accès TCP local |
| local_infile | OFF | Chargement local désactivé |
| secure_file_priv | /var/lib/mysql-files/ | Répertoire dédié |
| general_log | OFF | Journal général désactivé |
| require_secure_transport | OFF | TLS non obligatoire |
| have_ssl | YES | TLS disponible |

Le journal général reste désactivé afin de préserver
la configuration utilisée pour les travaux pratiques.

Preuve : evidence/P09_durcissement/p9_mysql_variables.txt

## 4. Permissions des répertoires

Permissions observées :

| Répertoire | Permissions | Propriétaire |
|---|---|---|
| /var/lib/mysql | 700 | mysql:mysql |
| /var/lib/mysql-files | 700 | mysql:mysql |
| /var/log/mysql | 750 | mysql:adm |

Ces permissions limitent l'accès aux fichiers sensibles
du serveur MySQL.

Preuve : evidence/P09_durcissement/p9_directory_permissions.txt

## 5. Vérification du chiffrement TLS

La disponibilité de TLS a été vérifiée :

    SHOW VARIABLES LIKE 'have_ssl';

Résultat :

    have_ssl = YES

Une connexion TCP imposant TLS a ensuite été testée
avec le compte test_admin :

    mysql -u test_admin -p --protocol=TCP --ssl-mode=REQUIRED

La variable de session Ssl_cipher a retourné :

    TLS_AES_256_GCM_SHA384

Le test confirme qu'une connexion TCP chiffrée
fonctionne correctement.

Cependant :

    require_secure_transport = OFF

Le serveur ne rend donc pas obligatoire l'utilisation
de TLS pour toutes les connexions TCP.

Preuve : evidence/P09_durcissement/p9_tls_test.txt

## 6. Comptes et privilèges

Les comptes système MySQL ont été examinés.

Constats :
- root@localhost utilise auth_socket ;
- les comptes système observés sont verrouillés ;
- les comptes de test RBAC sont actifs ;
- osboxes@localhost possède des privilèges administratifs élevés.

Les privilèges du compte osboxes doivent être réexaminés
avant toute utilisation en production.

Aucune révocation n'a été effectuée afin de ne pas
perturber l'environnement de travaux pratiques.

## 7. Risques résiduels et recommandations

### 7.1 TLS non obligatoire

Risque :
Certaines connexions TCP pourraient être établies
sans chiffrement.

Recommandation :
Étudier l'activation de require_secure_transport=ON
après vérification de la compatibilité des applications.

### 7.2 Compte osboxes privilégié

Risque :
Un compte disposant de privilèges élevés augmente
l'impact potentiel d'une compromission.

Recommandation :
Appliquer le principe du moindre privilège après
identification des besoins réels du compte.

### 7.3 Configuration du projet

Le fichier config/mysql/99-hardening.cnf contient
actuellement uniquement des commentaires.

Il ne doit pas être considéré comme une configuration
de durcissement appliquée.

Les paramètres effectivement observés proviennent
de la configuration active du serveur MySQL.

## 8. Conclusion

L'audit a confirmé plusieurs protections existantes :
restriction des connexions réseau à localhost,
désactivation de local_infile, permissions restrictives
et disponibilité du chiffrement TLS.

Une connexion TCP chiffrée a été testée avec succès.

Deux points nécessitent une attention particulière :
l'absence d'obligation globale de TLS et les privilèges
élevés du compte osboxes.

Les contrôles ont été réalisés sans modifier les
paramètres susceptibles de perturber les autres
parties du projet.

## 9. Fichiers de preuve

- evidence/P09_durcissement/p9_mysql_variables.txt
- evidence/P09_durcissement/p9_network_ports.txt
- evidence/P09_durcissement/p9_directory_permissions.txt
- evidence/P09_durcissement/p9_tls_test.txt
