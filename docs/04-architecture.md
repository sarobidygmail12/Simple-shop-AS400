# 4. Architecture : qui appelle qui

## Vue d'ensemble

```
          ┌──────────────┐        ┌──────────────┐        ┌──────────────┐
 Écran    │   STKAFF     │        │  TSTSTKSRV   │        │   STKALRJ    │  CL
 5250 ───►│   *PGM       │        │  tests       │        │   *PGM       │
          │ (affichage)  │        │  RPGUnit     │        └──────┬───────┘
          └──────┬───────┘        └──────┬───────┘               │ SBMJOB
                 │ appelle               │ appelle               ▼
                 ▼                       ▼                ┌──────────────┐
          ┌─────────────────────────────────────┐         │   STKALR     │
          │              STKSRV  *SRVPGM        │         │   *PGM batch │
          │   (TOUTES les règles métier)        │         └──────┬───────┘
          │                                     │                │ SELECT
          │ stk_lireArticle                     │                ▼
          │ stk_verifierMouvement   (sans base) │         ┌──────────────┐
          │ stk_calculerNouveauStock(sans base) │         │  V_ALERTE    │ vue
          │ stk_estEnAlerte         (sans base) │         └──────┬───────┘
          │ stk_enregistrerMouvement            │                │
          └──────────────┬──────────────────────┘                │
                         │ SQL (SELECT / UPDATE / INSERT)        │
                         ▼                                       ▼
          ┌──────────────────────────┐  clé étrangère  ┌──────────────────┐
          │ MOUVEMENT (historique)   │────────────────►│ ARTICLE          │
          └──────────────────────────┘                 └──────────────────┘
                     tables journalisées dans QSQJRN (COMMIT / ROLLBACK)
```

**Le principe le plus important** : l'écran (`STKAFF`) ne contient **aucune règle**.
Il affiche et il appelle `STKSRV`. Ainsi :

- une règle n'est écrite qu'**une seule fois** ;
- demain, une API REST ou une page web appellera les **mêmes** procédures ;
- les règles se testent sans écran (RPGUnit).

## Les couches

| Couche | Objets | Fait | Ne fait pas |
|---|---|---|---|
| Présentation | `STKAFF`, `STKECR` | afficher, saisir, montrer les messages | aucune règle, aucun SQL |
| Métier | `STKSRV` | règles, calculs, transactions | aucun affichage |
| Données | `ARTICLE`, `MOUVEMENT`, `V_ALERTE`, `CATEGORIE` | stocker, contraintes | — |
| Lancement | `INSTALL`, `STKALRJ` (CL) | préparer, soumettre en batch | aucune règle |

## Le déroulé d'une vente (sortie de 2 laits)

```
STKAFF                      STKSRV                                  Db2
  │ stk_enregistrerMouvement('LAIT1L','S',2,'Vente')
  │──────────────────────────►│
  │                           │ 1. stk_lireArticle ─── SELECT ──────► stock = 8
  │                           │ 2. stk_verifierMouvement : actif ? 2 ≤ 8 ? OK
  │                           │ 3. nouveau stock = 8 - 2 = 6
  │                           │ 4. UPDATE ARTICLE SET QTE_STOCK = 6
  │                           │       WHERE ... AND QTE_STOCK = 8 ──► 1 ligne
  │                           │ 5. INSERT INTO MOUVEMENT ───────────► OK
  │                           │ 6. COMMIT ──────────────────────────► les 2 écritures
  │◄──────────────────────────│                                       sont validées
  │ « Mouvement enregistré. Nouveau stock : 6 »
```

Si l'étape 4 ou 5 échoue : `ROLLBACK`, **rien** n'est écrit, et l'écran
affiche le code erreur.

## Les transactions (commitment control)

1. `INSTALL` crée le journal `QSQJRN` **avant** les tables.
   Toute table créée ensuite par SQL dans la bibliothèque est journalisée automatiquement.
2. `STKSRV` est compilé avec `set option commit = *chg` : chaque modification
   fait partie d'une transaction, jusqu'au `COMMIT` ou au `ROLLBACK`.
3. `STKSRV` est créé avec `ACTGRP(*CALLER)` (valeur par défaut de `CRTSRVPGM`) :
   il tourne dans le groupe d'activation de celui qui l'appelle (`EPICERIE` pour `STKAFF`).

## Versioning du service program

Un programme comme `STKAFF` mémorise la **signature** de `STKSRV` (`STKSRV V1.00`)
au moment de sa compilation. Au lancement, si la signature a disparu, il refuse de démarrer
(erreur `MCH4431` « signature violation »).

**Ajouter une procédure sans recompiler les programmes existants** (exemple : `stk_valeurStock`) :

```
STRPGMEXP PGMLVL(*CURRENT) SIGNATURE('STKSRV V1.01')
  EXPORT SYMBOL('STK_LIREARTICLE')
  EXPORT SYMBOL('STK_VERIFIERMOUVEMENT')
  EXPORT SYMBOL('STK_CALCULERNOUVEAUSTOCK')
  EXPORT SYMBOL('STK_ESTENALERTE')
  EXPORT SYMBOL('STK_ENREGISTRERMOUVEMENT')
  EXPORT SYMBOL('STK_VALEURSTOCK')          /* nouveau : TOUJOURS à la fin */
ENDPGMEXP

STRPGMEXP PGMLVL(*PRV) SIGNATURE('STKSRV V1.00')   /* l'ancienne version, gardée */
  EXPORT SYMBOL('STK_LIREARTICLE')
  EXPORT SYMBOL('STK_VERIFIERMOUVEMENT')
  EXPORT SYMBOL('STK_CALCULERNOUVEAUSTOCK')
  EXPORT SYMBOL('STK_ESTENALERTE')
  EXPORT SYMBOL('STK_ENREGISTRERMOUVEMENT')
ENDPGMEXP
```

Les programmes compilés avec la V1.00 continuent de marcher, les nouveaux utilisent la V1.01.
Règles : on ajoute **à la fin**, on ne supprime jamais, on ne change pas l'ordre.

La CI (`scripts/verifier-sources.sh`) vérifie que les procédures exportées du RPG,
le binder source et les prototypes du copybook sont **les mêmes**.

## Conventions du projet

| Sujet | Convention |
|---|---|
| Format RPG | `**FREE` uniquement |
| Procédures exportées | préfixe `stk_` + verbe : `stk_lireArticle` |
| Constantes | MAJUSCULES : `MVT_SORTIE`, `ERR_STOCK_INSUFFISANT` |
| Nombres et textes | jamais « en dur » : une constante nommée |
| SQL | statique avec variables hôtes (`:code`), jamais de SQL construit en collant des textes (risque d'injection SQL) |
| Après chaque SQL | tester `SQLSTATE` |
| Argent | `DECIMAL` / `packed`, jamais de flottant |
| Noms SQL longs | toujours un nom système court (`FOR COLUMN ARTCOD`) |
| Textes à l'écran | sans accents (compatibles avec tous les CCSID) ; accents permis dans les commentaires |
