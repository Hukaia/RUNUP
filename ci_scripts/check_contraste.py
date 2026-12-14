#!/usr/bin/env python3
"""Les petits textes posés sur l'accent se lisent-ils, quel que soit l'accent choisi ?

# POURQUOI CE CONTRÔLE EXISTE (chantier 11 du check-up, 5 décembre 2026)

`HZAccent.encre` blanchissait les petits libellés sur le violet, le bleu et le vert, au nom d'une
« règle du rose » qui disait le rose seul trop clair pour du blanc. Le calcul disait l'inverse pour
le vert (3,17:1) et de justesse pour le bleu (4,4988:1). Aucun contrôle ne calculait un contraste :
la règle tenait sur une phrase.

# CE QU'IL VÉRIFIE

1. Pour chacun des quatre accents de `HZCouleur.swift`, l'encre de `HZAccent.encre` y tient au
   moins 4,5:1 (WCAG 2, texte normal ; pas d'arrondi, WCAG n'en prévoit pas).
2. Le widget (`WidgetAccentPalette.swift`) dessine les mêmes accents que l'app.
3. Aucun petit texte (corps 10 à 17) n'est écrit dans l'accent : sur le noir, le violet n'y tient
   que 3,44:1.
"""
import pathlib, re, sys

RACINE = pathlib.Path(__file__).resolve().parent.parent
COULEURS = RACINE / "Haizo/DesignSystem/Refonte/HZCouleur.swift"
WIDGET = RACINE / "HaizoWidgets/WidgetAccentPalette.swift"
SEUIL = 4.5
BLANC = 0xFFFFFF


def lineaire(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def luminance(h):
    r, g, b = (h >> 16) & 255, (h >> 8) & 255, h & 255
    return 0.2126 * lineaire(r) + 0.7152 * lineaire(g) + 0.0722 * lineaire(b)


def contraste(a, b):
    la, lb = sorted([luminance(a), luminance(b)], reverse=True)
    return (la + 0.05) / (lb + 0.05)


def bloc(source, entete):
    """Le corps de `var <entete>: Color { … }`, jusqu'à l'accolade fermante."""
    debut = source.index(f"var {entete}: Color {{")
    profondeur, i = 0, source.index("{", debut)
    while True:
        if source[i] == "{":
            profondeur += 1
        elif source[i] == "}":
            profondeur -= 1
            if profondeur == 0:
                return source[debut:i]
        i += 1


def table(corps):
    """{accent: valeur} depuis les `case .x(, .y): return Color(hex: 0x…)` ou `HZCouleur.blanc`."""
    resultat = {}
    for cas, valeur in re.findall(r"case ([^:]+):\s*return ([^\n]+)", corps):
        hexa = re.search(r"0x([0-9A-Fa-f]{6})", valeur)
        if hexa:
            v = int(hexa.group(1), 16)
        elif "HZCouleur.blanc" in valeur:
            v = BLANC
        else:
            continue
        for nom in re.findall(r"\.(\w+)", cas):
            resultat[nom] = v
    return resultat


def main() -> int:
    texte = COULEURS.read_text(encoding="utf-8")
    # Seulement `HZAccent` : le fichier déclare d'autres `couleur` plus haut (les intensités).
    source = texte[texte.index("enum HZAccent"):]
    accents = table(bloc(source, "couleur"))
    encres = table(bloc(source, "encre"))
    erreurs = []
    if set(accents) != {"rose", "violet", "bleu", "vert"}:
        erreurs.append(f"accents lus : {sorted(accents)} — le contrôle ne reconnaît plus HZCouleur.swift.")
    for nom, accent in sorted(accents.items()):
        encre = encres.get(nom)
        if encre is None:
            erreurs.append(f"{nom} : aucune encre déclarée dans `HZAccent.encre`.")
            continue
        rapport = contraste(encre, accent)
        etat = "ok" if rapport >= SEUIL else "TROP FAIBLE"
        print(f"  {nom:6} #{accent:06X}  encre #{encre:06X} : {rapport:.2f}:1  {etat}")
        if rapport < SEUIL:
            erreurs.append(f"{nom} : l'encre #{encre:06X} ne tient que {rapport:.3f}:1 sur #{accent:06X} (il faut {SEUIL}:1).")

    # 4. Le blanc des tuiles de course (le mois, la distance) tient 4,5:1 sur chaque fond de
    #    discipline, et sur chaque bande du triathlon (chantier « plus stylée », 14 décembre).
    disciplines = (RACINE / "Haizo/DesignSystem/Refonte/HZDiscipline.swift").read_text(encoding="utf-8")
    fonds = [int(h, 16) for h in re.findall(r"0x([0-9A-Fa-f]{6})", disciplines[disciplines.index("var fond"):disciplines.index("static let bordDeRoute")])]
    if len(fonds) < 7:
        erreurs.append(f"fonds de discipline lus : {len(fonds)} — le contrôle ne reconnaît plus HZDiscipline.swift.")
    for fond in fonds:
        rapport = contraste(BLANC, fond)
        print(f"  discipline #{fond:06X}  blanc : {rapport:.2f}:1  {'ok' if rapport >= SEUIL else 'TROP FAIBLE'}")
        if rapport < SEUIL:
            erreurs.append(f"le blanc ne tient que {rapport:.3f}:1 sur le fond de discipline #{fond:06X}.")

    # 5. Le jour ET la nuit (chantier « plus stylée », mode sombre, 14 décembre) : chaque texte de la
    #    feuille tient 4,5:1 sur la feuille et sur une tuile grise, dans les deux modes, et le blanc
    #    tient sur un aplat. Les valeurs sont lues dans `jourEtNuit(0xJOUR, 0xNUIT)`.
    doubles = {nom: (int(j, 16), int(n, 16)) for nom, j, n in re.findall(
        r"static let ([a-zA-Z]+) = jourEtNuit\(0x([0-9A-Fa-f]{6}), 0x([0-9A-Fa-f]{6})\)", texte)}
    paires = [("encre", "feuille"), ("encre", "surfaceClaire"),
              ("secondaireSurClair", "feuille"), ("secondaireSurClair", "surfaceClaire"),
              ("blanc", "aplat")]
    for texte_, fond_ in paires:
        for moment, rang in (("jour", 0), ("nuit", 1)):
            t = BLANC if texte_ == "blanc" else doubles.get(texte_, (None, None))[rang]
            f = doubles.get(fond_, (None, None))[rang]
            if t is None or f is None:
                erreurs.append(f"{texte_} sur {fond_} : jeton à deux valeurs introuvable — contrôle à revoir.")
                continue
            rapport = contraste(t, f)
            print(f"  {moment:4} {texte_} sur {fond_} : {rapport:.2f}:1  {'ok' if rapport >= SEUIL else 'TROP FAIBLE'}")
            if rapport < SEUIL:
                erreurs.append(f"{moment} : {texte_} #{t:06X} ne tient que {rapport:.3f}:1 sur {fond_} #{f:06X}.")

    widget = WIDGET.read_text(encoding="utf-8")
    for nom in ("violet", "bleu", "vert"):
        m = re.search(r'"%s"[^\n]*Color\(hex: 0x([0-9A-Fa-f]{6})\)' % nom, widget)
        if not m:
            erreurs.append(f"le widget ne déclare plus « {nom} » — contrôle à revoir.")
        elif int(m.group(1), 16) != accents.get(nom):
            erreurs.append(f"le widget dessine « {nom} » en #{m.group(1).upper()}, l'app en #{accents.get(nom, 0):06X}.")

    for chemin in sorted((RACINE / "Haizo").rglob("*.swift")):
        lignes = chemin.read_text(encoding="utf-8").splitlines()
        for i, ligne in enumerate(lignes):
            if "foregroundStyle(HZCouleur.accent)" not in ligne:
                continue
            voisinage = "\n".join(lignes[max(0, i - 3):i])
            if re.search(r"hz(Texte|Paragraphe)\(\.c1[0-7]\b", voisinage):
                erreurs.append(f"{chemin.relative_to(RACINE)}:{i + 1} : petit texte écrit dans l'accent "
                               f"(le violet n'y tient que 3,44:1 sur le noir).")

    if erreurs:
        print("\nContraste insuffisant :\n")
        for e in erreurs:
            print(f"  · {e}")
        return 1
    print("Contraste : chaque encre tient 4,5:1 sur son accent, le widget suit l'app, aucun petit texte dans l'accent.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
