#!/usr/bin/env python3
"""L'app s'appelle Haizo. Un seul mot subsiste de l'ancien nom, et chacun a sa raison écrite.

# POURQUOI CE CONTRÔLE EXISTE

Le 16 novembre 2026, RunUp est devenu Haizo. Le nom était écrit **1 415 fois dans 338
fichiers** : 174 fichiers Swift, 100 scripts, les cibles Xcode, les dossiers, 26 clés de
traduction et leurs 52 traductions, les documents, la fiche App Store.

À cette échelle, « j'ai bien regardé » n'est pas une réponse. Un renommage en masse laisse
toujours quelque chose, et ce quelque chose ne se voit pas : une chaîne traduite dans une seule
langue, un commentaire qui cite un chemin de fichier, un titre de page web. Ça ne casse rien à
la construction — ça se lit, un jour, sur un écran, dans la mauvaise marque.

Et l'inverse est pire. Un renommage en masse CASSE des choses en silence :

  - un identifiant d'abonnement App Store renommé, et tous les abonnements en cours cessent
    d'être reconnus ;
  - un groupe applicatif renommé, et le widget comme la montre repartent vides ;
  - une variable d'environnement Vercel renommée dans le code mais pas dans le tableau de bord,
    et le serveur ne démarre plus ;
  - un en-tête HTTP renommé des deux côtés, et toute app déjà installée perd le renouvellement
    de session pendant les jours que met un build à se livrer.

Ce contrôle tient les deux moitiés : l'ancien nom ne subsiste QUE dans la liste ci-dessous, et
cette liste est fermée, raisonnée, et comptée.

# CE QU'IL NE SAIT PAS FAIRE

Il ne lit pas les images. Un mot dessiné dans un PNG lui échappe — c'est la capture qui le dit.
Et il ne sait pas qu'une phrase écrite « Haizo » devrait dire « HAIZO » : la règle de graphie
est vérifiée par `graphies()`, qui ne couvre que les capitales.
"""
import pathlib
import re
import subprocess
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from check_liens import JOURNAUX  # noqa: E402

RACINE = pathlib.Path(__file__).resolve().parent.parent

#: Les extensions relues. Les binaires et les dépendances sont hors sujet.
#:
#: `.xcstrings` A ÉTÉ AJOUTÉ APRÈS COUP, ET C'EST LA LEÇON DE CE FICHIER. La première version de
#: cette liste ne le portait pas. Le contrôle disait donc « l'ancien nom ne subsiste nulle part »
#: alors que `InfoPlist.xcstrings` en gardait dix-huit occurrences, et la montre neuf — c'est-à-
#: dire les textes des DEMANDES D'AUTORISATION iOS, « RunUp lit tes données Santé… », que tout le
#: monde lit à la première ouverture. Le garde était vert et l'app portait l'ancien nom dans la
#: première phrase qu'elle adresse à quelqu'un.
#:
#: Un garde qui choisit les fichiers qu'il regarde ne vaut que ce que vaut cette liste. Les deux
#: entrées sans extension sont là pour la même raison : `.gitignore` gardait six chemins de
#: l'ancienne arborescence, et personne ne l'aurait su.
EXTENSIONS = {".swift", ".py", ".js", ".jsx", ".md", ".yml", ".yaml", ".json",
              ".html", ".sql", ".sh", ".xcconfig", ".xcprivacy", ".xcstrings",
              ".txt", ".entitlements", ".plist", ".pbxproj", ".storyboard", ".xib"}
NOMS_EN_PLUS = {"apple-app-site-association", ".gitignore", "Package.swift"}
IGNORES = {".git", "node_modules", ".build", "DerivedData"}

#: fragment toléré → pourquoi il ne peut PAS être renommé.
#:
#: Chacun est un identifiant qu'une personne ne voit jamais, et dont le renommage coûte une
#: panne. L'ordre importe : le plus long d'abord, pour qu'un préfixe n'avale pas son extension.
TOLERES = [
    ("com.hicsuntco.runup",
     "L'identifiant de l'app, et ses variantes — widget, montre, tests, et SURTOUT les produits "
     "d'abonnement `.plus.monthly` et `.plus.yearly`. Chez Apple, un identifiant différent est "
     "une app différente : nouvelle fiche, zéro avis, aucune mise à jour pour qui a déjà l'app, "
     "et les abonnements en cours cessent d'être reconnus."),
    ("claude/runup-ios-swiftui-app-5b1yv6",
     "LA BRANCHE DE TRAVAIL, ET C'EST CETTE LISTE QUI L'A OUBLIÉE. Elle n'y était pas le "
     "16 novembre : le balayage l'a donc renommée dans `testflight.yml`, vers une branche qui "
     "n'existe pas, et le workflow a cessé de partir EN SILENCE pendant douze commits — avec ses "
     "122 appels de gardes et la seule build installable sur un téléphone. Un nom de branche est "
     "une adresse, exactement comme l'identifiant de paquet et le domaine juste à côté : personne "
     "ne le voit, et le changer coûte une panne. `check_branche.py` le compare maintenant à la "
     "vraie branche, puisqu'un renommage cohérent partout est cohérent ET faux."),
    ("group.com.hicsuntco.runup",
     "Le groupe applicatif, seul canal par lequel le widget et la montre lisent les données de "
     "l'app. Le renommer les vide."),
    ("runup-nu.vercel.app",
     "Le domaine. Il porte les domaines associés, les liens de club `/club/`, le parrainage "
     "`/r/CODE` et `/api/coach`. Tout lien déjà partagé meurt avec lui. Décision de Charlotte, "
     "16 novembre : il reste, et se migrera à part, avec une redirection."),
    ("hukaia.github.io/RUNUP",
     "L'adresse des pages publiées, et c'est la plus dangereuse : `privacy.html` est l'adresse "
     "de confidentialité INSCRITE SUR LA FICHE APP STORE. Elle contient le nom du dépôt GitHub, "
     "donc renommer le dépôt la casse — ce qui est déjà arrivé une fois au changement de "
     "propriétaire, et que `Liens.swift` raconte en entier."),
    ("runup://",
     "Le schéma d'URL. `runup://live` est dans les widgets déjà posés sur des écrans "
     "d'accueil. (Le retour de Strava ne l'utilise plus : depuis le 20 décembre 2026, "
     "l'application Strava de Haizo revient sur `haizo://runup-nu.vercel.app/strava`.)"),
    ("X-RunUp-Session-Renewed",
     "Un en-tête HTTP partagé avec le serveur. Le renommer des DEUX côtés passerait les gardes, "
     "et casserait quand même : l'app se livre en jours par TestFlight quand le serveur se "
     "déploie en minutes, et toute app encore installée perdrait le renouvellement de session "
     "pendant cette fenêtre."),
    ("RUNUP_APP_SECRET",
     "Une variable d'environnement du projet Vercel, et la suivante aussi. Elles vivent dans le "
     "tableau de bord, pas dans le dépôt : les renommer ici sans les renommer là-bas fait "
     "échouer `requireEnv` et coupe le serveur net."),
    ("RUNUP_SESSION_SECRET",
     "La clé qui signe les sessions, dans le tableau de bord Vercel. La renommer ici seulement "
     "fait échouer `requireEnv` au premier appel, et plus personne ne se connecte."),
    ("RUNUP_ADMIN_EMAILS",
     "La liste des comptes de la maison, dans le tableau de bord Vercel. Elle est citée telle "
     "quelle dans deux phrases de l'app, qui expliquent où aller la créer : la renommer rendrait "
     "ces phrases fausses en plus de couper l'accès."),
    ('"runup."',
     "LE PRÉFIXE DES NOTIFICATIONS POSÉES AVANT LE 16 NOVEMBRE, épelé une seule fois, dans "
     "`NotificationService.prefixeDeLAncienNom`. Le bilan du dimanche y était posé répété chaque "
     "semaine ; le renommage a changé l'identifiant sans retirer l'ancien, et il sonnait en double "
     "le 27 décembre. On ne le retire qu'en le nommant : c'est une adresse sur le téléphone, pas "
     "un mot qu'on lit. Entre guillemets, pour ne tolérer que la chaîne elle-même."),
    ("vercel.com/hic-sunt/runup",
     "L'adresse du projet dans le tableau de bord Vercel, citée en commentaire pour qu'on la "
     "retrouve. Elle désigne un projet existant ; elle ne se décrète pas."),
]

ANCIEN = re.compile(r"runup", re.IGNORECASE)
#: Les capitales ne servent qu'au logo. Partout ailleurs, Haizo est un mot dans une phrase.
CAPITALES = re.compile(r"\bHAIZO\b")
#: Où les capitales ont encore leur place.
#:
#: LA LISTE A FONDU LE 16 NOVEMBRE, et c'est le bon sens de l'histoire. Elle portait les quatre
#: écrans qui composaient le nom en capitales dans la fonte de l'interface ; ils posent
#: maintenant le mot DESSINÉ du kit, en minuscules, et n'ont plus de capitales à justifier.
#: Elle a fondu une deuxième fois le même jour : les cartons d'ouverture et de fin du film
#: gravaient le nom à 220 points dans une TROISIÈME fonte, Bricolage Grotesque Condensed. Ils
#: posent maintenant la même forme que l'app. Il ne reste qu'une adresse de test — et les deux
#: fichiers de ce contrôle, qui doivent épeler ce qu'ils jugent.
PORTEURS_DU_LOGO = {
    "ci_scripts/check_marque.py",
    "ci_scripts/test_marque.py",
    "HaizoTests/ContactMatcherTests.swift",
}


def ignores_par_git(racine, chemins):
    """Ce que git ignore, parmi ces chemins. Vide si git ne répond pas.

    POURQUOI CE DÉTOUR. Le 16 novembre, TestFlight a refusé sur trois lignes de
    `Haizo.xcodeproj/project.pbxproj` — un fichier que XcodeGen FABRIQUE au début du workflow et
    que `.gitignore` écarte. Il n'existe pas en local. Ce contrôle lisait donc un ensemble de
    fichiers EN LOCAL et un autre EN CI, sans que rien ne le dise : la barrière passait, la chaîne
    refusait, et la différence n'était écrite nulle part.

    Le groupe qu'il nommait, « RUNUP », est le nom du DÉPÔT — que Charlotte a gardé, au même titre
    que `hukaia.github.io/RUNUP` juste au-dessus. Ce n'était pas un reste de marque dans le code :
    c'était le garde qui jugeait une sortie de build.

    Un contrôle qui dit ce que le DÉPÔT raconte doit lire ce que le dépôt CONTIENT. Git sait
    exactement ce que c'est, et il le sait des deux côtés — c'est ce qui rend local et CI d'accord
    par construction, au lieu de l'être par chance.
    """
    if not chemins:
        return set()
    try:
        sortie = subprocess.run(
            ["git", "check-ignore", "--stdin"], cwd=racine, text=True, timeout=30,
            input="\n".join(str(c) for c in chemins), capture_output=True)
    except (OSError, subprocess.SubprocessError):
        return set()
    # Code 0 : au moins un chemin ignoré. 1 : aucun. Autre : git n'a pas pu répondre.
    if sortie.returncode not in (0, 1):
        return set()
    return {ligne.strip() for ligne in sortie.stdout.splitlines() if ligne.strip()}


def fichiers(racine=RACINE):
    candidats = []
    for p in sorted(racine.rglob("*")):
        if not p.is_file() or set(p.relative_to(racine).parts) & IGNORES:
            continue
        if p.suffix in EXTENSIONS or p.name in NOMS_EN_PLUS:
            candidats.append(p)
    ignores = ignores_par_git(racine, [c.relative_to(racine) for c in candidats])
    for p in candidats:
        if str(p.relative_to(racine)) not in ignores:
            yield p


def restes(texte: str) -> list:
    """Les occurrences de l'ancien nom qu'aucune tolérance n'explique, avec leur ligne."""
    masque = texte
    for mot, _ in sorted(TOLERES, key=lambda t: -len(t[0])):
        masque = masque.replace(mot, " " * len(mot))
    return [(i, ligne.strip()[:120])
            for i, ligne in enumerate(masque.splitlines(), start=1)
            if ANCIEN.search(ligne)]


def graphies(texte: str) -> list:
    """Les HAIZO en capitales. Elles n'ont leur place que dans le logo."""
    return [(i, ligne.strip()[:120])
            for i, ligne in enumerate(texte.splitlines(), start=1)
            if CAPITALES.search(ligne)]


#: Les deux seuls fichiers qui ont le droit d'épeler l'ancien nom hors tolérance : ce contrôle,
#: et ses cas.
#:
#: Ils doivent l'écrire pour le chercher — dans la recherche, dans les raisons qui expliquent
#: pourquoi tel identifiant le garde, et dans les cas qui prouvent qu'il est bien refusé.
#: L'alternative serait de fabriquer le motif par morceaux pour que le mot n'apparaisse jamais ;
#: ce serait un garde que personne ne peut relire, et des cas qui ne montrent pas ce qu'ils
#: éprouvent. Deux exemptions, nommées, pour les deux fichiers dont c'est le sujet.
#:
#: Elles ne portent QUE sur l'ancien nom. Les capitales de « HAIZO » y restent jugées comme
#: partout ailleurs — d'où leur présence dans `PORTEURS_DU_LOGO`, qui est une autre liste.
SUR_LE_SUJET = {"ci_scripts/check_marque.py", "ci_scripts/test_marque.py"}

#: Les journaux gardent l'ancien nom, et c'est leur travail.
#:
#: Ils racontent ce qui a été fait — « RunUp devient Haizo », « le remplacement a transformé
#: TEST@RUNUP.APP en TEST@Haizo.APP ». Un journal qui ne peut pas nommer ce qui a changé ne
#: raconte rien, et un garde qui l'y oblige réécrit l'histoire à chaque renommage.
#:
#: La liste est IMPORTÉE de `check_liens.py`, qui tient exactement la même exception pour les
#: anciennes adresses et pour la même raison. Deux copies de cette liste, et l'une des deux
#: serait fausse le jour où un journal s'ajoute : c'est précisément le défaut que tout ce
#: chantier a passé la matinée à corriger ailleurs.


#: Le dessin du mot, et le seul exemplaire qui existe.
MOT = "Haizo/Resources/Assets.xcassets/haizo-mot.imageset"


def le_mot(racine=RACINE) -> list:
    """Le fichier du mot est là, et il se rendra comme on croit qu'il se rend.

    # DEUX PANNES SILENCIEUSES, ET ELLES NE SE RESSEMBLENT PAS

    LA PREMIÈRE EST BRUYANTE MAIS TARDIVE. `montage.py` ouvre ce fichier pour graver les cartons
    du film. S'il n'est plus là, la campagne photographie trente-neuf écrans puis meurt à
    l'étape de composition — c'est exactement ce qui est arrivé le 15 novembre avec une police,
    pour quarante-cinq minutes perdues et une ligne à corriger.

    LA SECONDE NE FAIT AUCUN BRUIT. L'image est déclarée `template` : elle ne porte que sa
    forme, et prend le style qu'on lui donne. C'est ce qui permet à la carte de partage de la
    remplir d'un DÉGRADÉ. Si quelqu'un repasse l'intention à `original`, `foregroundStyle` cesse
    de s'appliquer et le mot devient un bloc blanc sur la carte — sans erreur, sans
    avertissement, et sans que la construction bronche.
    """
    import json
    plaintes = []
    dossier = racine / MOT
    contents = dossier / "Contents.json"
    if not contents.is_file():
        return [f"{MOT}/Contents.json est introuvable : le mot de la marque n'a plus de "
                f"déclaration, et `Image(\"haizo-mot\")` rendra du vide."]
    d = json.loads(contents.read_text(encoding="utf-8"))
    noms = [i.get("filename") for i in d.get("images", []) if i.get("filename")]
    if not noms:
        plaintes.append(f"{MOT}/Contents.json ne nomme aucun fichier.")
    for nom in noms:
        if not (dossier / nom).is_file():
            plaintes.append(f"{MOT}/{nom} est déclaré mais absent.")
    intention = (d.get("properties") or {}).get("template-rendering-intent")
    if intention != "template":
        plaintes.append(
            f"{MOT} : l'intention de rendu vaut « {intention} » et non « template ». Le mot "
            f"cesserait alors de prendre le style qu'on lui donne — et la carte de partage, qui "
            f"le remplit d'un dégradé, afficherait un bloc blanc sans que rien ne le signale.")

    # Et le chemin que les scripts ouvrent doit être celui-là.
    montage = (racine / "ci_scripts" / "montage.py")
    if montage.is_file():
        texte = montage.read_text(encoding="utf-8")
        for ligne in texte.splitlines():
            if "haizo-mot.png" in ligne and "=" in ligne and not ligne.strip().startswith("#"):
                chemin = ligne.split('"')[1] if '"' in ligne else ""
                if chemin and not (racine / chemin).is_file():
                    plaintes.append(
                        f"ci_scripts/montage.py ouvre « {chemin} », qui n'existe pas. La "
                        f"campagne photographierait tout avant de mourir à la composition.")
    return plaintes


def noms(racine=RACINE) -> list:
    """Les endroits qui portent encore l'ancien nom, ou qui crient le nouveau.

    SÉPARÉE DE `le_mot` À DESSEIN. Les deux règles de ce contrôle n'ont ni le même objet ni la
    même portée : celle-ci relit TOUT le dépôt, l'autre inspecte UN imageset. Les mêler dans
    `main` a fait échouer d'un coup les dix cas qui n'éprouvaient que les noms, parce qu'un dépôt
    fabriqué pour un cas ne contient évidemment pas le catalogue de l'app. Un contrôle qui ne
    peut plus être éprouvé par morceaux finit éprouvé par aucun.
    """
    plaintes = []
    for p in fichiers(racine):
        try:
            texte = p.read_text(encoding="utf-8")
        except (UnicodeDecodeError, OSError):
            continue
        nom = p.relative_to(racine).as_posix()
        if nom not in SUR_LE_SUJET and p.name not in JOURNAUX:
            for ligne, extrait in restes(texte):
                plaintes.append(f"{nom}:{ligne} — l'ancien nom subsiste : {extrait}")
        if nom not in PORTEURS_DU_LOGO and p.name not in JOURNAUX:
            for ligne, extrait in graphies(texte):
                plaintes.append(
                    f"{nom}:{ligne} — « HAIZO » en capitales hors du logo. Dans une phrase, "
                    f"c'est « Haizo » : {extrait}")

    return plaintes


def main(racine=RACINE) -> int:
    plaintes = le_mot(racine) + noms(racine)
    if plaintes:
        for plainte in plaintes:
            print(f"::error::{plainte}", file=sys.stderr)
        print("::error::L'app s'appelle Haizo. Ce qui garde l'ancien nom est dans la liste "
              "fermée de ci_scripts/check_marque.py, avec une raison par entrée — ce sont des "
              "identifiants qu'une personne ne voit jamais et dont le renommage coûte une "
              "panne. Tout le reste se lit, et doit dire Haizo.", file=sys.stderr)
        return 1

    print(f"Marque : l'ancien nom ne subsiste que dans {len(TOLERES)} identifiants, "
          f"chacun avec sa raison. Le logo porte les capitales, les phrases non.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
