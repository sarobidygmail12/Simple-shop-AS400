#!/usr/bin/env bash
# =====================================================================
# build.sh : compile TOUT le projet EPICERIE sur l'IBM i.
#
# A lancer en SSH sur l'IBM i (ex. PUB400), dans le dossier du projet :
#     bash build.sh MABIB                    -> compile tout
#     bash build.sh MABIB --tests            -> compile + lance RPGUnit
#     bash build.sh MABIB --tests BIBRPGUNIT -> si RPGUnit est ailleurs
#
# MABIB = VOTRE bibliotheque (sur PUB400 : votre profil + "1",
#         ex. MONUSER1). Elle doit deja exister.
#
# Ordre (chaque etape a besoin de la precedente) :
#   1. INSTALL : journal + fichier de messages
#   2. DDS     : fichier CATEGORIE + ecran STKECR
#   3. SQL     : tables ARTICLE, MOUVEMENT, vue V_ALERTE, donnees
#   4. STKSRV  : module -> service program -> binding directory
#   5. Programmes : STKAFF (ecran), STKALR (batch), STKALRJ (CL)
#   6. (option) tests RPGUnit
#
# "system -i" lance une commande CL dans le travail en cours : la liste
# de bibliotheques (ADDLIBLE) reste donc valable d'une commande a l'autre.
# =====================================================================
set -euo pipefail

readonly BIB_RPGUNIT_PAR_DEFAUT="RPGUNIT"
readonly FORMAT_NOM_BIB='^[A-Z][A-Z0-9_]{0,9}$'   # 10 caracteres maximum

# ---------- Lecture des parametres ----------
if [[ $# -lt 1 ]]; then
  echo "Usage : bash build.sh MABIB [--tests [BIBRPGUNIT]]" >&2
  exit 1
fi

BIB=$(echo "$1" | tr '[:lower:]' '[:upper:]')
readonly BIB
LANCER_TESTS="non"
BIB_RPGUNIT="$BIB_RPGUNIT_PAR_DEFAUT"
if [[ "${2:-}" == "--tests" ]]; then
  LANCER_TESTS="oui"
  BIB_RPGUNIT=$(echo "${3:-$BIB_RPGUNIT_PAR_DEFAUT}" | tr '[:lower:]' '[:upper:]')
fi
readonly LANCER_TESTS BIB_RPGUNIT

if [[ ! "$BIB" =~ $FORMAT_NOM_BIB ]]; then
  echo "Nom de bibliotheque invalide : '$BIB' (lettres, chiffres, _ ; 10 max)" >&2
  exit 1
fi

# Dossier du projet (la ou se trouve build.sh), en chemin absolu
DOSSIER=$(cd "$(dirname "$0")" && pwd)
readonly DOSSIER
if [[ "$DOSSIER" == *" "* || "$DOSSIER" == *"'"* ]]; then
  echo "Le chemin du projet ne doit contenir ni espace ni apostrophe : $DOSSIER" >&2
  exit 1
fi
cd "$DOSSIER"

# ---------- Petits outils ----------

# Lance une commande CL. Si elle echoue, le script s'arrete (set -e).
cl() {
  echo ">> $1"
  system -i "$1"
}

# Lance une commande CL dont l'echec est normal (ex. "existe deja").
cl_tolerant() {
  echo ">> $1"
  system -i "$1" > /dev/null 2>&1 || echo "   (deja fait : on continue)"
}

# Vrai si l'objet existe deja. Ex : existe ARTICLE '*FILE'
existe() {
  system -i "CHKOBJ OBJ($BIB/$1) OBJTYPE($2)" > /dev/null 2>&1
}

etape() {
  echo
  echo "=============================================================="
  echo " $1"
  echo "=============================================================="
}

# ---------- 0. Bibliotheque dans la liste (*LIBL) ----------
etape "0. Verification de la bibliotheque $BIB"
if ! system -i "CHKOBJ OBJ(QSYS/$BIB) OBJTYPE(*LIB)" > /dev/null 2>&1; then
  echo "La bibliotheque $BIB n'existe pas (ou vous n'y avez pas acces)." >&2
  exit 1
fi
cl_tolerant "ADDLIBLE LIB($BIB)"

# ---------- 1. Installation : journal + messages ----------
etape "1. Programme INSTALL (journal QSQJRN + messages STKMSG)"
cl "CRTBNDCL PGM($BIB/INSTALL) SRCSTMF('$DOSSIER/qclsrc/install.clle') TEXT('Installation epicerie') REPLACE(*YES)"
cl "CALL PGM($BIB/INSTALL) PARM('$BIB')"

# ---------- 2. DDS : copie dans des MEMBRES puis compilation ----------
# CRTPF et CRTDSPF lisent un MEMBRE d'un fichier source (QDDSSRC),
# pas un fichier de l'IFS : on copie donc le fichier Git dans un membre.
etape "2. Sources DDS (fichier CATEGORIE, ecran STKECR)"
if ! existe QDDSSRC '*FILE'; then
  cl "CRTSRCPF FILE($BIB/QDDSSRC) RCDLEN(92) TEXT('Sources DDS epicerie')"
fi

copier_dans_membre() {   # $1 = fichier IFS, $2 = nom du membre, $3 = type
  cl "CPYFRMSTMF FROMSTMF('$DOSSIER/$1') TOMBR('/QSYS.LIB/$BIB.LIB/QDDSSRC.FILE/$2.MBR') MBROPT(*REPLACE)"
  cl "CHGPFM FILE($BIB/QDDSSRC) MBR($2) SRCTYPE($3)"
}

copier_dans_membre dds/categorie.pf CATEGORIE PF
copier_dans_membre dds/stkecr.dspf  STKECR    DSPF

# On ne recree jamais un fichier de donnees qui existe : on perdrait les donnees.
if existe CATEGORIE '*FILE'; then
  echo "   CATEGORIE existe deja : on le garde (et ses donnees)."
else
  cl "CRTPF FILE($BIB/CATEGORIE) SRCFILE($BIB/QDDSSRC) SRCMBR(CATEGORIE)"
fi
cl "CRTDSPF FILE($BIB/STKECR) SRCFILE($BIB/QDDSSRC) SRCMBR(STKECR) REPLACE(*YES)"

# ---------- 3. SQL : tables, vue, donnees de test ----------
etape "3. Tables SQL"
executer_sql() {   # $1 = fichier .sql
  cl "RUNSQLSTM SRCSTMF('$DOSSIER/$1') COMMIT(*NONE) NAMING(*SYS) DFTRDBCOL($BIB)"
}

if existe ARTICLE '*FILE'; then
  echo "   Les tables existent deja : on les garde (et leurs donnees)."
else
  executer_sql sql/article.sql
  executer_sql sql/mouvement.sql
  executer_sql sql/donnees_test.sql
fi
executer_sql sql/v_alerte.sql      # CREATE OR REPLACE : toujours relancable

# ---------- 4. Service program STKSRV ----------
etape "4. Service program STKSRV (les regles metier)"
# INCDIR : dossier ou chercher les /copy (qrpglesrc/stksrv_h.rpgleinc)
cl "CRTSQLRPGI OBJ($BIB/STKSRV) SRCSTMF('$DOSSIER/qrpglesrc/stksrv.sqlrpgle') OBJTYPE(*MODULE) RPGPPOPT(*LVL2) COMPILEOPT('INCDIR(''$DOSSIER'')') DBGVIEW(*SOURCE) REPLACE(*YES)"
cl "CRTSRVPGM SRVPGM($BIB/STKSRV) MODULE($BIB/STKSRV) EXPORT(*SRCFILE) SRCSTMF('$DOSSIER/qsrvsrc/stksrv.bnd') TEXT('Regles stock epicerie') REPLACE(*YES)"

# Binding directory : un "annuaire" ou le compilateur trouve STKSRV
if ! existe STKBND '*BNDDIR'; then
  cl "CRTBNDDIR BNDDIR($BIB/STKBND) TEXT('Annuaire epicerie')"
  cl "ADDBNDDIRE BNDDIR($BIB/STKBND) OBJ(($BIB/STKSRV *SRVPGM))"
fi

# ---------- 5. Programmes ----------
etape "5. Programmes STKAFF, STKALR, STKALRJ"
cl "CRTBNDRPG PGM($BIB/STKAFF) SRCSTMF('$DOSSIER/qrpglesrc/stkaff.rpgle') INCDIR('$DOSSIER') BNDDIR($BIB/STKBND) DBGVIEW(*SOURCE) TEXT('Ecran mouvements de stock') REPLACE(*YES)"
cl "CRTSQLRPGI OBJ($BIB/STKALR) SRCSTMF('$DOSSIER/qrpglesrc/stkalr.sqlrpgle') OBJTYPE(*PGM) DBGVIEW(*SOURCE) TEXT('Rapport des alertes') REPLACE(*YES)"
cl "CRTBNDCL PGM($BIB/STKALRJ) SRCSTMF('$DOSSIER/qclsrc/stkalrj.clle') TEXT('Lance le rapport des alertes') REPLACE(*YES)"

# ---------- 6. Tests RPGUnit (optionnel) ----------
if [[ "$LANCER_TESTS" == "oui" ]]; then
  etape "6. Tests RPGUnit (bibliotheque $BIB_RPGUNIT)"
  if ! system -i "CHKOBJ OBJ(QSYS/$BIB_RPGUNIT) OBJTYPE(*LIB)" > /dev/null 2>&1; then
    echo "RPGUnit introuvable (bibliotheque $BIB_RPGUNIT). Voir docs/02-installation-pub400.md" >&2
    exit 1
  fi
  cl_tolerant "ADDLIBLE LIB($BIB_RPGUNIT)"
  cl "CRTSQLRPGI OBJ($BIB/TSTSTKSRV) SRCSTMF('$DOSSIER/qtestsrc/tststksrv.sqlrpgle') OBJTYPE(*MODULE) RPGPPOPT(*LVL2) COMPILEOPT('INCDIR(''$DOSSIER'')') DBGVIEW(*SOURCE) REPLACE(*YES)"
  cl "CRTSRVPGM SRVPGM($BIB/TSTSTKSRV) MODULE($BIB/TSTSTKSRV) EXPORT(*ALL) BNDSRVPGM(($BIB_RPGUNIT/RUTESTCASE) ($BIB/STKSRV)) ACTGRP(*CALLER) REPLACE(*YES)"
  cl "RUCALLTST TSTPGM($BIB/TSTSTKSRV)"
fi

etape "Termine !"
echo "Ecran      : ADDLIBLE $BIB   puis   CALL STKAFF"
echo "Batch      : CALL $BIB/STKALRJ PARM('$BIB')   puis   WRKSPLF"
