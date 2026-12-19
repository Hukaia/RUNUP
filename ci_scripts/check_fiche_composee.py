#!/usr/bin/env python3
"""Refuse une fiche App Store composée qui partirait incomplète ou fausse.

`appstore/composition/fiche.json` décrit les huit images de la fiche : ce que chacune montre,
ses textes dans les trois langues, et les morceaux d'écran qu'elle agrandit. Trois fautes s'y
glissent sans que rien ne rougisse, parce que la composition elle-même ne plante pas :

  · UNE LANGUE QUI MANQUE. `composer.js` poserait `undefined` en titre de l'image espagnole.
    La fiche espagnole partirait avec un mot technique en grand, au-dessus du téléphone.
  · UNE CAPTURE QUE LE TEST NE PREND PAS. Un écran renommé dans `CapturesUITests` laisse la
    fiche citer un fichier qui n'existe plus : la composition s'arrête, mais seulement après
    une heure de machine. Ici, en une seconde.
  · UN CADRAGE HORS DE L'IMAGE. Une fraction au-delà de 1 agrandit du vide : un rectangle noir
    posé à côté du téléphone, avec son ombre.

Et la règle de rédaction de toute l'app : pas de tiret cadratin dans un texte montré.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FICHE = ROOT / "appstore" / "composition" / "fiche.json"
TEST = ROOT / "HaizoUITests" / "CapturesUITests.swift"
LANGUES = ("fr", "en", "es")
TEXTES = ("sourcil", "titre", "sous")


def captures_prises(source: str) -> set:
    """Les noms de fichier que le test écrit : « 1-accueil » pour une capture de la fiche
    historique, « recap » pour une capture de diagnostic. Voir `prendre(…)`."""
    noms = set()
    for appel in re.finditer(r"prendre\(rang:\s*(\d+),[^)]*?nom:\s*\"([^\"]+)\"([^)]*)\)", source, re.S):
        rang, nom, reste = appel.groups()
        noms.add(nom if "diagnostic: true" in appel.group(0) else f"{rang}-{nom}")
    return noms


def verifier(fiche: dict, prises: set) -> list:
    fautes = []
    cadres = fiche.get("cadres", [])
    if not 3 <= len(cadres) <= 10:
        fautes.append(f"{len(cadres)} images : App Store Connect en prend de 3 à 10.")
    for rang, cadre in enumerate(cadres, 1):
        nom = cadre.get("id", f"image {rang}")
        for champ in TEXTES:
            valeur = cadre.get(champ)
            if not isinstance(valeur, dict):
                fautes.append(f"{nom} : « {champ} » n'est pas donné par langue.")
                continue
            for langue in LANGUES:
                texte = valeur.get(langue, "")
                if not isinstance(texte, str) or not texte.strip():
                    fautes.append(f"{nom} : « {champ} » manque en {langue}.")
                elif "—" in texte:
                    fautes.append(f"{nom} : tiret cadratin dans « {champ} » ({langue}).")
                elif texte.count("<em>") != texte.count("</em>"):
                    fautes.append(f"{nom} : <em> mal fermé dans « {champ} » ({langue}).")
        cites = [cadre["ecran"]] if cadre.get("ecran") else []
        cites += [a.get("ecran") for a in cadre.get("affiches", [])]
        if not cites:
            fautes.append(f"{nom} : aucune capture à montrer.")
        for ecran in cites:
            if ecran not in prises:
                fautes.append(f"{nom} : « {ecran} » n'est pas une capture que CapturesUITests prend.")
        for morceau in cadre.get("affiches", []) + cadre.get("appels", []):
            crops = morceau.get("crop")
            for crop in (crops.values() if isinstance(crops, dict) else [crops]):
                if not (isinstance(crop, list) and len(crop) == 4):
                    fautes.append(f"{nom} : cadrage illisible {crop!r}.")
                    continue
                x, y, l, h = crop
                if min(x, y) < 0 or l <= 0 or h <= 0 or x + l > 1 or y + h > 1:
                    fautes.append(f"{nom} : cadrage {crop} hors de la capture.")
    return fautes


def main() -> int:
    fiche = json.loads(FICHE.read_text(encoding="utf-8"))
    fautes = verifier(fiche, captures_prises(TEST.read_text(encoding="utf-8")))
    for faute in fautes:
        print("ECHEC :", faute)
    if fautes:
        return 1
    print(f"Fiche composée : {len(fiche['cadres'])} images, trois langues, captures et cadrages valides.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
