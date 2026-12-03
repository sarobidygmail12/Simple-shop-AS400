**FREE
// =====================================================================
// Fichier : qtestsrc/tststksrv.sqlrpgle
// Objet   : TSTSTKSRV (*SRVPGM de test RPGUnit)
//
// Role : verifie AUTOMATIQUEMENT les regles de STKSRV.
//   Un test = une procedure exportee dont le nom commence par "test".
//   RPGUnit (outil libre iRPGUnit) appelle chaque test et affiche
//   OK ou ECHEC. Pour chaque test :
//     - Preparer (Arrange) : mettre les donnees de depart
//     - Agir     (Act)     : appeler la procedure a tester
//     - Verifier (Assert)  : comparer avec le resultat attendu
//
//   setUp    : lance AVANT chaque test -> cree l'article ZZTEST01
//   tearDown : lance APRES chaque test -> efface tout ce qui a ete cree
//   => chaque test part de la meme situation et ne gene pas les autres.
//
// Lancement (fait par build.sh --tests) :
//   RUCALLTST TSTPGM(MABIB/TSTSTKSRV)
//
// Depend de : RPGUnit (bibliotheque RPGUNIT), service program STKSRV,
//             tables ARTICLE et MOUVEMENT.
// =====================================================================
ctl-opt nomain option(*srcstmt : *nodebugio);

/copy qrpglesrc/stksrv_h.rpgleinc
// Les assertions de RPGUnit : assert, aEqual (texte), iEqual (entier)...
/include qinclude,testcase

exec sql set option commit = *chg, naming = *sys;

// Article reserve aux tests (le prefixe ZZ evite de toucher aux vrais)
dcl-s codeTest       char(10) inz('ZZTEST01');
dcl-s codeInexistant char(10) inz('ZZINCONNU');

dcl-c STOCK_DE_DEPART 10;
dcl-c SEUIL_DE_TEST   5;


// =====================================================================
// Preparation et nettoyage
// =====================================================================
dcl-proc setUp export;
  dcl-s stockDepart int(10) inz(STOCK_DE_DEPART);
  dcl-s seuilTest   int(10) inz(SEUIL_DE_TEST);

  supprimerDonneesDeTest();

  exec sql
    insert into ARTICLE
           (CODE_ARTICLE, LIBELLE, CODE_CATEGORIE,
            PRIX_VENTE, QTE_STOCK, SEUIL_ALERTE, ACTIF)
    values (:codeTest, 'Article de test', 'EPI',
            1.00, :stockDepart, :seuilTest, 'O');
  exec sql commit;
end-proc;


dcl-proc tearDown export;
  supprimerDonneesDeTest();
end-proc;


// =====================================================================
// Tests des regles SANS base de donnees (procedures "pures")
// =====================================================================
dcl-proc test_entreeValideOk export;
  dcl-ds article  likeds(article_t);
  dcl-ds resultat likeds(resultat_t);

  article = creerArticle(STOCK_DE_DEPART : ARTICLE_ACTIF);

  resultat = stk_verifierMouvement(article : MVT_ENTREE : 5);

  assert(resultat.estOk : 'Une entree de 5 doit etre acceptee');
end-proc;


dcl-proc test_sortieTropGrandeRefusee export;
  dcl-ds article  likeds(article_t);
  dcl-ds resultat likeds(resultat_t);

  article = creerArticle(STOCK_DE_DEPART : ARTICLE_ACTIF);

  resultat = stk_verifierMouvement(article : MVT_SORTIE : STOCK_DE_DEPART + 1);

  aEqual(ERR_STOCK_INSUFFISANT : resultat.codeErreur);
end-proc;


dcl-proc test_sortieToutLeStockOk export;
  dcl-ds article  likeds(article_t);
  dcl-ds resultat likeds(resultat_t);

  article = creerArticle(STOCK_DE_DEPART : ARTICLE_ACTIF);

  resultat = stk_verifierMouvement(article : MVT_SORTIE : STOCK_DE_DEPART);

  assert(resultat.estOk : 'Vendre tout le stock (stock final 0) est permis');
end-proc;


dcl-proc test_sortieQuantiteZeroRefusee export;
  dcl-ds article  likeds(article_t);
  dcl-ds resultat likeds(resultat_t);

  article = creerArticle(STOCK_DE_DEPART : ARTICLE_ACTIF);

  resultat = stk_verifierMouvement(article : MVT_SORTIE : 0);

  aEqual(ERR_QUANTITE_INVALIDE : resultat.codeErreur);
end-proc;


dcl-proc test_quantiteNegativeRefusee export;
  dcl-ds article  likeds(article_t);
  dcl-ds resultat likeds(resultat_t);

  article = creerArticle(STOCK_DE_DEPART : ARTICLE_ACTIF);

  resultat = stk_verifierMouvement(article : MVT_ENTREE : -3);

  aEqual(ERR_QUANTITE_INVALIDE : resultat.codeErreur);
end-proc;


dcl-proc test_ajustementAZeroOk export;
  dcl-ds article  likeds(article_t);
  dcl-ds resultat likeds(resultat_t);

  article = creerArticle(STOCK_DE_DEPART : ARTICLE_ACTIF);

  resultat = stk_verifierMouvement(article : MVT_AJUSTEMENT : 0);

  assert(resultat.estOk : 'Inventaire a 0 (rayon vide) doit etre accepte');
end-proc;


dcl-proc test_articleInactifRefuse export;
  dcl-ds article  likeds(article_t);
  dcl-ds resultat likeds(resultat_t);

  article = creerArticle(STOCK_DE_DEPART : ARTICLE_INACTIF);

  resultat = stk_verifierMouvement(article : MVT_ENTREE : 1);

  aEqual(ERR_ARTICLE_INACTIF : resultat.codeErreur);
end-proc;


dcl-proc test_typeInconnuRefuse export;
  dcl-ds article  likeds(article_t);
  dcl-ds resultat likeds(resultat_t);

  article = creerArticle(STOCK_DE_DEPART : ARTICLE_ACTIF);

  resultat = stk_verifierMouvement(article : 'X' : 1);

  aEqual(ERR_TYPE_INVALIDE : resultat.codeErreur);
end-proc;


dcl-proc test_calculDuNouveauStock export;
  iEqual(13 : stk_calculerNouveauStock(10 : MVT_ENTREE : 3));
  iEqual(7  : stk_calculerNouveauStock(10 : MVT_SORTIE : 3));
  iEqual(3  : stk_calculerNouveauStock(10 : MVT_AJUSTEMENT : 3));
end-proc;


dcl-proc test_alerteSiStockEgalSeuil export;
  dcl-ds article likeds(article_t);

  article = creerArticle(SEUIL_DE_TEST : ARTICLE_ACTIF);

  assert(stk_estEnAlerte(article) : 'Stock = seuil -> alerte attendue');
end-proc;


dcl-proc test_pasAlerteSiStockAuDessus export;
  dcl-ds article likeds(article_t);

  article = creerArticle(SEUIL_DE_TEST + 1 : ARTICLE_ACTIF);

  assert(not stk_estEnAlerte(article) : 'Stock > seuil -> pas d alerte');
end-proc;


// =====================================================================
// Tests AVEC la base de donnees (article ZZTEST01 cree par setUp)
// =====================================================================
dcl-proc test_sortieMajStockEtHisto export;
  dcl-ds resultat likeds(resultat_t);

  resultat = stk_enregistrerMouvement(codeTest : MVT_SORTIE : 3 : 'Vente test');

  assert(resultat.estOk : 'La sortie de 3 doit reussir');
  iEqual(STOCK_DE_DEPART - 3 : lireStockEnBase());
  iEqual(1 : compterMouvementsEnBase());
end-proc;


dcl-proc test_sortieRefuseeRienModifie export;
  dcl-ds resultat likeds(resultat_t);

  resultat = stk_enregistrerMouvement(codeTest : MVT_SORTIE : 50 : 'Trop');

  aEqual(ERR_STOCK_INSUFFISANT : resultat.codeErreur);
  // Rien ne doit avoir change : ni le stock, ni l'historique
  iEqual(STOCK_DE_DEPART : lireStockEnBase());
  iEqual(0 : compterMouvementsEnBase());
end-proc;


dcl-proc test_ajustementRemplaceLeStock export;
  dcl-ds resultat likeds(resultat_t);

  resultat = stk_enregistrerMouvement(codeTest : MVT_AJUSTEMENT : 4 : 'Inventaire');

  assert(resultat.estOk : 'L ajustement doit reussir');
  iEqual(4 : lireStockEnBase());
end-proc;


dcl-proc test_articleInconnuRefuse export;
  dcl-ds resultat likeds(resultat_t);

  resultat = stk_enregistrerMouvement(codeInexistant : MVT_ENTREE : 1 : 'Test');

  aEqual(ERR_ARTICLE_INCONNU : resultat.codeErreur);
end-proc;


// =====================================================================
// Outils internes aux tests (non exportes : RPGUnit les ignore)
// =====================================================================
dcl-proc creerArticle;
  dcl-pi *n likeds(article_t);
    quantiteStock int(10) const;
    actif         char(1) const;
  end-pi;

  dcl-ds article likeds(article_t) inz;

  article.codeArticle   = codeTest;
  article.libelle       = 'Article de test';
  article.codeCategorie = 'EPI';
  article.prixVente     = 1;
  article.quantiteStock = quantiteStock;
  article.seuilAlerte   = SEUIL_DE_TEST;
  article.actif         = actif;
  return article;
end-proc;


dcl-proc lireStockEnBase;
  dcl-pi *n int(10);
  end-pi;

  dcl-s stock int(10) inz(-1);

  exec sql
    select QTE_STOCK into :stock
      from ARTICLE
     where CODE_ARTICLE = :codeTest;
  return stock;
end-proc;


dcl-proc compterMouvementsEnBase;
  dcl-pi *n int(10);
  end-pi;

  dcl-s nombre int(10) inz(-1);

  exec sql
    select count(*) into :nombre
      from MOUVEMENT
     where CODE_ARTICLE = :codeTest;
  return nombre;
end-proc;


// Les mouvements d'abord (cle etrangere), puis l'article
dcl-proc supprimerDonneesDeTest;
  exec sql delete from MOUVEMENT where CODE_ARTICLE = :codeTest;
  exec sql delete from ARTICLE   where CODE_ARTICLE = :codeTest;
  exec sql commit;
end-proc;
