# 3. Règles métier et codes erreur

## Les données

**Un article** (table `ARTICLE`) :

| Colonne | Exemple | Règle |
|---|---|---|
| `CODE_ARTICLE` | `LAIT1L` | unique (clé primaire) |
| `LIBELLE` | Lait demi-écrémé 1 L | obligatoire |
| `CODE_CATEGORIE` | `FRA` | un code du fichier `CATEGORIE` |
| `PRIX_VENTE` | 1.20 | ≥ 0, type `DECIMAL` (jamais de flottant pour de l'argent) |
| `QTE_STOCK` | 8 | ≥ 0 |
| `SEUIL_ALERTE` | 12 | ≥ 0 |
| `ACTIF` | `O` | `O` = vendu, `N` = arrêté. On ne supprime pas un article qui a un historique. |

**Un mouvement** (table `MOUVEMENT`) : une ligne par opération, jamais modifiée ni supprimée.

| Type | Nom | Effet sur le stock | Exemple |
|---|---|---|---|
| `E` | Entrée | stock + quantité | le fournisseur livre 24 bouteilles d'eau |
| `S` | Sortie | stock − quantité | un client achète 2 laits |
| `A` | Ajustement | stock = quantité | inventaire : on compte 7 savons en rayon |

## Les règles (dans l'ordre où elles sont vérifiées)

| N° | Règle | Code si non respectée | Où c'est vérifié |
|---|---|---|---|
| 1 | L'article doit exister | `STK0001` | `stk_lireArticle` + clé étrangère `MOUVEMENT_FK_ARTICLE` |
| 2 | Le type doit être E, S ou A | `STK0005` | `stk_verifierMouvement` + `MOUVEMENT_CK_TYPE` |
| 3 | L'article doit être actif | `STK0002` | `stk_verifierMouvement` |
| 4 | Quantité ≥ 1 (≥ 0 pour un ajustement) | `STK0003` | `stk_verifierMouvement` + `MOUVEMENT_CK_QTE` |
| 5 | Une sortie ne rend jamais le stock négatif | `STK0004` | `stk_verifierMouvement` + `ARTICLE_CK_STOCK` |
| 6 | Si le stock a changé entre la lecture et l'écriture (autre caisse), on refuse | `STK0006` | `stk_enregistrerMouvement` (verrouillage optimiste) |
| 7 | Stock et historique sont écrits **ensemble** ou **pas du tout** | `STK0009` si erreur Db2 | `stk_enregistrerMouvement` (COMMIT / ROLLBACK) |
| 8 | Article actif avec stock ≤ seuil : **alerte** | (pas une erreur) | `stk_estEnAlerte` + vue `V_ALERTE` |

### Pourquoi vérifier deux fois (en RPG ET dans Db2) ?

- Le **RPG** donne un message clair à l'utilisateur (« Stock insuffisant. Disponible : 8 »).
- La **contrainte Db2** est le filet de sécurité : même un programme mal écrit,
  ou une requête SQL lancée à la main, ne pourra jamais mettre un stock négatif.

## Codes erreur

Définis **une seule fois** dans `qrpglesrc/stksrv_h.rpgleinc`.

| Code | Constante RPG | Message |
|---|---|---|
| `STK0001` | `ERR_ARTICLE_INCONNU` | Article inconnu |
| `STK0002` | `ERR_ARTICLE_INACTIF` | Article inactif : il n'est plus vendu |
| `STK0003` | `ERR_QUANTITE_INVALIDE` | Quantité invalide (minimum 1, ou 0 pour un ajustement) |
| `STK0004` | `ERR_STOCK_INSUFFISANT` | Stock insuffisant. Disponible : *n* |
| `STK0005` | `ERR_TYPE_INVALIDE` | Type de mouvement invalide (E, S ou A) |
| `STK0006` | `ERR_CONFLIT` | Stock modifié par un autre poste, recommencez |
| `STK0009` | `ERR_BASE_DE_DONNEES` | Erreur base de données, SQLSTATE *xxxxx* |

Messages des programmes CL (fichier de messages `STKMSG`, créé par `INSTALL`) :

| Code | Message |
|---|---|
| `STK0100` | Installation de la bibliothèque &1 terminée |
| `STK0101` | Rapport des alertes soumis en batch |

## Exemples (données de test)

| Situation | Résultat |
|---|---|
| Sortie de 3 `RIZ5KG` (stock 40) | OK, stock 37, 1 ligne dans MOUVEMENT |
| Sortie de 10 `LAIT1L` (stock 8) | `STK0004`, rien n'est modifié |
| Entrée de 5 `BISCUIT` (inactif) | `STK0002` |
| Ajustement `SAVON` à 0 | OK, stock 0 |
| Entrée de 1 `XYZ` | `STK0001` |
