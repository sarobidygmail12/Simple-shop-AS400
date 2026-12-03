#!/usr/bin/env bash
# =====================================================================
# scripts/verifier-sources.sh
#
# Verifications SANS IBM i (lancees par GitHub Actions a chaque push,
# et utilisables sur votre PC) : on ne peut pas compiler du RPG sur
# Linux, mais on peut attraper les erreurs les plus frequentes :
#   1. chaque source RPG commence par **FREE
#   2. aucune tabulation (les compilateurs IBM i ne les aiment pas)
#   3. DDS : 80 colonnes maximum et un "A" en colonne 6
#   4. les procedures exportees de STKSRV = la liste du binder source
#      = les prototypes du copybook (les trois doivent etre identiques)
#   5. aucun mot de passe en clair dans les sources
#
# Usage : bash scripts/verifier-sources.sh
# =====================================================================
set -euo pipefail

cd "$(dirname "$0")/.."

readonly LARGEUR_MAX_DDS=80
readonly SOURCE_SERVICE="qrpglesrc/stksrv.sqlrpgle"
readonly BINDER_SOURCE="qsrvsrc/stksrv.bnd"
readonly COPYBOOK="qrpglesrc/stksrv_h.rpgleinc"

nombre_erreurs=0

erreur() {
  echo "ERREUR : $1"
  nombre_erreurs=$((nombre_erreurs + 1))
}

ok() {
  echo "ok     : $1"
}

# ---------- 1. **FREE en premiere ligne ----------
for fichier in qrpglesrc/*.rpgle qrpglesrc/*.sqlrpgle qrpglesrc/*.rpgleinc qtestsrc/*.sqlrpgle; do
  premiere_ligne=$(head -n 1 "$fichier" | tr '[:lower:]' '[:upper:]' | tr -d '\r')
  if [[ "$premiere_ligne" != "**FREE" ]]; then
    erreur "$fichier ne commence pas par **FREE"
  fi
done
ok "verification **FREE terminee"

# ---------- 2. Pas de tabulation ----------
if grep -rlP '\t' qrpglesrc qtestsrc qclsrc qsrvsrc dds sql; then
  erreur "tabulation trouvee dans les fichiers ci-dessus"
else
  ok "aucune tabulation"
fi

# ---------- 3. Format DDS ----------
for fichier in dds/*; do
  probleme=$(awk -v max="$LARGEUR_MAX_DDS" '
    length($0) > max          { print FILENAME ":" FNR " : plus de " max " colonnes"; next }
    length($0) > 0 && substr($0, 6, 1) != "A" { print FILENAME ":" FNR " : pas de A en colonne 6" }
  ' "$fichier")
  if [[ -n "$probleme" ]]; then
    erreur "$probleme"
  fi
done
ok "verification DDS terminee"

# ---------- 4. Exports = binder source = prototypes ----------
# Les noms sont compares en MAJUSCULES (c'est ainsi que RPG les exporte).
exports_rpg=$(grep -ioE '^dcl-proc +[a-z0-9_]+ +export' "$SOURCE_SERVICE" \
  | awk '{print toupper($2)}' | sort)
exports_binder=$(grep -oE "SYMBOL\('[A-Z0-9_]+'\)" "$BINDER_SOURCE" \
  | sed -E "s/SYMBOL\('([A-Z0-9_]+)'\)/\1/" | sort)
prototypes=$(grep -ioE '^dcl-pr +[a-z0-9_]+' "$COPYBOOK" \
  | awk '{print toupper($2)}' | sort)

if [[ "$exports_rpg" != "$exports_binder" ]]; then
  erreur "exports RPG et binder source differents :"
  diff <(echo "$exports_rpg") <(echo "$exports_binder") || true
elif [[ "$exports_rpg" != "$prototypes" ]]; then
  erreur "exports RPG et prototypes du copybook differents :"
  diff <(echo "$exports_rpg") <(echo "$prototypes") || true
else
  ok "exports, binder source et prototypes identiques ($(echo "$exports_rpg" | wc -l) procedures)"
fi

# ---------- 5. Pas de mot de passe en clair ----------
if grep -rniE '(password|motdepasse|pwd)[[:space:]]*[=:(]' \
     qrpglesrc qtestsrc qclsrc sql build.sh; then
  erreur "mot de passe possible dans les sources ci-dessus"
else
  ok "aucun mot de passe en clair"
fi

echo
if [[ $nombre_erreurs -gt 0 ]]; then
  echo "$nombre_erreurs erreur(s) trouvee(s)."
  exit 1
fi
echo "Tout est bon."
