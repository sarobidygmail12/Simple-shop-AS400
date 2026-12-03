-- =====================================================================
-- Fichier : sql/donnees_test.sql
-- Rôle    : remplir les fichiers avec quelques produits d'épicerie
--           pour pouvoir tester tout de suite.
--
-- Lancé UNE SEULE FOIS par build.sh, juste après la création des tables
-- (relancé, il donnerait une erreur "clé en double").
--
-- À noter : CATEGORIE est un fichier créé en DDS (dds/categorie.pf),
-- et pourtant on le remplit avec SQL. SQL et DDS travaillent sur les
-- mêmes fichiers : c'est très courant sur IBM i.
-- =====================================================================

-- ---------- Catégories (fichier DDS CATEGORIE) ----------
INSERT INTO CATEGORIE (CATCOD, CATLIB) VALUES
  ('EPI', 'Epicerie seche'),
  ('BOI', 'Boissons'),
  ('FRA', 'Produits frais'),
  ('HYG', 'Hygiene et entretien');

-- ---------- Articles ----------
-- Colonnes : code, libellé, catégorie, prix, stock, seuil d'alerte, actif
INSERT INTO ARTICLE
  (CODE_ARTICLE, LIBELLE, CODE_CATEGORIE, PRIX_VENTE, QTE_STOCK, SEUIL_ALERTE, ACTIF)
VALUES
  ('RIZ5KG',   'Riz blanc sac 5 kg',        'EPI', 12.50,  40, 10, 'O'),
  ('HUILE1L',  'Huile de tournesol 1 L',    'EPI',  3.90,  25, 10, 'O'),
  ('SUCRE1KG', 'Sucre en poudre 1 kg',      'EPI',  1.80,  30,  8, 'O'),
  ('CAFE250',  'Cafe moulu 250 g',          'EPI',  4.20,   0,  5, 'O'),
  ('EAU150',   'Eau minerale 1,5 L',        'BOI',  0.60, 100, 24, 'O'),
  ('JUS1L',    'Jus d orange 1 L',          'BOI',  2.30,  12,  6, 'O'),
  ('LAIT1L',   'Lait demi-ecreme 1 L',      'FRA',  1.20,   8, 12, 'O'),
  ('YAOURT4',  'Yaourts nature x4',         'FRA',  1.90,  15,  6, 'O'),
  ('SAVON',    'Savon de Marseille',        'HYG',  1.50,   3,  5, 'O'),
  ('BISCUIT',  'Biscuits (plus vendus)',    'EPI',  2.10,   0,  0, 'N');

-- Résultat attendu dans V_ALERTE : CAFE250, LAIT1L, SAVON
-- (BISCUIT est inactif, donc jamais en alerte).
