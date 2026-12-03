-- =====================================================================
-- Fichier : sql/article.sql
-- Objet   : table ARTICLE (*FILE)  -  les produits vendus par l'épicerie
--
-- Une ligne = un produit (riz, huile, lait...).
-- Lancé par build.sh avec :
--   RUNSQLSTM SRCSTMF('.../sql/article.sql') COMMIT(*NONE)
--             NAMING(*SYS) DFTRDBCOL(MABIB)
--   -> DFTRDBCOL dit "crée la table dans la bibliothèque MABIB".
--
-- Nom long / nom court :
--   SQL accepte des noms longs (CODE_ARTICLE), mais l'IBM i garde aussi
--   un "nom système" de 10 caractères maximum (ARTCOD).
--   "FOR COLUMN ARTCOD" choisit ce nom court nous-mêmes, sinon le système
--   invente un nom peu lisible (CODE_00001).
-- =====================================================================

CREATE TABLE ARTICLE (
  CODE_ARTICLE   FOR COLUMN ARTCOD CHAR(10)      NOT NULL,
  LIBELLE        FOR COLUMN ARTLIB VARCHAR(50)   NOT NULL,
  CODE_CATEGORIE FOR COLUMN CATCOD CHAR(3)       NOT NULL,
  -- Prix en DECIMAL : jamais de nombre "à virgule flottante" pour de l'argent
  PRIX_VENTE     FOR COLUMN ARTPRX DECIMAL(7, 2) NOT NULL DEFAULT 0,
  QTE_STOCK      FOR COLUMN ARTQTE INTEGER       NOT NULL DEFAULT 0,
  SEUIL_ALERTE   FOR COLUMN ARTSEU INTEGER       NOT NULL DEFAULT 0,
  -- 'O' = article vendu, 'N' = article arrêté (on ne le supprime pas)
  ACTIF          FOR COLUMN ARTACT CHAR(1)       NOT NULL DEFAULT 'O',
  DATE_CREATION  FOR COLUMN ARTDCR TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP,

  -- Contraintes Db2 : le "dernier filet de sécurité".
  -- Même si un programme a un bug, la base refuse une donnée fausse.
  CONSTRAINT ARTICLE_PK        PRIMARY KEY (CODE_ARTICLE),
  CONSTRAINT ARTICLE_CK_PRIX   CHECK (PRIX_VENTE >= 0),
  CONSTRAINT ARTICLE_CK_STOCK  CHECK (QTE_STOCK >= 0),
  CONSTRAINT ARTICLE_CK_SEUIL  CHECK (SEUIL_ALERTE >= 0),
  CONSTRAINT ARTICLE_CK_ACTIF  CHECK (ACTIF IN ('O', 'N'))
)
-- Nom du "format d'enregistrement" (utile si un programme RPG lit la table
-- en natif avec DCL-F). Il doit être différent du nom de la table.
RCDFMT ARTICLER;

-- Textes visibles avec DSPFD / DSPFFD / WRKOBJ
LABEL ON TABLE ARTICLE IS 'Articles de l''epicerie';

LABEL ON COLUMN ARTICLE (
  CODE_ARTICLE   TEXT IS 'Code article',
  LIBELLE        TEXT IS 'Libelle',
  CODE_CATEGORIE TEXT IS 'Code categorie (fichier CATEGORIE)',
  PRIX_VENTE     TEXT IS 'Prix de vente unitaire',
  QTE_STOCK      TEXT IS 'Quantite en stock',
  SEUIL_ALERTE   TEXT IS 'Seuil d''alerte reappro',
  ACTIF          TEXT IS 'Actif O/N',
  DATE_CREATION  TEXT IS 'Date de creation'
);
