-- =====================================================================
-- Fichier : sql/mouvement.sql
-- Objet   : table MOUVEMENT (*FILE)  -  l'historique du stock
--
-- Une ligne = une opération sur le stock :
--   'E' = ENTREE      (livraison du fournisseur : le stock monte)
--   'S' = SORTIE      (vente au client : le stock baisse)
--   'A' = AJUSTEMENT  (inventaire : on compte les produits en rayon,
--                      la quantité comptée devient le nouveau stock)
--
-- On n'efface et on ne modifie JAMAIS un mouvement : c'est la trace
-- de tout ce qui s'est passé (comme un relevé de banque).
--
-- Dépend de : table ARTICLE (clé étrangère) -> créer article.sql avant.
-- =====================================================================

CREATE TABLE MOUVEMENT (
  -- Numéro donné automatiquement par Db2 (1, 2, 3...)
  ID_MOUVEMENT   FOR COLUMN MVTID  BIGINT
                 GENERATED ALWAYS AS IDENTITY (START WITH 1 INCREMENT BY 1),
  CODE_ARTICLE   FOR COLUMN ARTCOD CHAR(10)    NOT NULL,
  TYPE_MOUVEMENT FOR COLUMN MVTTYP CHAR(1)     NOT NULL,
  QUANTITE       FOR COLUMN MVTQTE INTEGER     NOT NULL,
  STOCK_AVANT    FOR COLUMN MVTAVT INTEGER     NOT NULL,
  STOCK_APRES    FOR COLUMN MVTAPR INTEGER     NOT NULL,
  COMMENTAIRE    FOR COLUMN MVTCOM VARCHAR(50) NOT NULL DEFAULT '',
  DATE_MOUVEMENT FOR COLUMN MVTDAT TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP,
  -- USER = le profil IBM i qui a fait l'opération (rempli tout seul)
  UTILISATEUR    FOR COLUMN MVTUSR VARCHAR(18) NOT NULL DEFAULT USER,

  CONSTRAINT MOUVEMENT_PK PRIMARY KEY (ID_MOUVEMENT),

  -- Clé étrangère : impossible d'écrire un mouvement pour un article
  -- qui n'existe pas, et impossible de supprimer un article qui a
  -- des mouvements (RESTRICT).
  CONSTRAINT MOUVEMENT_FK_ARTICLE FOREIGN KEY (CODE_ARTICLE)
             REFERENCES ARTICLE (CODE_ARTICLE) ON DELETE RESTRICT,

  CONSTRAINT MOUVEMENT_CK_TYPE  CHECK (TYPE_MOUVEMENT IN ('E', 'S', 'A')),
  -- Entrée et sortie : quantité > 0. Ajustement : 0 est permis (rayon vide).
  CONSTRAINT MOUVEMENT_CK_QTE   CHECK (QUANTITE > 0
                                       OR (TYPE_MOUVEMENT = 'A' AND QUANTITE = 0)),
  CONSTRAINT MOUVEMENT_CK_STOCK CHECK (STOCK_APRES >= 0)
)
RCDFMT MOUVEMENTR;

-- Index : rend rapide la recherche "tous les mouvements d'un article,
-- du plus ancien au plus récent". Nom court système : MVTIX01.
CREATE INDEX MOUVEMENT_IX_ARTICLE FOR SYSTEM NAME MVTIX01
  ON MOUVEMENT (CODE_ARTICLE, DATE_MOUVEMENT, ID_MOUVEMENT);

LABEL ON TABLE MOUVEMENT IS 'Mouvements de stock (historique)';

LABEL ON COLUMN MOUVEMENT (
  ID_MOUVEMENT   TEXT IS 'Numero du mouvement',
  CODE_ARTICLE   TEXT IS 'Code article',
  TYPE_MOUVEMENT TEXT IS 'Type E=Entree S=Sortie A=Ajust',
  QUANTITE       TEXT IS 'Quantite',
  STOCK_AVANT    TEXT IS 'Stock avant le mouvement',
  STOCK_APRES    TEXT IS 'Stock apres le mouvement',
  COMMENTAIRE    TEXT IS 'Commentaire',
  DATE_MOUVEMENT TEXT IS 'Date et heure',
  UTILISATEUR    TEXT IS 'Utilisateur IBM i'
);
