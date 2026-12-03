**FREE
// =====================================================================
// Fichier : qrpglesrc/stkaff.rpgle
// Objet   : STKAFF (*PGM)  -  programme interactif (ecran 5250)
//
// Role : l'epicier tape un code article, un type de mouvement et une
//   quantite. Le programme affiche l'article et enregistre le mouvement.
//   Ce programme ne contient AUCUNE regle metier : il appelle STKSRV.
//   (L'ecran s'occupe de l'affichage, STKSRV s'occupe des regles.)
//
// Lancement : ADDLIBLE MABIB   puis   CALL STKAFF
// Touches   : Entree = enregistrer   F5 = afficher l'article   F3 = quitter
//
// Compilation (faite par build.sh) :
//   CRTBNDRPG PGM(MABIB/STKAFF) SRCSTMF('.../qrpglesrc/stkaff.rpgle')
//             BNDDIR(MABIB/STKBND)
//   BNDDIR = "binding directory" : la liste ou le compilateur trouve
//            le service program STKSRV.
//
// Depend de : ecran STKECR (dds/stkecr.dspf), service program STKSRV
// =====================================================================
ctl-opt dftactgrp(*no)                  // programme ILE moderne
        actgrp('EPICERIE')              // groupe d'activation nomme
        main(principal)                 // point d'entree = procedure principal
        option(*srcstmt : *nodebugio);

// Le fichier ecran. INDDS : les indicateurs de l'ecran arrivent dans
// la data structure "indicateurs" (plus lisible que *IN03, *IN30...).
dcl-f STKECR workstn indds(indicateurs);

/copy qrpglesrc/stksrv_h.rpgleinc

// Les numeros = ceux du DDS (CA03, CF05, conditions 30 et 31)
dcl-ds indicateurs len(99) qualified;
  quitter       ind pos(3);    // F3
  afficher      ind pos(5);    // F5
  alerteStock   ind pos(30);   // affiche "ALERTE : stock bas"
  messageErreur ind pos(31);   // message en rouge
end-ds;


// =====================================================================
// principal : boucle "afficher l'ecran -> traiter -> recommencer"
// =====================================================================
dcl-proc principal;

  dow *on;
    exfmt SAISIE;                 // EXFMT = afficher puis attendre la saisie

    if indicateurs.quitter;
      leave;
    endif;

    effacerMessage();

    if indicateurs.afficher;
      chargerArticle();
    else;
      enregistrerSaisie();
    endif;
  enddo;
end-proc;


// Lit l'article tape (ECODE) et remplit la partie "Article" de l'ecran
dcl-proc chargerArticle;
  dcl-ds article  likeds(article_t) inz;
  dcl-ds resultat likeds(resultat_t);

  resultat = stk_lireArticle(ECODE : article);

  if not resultat.estOk;
    viderArticle();
    afficherResultat(resultat);
    return;
  endif;

  ELIB   = article.libelle;
  EPRIX  = article.prixVente;
  ESTOCK = article.quantiteStock;
  ESEUIL = article.seuilAlerte;
  indicateurs.alerteStock = stk_estEnAlerte(article);
end-proc;


// Enregistre le mouvement saisi (touche Entree)
dcl-proc enregistrerSaisie;
  dcl-ds resultat likeds(resultat_t);

  resultat = stk_enregistrerMouvement(ECODE : ETYPE : EQTE : %trimr(ECOMM));
  afficherResultat(resultat);

  if not resultat.estOk;
    return;
  endif;

  // Succes : on vide la saisie et on montre le nouveau stock
  EQTE  = 0;
  ECOMM = *blanks;
  chargerArticle();
end-proc;


dcl-proc afficherResultat;
  dcl-pi *n;
    resultat likeds(resultat_t) const;
  end-pi;

  EMSG = resultat.message;
  indicateurs.messageErreur = not resultat.estOk;
end-proc;


dcl-proc effacerMessage;
  EMSG = *blanks;
  indicateurs.messageErreur = *off;
end-proc;


dcl-proc viderArticle;
  ELIB   = *blanks;
  EPRIX  = 0;
  ESTOCK = 0;
  ESEUIL = 0;
  indicateurs.alerteStock = *off;
end-proc;
