# 5. Exercices pour progresser

Faites-les dans l'ordre. Pour chaque exercice : une **branche Git**, des **tests**,
puis une **pull request** sur GitHub, comme en entreprise.

```bash
git switch -c exercice-1
# ... modifications ...
bash scripts/verifier-sources.sh      # sur votre PC
git add -A && git commit -m "Exercice 1 : ..."
git push -u origin exercice-1         # puis ouvrir la pull request sur GitHub
```

## Niveau 1 : découvrir

**1. Ajouter un produit en SQL.**
Ajoutez « Farine 1 kg » (`FARINE1KG`, catégorie `EPI`, prix 1.10, stock 20, seuil 5)
avec un `INSERT` dans *Run SQL Scripts*. Affichez-le dans `STKAFF` avec F5.
Essayez ensuite un prix négatif : quelle contrainte refuse ? Quel SQLSTATE ?

**2. Lire un objet.**
Lancez `DSPFD MONUSER1/ARTICLE` puis `DSPFFD MONUSER1/ARTICLE`.
Retrouvez les noms courts (`ARTCOD`…) et les textes (`LABEL ON`).

**3. Déboguer.**
Lancez `STRDBG PGM(MONUSER1/STKAFF) UPDPROD(*YES)`, mettez un point d'arrêt
dans `enregistrerSaisie`, faites une vente et regardez la valeur de `resultat`.

## Niveau 2 : modifier une règle

**4. Commentaire obligatoire pour un ajustement.**
Un inventaire doit toujours être justifié.
- Ajoutez dans le copybook `ERR_COMMENTAIRE_OBLIGATOIRE 'STK0007'` et son texte.
- Ajoutez le contrôle dans `stk_enregistrerMouvement` (le commentaire n'est pas passé
  à `stk_verifierMouvement` : faut-il changer ses paramètres ? attention au versioning !).
- Écrivez **d'abord** le test RPGUnit qui échoue, puis le code qui le fait passer.
- Mettez à jour `docs/03-regles-metier.md`.

**5. Interdire de vendre plus de 100 unités en une fois.**
Constante `QUANTITE_MAXIMALE`, code `STK0008`, test, doc.

## Niveau 3 : ajouter une fonction

**6. `stk_valeurStock` : la valeur totale du stock** (somme de `QTE_STOCK * PRIX_VENTE`).
- Nouvelle procédure exportée + prototype dans le copybook.
- Ajoutez l'export **à la fin** du binder source, changez la signature en `V1.01`
  et gardez l'ancienne en `*PRV` (voir `docs/04-architecture.md`).
- Vérifiez : `STKAFF` **non recompilé** fonctionne toujours.
- Affichez la valeur à la fin du rapport `STKALR`.

**7. Un fichier logique en DDS.**
Créez `dds/articlel1.lf` : les articles triés par catégorie puis libellé.
Lisez-le en RPG natif (`dcl-f ARTICLEL1 keyed;` + `read`) dans un petit programme.

**8. Clé étrangère vers CATEGORIE.**
Le PF `CATEGORIE` n'a pas de contrainte de clé primaire. Ajoutez-la
(`ADDPFCST TYPE(*PRIKEY)`), puis une clé étrangère `ARTICLE.CODE_CATEGORIE → CATEGORIE.CATCOD`.

## Niveau 4 : comme en production

**9. Un sous-fichier (subfile).**
Ajoutez à l'écran une liste déroulante des derniers mouvements d'un article
(`SFL` / `SFLCTL` dans le DSPF). C'est l'écran le plus courant sur IBM i.

**10. Une API REST.**
Exposez `stk_lireArticle` en JSON : avec IWS (*Integrated Web Services*,
`/QIBM/ProdData/OS/WebServices`), ou en SQL avec `JSON_OBJECT` derrière un petit serveur.
La règle reste dans `STKSRV` : l'API ne fait qu'appeler.

**11. La CI complète.**
Configurez les variables et le secret décrits dans `.github/workflows/ci.yml`,
puis lancez le job « compiler-sur-ibmi » depuis l'onglet **Actions** de GitHub.
