# Preuves — Phase 5 : Prévention des injections SQL (avant / après)

Responsable : Membre 4
Environnement : VM du labo `datasec-lab` (Ubuntu 24.04, MySQL 8.0.46, PHP 8)

Page corrigée : `app/public/search.php` — même page, même compte MySQL (`app_member`),
mêmes données que `app/vulnerable/search_vuln.php`. Seule la construction de la
requête change : **requête préparée + paramètre lié**. Les cinq défenses de P5 :

1. Requête préparée (le code SQL est figé) ;
2. Paramètre lié `?` (le terme `%…%` est une donnée, jamais du code) ;
3. Validation serveur (longueur ≤ 100, champ de recherche pris dans une liste fermée,
   car un nom de colonne ne peut pas être un paramètre lié) ;
4. Erreurs génériques (aucun détail SQL affiché, même en mode dev) ;
5. Moindre privilège (la page tourne en `app_member` — défense de P2).

## Comment reproduire

```bash
bash scripts/test_sqli.sh | tee evidence/P05_remediation_sqli/p5_sqli_tests.txt
```

Le script se connecte en adhérent (`s.bennani`) et rejoue **les mêmes charges**
contre les deux pages. Résultat attendu : **13 PASS, 0 FAIL**.

## Fichiers de preuve

| Fichier | Contenu |
|---|---|
| `p5_sqli_tests.txt` | Sortie de `scripts/test_sqli.sh`. Bloc **AVANT** : la page vulnérable laisse fuir les emprunts (64) et amendes (17) de tous ; le moindre privilège bloque `users`/`staff` (1142). Bloc **APRÈS** : chaque injection renvoie **0 ligne** sur `search.php`, et la recherche normale fonctionne toujours. |
| `01_avant_union_loans_fuite.png` | Rappel « avant » : `search_vuln.php` avec `… UNION … FROM loans -- -` → 64 emprunts (preuve de la faille). |
| `02_apres_union_loans_0.png` | « après » : la **même** charge sur `search.php` → **0 résultat**. |
| `03_apres_recherche_normale.png` | `search.php` : une recherche légitime par titre (« the ») renvoie bien un livre → la correction ne casse pas la fonctionnalité. |
| `04_apres_recherche_auteur.png` | `search.php` : recherche par auteur (« Camus ») → 2 livres. Montre aussi la liste fermée de champs (titre/auteur/catégorie). |

**Pourquoi la requête préparée corrige la faille** : le code SQL part une première fois
vers MySQL, qui le compile ; l'entrée de l'utilisateur part ensuite **séparément**, en
tant que valeur. Un `'` ou un `UNION` dans le champ n'est alors qu'un caractère du texte
cherché, jamais du code exécutable.
