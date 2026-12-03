-- =====================================================================
-- Fichier : sql/v_alerte.sql
-- Objet   : vue V_ALERTE (*FILE de type vue)
--
-- Une vue = une requête enregistrée avec un nom. Elle ne stocke rien :
-- à chaque lecture, Db2 relit la table ARTICLE.
--
-- Règle métier : un article ACTIF est "en alerte" quand
--                QTE_STOCK <= SEUIL_ALERTE  -> il faut commander.
-- Quantité conseillée à commander : de quoi revenir à 2 x le seuil.
--
-- Utilisée par : programme batch STKALR (rapport imprimé).
-- "CREATE OR REPLACE" : on peut relancer ce script sans erreur.
-- =====================================================================

CREATE OR REPLACE VIEW V_ALERTE (
  CODE_ARTICLE,
  LIBELLE,
  QTE_STOCK,
  SEUIL_ALERTE,
  QTE_A_COMMANDER
) AS
SELECT CODE_ARTICLE,
       LIBELLE,
       QTE_STOCK,
       SEUIL_ALERTE,
       (SEUIL_ALERTE * 2) - QTE_STOCK
  FROM ARTICLE
 WHERE ACTIF = 'O'
   AND QTE_STOCK <= SEUIL_ALERTE;

LABEL ON TABLE V_ALERTE IS 'Articles a reapprovisionner';
