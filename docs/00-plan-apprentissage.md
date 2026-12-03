# 0. Plan d'apprentissage : le RPG en 2 semaines

Environ 1 à 2 heures par jour. La méthode : **lire, casser, réparer**.
À chaque étape, on lit un fichier, on change quelque chose, on compile
et on regarde ce qui se passe, même quand c'est une erreur.

> Cochez les cases au fur et à mesure : modifiez ce fichier, remplacez `[ ]` par `[x]`,
> puis faites un commit. Votre progression reste visible sur GitHub.

---

## Jours 1 et 2 : l'environnement

- [ ] Créer un compte sur [PUB400.com](https://pub400.com)
- [ ] Se connecter en 5250 (ACS ou tn5250) et en SSH (`ssh -p 2222 MONUSER@pub400.com`)
- [ ] Installer VS Code et l'extension **Code for IBM i**
- [ ] Lancer `bash build.sh MONUSER1` ([installation](02-installation-pub400.md))
- [ ] Lire le [glossaire](01-glossaire.md)
- [ ] **Objectif :** `CALL STKAFF` affiche l'écran

## Jours 3 et 4 : les bases du RPG

À lire : `qrpglesrc/stksrv_h.rpgleinc`, puis le début de `qrpglesrc/stksrv.sqlrpgle`.

| Notion | Exemple dans le projet |
|---|---|
| Variables : `dcl-s` | `dcl-s stockAvant int(10);` |
| Constantes : `dcl-c` | `dcl-c MVT_SORTIE 'S';` |
| Structures : `dcl-ds` | `article_t`, `resultat_t` |
| Conditions : `if`, `select` | `stk_calculerNouveauStock` |
| Fonctions intégrées : `%char`, `%trim`, `%subst` | `%char(stockApres)` |

- [ ] Je sais déclarer une variable, une constante et une structure
- [ ] **Exercice :** changer le texte d'un message, recompiler, le voir à l'écran

## Jours 5 et 6 : les procédures

- [ ] Comprendre `dcl-proc`, `dcl-pi`, `return`, `export`
- [ ] Comprendre à quoi sert un prototype (`dcl-pr`) dans le copybook
- [ ] **Exercice :** [exercice 5](05-exercices.md) « pas plus de 100 unités par vente »

## Jours 7 et 8 : SQL dans le RPG

À lire : `stk_lireArticle` (dans `stksrv.sqlrpgle`) et `qrpglesrc/stkalr.sqlrpgle`.

- [ ] Comprendre `exec sql`, les variables hôtes (`:code`) et `SQLSTATE`
- [ ] Comprendre un curseur : `declare`, `open`, `fetch`, `close`
- [ ] **Exercice :** ajouter au rapport la valeur du stock de chaque article (`QTE_STOCK * PRIX_VENTE`)

## Jours 9 et 10 : l'écran 5250 (DDS)

À lire : `dds/stkecr.dspf` et `qrpglesrc/stkaff.rpgle`.

- [ ] Comprendre `exfmt`, les indicateurs (`indds`) et les touches F3 / F5
- [ ] Comprendre les colonnes du DDS (ligne, position, usage `B` ou `O`)
- [ ] **Exercice :** afficher la catégorie de l'article à l'écran

## Jours 11 et 12 : transactions et tests

À lire : `stk_enregistrerMouvement` et `qtestsrc/tststksrv.sqlrpgle`.

- [ ] Comprendre `COMMIT` et `ROLLBACK`, et pourquoi il faut un journal
- [ ] Lancer les tests : `bash build.sh MONUSER1 --tests`
- [ ] **Exercice :** [exercice 4](05-exercices.md) (commentaire obligatoire pour un inventaire), en écrivant **le test d'abord**

## Jours 13 et 14 : le débogage

- [ ] Lire une liste de compilation (`WRKSPLF`, chercher les lignes `*RNF`)
- [ ] Lire l'historique du travail (`DSPJOBLOG`, F10, Maj+F6)
- [ ] Déboguer avec `STRDBG` et un point d'arrêt
- [ ] **Exercice :** mettre un bug exprès, puis le retrouver avec le débogueur

---

## Et après ?

- [ ] Exercice 6 : nouvelle procédure et versioning du service program
- [ ] Exercice 7 : fichier logique en DDS et lecture RPG native
- [ ] Exercice 9 : un sous-fichier (subfile), l'écran le plus courant sur IBM i
- [ ] Première contribution à un projet open source IBM i (iRPGUnit, Code for IBM i…)

## Ce qui fait gagner du temps

- **Une petite chose à la fois** : un changement, une compilation, un test.
- **Un commit à chaque étape qui marche.** Si tout est cassé : `git restore .`
- **Les erreurs reviennent toujours** : notez dans un carnet chaque erreur `*RNF` rencontrée et sa solution.
