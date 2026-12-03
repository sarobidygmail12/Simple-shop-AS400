# 2. Installation sur PUB400 (pas à pas)

[PUB400.com](https://pub400.com) offre un accès **gratuit** à un vrai IBM i,
idéal pour apprendre. Ces étapes marchent aussi sur un IBM i d'entreprise.

## Étape 1 : créer son compte

1. Inscrivez-vous sur pub400.com. Vous recevez un **profil** (ex. `MONUSER`).
2. Votre **bibliothèque personnelle** porte en général le nom du profil suivi de `1`
   (ex. `MONUSER1`). Vérifiez-le sur l'écran 5250 avec `WRKLIB MONUSER*`.
   Sur PUB400 on ne peut pas créer d'autre bibliothèque : tout le projet ira dans celle-ci.

> Dans toute la doc, remplacez `MONUSER` par votre profil et `MONUSER1` par votre bibliothèque.

## Étape 2 : se connecter

**En 5250 (écran vert)** : avec IBM i Access Client Solutions (ACS),
ou `tn5250` sous Linux, sur `pub400.com`, port 23.

**En SSH (ligne de commande)** : PUB400 utilise le port **2222**.

```bash
ssh -p 2222 MONUSER@pub400.com
```

Si la commande `git` n'est pas trouvée, ajoutez les outils open source au chemin :

```bash
export PATH=/QOpenSys/pkgs/bin:$PATH
```

## Étape 3 : récupérer le projet

```bash
cd ~                       # votre dossier personnel dans l'IFS (/home/MONUSER)
git clone https://github.com/sarobidygmail12/Simple-shop-AS400.git
cd Simple-shop-AS400
```

Le chemin ne doit contenir **ni espace ni apostrophe** (les commandes CL ne l'aimeraient pas).

## Étape 4 : tout compiler

```bash
bash build.sh MONUSER1
```

Le script affiche chaque commande CL avant de la lancer (`>> CRTPF ...`).
S'il s'arrête, la dernière commande affichée est celle qui a échoué.
Relancer `build.sh` ne détruit pas vos données : les tables existantes sont gardées.

## Étape 5 : utiliser l'application

Sur l'écran 5250 :

```
ADDLIBLE MONUSER1
CALL STKAFF
```

Essayez, dans l'ordre :

1. Code `LAIT1L`, appuyez sur **F5** : l'article s'affiche, avec « ALERTE » (8 en stock, seuil 12).
2. Type `S`, quantité `10`, **Entrée** : refusé, « Stock insuffisant. Disponible : 8 ».
3. Type `E`, quantité `24`, **Entrée** : « Mouvement enregistré. Nouveau stock : 32 », l'alerte disparaît.

Voir l'historique en SQL (`STRSQL` sur l'écran 5250, ou *Run SQL Scripts* dans ACS) :

```sql
SELECT * FROM MONUSER1.MOUVEMENT ORDER BY ID_MOUVEMENT DESC;
```

Lancer le rapport batch des alertes :

```
CALL MONUSER1/STKALRJ PARM('MONUSER1')
WRKSPLF
```

Dans `WRKSPLF`, option **5** sur le fichier `QSYSPRT` pour lire le rapport.

## Étape 6 (optionnelle) : les tests RPGUnit

Les tests ont besoin de l'outil libre **iRPGUnit** (projet `tools-400/irpgunit` sur GitHub).

1. Vérifiez s'il est déjà installé : `DSPOBJD OBJ(RPGUNIT) OBJTYPE(*LIB)`.
2. Sinon, suivez son guide d'installation (restauration d'un fichier `SAVF`).
   Sur PUB400, s'il ne peut pas aller dans `RPGUNIT`, installez-le où c'est permis
   et donnez ce nom à `build.sh`.
3. Lancez :

```bash
bash build.sh MONUSER1 --tests              # RPGUnit dans la bibliothèque RPGUNIT
bash build.sh MONUSER1 --tests AUTREBIB     # RPGUnit ailleurs
```

Le résultat attendu : **15 tests**, avec `0 failures, 0 errors`
(la présentation exacte dépend de la version de RPGUnit).

## En cas de problème

| Symptôme | Cause probable | Solution |
|---|---|---|
| `CPF9801` objet introuvable | la bibliothèque n'est pas dans la liste | `ADDLIBLE MONUSER1` |
| `SQL0204` « ARTICLE dans *LIBL n'existe pas » | idem, à l'exécution | `ADDLIBLE MONUSER1` |
| `SQL7008` « ARTICLE n'est pas valide pour l'opération » | la table n'est pas journalisée (créée avant le journal) | `STRJRNPF FILE(MONUSER1/ARTICLE) JRN(MONUSER1/QSQJRN)` (idem pour MOUVEMENT) |
| `/copy` introuvable à la compilation | `build.sh` n'est pas lancé depuis le dossier du projet | `cd Simple-shop-AS400` puis relancer |
| erreur de compilation RPG | faute dans le source | `WRKSPLF` : la **liste de compilation** (même nom que le programme) donne la ligne et le message |
| « ça plante » sans détail | — | `DSPJOBLOG`, puis **F10** et **Maj+F6** : les derniers messages expliquent l'erreur |
| `system: command not found` | vous n'êtes pas en SSH sur l'IBM i | `build.sh` se lance **sur l'IBM i**, pas sur votre PC |
