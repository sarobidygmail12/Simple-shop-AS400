# Simple-shop-AS400

**Gestion de stock d'une épicerie sur IBM i (AS/400), pour apprendre le RPG pas à pas.**

RPG free-form · SQL Db2 · DDS · CL · service program versionné · commitment control · tests RPGUnit · CI GitHub.
Tout le code est commenté en **français simple**.

---

## Sommaire

1. [À quoi sert ce projet ?](#1-à-quoi-sert-ce-projet-)
2. [Ce que fait l'application](#2-ce-que-fait-lapplication)
3. [Démarrage rapide](#3-démarrage-rapide)
4. [Les 3 notions à connaître avant de commencer](#4-les-3-notions-à-connaître-avant-de-commencer)
5. [Les fichiers du projet](#5-les-fichiers-du-projet)
6. [Les objets créés sur l'IBM i](#6-les-objets-créés-sur-libm-i)
7. [Comment ça marche](#7-comment-ça-marche)
8. [Documentation complète](#8-documentation-complète)

---

## 1. À quoi sert ce projet ?

Apprendre le développement IBM i avec un programme **petit mais réaliste**, construit
comme en entreprise. En lisant et en modifiant ce projet, vous apprenez à :

| Compétence | Où la voir |
|---|---|
| Écrire du RPG moderne (`**FREE`) | `qrpglesrc/` |
| Mettre du SQL dans le RPG (`exec sql`) | `qrpglesrc/stksrv.sqlrpgle` |
| Créer des tables Db2 avec des contraintes | `sql/` |
| Décrire un fichier et un écran 5250 en DDS | `dds/` |
| Écrire des programmes CL | `qclsrc/` |
| Créer un service program et gérer ses versions | `qsrvsrc/stksrv.bnd` |
| Utiliser les transactions (COMMIT / ROLLBACK) | `stk_enregistrerMouvement` |
| Écrire des tests unitaires RPGUnit | `qtestsrc/` |
| Compiler avec un script et utiliser la CI GitHub | `build.sh`, `.github/workflows/` |

Pas besoin d'un IBM i payant : tout fonctionne sur **[PUB400.com](https://pub400.com)** (gratuit).

---

## 2. Ce que fait l'application

Une épicerie suit son stock. L'épicier utilise un **écran 5250** (l'écran vert) :

```
 STKAFF              EPICERIE - Mouvements de stock               03/12/26

 Code article . . . : LAIT1L
 Type de mouvement  : S     E=Entree S=Sortie A=Ajustement
 Quantite . . . . . : 2
 Commentaire  . . . : Vente caisse 1

 --- Article ---
 Libelle  . . . . . : Lait demi-ecreme 1 L
 Prix de vente  . . :      1,20
 Stock actuel . . . :         8
 Seuil d alerte . . :        12

 ALERTE : stock bas, a commander

 Mouvement enregistre. Nouveau stock : 6
 F3=Quitter  F5=Afficher article    Entree=Enregistrer le mouvement
```

**Trois types de mouvement :**

| Type | Signification | Effet sur le stock |
|---|---|---|
| `E` Entrée | le fournisseur livre | stock **+** quantité |
| `S` Sortie | un client achète | stock **−** quantité |
| `A` Ajustement | inventaire : on compte le rayon | stock **=** quantité comptée |

**Les règles :**

1. L'article doit exister et être actif.
2. La quantité est d'au moins 1 (0 est permis pour un inventaire).
3. Une vente ne rend **jamais** le stock négatif.
4. Le stock et l'historique sont enregistrés **ensemble, ou pas du tout**.
5. Quand le stock atteint le seuil d'alerte, il faut recommander : un **rapport batch**
   imprime la liste des produits concernés.

Chaque refus a un code clair (`STK0001` à `STK0009`) : voir
[docs/03-regles-metier.md](docs/03-regles-metier.md).

---

## 3. Démarrage rapide

**Il vous faut :** un compte PUB400 (ou un autre IBM i) et sa bibliothèque personnelle
(sur PUB400 : votre profil suivi de `1`, par exemple `MONUSER1`).

**① Se connecter en SSH à l'IBM i** (PUB400 utilise le port 2222)

```bash
ssh -p 2222 MONUSER@pub400.com
export PATH=/QOpenSys/pkgs/bin:$PATH      # pour avoir git et bash
```

**② Récupérer le projet**

```bash
git clone https://github.com/sarobidygmail12/Simple-shop-AS400.git
cd Simple-shop-AS400
```

**③ Tout compiler dans votre bibliothèque**

```bash
bash build.sh MONUSER1
```

**④ Lancer l'écran** (dans une session 5250)

```
ADDLIBLE MONUSER1
CALL STKAFF
```

**⑤ Lancer le rapport des alertes** (en batch)

```
CALL MONUSER1/STKALRJ PARM('MONUSER1')
WRKSPLF
```

**⑥ (Optionnel) Lancer les tests**, si iRPGUnit est installé

```bash
bash build.sh MONUSER1 --tests
```

Un problème ? Le tableau « En cas de problème » de
[docs/02-installation-pub400.md](docs/02-installation-pub400.md) donne les erreurs les plus courantes et leur solution.

---

## 4. Les 3 notions à connaître avant de commencer

**Bibliothèque, objet, membre.** L'IBM i range tout comme une armoire :

```
Bibliothèque MONUSER1              ← l'armoire (*LIB)
 ├── ARTICLE     *FILE             ← un tiroir = un objet (nom + type)
 ├── STKAFF      *PGM              ← un autre objet
 └── QDDSSRC     *FILE source      ← un tiroir à dossiers
      ├── membre CATEGORIE         ← un dossier = le texte d'un source
      └── membre STKECR
```

**Source dans Git, objet sur l'IBM i.** Les sources de ce dépôt sont de simples fichiers
texte. `build.sh` les **compile** : chaque source devient un **objet** dans votre bibliothèque.

```
qrpglesrc/stkaff.rpgle  ──CRTBNDRPG──►  MONUSER1/STKAFF   (*PGM)
sql/article.sql         ──RUNSQLSTM──►  MONUSER1/ARTICLE  (*FILE)
```

**Programme ou service program.** Un `*PGM` se lance avec `CALL`.
Un `*SRVPGM` est une **boîte à outils** : il ne se lance pas, d'autres programmes appellent
ses procédures. Ici, **toutes les règles** sont dans le service program `STKSRV`.

Toutes les autres notions sont expliquées dans le [glossaire](docs/01-glossaire.md).

---

## 5. Les fichiers du projet

```
Simple-shop-AS400/
│
├── README.md                     ← ce fichier
├── build.sh                      ← compile TOUT (à lancer sur l'IBM i)
│
├── sql/                          ← BASE DE DONNÉES (Db2)
│   ├── article.sql                 table des produits + contraintes
│   ├── mouvement.sql               table de l'historique + clé étrangère
│   ├── v_alerte.sql                vue : produits à recommander
│   └── donnees_test.sql            10 produits pour tester
│
├── dds/                          ← DDS (format à colonnes fixes)
│   ├── categorie.pf                fichier physique des rayons
│   └── stkecr.dspf                 l'écran 5250
│
├── qrpglesrc/                    ← PROGRAMMES RPG
│   ├── stksrv_h.rpgleinc           copybook : constantes, codes erreur, prototypes
│   ├── stksrv.sqlrpgle             service program : LES RÈGLES MÉTIER
│   ├── stkaff.rpgle                programme de l'écran
│   └── stkalr.sqlrpgle             programme batch : rapport imprimé
│
├── qsrvsrc/
│   └── stksrv.bnd                ← binder source : procédures exportées + version
│
├── qclsrc/                       ← PROGRAMMES CL
│   ├── install.clle                prépare le journal et les messages
│   └── stkalrj.clle                lance le rapport en batch
│
├── qtestsrc/
│   └── tststksrv.sqlrpgle        ← 15 tests unitaires RPGUnit
│
├── scripts/
│   └── verifier-sources.sh       ← contrôles lancés par la CI
├── .github/workflows/ci.yml      ← CI GitHub Actions
│
└── docs/                         ← DOCUMENTATION (à lire dans l'ordre)
    ├── 00-plan-apprentissage.md
    ├── 01-glossaire.md
    ├── 02-installation-pub400.md
    ├── 03-regles-metier.md
    ├── 04-architecture.md
    └── 05-exercices.md
```

Les dossiers `qrpglesrc`, `qclsrc`, `qsrvsrc` portent les noms classiques des
**fichiers source** IBM i (`QRPGLESRC`, `QCLSRC`…).

**Par où commencer la lecture du code ?**

1. `sql/article.sql` : les données
2. `qrpglesrc/stksrv_h.rpgleinc` : les constantes et la liste des procédures
3. `qrpglesrc/stksrv.sqlrpgle` : les règles (le cœur du projet)
4. `qrpglesrc/stkaff.rpgle` + `dds/stkecr.dspf` : l'écran
5. `qtestsrc/tststksrv.sqlrpgle` : les tests

---

## 6. Les objets créés sur l'IBM i

Après `bash build.sh MONUSER1`, voici ce que contient votre bibliothèque
(à voir avec `WRKOBJ MONUSER1/*ALL`) :

| Objet | Type | Créé à partir de | Rôle |
|---|---|---|---|
| `QSQJRN`, `QSQJRN0001` | `*JRN`, `*JRNRCV` | `qclsrc/install.clle` | journal : rend possibles COMMIT et ROLLBACK |
| `STKMSG` | `*MSGF` | `qclsrc/install.clle` | messages des programmes CL |
| `QDDSSRC` | `*FILE` source | `build.sh` | contient les membres DDS |
| `CATEGORIE` | `*FILE` PF | `dds/categorie.pf` | rayons (EPI, BOI, FRA, HYG) |
| `STKECR` | `*FILE` DSPF | `dds/stkecr.dspf` | écran 5250 |
| `ARTICLE` | `*FILE` table | `sql/article.sql` | les produits |
| `MOUVEMENT` | `*FILE` table | `sql/mouvement.sql` | l'historique du stock |
| `MVTIX01` | `*FILE` index | `sql/mouvement.sql` | recherche rapide par article |
| `V_ALERTE` | `*FILE` vue | `sql/v_alerte.sql` | produits à recommander |
| `STKSRV` | `*MODULE` + `*SRVPGM` | `stksrv.sqlrpgle` + `stksrv.bnd` | les règles métier |
| `STKBND` | `*BNDDIR` | `build.sh` | annuaire pour trouver `STKSRV` |
| `STKAFF` | `*PGM` | `qrpglesrc/stkaff.rpgle` | écran de saisie |
| `STKALR` | `*PGM` | `qrpglesrc/stkalr.sqlrpgle` | rapport batch |
| `INSTALL`, `STKALRJ` | `*PGM` CL | `qclsrc/*.clle` | installation, lancement batch |
| `TSTSTKSRV` | `*SRVPGM` | `qtestsrc/tststksrv.sqlrpgle` | tests (avec `--tests`) |

---

## 7. Comment ça marche

```
   Écran 5250            Tests RPGUnit           Batch (SBMJOB)
  ┌──────────┐          ┌───────────┐           ┌──────────┐
  │  STKAFF  │          │ TSTSTKSRV │           │  STKALR  │
  └────┬─────┘          └─────┬─────┘           └────┬─────┘
       │     appellent        │                      │ lit
       ▼                      ▼                      ▼
  ┌─────────────────────────────────┐          ┌──────────┐
  │   STKSRV  (service program)     │          │ V_ALERTE │
  │   toutes les règles métier      │          └────┬─────┘
  └───────────────┬─────────────────┘               │
                  │ SQL                             │
                  ▼                                 ▼
          ┌──────────────┐  clé étrangère   ┌──────────────┐
          │  MOUVEMENT   │ ───────────────► │   ARTICLE    │
          └──────────────┘                  └──────────────┘
```

- **L'écran ne contient aucune règle** : il affiche et il appelle `STKSRV`.
  Une règle est donc écrite **une seule fois**, et la même procédure pourra servir
  demain à une API REST ou à une page web.
- **Une vente se fait en une transaction** : `UPDATE ARTICLE` puis `INSERT MOUVEMENT`,
  puis `COMMIT`. À la moindre erreur : `ROLLBACK`, rien n'est écrit.
- **Double sécurité** : le RPG vérifie les règles pour afficher un message clair, et
  les contraintes Db2 refusent toute donnée fausse, même venant d'un autre programme.
- **Deux caisses en même temps ?** Le stock n'est mis à jour que s'il n'a pas changé
  depuis sa lecture (verrouillage optimiste). Sinon : message `STK0006`, on recommence.

Détails, schéma d'une vente pas à pas et versioning du service program :
[docs/04-architecture.md](docs/04-architecture.md).

---

## 8. Documentation complète

| Document | Contenu |
|---|---|
| [00 – Plan d'apprentissage](docs/00-plan-apprentissage.md) | le RPG en 2 semaines, étape par étape, avec cases à cocher |
| [01 – Glossaire](docs/01-glossaire.md) | bibliothèque, membre, PF, DSPF, module, service program, journal… avec des mots simples |
| [02 – Installation PUB400](docs/02-installation-pub400.md) | pas à pas, essais à faire, solutions aux erreurs courantes |
| [03 – Règles métier](docs/03-regles-metier.md) | toutes les règles et tous les codes erreur |
| [04 – Architecture](docs/04-architecture.md) | qui appelle qui, transactions, versioning, conventions |
| [05 – Exercices](docs/05-exercices.md) | 11 exercices, du plus simple (ajouter un produit) au plus avancé (API REST) |

---

## Licence

MIT : voir [LICENSE](LICENSE). Libre à vous de copier, modifier et partager ce projet.
