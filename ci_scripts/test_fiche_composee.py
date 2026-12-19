#!/usr/bin/env python3
"""Les cas de `check_fiche_composee.py` : chaque faute qu'il prétend attraper, cassée exprès.

Un contrôle qui ne rougit pas quand on casse la fiche ne vaut rien. Chaque cas part de la vraie
fiche, y introduit UNE faute, et exige qu'elle soit nommée. Le TÉMOIN, la fiche intacte, doit
passer : sans lui, un contrôle qui refuse tout passerait tous les cas.
"""
import copy
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import check_fiche_composee as c  # noqa: E402

FICHE = json.loads(c.FICHE.read_text(encoding="utf-8"))
PRISES = c.captures_prises(c.TEST.read_text(encoding="utf-8"))


def casse(modifier):
    fiche = copy.deepcopy(FICHE)
    modifier(fiche)
    return c.verifier(fiche, PRISES)


def premier_appel(f):
    return next(cadre for cadre in f["cadres"] if cadre.get("appels"))


CAS = [
    ("une langue qui manque", lambda f: f["cadres"][1]["titre"].pop("es"), "manque en es"),
    ("un texte vide", lambda f: f["cadres"][2]["sous"].update(en="  "), "manque en en"),
    ("un tiret cadratin", lambda f: f["cadres"][0]["sous"].update(fr="Ta sortie — ton affiche"), "cadratin"),
    ("un <em> ouvert", lambda f: f["cadres"][3]["titre"].update(fr="Ta course <em>se dessine"), "<em>"),
    ("un texte non localisé", lambda f: f["cadres"][4].update(sourcil="Le plan"), "par langue"),
    ("une capture que le test ne prend pas", lambda f: f["cadres"][5].update(ecran="recapitulatif"), "CapturesUITests"),
    ("une affiche d'une capture inconnue", lambda f: f["cadres"][0]["affiches"][0].update(ecran="mur"), "CapturesUITests"),
    ("un cadrage qui déborde", lambda f: premier_appel(f)["appels"][0].update(crop=[0.5, 0.2, 0.6, 0.1]), "hors de la capture"),
    ("un cadrage par langue qui déborde",
     lambda f: premier_appel(f)["appels"][0].update(crop={"fr": [0, 0, 1, 1], "en": [0, 0.95, 1, 0.1], "es": [0, 0, 1, 1]}),
     "hors de la capture"),
    ("trop d'images", lambda f: f["cadres"].extend(copy.deepcopy(f["cadres"][:3])), "de 3 à 10"),
    ("une image sans capture", lambda f: f["cadres"][2].pop("ecran"), "aucune capture"),
]


def main() -> int:
    echecs = 0
    temoin = c.verifier(copy.deepcopy(FICHE), PRISES)
    if temoin:
        print("ÉCHEC témoin : la vraie fiche est refusée :", temoin)
        echecs += 1
    for nom, modifier, attendu in CAS:
        fautes = casse(modifier)
        if not any(attendu in faute for faute in fautes):
            print(f"ÉCHEC « {nom} » : attendu « {attendu} », obtenu {fautes}")
            echecs += 1
    if echecs:
        return 1
    print(f"check_fiche_composee : {len(CAS)} cas et le témoin passent.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
