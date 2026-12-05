#!/usr/bin/env python3
"""Le coach ne doit jamais avoir pour consigne de nier être une IA.

# POURQUOI CE CONTRÔLE EXISTE (chantier 9 du check-up, 5 décembre 2026)

Les deux consignes du coach, écrite et vocale, disaient « Tu n'es PAS un assistant ni une IA » et
« Ne dis jamais que tu es une IA ». La fiche de l'App Store promettait « un vrai coach, pas un
chatbot ». C'est contraire à la règle 5.1.2(i) de l'App Store et à l'article 50 du règlement
européen sur l'IA, et trompeur pour quelqu'un qui pose une question sur une douleur.

Le serveur préfixe désormais un socle qui dit le contraire (`lib/accesAuCoach.js`). Ce contrôle
empêche qu'une consigne de déni revienne côté app, côté serveur ou sur la fiche, par un copier-
coller d'une vieille version : il cherche les formulations, dans les trois langues.
"""
import pathlib, re, sys

RACINE = pathlib.Path(__file__).resolve().parent.parent
FICHIERS = (
    list((RACINE / "Haizo").rglob("*.swift"))
    + list((RACINE / "api").rglob("*.js"))
    + list((RACINE / "lib").rglob("*.js"))
    + [RACINE / "APP_STORE_LISTING.md"]
)

# Ce qui ferait nier, ou vendrait le contraire de la vérité.
INTERDITS = [
    r"ne dis jamais que tu es une ia",
    r"tu n'es pas (un assistant ni )?une ia",
    r"never (say|reveal|admit) (that )?you are an ai",
    r"you are not an ai",
    r"nunca digas que eres una ia",
    r"no eres una ia",
    r"pas un chatbot",
    r"not a chatbot",
    r"no un chatbot",
]


def main() -> int:
    trouves = []
    for chemin in FICHIERS:
        if not chemin.exists():
            continue
        for numero, ligne in enumerate(chemin.read_text(encoding="utf-8").splitlines(), 1):
            nue = ligne.strip()
            # Les commentaires qui RACONTENT l'ancienne consigne ne la donnent pas.
            if nue.startswith(("//", "///", "#", "*")):
                continue
            bas = ligne.lower().replace("’", "'")
            for motif in INTERDITS:
                if re.search(motif, bas):
                    trouves.append(f"{chemin.relative_to(RACINE)}:{numero} : « {nue[:100]} »")
    if trouves:
        print("Une consigne ou un texte fait nier au coach qu'il est une IA :\n")
        for t in trouves:
            print(f"  · {t}")
        print("\n    Le coach est une IA, et il le dit (voir lib/accesAuCoach.js, socle).")
        return 1
    print("Coach : aucune consigne de déni, ni sur la fiche.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
