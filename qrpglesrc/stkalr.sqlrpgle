**FREE
// =====================================================================
// Fichier : qrpglesrc/stkalr.sqlrpgle   (RPG + SQL integre)
// Objet   : STKALR (*PGM)  -  programme BATCH (sans ecran)
//
// Role : imprime la liste des articles a recommander (vue V_ALERTE).
//   Le resultat est un "spool" (fichier d'impression) : on le lit
//   avec WRKSPLF, ou on l'envoie a l'imprimante.
//
// Lancement : ne pas l'appeler directement, utiliser le CL STKALRJ
//             qui le soumet en batch (SBMJOB).
//
// Compilation (faite par build.sh) :
//   CRTSQLRPGI OBJ(MABIB/STKALR) OBJTYPE(*PGM)
//
// Depend de : vue V_ALERTE (sql/v_alerte.sql)
// =====================================================================
ctl-opt dftactgrp(*no)
        actgrp(*new)                    // batch : un groupe neuf, detruit a la fin
        main(principal)
        option(*srcstmt : *nodebugio);

// QSYSPRT : fichier d'impression standard IBM i, 132 caracteres par ligne.
// "Program described" : c'est NOUS qui decrivons la ligne (DS ci-dessous).
dcl-f QSYSPRT printer(132);

// Lecture seule : pas besoin de transaction
exec sql set option commit = *none, naming = *sys;

dcl-c SQL_FIN_DES_DONNEES '02000';
dcl-c SQL_OK              '00000';
dcl-c LARGEUR_LIGNE       132;

// Une ligne de detail : chaque info a sa position (pos) sur la feuille
dcl-ds ligneDetail len(LARGEUR_LIGNE) qualified;
  code       char(10) pos(1);
  libelle    char(50) pos(13);
  stock      char(10) pos(65);
  seuil      char(10) pos(77);
  aCommander char(12) pos(89);
end-ds;

dcl-ds ligneTexte len(LARGEUR_LIGNE) qualified;
  texte char(LARGEUR_LIGNE) pos(1);
end-ds;


dcl-proc principal;
  dcl-s nombreArticles int(10) inz(0);

  // Variables hote pour le FETCH
  dcl-s code       char(10);
  dcl-s libelle    varchar(50);
  dcl-s stock      int(10);
  dcl-s seuil      int(10);
  dcl-s aCommander int(10);

  imprimerEntete();

  // Un CURSEUR = lire le resultat d'un SELECT ligne par ligne
  exec sql
    declare curseurAlerte cursor for
      select CODE_ARTICLE, LIBELLE, QTE_STOCK, SEUIL_ALERTE, QTE_A_COMMANDER
        from V_ALERTE
       order by CODE_ARTICLE;

  exec sql open curseurAlerte;
  if SQLSTATE <> SQL_OK;
    imprimerTexte('ERREUR ouverture du curseur, SQLSTATE ' + SQLSTATE);
    return;
  endif;

  dow *on;
    exec sql
      fetch next from curseurAlerte
       into :code, :libelle, :stock, :seuil, :aCommander;

    if SQLSTATE = SQL_FIN_DES_DONNEES;
      leave;                                   // plus de ligne : fini
    endif;
    if SQLSTATE <> SQL_OK;
      imprimerTexte('ERREUR lecture, SQLSTATE ' + SQLSTATE);
      leave;
    endif;

    ligneDetail.code       = code;
    ligneDetail.libelle    = libelle;
    ligneDetail.stock      = %char(stock);
    ligneDetail.seuil      = %char(seuil);
    ligneDetail.aCommander = %char(aCommander);
    write QSYSPRT ligneDetail;
    nombreArticles += 1;
  enddo;

  exec sql close curseurAlerte;

  imprimerTexte(' ');
  if nombreArticles = 0;
    imprimerTexte('Aucun article a recommander. Bravo !');
  else;
    imprimerTexte('Nombre d articles a recommander : ' + %char(nombreArticles));
  endif;
end-proc;


dcl-proc imprimerEntete;
  imprimerTexte('EPICERIE - Articles a recommander - '
                + %char(%date() : *iso));
  imprimerTexte(' ');

  ligneDetail.code       = 'Code';
  ligneDetail.libelle    = 'Libelle';
  ligneDetail.stock      = 'Stock';
  ligneDetail.seuil      = 'Seuil';
  ligneDetail.aCommander = 'A commander';
  write QSYSPRT ligneDetail;

  ligneTexte.texte = *all'-';          // une ligne remplie de tirets
  write QSYSPRT ligneTexte;
end-proc;


dcl-proc imprimerTexte;
  dcl-pi *n;
    texte varchar(LARGEUR_LIGNE) const;
  end-pi;

  ligneTexte.texte = texte;
  write QSYSPRT ligneTexte;
end-proc;
