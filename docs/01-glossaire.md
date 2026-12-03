# 1. Glossaire IBM i pour débutant

Les mots de l'IBM i (on dit aussi AS/400), expliqués simplement,
avec un exemple tiré du projet.

## Le rangement : bibliothèque, objet, fichier, membre

Imaginez une **armoire** :

```
Bibliothèque  MONUSER1                 ← l'armoire
 ├── Objet ARTICLE      (*FILE)        ← un tiroir
 ├── Objet STKAFF       (*PGM)         ← un tiroir
 └── Objet QDDSSRC      (*FILE source) ← un tiroir à dossiers
      ├── Membre CATEGORIE             ← un dossier dans le tiroir
      └── Membre STKECR                ← un autre dossier
```

| Mot | Explication | Dans le projet |
|---|---|---|
| **Bibliothèque** (`*LIB`) | Un conteneur d'objets, comme un dossier. Une seule profondeur : pas de bibliothèque dans une bibliothèque. | `MONUSER1` (votre bibliothèque PUB400) |
| **Objet** | Tout ce qui existe sur l'IBM i : programme, fichier, journal… Chaque objet a un **nom** (10 caractères max) et un **type** (`*PGM`, `*FILE`…). | `STKAFF *PGM` |
| **Fichier** (`*FILE`) | Un objet qui contient des données ou les décrit. Il y en a plusieurs sortes (voir plus bas). | `ARTICLE` |
| **Membre** | Une « partie » d'un fichier. Dans un fichier **source**, chaque membre contient le texte d'un programme. | `QDDSSRC(CATEGORIE)` |
| **Fichier source** | Un fichier spécial dont chaque membre contient du code source. Noms classiques : `QRPGLESRC`, `QCLSRC`, `QDDSSRC`. | `QDDSSRC` |
| **Liste de bibliothèques** (`*LIBL`) | La liste des armoires où le système cherche un objet quand on ne précise pas la bibliothèque. On ajoute une bibliothèque avec `ADDLIBLE`. | `ADDLIBLE MONUSER1` puis `CALL STKAFF` |
| **IFS** | Le « système de fichiers » de type Windows/Linux de l'IBM i (`/home/...`). Git y range les sources du projet. | `/home/MONUSER/Simple-shop-AS400/` |

> **Pourquoi deux endroits ?** Historiquement, le code source était dans des **membres**.
> Aujourd'hui on le met souvent dans l'**IFS**, car Git sait gérer des fichiers, pas des membres.
> Les compilateurs RPG, CL et SQL lisent l'IFS directement (`SRCSTMF`).
> Mais `CRTPF` et `CRTDSPF` (DDS) lisent encore des membres : `build.sh` copie donc
> les fichiers DDS dans des membres avec `CPYFRMSTMF`.

## Les sortes de fichiers

| Sigle | Nom | Rôle | Dans le projet |
|---|---|---|---|
| **PF** | Physical File | Contient les données (comme une table) | `CATEGORIE` |
| **LF** | Logical File | Une autre « vue » d'un PF (tri, sélection) | (exercice) |
| **DSPF** | Display File | La description d'un écran 5250 | `STKECR` |
| **PRTF** | Printer File | La description d'un état imprimé | `QSYSPRT` (fourni par IBM) |
| Table SQL | — | Un PF créé avec `CREATE TABLE` | `ARTICLE`, `MOUVEMENT` |
| Vue SQL | — | Un LF créé avec `CREATE VIEW` | `V_ALERTE` |

**DDS** (*Data Description Specifications*) : l'ancien langage, à colonnes fixes, pour décrire
PF, LF, DSPF et PRTF. Toujours très utilisé, surtout pour les écrans.

## Les programmes

| Mot | Explication | Dans le projet |
|---|---|---|
| **RPG** | Le langage de gestion de l'IBM i. Le RPG moderne s'écrit en format libre (`**FREE`). | tous les `.rpgle` |
| **SQL intégré** | Du SQL écrit dans le RPG avec `exec sql`. Fichier `.sqlrpgle`, compilé par `CRTSQLRPGI`. | `stksrv.sqlrpgle` |
| **Variable hôte** | Une variable RPG utilisée dans le SQL, précédée de `:`. | `:codeArticle` |
| **SQLSTATE** | Code à 5 caractères rempli après chaque instruction SQL. `00000` = OK, `02000` = rien trouvé. | `if SQLSTATE = SQL_AUCUNE_LIGNE` |
| **CL** | *Control Language* : le langage des commandes (`CRTPF`, `CALL`…). Sert à enchaîner des actions. | `install.clle` |
| **Copybook** | Un morceau de source inclus avec `/copy`. Évite de répéter les mêmes déclarations. | `stksrv_h.rpgleinc` |
| **Prototype** (`dcl-pr`) | La « fiche » d'une procédure : son nom et ses paramètres. | dans le copybook |
| **Procédure** (`dcl-proc`) | Une fonction RPG. `export` = appelable depuis un autre objet. | `stk_enregistrerMouvement` |

## ILE : module, programme, service program

ILE (*Integrated Language Environment*) est la façon moderne de construire des programmes :

```
 source .sqlrpgle ──CRTSQLRPGI──► *MODULE ──CRTSRVPGM──► *SRVPGM  (boîte à outils)
 source .rpgle    ──CRTBNDRPG───────────────────────────► *PGM     (programme lançable)
```

| Mot | Explication | Dans le projet |
|---|---|---|
| **Module** (`*MODULE`) | Le résultat de la compilation. Pas exécutable tout seul : une « pièce détachée ». | `STKSRV *MODULE` |
| **Programme** (`*PGM`) | Ce qu'on lance avec `CALL`. | `STKAFF` |
| **Service program** (`*SRVPGM`) | Une « boîte à outils » de procédures, partagée par plusieurs programmes. On ne le lance pas avec `CALL`. Si on corrige une règle, tous les programmes en profitent sans recompilation. | `STKSRV` |
| **Binder source** | La liste des procédures exportées par un service program, et sa **signature** (numéro de version). | `stksrv.bnd` |
| **Binding directory** (`*BNDDIR`) | Un annuaire : il dit au compilateur dans quel service program trouver une procédure. | `STKBND` |
| **Groupe d'activation** | Un « espace de travail » en mémoire pour un programme. Les transactions (COMMIT) vivent dedans. | `actgrp('EPICERIE')` |

## Transactions

| Mot | Explication | Dans le projet |
|---|---|---|
| **Journal** (`*JRN`) + **récepteur** (`*JRNRCV`) | Le récepteur est un « cahier » où le système note chaque modification des tables. Le journal choisit le cahier. Sans journal : pas de COMMIT/ROLLBACK. | `QSQJRN` |
| **Commitment control** | Le mécanisme qui groupe plusieurs écritures en une **transaction**. | `commit = *chg` |
| **COMMIT** | « Je valide tout ce que j'ai fait depuis le dernier COMMIT. » | fin de `stk_enregistrerMouvement` |
| **ROLLBACK** | « J'annule tout ce que j'ai fait depuis le dernier COMMIT. » | `annulerTransaction` |
| **Contrainte** | Une règle vérifiée par Db2 lui-même (clé primaire, clé étrangère, CHECK). | `ARTICLE_CK_STOCK` |
| **Verrouillage optimiste** | On met à jour « seulement si la valeur n'a pas changé depuis ma lecture ». Sinon, quelqu'un d'autre est passé avant : on refuse. | `where QTE_STOCK = :stockAvant` |

## Travaux et écrans

| Mot | Explication |
|---|---|
| **5250** | L'écran « vert » texte de l'IBM i. On s'y connecte avec un émulateur (ACS, tn5250…). |
| **Travail** (*job*) | Tout ce qui tourne sur l'IBM i est un travail : votre session 5250, un batch… |
| **Batch** | Un travail sans écran, lancé avec `SBMJOB`, qui attend son tour dans une **file d'attente** (JOBQ). |
| **Spool** | Un état imprimé en attente. On le voit avec `WRKSPLF`. |
| **Historique du travail** (*joblog*) | Tous les messages d'un travail : **le premier endroit où regarder en cas d'erreur** (`DSPJOBLOG`). |
| **Message ID** | Un code de message à 7 caractères : 3 lettres + 4 chiffres (`CPF9801`, `STK0004`). |
| `MONMSG` | En CL : « si ce message arrive, ne plante pas, fais plutôt ceci ». |
