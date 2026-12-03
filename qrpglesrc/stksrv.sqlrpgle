**FREE
// =====================================================================
// Fichier : qrpglesrc/stksrv.sqlrpgle   (RPG + SQL integre)
// Objet   : STKSRV (*SRVPGM = service program)
//
// Role : TOUTES les regles de gestion du stock de l'epicerie.
//   Un service program, c'est une "boite a outils" : il ne se lance pas
//   tout seul (pas de CALL), il fournit des procedures que d'autres
//   programmes appellent (STKAFF, les tests TSTSTKSRV...).
//   => une regle n'est ecrite qu'a UN seul endroit.
//
// Compilation (faite par build.sh) :
//   1) CRTSQLRPGI OBJ(MABIB/STKSRV) OBJTYPE(*MODULE)
//        -> le pre-compilateur SQL transforme les EXEC SQL en appels,
//           puis le compilateur RPG cree le *MODULE.
//   2) CRTSRVPGM SRVPGM(MABIB/STKSRV) EXPORT(*SRCFILE)
//        -> assemble le module en *SRVPGM. La liste des procedures
//           visibles de l'exterieur est dans qsrvsrc/stksrv.bnd
//
// Depend de : tables ARTICLE et MOUVEMENT (dossier sql/)
//             copybook qrpglesrc/stksrv_h.rpgleinc
// =====================================================================
ctl-opt nomain                          // pas de code principal : que des procedures
        option(*srcstmt : *nodebugio);  // numeros de ligne = ceux du source

/copy qrpglesrc/stksrv_h.rpgleinc

// Options SQL. ATTENTION : doit etre la PREMIERE instruction SQL du source.
//   commit = *chg : transactions actives (COMMIT valide, ROLLBACK annule)
//   naming = *sys : tables cherchees dans la liste de bibliotheques (*LIBL)
//   datfmt = *iso : dates au format AAAA-MM-JJ
exec sql set option commit = *chg, naming = *sys, datfmt = *iso;

// Les 2 premiers caracteres de SQLSTATE donnent la "classe" du resultat
dcl-c SQL_AUCUNE_LIGNE          '02000';  // SELECT/UPDATE : rien trouve
dcl-c SQL_CLASSE_SUCCES         '00';
dcl-c SQL_CLASSE_AVERTISSEMENT  '01';
dcl-c SQL_CLASSE_AUCUNE_DONNEE  '02';


// =====================================================================
// stk_lireArticle : lit un article dans la table ARTICLE
// =====================================================================
dcl-proc stk_lireArticle export;
  dcl-pi *n likeds(resultat_t);
    codeArticle char(10) const;
    article     likeds(article_t);
  end-pi;

  // Variables "hote" : SQL y range les colonnes lues (le ":" devant)
  dcl-s libelle       varchar(50);
  dcl-s codeCategorie char(3);
  dcl-s prixVente     packed(7 : 2);
  dcl-s quantiteStock int(10);
  dcl-s seuilAlerte   int(10);
  dcl-s actif         char(1);

  clear article;

  exec sql
    select LIBELLE, CODE_CATEGORIE, PRIX_VENTE,
           QTE_STOCK, SEUIL_ALERTE, ACTIF
      into :libelle, :codeCategorie, :prixVente,
           :quantiteStock, :seuilAlerte, :actif
      from ARTICLE
     where CODE_ARTICLE = :codeArticle;

  // Toujours regarder SQLSTATE juste apres une instruction SQL
  if SQLSTATE = SQL_AUCUNE_LIGNE;
    return creerErreur(ERR_ARTICLE_INCONNU : TXT_ARTICLE_INCONNU);
  endif;
  if sqlEstEnErreur();
    return creerErreurBaseDeDonnees();
  endif;

  article.codeArticle   = codeArticle;
  article.libelle       = libelle;
  article.codeCategorie = codeCategorie;
  article.prixVente     = prixVente;
  article.quantiteStock = quantiteStock;
  article.seuilAlerte   = seuilAlerte;
  article.actif         = actif;

  return creerSucces(TXT_ARTICLE_TROUVE);
end-proc;


// =====================================================================
// stk_verifierMouvement : controle les regles metier.
// Ne lit et n'ecrit RIEN en base : on peut la tester tres facilement.
// Ordre des controles = ordre des regles dans docs/03-regles-metier.md
// =====================================================================
dcl-proc stk_verifierMouvement export;
  dcl-pi *n likeds(resultat_t);
    article       likeds(article_t) const;
    typeMouvement char(1) const;
    quantite      int(10) const;
  end-pi;

  if not estTypeMouvementValide(typeMouvement);
    return creerErreur(ERR_TYPE_INVALIDE : TXT_TYPE_INVALIDE);
  endif;

  if article.actif <> ARTICLE_ACTIF;
    return creerErreur(ERR_ARTICLE_INACTIF : TXT_ARTICLE_INACTIF);
  endif;

  if not estQuantiteValide(typeMouvement : quantite);
    return creerErreur(ERR_QUANTITE_INVALIDE : TXT_QUANTITE_INVALIDE);
  endif;

  // Regle d'or : une vente ne rend jamais le stock negatif
  if typeMouvement = MVT_SORTIE and quantite > article.quantiteStock;
    return creerErreur(ERR_STOCK_INSUFFISANT
                       : TXT_STOCK_INSUFFISANT + %char(article.quantiteStock));
  endif;

  return creerSucces(TXT_MOUVEMENT_VALIDE);
end-proc;


// =====================================================================
// stk_calculerNouveauStock : stock apres le mouvement
//   Entree     : stock + quantite
//   Sortie     : stock - quantite
//   Ajustement : quantite (c'est ce qu'on a compte en rayon)
// =====================================================================
dcl-proc stk_calculerNouveauStock export;
  dcl-pi *n int(10);
    stockActuel   int(10) const;
    typeMouvement char(1) const;
    quantite      int(10) const;
  end-pi;

  select;
    when typeMouvement = MVT_ENTREE;
      return stockActuel + quantite;
    when typeMouvement = MVT_SORTIE;
      return stockActuel - quantite;
    when typeMouvement = MVT_AJUSTEMENT;
      return quantite;
    other;
      // Type inconnu : on ne change rien (stk_verifierMouvement l'a deja refuse)
      return stockActuel;
  endsl;
end-proc;


// =====================================================================
// stk_estEnAlerte : *on si un article actif doit etre recommande
// (meme regle que la vue SQL V_ALERTE)
// =====================================================================
dcl-proc stk_estEnAlerte export;
  dcl-pi *n ind;
    article likeds(article_t) const;
  end-pi;

  return article.actif = ARTICLE_ACTIF
         and article.quantiteStock <= article.seuilAlerte;
end-proc;


// =====================================================================
// stk_enregistrerMouvement : LA procedure principale.
//   1. lire l'article
//   2. verifier les regles
//   3. calculer le nouveau stock
//   4. mettre a jour ARTICLE   \  une seule TRANSACTION :
//   5. ecrire dans MOUVEMENT    } COMMIT si tout est bon,
//   6. COMMIT                  /  ROLLBACK a la moindre erreur.
// =====================================================================
dcl-proc stk_enregistrerMouvement export;
  dcl-pi *n likeds(resultat_t);
    codeArticle   char(10) const;
    typeMouvement char(1) const;
    quantite      int(10) const;
    commentaire   varchar(50) const;
  end-pi;

  dcl-ds article  likeds(article_t) inz;
  dcl-ds resultat likeds(resultat_t) inz;
  dcl-s stockAvant int(10);
  dcl-s stockApres int(10);

  // 1. Lire l'article
  resultat = stk_lireArticle(codeArticle : article);
  if not resultat.estOk;
    return resultat;
  endif;

  // 2. Verifier les regles metier
  resultat = stk_verifierMouvement(article : typeMouvement : quantite);
  if not resultat.estOk;
    return resultat;
  endif;

  // 3. Calculer
  stockAvant = article.quantiteStock;
  stockApres = stk_calculerNouveauStock(stockAvant : typeMouvement : quantite);

  // 4. Mettre a jour le stock.
  //    "and QTE_STOCK = :stockAvant" = verrouillage OPTIMISTE :
  //    si un autre poste a vendu entre notre lecture et maintenant,
  //    le stock a change, aucune ligne n'est modifiee, et on refuse.
  exec sql
    update ARTICLE
       set QTE_STOCK = :stockApres
     where CODE_ARTICLE = :codeArticle
       and QTE_STOCK    = :stockAvant;

  if SQLSTATE = SQL_AUCUNE_LIGNE;
    return annulerTransaction(creerErreur(ERR_CONFLIT : TXT_CONFLIT));
  endif;
  if sqlEstEnErreur();
    return annulerTransaction(creerErreurBaseDeDonnees());
  endif;

  // 5. Garder la trace dans l'historique
  exec sql
    insert into MOUVEMENT
           (CODE_ARTICLE, TYPE_MOUVEMENT, QUANTITE,
            STOCK_AVANT, STOCK_APRES, COMMENTAIRE)
    values (:codeArticle, :typeMouvement, :quantite,
            :stockAvant, :stockApres, :commentaire);

  if sqlEstEnErreur();
    return annulerTransaction(creerErreurBaseDeDonnees());
  endif;

  // 6. Tout est bon : on valide les DEUX ecritures en meme temps
  exec sql commit;
  if sqlEstEnErreur();
    return annulerTransaction(creerErreurBaseDeDonnees());
  endif;

  return creerSucces(TXT_MOUVEMENT_OK + %char(stockApres));
end-proc;


// =====================================================================
// Procedures INTERNES (sans "export" : invisibles hors de ce module)
// =====================================================================

// Le type est-il E, S ou A ?
dcl-proc estTypeMouvementValide;
  dcl-pi *n ind;
    typeMouvement char(1) const;
  end-pi;

  return typeMouvement = MVT_ENTREE
         or typeMouvement = MVT_SORTIE
         or typeMouvement = MVT_AJUSTEMENT;
end-proc;


// Entree/sortie : minimum 1.  Ajustement : 0 ou plus.
dcl-proc estQuantiteValide;
  dcl-pi *n ind;
    typeMouvement char(1) const;
    quantite      int(10) const;
  end-pi;

  if typeMouvement = MVT_AJUSTEMENT;
    return quantite >= STOCK_VIDE;
  endif;
  return quantite >= QUANTITE_MINIMALE;
end-proc;


// Annule la transaction en cours puis renvoie l'erreur recue
dcl-proc annulerTransaction;
  dcl-pi *n likeds(resultat_t);
    erreur likeds(resultat_t) const;
  end-pi;

  exec sql rollback;
  return erreur;
end-proc;


// *on si la derniere instruction SQL a echoue.
// Classes 00 (succes), 01 (avertissement), 02 (aucune ligne) = pas une panne.
dcl-proc sqlEstEnErreur;
  dcl-pi *n ind;
  end-pi;

  dcl-s classe char(2);

  classe = %subst(SQLSTATE : 1 : 2);
  return classe <> SQL_CLASSE_SUCCES
         and classe <> SQL_CLASSE_AVERTISSEMENT
         and classe <> SQL_CLASSE_AUCUNE_DONNEE;
end-proc;


dcl-proc creerSucces;
  dcl-pi *n likeds(resultat_t);
    message varchar(80) const;
  end-pi;

  dcl-ds resultat likeds(resultat_t) inz;

  resultat.estOk = *on;
  resultat.codeErreur = *blanks;
  resultat.message = message;
  return resultat;
end-proc;


dcl-proc creerErreur;
  dcl-pi *n likeds(resultat_t);
    codeErreur char(7) const;
    message    varchar(80) const;
  end-pi;

  dcl-ds resultat likeds(resultat_t) inz;

  resultat.estOk = *off;
  resultat.codeErreur = codeErreur;
  resultat.message = message;
  return resultat;
end-proc;


// Erreur technique : on donne le SQLSTATE pour aider le support
dcl-proc creerErreurBaseDeDonnees;
  dcl-pi *n likeds(resultat_t);
  end-pi;

  return creerErreur(ERR_BASE_DE_DONNEES : TXT_BASE_DE_DONNEES + SQLSTATE);
end-proc;
