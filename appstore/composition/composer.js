// LES CAPTURES DE LA FICHE APP STORE, COMPOSÉES EN HTML ET PHOTOGRAPHIÉES PAR CHROMIUM.
//
//   node appstore/composition/composer.js <langue> <dossier des captures brutes> <sortie>
//   node appstore/composition/composer.js fr-FR captures/fr-FR/clair out/fr-FR
//
// Entrée : les captures brutes que `HaizoUITests.CapturesUITests` écrit (passe claire), nommées
// comme le test les nomme : `1-accueil.png` pour les six de la série historique, `recap.png`,
// `collection.png`, `affiche-course.png`, `fil.png`… pour celles du dossier `diagnostic/`. Les
// deux formes sont cherchées, à la racine du dossier puis dans `diagnostic/`.
// Sortie : `1.png` … `10.png` en 1290 × 2796, la taille qu'App Store Connect exige.
//
// POURQUOI DU HTML ET PLUS PILLOW (19 décembre 2026). `ci_scripts/screenshots.py` dessinait le
// châssis, le dégradé et le texte à la main, pixel par pixel. La refonte de la fiche demandait
// des ombres portées, des morceaux d'écran posés hors du téléphone, un tracé qui traverse les
// huit images et une typographie à axes variables (Archivo élargi) : un navigateur fait tout
// cela nativement, et le rendu se règle dans `fiche.html` comme une page, pas comme un calcul.
//
// Ce que chaque image montre, ses textes et ses cadrages vivent dans `fiche.json`.
// `ci_scripts/check_fiche_composee.py` le vérifie : trois langues partout, des cadrages dans
// l'image, et aucune capture citée que le test ne prend pas.
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');

(async () => {
  const [langue, ecrans, sortie] = process.argv.slice(2);
  if (!langue || !ecrans || !sortie) {
    console.error('Usage : node composer.js <fr-FR|en-US|es-ES> <dossier des captures> <sortie>');
    process.exit(2);
  }
  const C = JSON.parse(fs.readFileSync(path.join(__dirname, 'fiche.json'), 'utf8'));
  const l = langue.slice(0, 2);
  const L = (v) => (v && typeof v === 'object' && !Array.isArray(v)) ? v[l] : v;
  // Une capture manquante est une erreur, pas un téléphone vide sur la fiche.
  const src = (nom) => {
    for (const p of [path.resolve(ecrans, nom + '.png'), path.resolve(ecrans, 'diagnostic', nom + '.png')]) {
      if (fs.existsSync(p)) return 'file://' + p;
    }
    console.error(`Capture introuvable : ${nom}.png dans ${ecrans}`);
    process.exit(1);
  };
  const cadres = C.cadres.map(c => ({
    ...c, sourcil: L(c.sourcil), titre: L(c.titre), sous: L(c.sous),
    ecran: c.ecran && src(c.ecran),
    affiches: c.affiches && c.affiches.map(a => ({ ...a, crop: L(a.crop), src: src(a.ecran) })),
    appels: c.appels && c.appels.map(a => ({ ...a, crop: L(a.crop) })),
  }));
  const W = 1290, H = 2796;
  const navigateur = await chromium.launch();
  const page = await navigateur.newPage({ viewport: { width: W * cadres.length, height: H }, deviceScaleFactor: 1 });
  let erreur = false;
  page.on('pageerror', e => { erreur = true; console.error('Erreur dans la page :', e.message); });
  await page.addInitScript(f => { window.FICHE = f; }, { langue, cadres });
  await page.goto('file://' + path.join(__dirname, 'fiche.html'));
  await page.evaluate(() => window.PRET);
  // Les polices : une police qui manque retombe sans bruit sur celle du système.
  const polices = await page.evaluate(() => [...document.fonts]
    .filter(f => f.status !== 'loaded').map(f => `${f.family} ${f.weight}`));
  if (polices.length) { console.error('Polices non chargées :', polices.join(', ')); process.exit(1); }
  if (erreur) process.exit(1);
  fs.mkdirSync(sortie, { recursive: true });
  for (let i = 0; i < cadres.length; i++) {
    await page.screenshot({ path: path.join(sortie, `${i + 1}.png`), clip: { x: i * W, y: 0, width: W, height: H } });
  }
  await navigateur.close();
  console.log(`${cadres.length} captures composées dans ${sortie} (${langue})`);
})();
