// LES CALQUES DU FILM D'APERÇU, PHOTOGRAPHIÉS PAR CHROMIUM (25 décembre 2026).
//
//   node appstore/composition/film.js <commande.json>
//
// `commande.json` : { "geo": {…}, "calques": [ { "calque": "decor"|"ile"|"titre"|"carte",
//                     "sortie": "chemin.png", "titre": "…", "sous": "…", … }, … ] }
//
// Appelé par `ci_scripts/montage.py`, qui décide de la géométrie du téléphone et pose la vidéo
// de l'app dans son écran. Un seul lancement de Chromium pour tous les calques d'un film.
// Les calques « ile » et « titre » sont transparents : ils se posent PAR-DESSUS la vidéo.
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');

(async () => {
  const [commande] = process.argv.slice(2);
  if (!commande) {
    console.error('Usage : node film.js <commande.json>');
    process.exit(2);
  }
  const C = JSON.parse(fs.readFileSync(commande, 'utf8'));
  const navigateur = await chromium.launch();
  let echec = false;
  for (const calque of C.calques) {
    const page = await navigateur.newPage({ viewport: { width: 1290, height: 2796 }, deviceScaleFactor: 1 });
    page.on('pageerror', (e) => { echec = true; console.error(`Erreur dans la page (${calque.calque}) :`, e.message); });
    await page.addInitScript((f) => { window.FILM = f; }, { ...calque, geo: C.geo });
    await page.goto('file://' + path.join(__dirname, 'film.html'));
    await page.evaluate(() => window.PRET);
    // Une police qui manque retombe sans bruit sur celle du système : on le refuse.
    const polices = await page.evaluate(() => [...document.fonts]
      .filter((f) => f.status === 'error').map((f) => f.family));
    if (polices.length) { echec = true; console.error('Polices non chargées :', polices.join(', ')); }
    fs.mkdirSync(path.dirname(calque.sortie), { recursive: true });
    await page.screenshot({ path: calque.sortie, omitBackground: true });
    await page.close();
  }
  await navigateur.close();
  if (echec) process.exit(1);
})();
