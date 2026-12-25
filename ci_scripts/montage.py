#!/usr/bin/env python3
"""Monte l'aperçu App Store : la fiche, mais animée.

    Entrée  : un enregistrement du simulateur, et une liste de plans
    Sortie  : un .mp4 de 886 × 1920, 30 i/s, H.264, prêt pour App Store Connect

    python3 ci_scripts/montage.py --entree brut.mov --sortie apercu.mp4 --plans plans.json

# POURQUOI UN MONTAGE, ET PAS LA CAPTATION

La première version envoyait l'enregistrement brut, conformé au format d'Apple. Verdict :
« niveau débutant ». Il était juste. Un enregistrement d'écran n'est pas un film — c'est
quelqu'un qui tapote des onglets. Pas de rythme, pas de cadrage, pas d'emphase, et surtout rien
de la fiche : ni le fond os, ni la typographie, ni les filets. Les captures et la vidéo
racontaient deux produits différents.

Ce script fait de la vidéo ce que la fiche fait des captures, et avec les MÊMES pièces : le
même fond noir, le même halo et le même tracé roses, le même téléphone, les mêmes polices. Une
fiche qu'on fait défiler, et une vidéo qui se joue, doivent se reconnaître.

# LE STYLE DE LA FICHE DE LA 3.5 (25 décembre 2026)

Les calques étaient dessinés par Pillow avec les pièces de `screenshots.py` : fond os, filets,
petit téléphone, logo en minuscules. La fiche validée par Charlotte le 21 décembre est composée
en HTML (`appstore/composition/fiche.html`) : noir, rose, Archivo. Le film gardait l'ancienne,
juste à côté. Ses calques sont maintenant photographiés par Chromium depuis
`appstore/composition/film.html`, qui reprend les pièces de la fiche ; voir `calques`.

# COMMENT

Chaque plan est un morceau de l'enregistrement, posé dans l'écran du téléphone, entre le décor
(fond, halo, tracé, téléphone) et l'île. Les plans s'enchaînent par des coupes franches : un
fondu entre deux plans de trois secondes mange un cinquième du film pour ne rien dire.

Le titre de chaque plan entre par un glissement court. Le reste ne bouge pas : ce qui doit bouger
dans un aperçu d'app, c'est l'app.
"""
from __future__ import annotations

import argparse
import json
import pathlib
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import bascules as B  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402

RACINE = pathlib.Path(__file__).resolve().parent.parent
LARGEUR, HAUTEUR = 886, 1920
IPS = 30
DEBIT = "11M"
SECONDES_MIN, SECONDES_MAX = 15, 30

# LE TÉLÉPHONE DU FILM, et c'est la seule définition de sa géométrie.
#
# `film.html` le dessine avec ces nombres (ils lui sont passés), et `plan_video` pose la vidéo
# exactement dans son écran. Deux définitions finiraient par diverger, et la vidéo tomberait à
# côté de son trou.
#
# Le même téléphone que la fiche (1010 px de large), réduit pour tenir EN ENTIER sous le titre :
# dans un film, la barre d'onglets doit rester visible, on y voit l'app changer d'écran. L'écran
# a exactement les proportions d'une capture (1320 × 2868), pour que la vidéo n'y soit pas
# déformée.
CANVAS = (1290, 2796)
TEL_W, TEL_Y = 900, 760
_K = TEL_W / 1010
_CADRE, _DALLE = round(13 * _K), round(20 * _K)
_ECRAN_W = TEL_W - 2 * (_CADRE + _DALLE)
ECRAN_WH = (_ECRAN_W, round(_ECRAN_W * 2868 / 1320))
TEL_X = (CANVAS[0] - TEL_W) // 2
ECRAN_XY = (TEL_X + _CADRE + _DALLE, TEL_Y + _CADRE + _DALLE)
RAYON_ECRAN = round(131 * _K)
GEO = {
    "telX": TEL_X, "telY": TEL_Y, "telW": TEL_W,
    "telH": ECRAN_WH[1] + 2 * (_CADRE + _DALLE), "telR": round(162 * _K),
    "dalleX": _CADRE, "dalleY": _CADRE,
    "dalleW": ECRAN_WH[0] + 2 * _DALLE, "dalleH": ECRAN_WH[1] + 2 * _DALLE,
    "dalleR": round(150 * _K),
    "x": ECRAN_XY[0], "y": ECRAN_XY[1], "w": ECRAN_WH[0], "h": ECRAN_WH[1], "r": RAYON_ECRAN,
    "ileW": round(ECRAN_WH[0] * 0.29), "ileH": round(84 * _K),
    "ileX": ECRAN_XY[0] + (ECRAN_WH[0] - round(ECRAN_WH[0] * 0.29)) // 2,
    "ileY": ECRAN_XY[1] + round(36 * _K),
}
#: Le noir de la fiche, pour les marges qu'Apple laisserait autour du film.
NOIR_DE_LA_FICHE = "0x0B0B0C"
FILM_JS = RACINE / "appstore" / "composition" / "film.js"


def calques(commandes: list[dict]) -> None:
    """Photographie des calques de `film.html` (un seul lancement de Chromium par appel).

    Chaque commande : `calque` (« decor », « ile », « titre » ou « carte »), `sortie`, et ce que
    le calque écrit. Les calques sont TOUJOURS redessinés, jamais repris d'un fichier déjà là :
    voir `plaque`.
    """
    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8") as f:
        json.dump({"geo": GEO, "calques": [{**c, "sortie": str(c["sortie"])} for c in commandes]},
                  f, ensure_ascii=False)
    try:
        subprocess.run(["node", str(FILM_JS), f.name], check=True)
    finally:
        pathlib.Path(f.name).unlink(missing_ok=True)


def masque_ecran() -> Image.Image:
    """La forme de l'écran : un rectangle aux coins arrondis, blanc dedans, noir dehors.

    UNE SEULE FORME POUR LE TROU DU TÉLÉPHONE ET POUR LA VIDÉO, et c'est la correction du 24
    novembre : la vidéo passait en rectangle sous un téléphone arrondi, et ses quatre angles
    dépassaient à chaque coin, dans les trois films.
    """
    masque = Image.new("L", ECRAN_WH, 0)
    ImageDraw.Draw(masque).rounded_rectangle((0, 0, ECRAN_WH[0] - 1, ECRAN_WH[1] - 1),
                                             radius=RAYON_ECRAN, fill=255)
    return masque


def plaque(titre: str, sous: str, rang: int, total: int, bandeau: str,
           dossier: pathlib.Path) -> tuple[pathlib.Path, pathlib.Path, pathlib.Path]:
    """Les trois calques d'un plan : le décor (téléphone compris), l'île, le titre.

    # RIEN N'EST REPRIS D'UN FICHIER DÉJÀ LÀ, ET C'EST LA CORRECTION DU 24 NOVEMBRE.

    Chaque calque n'était dessiné que si son fichier manquait. Or le workflow montait les trois
    langues dans le même dossier de travail, le français d'abord : les films anglais et espagnol
    reprenaient les titres que le français avait laissés. Un calque coûte une fraction de seconde
    à dessiner ; il n'y avait rien à économiser, seulement de quoi se tromper de langue.

    `total` et `bandeau` ne servent plus : le film de la 3.5 n'a ni numéro ni ligne courante,
    comme la fiche. Ils restent dans la signature pour les appelants.
    """
    dossier.mkdir(parents=True, exist_ok=True)
    f, c, tt = dossier / f"fond-{rang}.png", dossier / "ile.png", dossier / f"titre-{rang}.png"
    calques([{"calque": "decor", "sortie": f}, {"calque": "ile", "sortie": c},
             {"calque": "titre", "sortie": tt, "titre": titre, "sous": sous}])
    masque_ecran().save(dossier / "masque-ecran.png")
    return f, c, tt


#: Le mot de la marque, dessiné. Lu dans les ressources de l'app par `film.html` : un seul fichier
#: porte la forme, et `check_marque.py` vérifie qu'il existe toujours là où on le cherche.
MARQUE = "Haizo/Resources/Assets.xcassets/haizo-mot.imageset/haizo-mot.png"
#: La marque sur les cartes : 170 px de haut, ses proportions (695 × 222) pour la largeur.
MARQUE_H = 170


def carte_titre(dossier: pathlib.Path, bandeau: str, mot: str, sous: str,
                role: str) -> pathlib.Path:
    """L'image d'ouverture ou de fin : le décor de la fiche, la marque dessinée au centre.

    Une seconde et demie à chaque bout : Apple demande qu'un aperçu soit d'abord du contenu
    capturé dans l'app. NOMMÉE PAR SON RÔLE, et toujours redessinée : le film s'est terminé un
    jour sur sa carte d'ouverture, retrouvée déjà là sous le même nom.
    """
    f = dossier / f"carte-{role}.png"
    largeur = round(MARQUE_H * 695 / 222)
    calques([{"calque": "carte", "sortie": f, "sous": sous,
              "marqueW": largeur, "marqueH": MARQUE_H}])
    with Image.open(f) as im:
        im.convert("RGB").save(f)
    return f


# L'ENTRÉE DU TITRE. Quarante pixels de montée, un tiers de seconde, et une opacité qui suit.
ENTREE_DUREE = 0.34
ENTREE_MONTEE = 40


def plan_video(entree: pathlib.Path, debut: float, duree: float,
               fond_png: pathlib.Path, chassis_png: pathlib.Path, titre_png: pathlib.Path,
               sortie: pathlib.Path) -> None:
    """Un plan : l'enregistrement dans l'écran, entre le décor et l'île, titre par-dessus."""
    d, h = ENTREE_DUREE, ENTREE_MONTEE
    # `fps` AVANT `trim`, ET C'EST LE DÉFAUT QUI A FAIT UN FILM TROP COURT.
    #
    # `simctl recordVideo` écrit en cadence VARIABLE : quand l'écran ne bouge pas, il n'émet
    # presque aucune image. Un plan fixe de deux secondes ne contenait donc qu'une poignée
    # d'images, et `trim` en rendait un peu plus d'une seconde — tandis que les plans où l'on
    # défile, eux, sortaient entiers. La version française est descendue à 12,8 s, sous le
    # plancher de quinze d'Apple.
    #
    # Remis en cadence fixe AVANT la découpe, les périodes immobiles retrouvent leurs images et
    # une seconde de source fait une seconde de film.
    filtre = (
        f"[0:v]fps={IPS},trim=start={debut}:duration={duree},setpts=PTS-STARTPTS,"
        f"scale={ECRAN_WH[0]}:{ECRAN_WH[1]},format=rgba[brut];"
        # Les coins de la vidéo sont arrondis comme le trou du châssis : voir `masque_ecran`.
        f"[4:v]loop=loop=-1:size=1:start=0,setpts=N/{IPS}/TB,format=gray[forme];"
        f"[brut][forme]alphamerge[ecran];"
        f"[1:v]loop=loop=-1:size=1:start=0,setpts=N/{IPS}/TB[bg];"
        f"[bg][ecran]overlay={ECRAN_XY[0]}:{ECRAN_XY[1]}:shortest=1[pose];"
        f"[2:v]loop=loop=-1:size=1:start=0,setpts=N/{IPS}/TB,format=rgba[ch];"
        f"[pose][ch]overlay=0:0:shortest=1[avecapp];"
        # Le titre monte et se révèle. `fade` agit sur l'alpha du calque, pas sur l'image dessous.
        f"[3:v]loop=loop=-1:size=1:start=0,setpts=N/{IPS}/TB,"
        f"format=rgba,fade=t=in:st=0:d={d}:alpha=1[titre];"
        f"[avecapp][titre]overlay=0:'if(lt(t,{d}), {h}*(1-t/{d}), 0)':shortest=1,"
        f"fps={IPS}[v]"
    )
    subprocess.run(
        ["ffmpeg", "-y", "-v", "error",
         "-i", str(entree), "-i", str(fond_png), "-i", str(chassis_png), "-i", str(titre_png),
         "-i", str(chassis_png.parent / "masque-ecran.png"),
         "-filter_complex", filtre, "-map", "[v]",
         "-t", f"{duree}", "-c:v", "libx264", "-crf", "16", "-pix_fmt", "yuv420p",
         str(sortie)], check=True)


#: Au-delà de cet écart, l'écran du plan ne ressemble à AUCUNE capture, même à la plus proche.
#: Un plan posé sur son écran rend 3 dans les campagnes (0,9 sur un enregistrement fabriqué) ; le
#: plus proche des autres écrans, 45 et plus. Sans ce plafond, l'écran d'accueil du simulateur
#: — sur lequel le film espagnol du 24 novembre finissait — passait pour « le plus proche de
#: l'accueil », à 108.
ECART_MAXIMUM = 20.0


def ecran_monte(morceau: pathlib.Path, duree: float, sortie: pathlib.Path) -> Image.Image:
    """Ce que l'écran du téléphone montre au milieu d'un plan MONTÉ, prêt à être comparé.

    Le même rognage que `bascules.py` (le haut de l'écran, au-dessus de la barre d'onglets), pris
    dans le morceau tel qu'il partira dans le film : derrière le châssis, à sa place.
    """
    sortie.unlink(missing_ok=True)
    x, y = ECRAN_XY
    largeur, hauteur = ECRAN_WH
    subprocess.run(
        ["ffmpeg", "-y", "-v", "error", "-ss", f"{duree / 2:.3f}", "-i", str(morceau),
         "-frames:v", "1",
         "-vf", f"crop={largeur}:{int(hauteur * B.HAUT_UTILE)}:{x}:{y},scale=258:-2,format=gray",
         str(sortie)], check=True)
    with Image.open(sortie) as im:
        return im.convert("L").copy()


def verifier_le_plan(nom: str, morceau: pathlib.Path, duree: float, temoins: pathlib.Path,
                     travail: pathlib.Path) -> str | None:
    """Le plan monté montre-t-il l'écran que son titre annonce ? Rend la plainte, ou rien.

    # POURQUOI LE MONTAGE SE RELIT

    `bascules.py` vérifie le découpage sur l'enregistrement, AVANT le montage. Le 24 novembre
    2026 il a validé l'espagnol — huit bascules sur huit — et le film monté sur ce même découpage
    posait « Tu día, en una pantalla » sur le Coach, puis chaque titre sur l'écran suivant, et
    finissait sur l'écran d'accueil du simulateur. La campagne était verte.

    Les deux outils ne lisaient pas l'enregistrement de la même façon, et un contrôle fait sur
    autre chose que ce qui sort ne contrôle pas ce qui sort. Celui-ci regarde le morceau qui
    part dans le film.
    """
    vise = B.ecran_vise(nom)
    image = ecran_monte(morceau, duree, travail / f"vu-{nom}.png")
    references = B.temoins(temoins, image)
    if vise not in references:
        return None
    classement = B.le_plus_proche(image, references)
    proche, ecart = classement[0]
    if proche == vise and ecart <= ECART_MAXIMUM:
        print(f"           écran « {vise} » sous son titre (écart {ecart:.1f})")
        return None
    if proche == vise:
        return (f"le plan « {nom} » ne montre aucun écran de l'app : le plus proche est "
                f"« {vise} », à {ecart:.1f} (plafond {ECART_MAXIMUM:.0f}) — image gardée : "
                f"{travail / f'vu-{nom}.png'}")
    return (f"le plan « {nom} » montre « {proche} » (écart {ecart:.1f}) et non « {vise} » "
            f"({dict(classement)[vise]:.1f}) — image gardée : {travail / f'vu-{nom}.png'}")


# ── LE DÉCALAGE, RELU DANS LA LECTURE DU MONTAGE ────────────────────────────────────────────────
#
# `bascules.py` cherche le décalage en demandant à ffmpeg « la première image après tel
# instant ». Le montage, lui, déroule l'enregistrement à trente images par seconde et coupe dans
# ce déroulé (`fps` puis `trim`, voir `plan_video`). Sur un enregistrement à cadence variable,
# ces deux lectures ne désignent pas toujours le même endroit : le 24 novembre 2026, sur
# l'espagnol, elles étaient à sept secondes l'une de l'autre. Le contrôle a validé huit bascules
# sur huit ; le film posait chaque titre sur l'écran suivant.
#
# On ne sait pas encore dire POURQUOI ces sept secondes (l'enregistrement fautif n'était pas
# gardé ; il l'est désormais quand un film échoue). On sait en revanche comment ne plus en
# dépendre : le montage vérifie le décalage qu'on lui donne DANS SA PROPRE LECTURE, et le
# recherche s'il ne tient pas.

#: De part et d'autre de chaque plan, l'instant où l'écran doit DÉJÀ et ENCORE être le bon. Le
#: test appuie 0,6 s avant le début du plan et le fondu dure 0,22 s : à 0,15 s du début, l'écran
#: est posé depuis un quart de seconde.
MARGE_DU_PLAN = 0.15
#: Aux BORDS d'un plan, l'écran peut encore s'installer (une courbe qui se trace, un chiffre qui
#: monte) : on y demande seulement qu'il soit reconnu, sans être plus loin de sa capture qu'un
#: AUTRE écran ne le serait (45 et plus, mesuré). Au MILIEU, il doit être posé : `ECART_MAXIMUM`.
ECART_AUX_BORDS = 40.0
#: Le pas auquel chercher le décalage, dans tout l'enregistrement.
#:
#: # TOUT L'ENREGISTREMENT, ET PLUS DIX SECONDES AUTOUR DE L'HEURE ANNONCÉE (25 décembre 2026)
#:
#: Le film espagnol de la campagne 306 n'a pas été monté : « aucun décalage, à 10 s près de
#: 34,98 s ». Relu image par image, le bon décalage était 21,6 s, treize secondes plus tôt.
#: L'enregistrement de `simctl` est à cadence variable : il n'écrit une image que quand l'écran
#: bouge, et sa première image, son zéro, peut arriver bien après la ligne « Recording started »
#: qu'on horodate. L'heure annoncée n'est donc qu'un point de départ, et la fenêtre de dix
#: secondes supposait une précision que cette horloge n'a pas.
#:
#: Le contenu, lui, ne se trompe pas : sur les 80 secondes de cette prise, UNE seule plage de
#: décalages (21,25 à 22 s) met chaque plan sur son écran, à ses deux bords et en son milieu. La
#: passe à blanc montre les mêmes écrans dans un autre ordre et à d'autres intervalles ; elle ne
#: tient pour aucun décalage. Chercher partout ne fabrique donc pas de faux accord, et entre
#: deux plages, s'il y en avait, c'est la plus proche de l'heure annoncée qui gagne.
PAS_DE_RECHERCHE = 0.25


def derouler(entree: pathlib.Path, travail: pathlib.Path) -> dict[int, pathlib.Path]:
    """L'enregistrement déroulé à trente images par seconde, en petit et en gris.

    LE MÊME `fps` QUE `plan_video`, et c'est tout l'intérêt : une image numéro N est ici ce que
    `trim=start=N/30` rendra là-bas. Les fichiers portent leur numéro d'image (`-frame_pts`), donc
    aucune recherche dans un conteneur n'intervient entre « tel instant » et « telle image ».
    """
    dossier = travail / "deroule"
    shutil.rmtree(dossier, ignore_errors=True)
    dossier.mkdir(parents=True)
    subprocess.run(
        ["ffmpeg", "-y", "-v", "error", "-i", str(entree), "-an",
         "-vf", f"fps={IPS},crop=in_w:in_h*{B.HAUT_UTILE}:0:0,scale=258:-2,format=gray",
         "-frame_pts", "1", str(dossier / "%06d.png")], check=True)
    return {int(f.stem): f for f in dossier.glob("*.png")}


def _ecran_a(images: dict[int, pathlib.Path], seconde: float) -> Image.Image | None:
    chemin = images.get(round(seconde * IPS))
    if chemin is None:
        return None
    with Image.open(chemin) as im:
        return im.convert("L").copy()


def tient(plans: list[dict], decalage: float, images: dict[int, pathlib.Path],
          references: dict[str, Image.Image]) -> bool:
    """Chaque plan qui a une capture montre-t-il son écran, du début à la fin, à ce décalage ?"""
    juges = 0
    for p in plans:
        vise = B.ecran_vise(p["nom"])
        if vise not in references:
            continue
        regards = ((p["debut"] + MARGE_DU_PLAN, ECART_AUX_BORDS),
                   ((p["debut"] + p["fin"]) / 2, ECART_MAXIMUM),
                   (p["fin"] - MARGE_DU_PLAN, ECART_AUX_BORDS))
        for instant, plafond in regards:
            image = _ecran_a(images, instant + decalage)
            if image is None:
                return False
            proche, ecart = B.le_plus_proche(image, references)[0]
            if proche != vise or ecart > plafond:
                return False
        juges += 1
    return juges > 0


def decalage_juste(plans: list[dict], decalage: float, images: dict[int, pathlib.Path],
                   references: dict[str, Image.Image]) -> float | None:
    """Le décalage reçu s'il tient ; sinon le milieu de la plage qui tient, la plus proche.

    Cherché dans TOUT l'enregistrement (voir `PAS_DE_RECHERCHE`). Rend `None` quand aucun
    décalage ne met tous les plans sur leur écran : il n'y a alors pas de film à monter, et
    c'est au montage de le dire.
    """
    if tient(plans, decalage, images, references):
        return decalage
    # De zéro jusqu'au dernier décalage qui laisse encore le dernier plan dans l'enregistrement.
    duree = (max(images) + 1) / IPS if images else 0.0
    fin = max((p["fin"] for p in plans), default=0.0)
    premier = -int(decalage // PAS_DE_RECHERCHE)
    dernier = int((duree - fin - decalage) // PAS_DE_RECHERCHE)
    bons = [k for k in range(premier, dernier + 1)
            if tient(plans, decalage + k * PAS_DE_RECHERCHE, images, references)]
    if not bons:
        return None
    # Les plages de décalages CONSÉCUTIFS qui tiennent ; on garde la plus proche du décalage
    # reçu, et son MILIEU : le bord d'une plage est un plan qui commence ou finit dans un fondu.
    plages, courante = [], [bons[0]]
    for k in bons[1:]:
        if k == courante[-1] + 1:
            courante.append(k)
        else:
            plages.append(courante); courante = [k]
    plages.append(courante)
    plage = min(plages, key=lambda pl: min(abs(k) for k in pl))
    return decalage + (plage[0] + plage[-1]) / 2 * PAS_DE_RECHERCHE


def plan_fixe(image: pathlib.Path, duree: float, sortie: pathlib.Path) -> None:
    """Une carte de titre, tenue le temps voulu."""
    subprocess.run(
        ["ffmpeg", "-y", "-v", "error", "-loop", "1", "-i", str(image),
         "-t", f"{duree}", "-r", str(IPS), "-c:v", "libx264", "-crf", "16",
         "-pix_fmt", "yuv420p", str(sortie)], check=True)


def secondes(chemin: pathlib.Path) -> float:
    """La durée RÉELLE d'un fichier, telle que ffprobe la lit."""
    return float(subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0",
         str(chemin)], capture_output=True, text=True, check=True).stdout.strip())


def assembler(morceaux: list[pathlib.Path], sortie: pathlib.Path, fond_hex: str) -> None:
    """Les plans bout à bout, puis une seule passe au format d'Apple.

    Coupes FRANCHES. Un fondu d'une demi-seconde entre deux plans de trois mange un sixième du
    film pour ne rien dire de plus, et brouille précisément l'instant où le plan change — qui est
    la seule chose qui donne du rythme.
    """
    liste = sortie.parent / "plans.txt"
    liste.write_text("".join(f"file '{m.resolve()}'\n" for m in morceaux), encoding="utf-8")
    filtre = (f"scale={LARGEUR}:{HAUTEUR}:force_original_aspect_ratio=decrease,"
              f"pad={LARGEUR}:{HAUTEUR}:(ow-iw)/2:(oh-ih)/2:color={fond_hex},fps={IPS}")
    subprocess.run(
        ["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0", "-i", str(liste),
         "-f", "lavfi", "-i", "anullsrc=channel_layout=stereo:sample_rate=48000",
         "-vf", filtre, "-c:v", "libx264", "-profile:v", "high", "-pix_fmt", "yuv420p",
         "-b:v", DEBIT, "-maxrate", DEBIT, "-bufsize", "22M",
         "-c:a", "aac", "-b:a", "256k", "-ar", "48000", "-ac", "2",
         "-movflags", "+faststart", "-shortest", str(sortie)], check=True)


def main() -> int:
    a = argparse.ArgumentParser(description="Monte l'aperçu App Store.")
    a.add_argument("--entree", type=pathlib.Path, required=True)
    a.add_argument("--sortie", type=pathlib.Path, required=True)
    a.add_argument("--plans", type=pathlib.Path, default=None,
                   help="JSON : { ouverture, fin, bandeau, plans: [{debut, duree, titre, sous, rang}] }")
    # LE DÉCOUPAGE ET LES TEXTES VIENNENT DE DEUX ENDROITS DIFFÉRENTS, ET C'EST VOULU.
    #
    # Le découpage est une mesure : le test le relève pendant qu'il tourne, parce qu'un
    # glissement lent dure ce qu'il dure. Les textes sont du contenu : ils se relisent, se
    # traduisent et se corrigent sans rien refilmer. Les mêler dans un seul fichier obligerait à
    # refaire une prise pour changer une virgule.
    a.add_argument("--temps", type=pathlib.Path, default=None,
                   help="Le découpage relevé par le test (temps.json)")
    a.add_argument("--textes", type=pathlib.Path, default=None,
                   help="Les titres, par langue (appstore/apercu.json)")
    a.add_argument("--langue", default="fr-FR")
    a.add_argument("--bandeau", default="")
    # Le décalage entre le début de l'ENREGISTREMENT et le début de la PRISE. La caméra tourne
    # pendant l'installation et le lancement de l'app ; les temps relevés par le test, eux,
    # comptent depuis l'instant où la prise commence. Sans ce décalage, le montage irait chercher
    # ses plans dans l'écran d'accueil du simulateur.
    #
    # ET CE DÉCALAGE SE COMPTE DEPUIS LA PREMIÈRE IMAGE ENREGISTRÉE, PAS DEPUIS L'APPEL À
    # `simctl`. Les deux sont séparés de trois secondes — le temps que la caméra démarre — et
    # pendant plusieurs exécutions le film a été coupé trois secondes trop tard : sous chaque
    # titre, l'écran du plan SUIVANT, et pour finir l'écran d'accueil du simulateur.
    #
    # Mesuré sur l'enregistrement brut, sur les huit changements d'onglet d'une prise : écart
    # constant de −3,17 s, étendue 0,7 s sur trente-cinq secondes de matière. C'est un retard au
    # démarrage, pas une dérive — une première correction l'avait pris pour une différence de
    # rythme entre les deux horloges et mettait les repères à l'échelle, ce qui déplaçait le
    # découpage dans l'autre sens. Le workflow horodate maintenant la ligne « Recording started »
    # de `simctl`, et il n'y a plus rien à corriger ici.
    a.add_argument("--decalage", type=float, default=0.0)
    a.add_argument("--travail", type=pathlib.Path, default=None)
    a.add_argument("--temoins", type=pathlib.Path, default=None,
                   help="Les captures claires de la langue : chaque plan monté leur est confronté")
    # LA COULEUR DES MARGES, s'il en reste une fois le plan mis au format d'Apple : le papier de
    # la fiche, lu dans `screenshots.py`, qui dessine déjà le décor de chaque plan.
    #
    # Elle était lue dans `Colors.swift` (« le fond de la fiche est le fond de l'app »). Ce
    # fichier est parti avec l'ancien design system le 19 novembre, et le montage plantait sur
    # son absence : la campagne 271 a passé le découpage, huit plans sur huit sur le bon écran,
    # puis s'est arrêtée ici. Et la raison ne tenait plus : la fiche est composée sur un papier
    # os, pas sur le fond de l'app.
    a.add_argument("--fond", default=NOIR_DE_LA_FICHE)
    options = a.parse_args()

    if shutil.which("ffmpeg") is None or shutil.which("ffprobe") is None:
        raise SystemExit("ffmpeg et ffprobe sont nécessaires.")
    if not options.entree.is_file():
        raise SystemExit(f"Enregistrement introuvable : {options.entree}")

    if options.plans:
        script = json.loads(options.plans.read_text(encoding="utf-8"))
    else:
        if not (options.temps and options.textes):
            raise SystemExit("Donne --plans, ou bien --temps et --textes.")
        bornes = json.loads(options.temps.read_text(encoding="utf-8"))
        textes = json.loads(options.textes.read_text(encoding="utf-8"))
        if options.langue not in textes:
            raise SystemExit(f"Langue absente de {options.textes.name} : {options.langue}")
        bloc = textes[options.langue]
        manquants = [b["nom"] for b in bornes if b["nom"] not in bloc["plans"]]
        if manquants:
            raise SystemExit(
                f"Le test a filmé des plans sans texte en {options.langue} : "
                f"{', '.join(manquants)}. Ajoute-les à {options.textes.name}.")
        if options.temoins:
            # Le dossier de travail n'est pas encore posé : la relecture a le sien, à côté.
            relecture = (options.travail or options.sortie.parent / "montage"
                         / options.sortie.stem)
            relecture.mkdir(parents=True, exist_ok=True)
            images = derouler(options.entree, relecture)
            references = B.temoins(options.temoins, next(iter(
                Image.open(f).convert("L") for f in list(images.values())[:1])))
            juste = decalage_juste(bornes, options.decalage, images, references)
            if juste is None:
                raise SystemExit(
                    f"Aucun décalage, dans tout l'enregistrement (annoncé : {options.decalage:.2f} s), "
                    f"ne met chaque plan sur son écran. Pas de film.")
            if juste != options.decalage:
                print(f"  DÉCALAGE RELU : {options.decalage:.2f} s ne tient pas dans la lecture "
                      f"du montage ; {juste:.2f} s met chaque plan sur son écran "
                      f"({juste - options.decalage:+.2f} s).")
                options.decalage = juste
            else:
                print(f"  décalage {options.decalage:.2f} s : chaque plan sur son écran, "
                      f"à ses deux bords, dans la lecture du montage.")
            shutil.rmtree(relecture / "deroule", ignore_errors=True)
        script = {
            "bandeau": options.bandeau,
            "ouverture": bloc.get("ouverture"),
            "fin": bloc.get("fin"),
            "plans": [{"debut": b["debut"] + options.decalage,
                       "duree": b["fin"] - b["debut"],
                       "rang": i, "nom": b["nom"], "titre": bloc["plans"][b["nom"]][0],
                       "sous": bloc["plans"][b["nom"]][1]}
                      for i, b in enumerate(bornes, start=1)],
        }
    # UN DOSSIER DE TRAVAIL PAR FILM. Le workflow monte les trois langues l'une après l'autre
    # dans le même dossier de sortie : un dossier commun mêlait leurs calques et leurs morceaux.
    travail = options.travail or options.sortie.parent / "montage" / options.sortie.stem
    travail.mkdir(parents=True, exist_ok=True)
    bandeau = script.get("bandeau", "")

    morceaux: list[pathlib.Path] = []
    manques: list[str] = []
    egares: list[str] = []
    duree_totale = 0.0

    ouverture = script.get("ouverture")
    if ouverture:
        img = carte_titre(travail, bandeau, ouverture["mot"], ouverture.get("sous", ""),
                          role="ouverture")
        m = travail / "00-ouverture.mp4"
        plan_fixe(img, ouverture["duree"], m)
        morceaux.append(m); duree_totale += ouverture["duree"]

    for i, p in enumerate(script["plans"], start=1):
        f, c, tt = plaque(p["titre"], p.get("sous", ""), p.get("rang", i),
                          len(script["plans"]), bandeau, travail)
        m = travail / f"{i:02d}-plan.mp4"
        plan_video(options.entree, p["debut"], p["duree"], f, c, tt, m)
        # CHAQUE PLAN EST MESURÉ, PAS SUPPOSÉ — mais le seuil a été posé trop serré.
        #
        # À deux dixièmes près, le contrôle a refusé deux montages entiers pour un DERNIER plan
        # qui rendait 1,40 s au lieu de 2,01. Or la caméra perd toujours un peu de sa fin, d'une
        # quantité qui varie d'une exécution à l'autre, et un plan final de 1,4 s au lieu de 2
        # ne se voit pas : ce qu'il fallait attraper, c'est le plan d'UNE IMAGE du premier essai,
        # pas six dixièmes de moins sur le dernier.
        #
        # Le contrôle qui compte vraiment est ailleurs, et il est plus sûr : la durée du FICHIER
        # final, mesurée après encodage, contre les bornes d'Apple. Celui-ci ne garde que les
        # cas où un plan est manifestement amputé.
        rendu = secondes(m)
        if rendu < max(0.8, p["duree"] * 0.6):
            manques.append(f"plan {i} « {p['titre']} » : {rendu:.2f} s rendues pour "
                           f"{p['duree']:.2f} s demandées")
        elif rendu < p["duree"] - 0.2:
            print(f"    (plan {i} raccourci de {p['duree'] - rendu:.2f} s — la caméra n'a pas "
                  f"couvert toute la prise)")
        morceaux.append(m); duree_totale += rendu
        print(f"  plan {i} : {p['debut']:.1f} → {p['debut'] + p['duree']:.1f} s  "
              f"({rendu:.2f} s)  « {p['titre']} »")
        if options.temoins and p.get("nom"):
            plainte = verifier_le_plan(p["nom"], m, rendu, options.temoins, travail)
            if plainte:
                egares.append(plainte)

    fin = script.get("fin")
    if fin:
        img = carte_titre(travail, bandeau, fin["mot"], fin.get("sous", ""), role="fin")
        m = travail / "99-fin.mp4"
        plan_fixe(img, fin["duree"], m)
        morceaux.append(m); duree_totale += fin["duree"]

    # UN PLAN PLUS COURT QUE DEMANDÉ EST UNE ERREUR, pas un détail de rendu. C'est par là que le
    # film est passé sous le plancher d'Apple sans que rien ne le dise.
    if manques:
        print("\nDes plans sont plus courts que l'enregistrement ne le permettait :", file=sys.stderr)
        for x in manques:
            print(f"  {x}", file=sys.stderr)
        raise SystemExit(
            "\nLa caméra n'a pas couvert toute la prise, ou le décalage est faux.")

    # UN TITRE SUR LE MAUVAIS ÉCRAN, ET IL N'Y A PAS DE FILM. Voir `verifier_le_plan`.
    if egares:
        print("\nLe film poserait des titres sur le mauvais écran :", file=sys.stderr)
        for x in egares:
            print(f"  {x}", file=sys.stderr)
        raise SystemExit("\nLe découpage ne désigne pas, dans l'enregistrement, ce qu'il croit.")

    options.sortie.parent.mkdir(parents=True, exist_ok=True)
    assembler(morceaux, options.sortie, options.fond)

    # LES DEUX BORNES D'APPLE SE VÉRIFIENT SUR LE FICHIER, PAS SUR LE PLAN.
    #
    # Elles l'étaient sur la somme des durées DEMANDÉES. Le premier montage en annonçait 17,8 et
    # en a produit 12,8 : le contrôle validait une intention. Un contrôle qui ne mesure pas ce
    # qui sort ne contrôle rien.
    duree_reelle = secondes(options.sortie)
    poids = options.sortie.stat().st_size / 1_000_000
    print(f"\n{options.sortie} — {duree_reelle:.1f} s, {poids:.1f} Mo")
    if not SECONDES_MIN <= duree_reelle <= SECONDES_MAX:
        raise SystemExit(
            f"Le montage fait {duree_reelle:.1f} s, et Apple en veut entre {SECONDES_MIN} et "
            f"{SECONDES_MAX}. Ajoute ou retire un plan, ou change leur durée.")
    if poids > 500:
        raise SystemExit("Au-delà des 500 Mo qu'Apple accepte.")
    # Les morceaux ont servi : ils pèsent autant que le film, et il y en a un jeu par langue
    # depuis que chaque film a son dossier. Les calques, eux, restent — quelques images, et la
    # preuve de ce qui a été écrit sur chaque plan.
    if options.travail is None:
        for morceau in morceaux:
            morceau.unlink(missing_ok=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
