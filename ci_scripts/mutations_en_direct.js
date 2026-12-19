#!/usr/bin/env node
// Le banc de la course en direct (tests/enDirect.test.js) rougit-il quand on casse le code exprès ?
//
// Chaque mutation retire une garde de lib/enDirect.js et déclare le test qui DOIT rougir. Un banc
// qui reste vert devant une garde retirée ne protège rien : c'est ce que ce script débusque. Le
// TÉMOIN (aucune mutation) doit, lui, rester entièrement vert.
//
// Il lui faut le même Postgres que le banc (HAIZO_PG_HOTE, HAIZO_PG_PORT). Le fichier d'origine
// est remis en place quoi qu'il arrive.
const fs = require('node:fs');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const RACINE = path.join(__dirname, '..');
const MODULE = path.join(RACINE, 'lib', 'enDirect.js');
const BANC = path.join(RACINE, 'tests', 'enDirect.test.js');

if (!process.env.HAIZO_PG_HOTE) {
  console.error('mutations_en_direct : aucun Postgres indiqué (HAIZO_PG_HOTE), rien n’a été éprouvé.');
  process.exit(1);
}

const MUTATIONS = [
  {
    nom: 'heure de départ aux microsecondes',
    avant: "date_trunc('milliseconds', now())", apres: 'now()',
    rougit: 'l’arrivée rend une ligne par personne',
  },
  {
    nom: 'blocage oublié dans la liste',
    avant: "WHERE (b.blocker_id = ${lecteur} AND b.blocked_id = l.user_id)\n             OR (b.blocker_id = l.user_id AND b.blocked_id = ${lecteur}))",
    apres: 'WHERE false)',
    rougit: 'un blocage, dans un sens ou dans l’autre',
  },
  {
    nom: 'suivi en attente compté comme accepté',
    avant: "f.followee_id = l.user_id AND f.status = 'accepted'", apres: 'f.followee_id = l.user_id',
    rougit: 'un suivi accepté suffit',
  },
  {
    nom: 'suivi lu dans le mauvais sens',
    avant: 'f.follower_id = ${lecteur} AND f.followee_id = l.user_id', apres: 'f.followee_id = ${lecteur} AND f.follower_id = l.user_id',
    rougit: 'le suivi compte dans un seul sens',
  },
  {
    nom: 'club : la présence du coureur n’est plus vérifiée',
    avant: 'JOIN club_members p ON p.club_id = v.club_id\n            WHERE v.user_id = ${lecteur} AND p.user_id = l.user_id)',
    apres: 'JOIN club_members p ON p.club_id = v.club_id\n            WHERE v.user_id = ${lecteur})',
    rougit: 'sans club commun ni suivi',
  },
  {
    nom: 'encouragement remis à chaque signal',
    avant: 'AND c.delivered_at IS NULL', apres: '',
    rougit: 'le signal remet chaque encouragement une fois',
  },
  {
    nom: 'sortie éteinte jamais considérée comme finie',
    avant: 'AND l.last_seen_at > now() - make_interval(secs => ${VIVANT_SECONDES})', apres: '',
    rougit: 'trois minutes sans signal',
  },
  {
    nom: 'plus de minute entre deux encouragements',
    avant: "if (recent.length > 0) return 'trop_tot';", apres: '',
    rougit: 'une minute entre deux encouragements',
  },
  {
    nom: 'on peut s’encourager soi-même',
    avant: 'if (lecteur === coureur) return null;', apres: '',
    rougit: 'on ne se voit pas soi-même',
  },
  {
    nom: 'le nouveau départ garde les vieux encouragements',
    avant: 'await sql`DELETE FROM live_cheers WHERE runner_id = ${userId}`;\n  const { rows } = await sql`\n    INSERT',
    apres: 'const { rows } = await sql`\n    INSERT',
    rougit: 'un nouveau départ efface',
  },
];

function jouer() {
  const r = spawnSync(process.execPath, ['--test', BANC], { encoding: 'utf8', env: process.env });
  const rouges = [...r.stdout.matchAll(/^not ok \d+ - (.*)$/gm)].map((m) => m[1]);
  const sautes = /# skipped [1-9]/.test(r.stdout);
  return { rouges, sautes, sortie: r.stdout };
}

const original = fs.readFileSync(MODULE, 'utf8');
let echecs = 0;
try {
  const temoin = jouer();
  if (temoin.rouges.length || temoin.sautes) {
    console.error('TÉMOIN rouge ou sauté :', temoin.rouges, temoin.sortie.slice(-800));
    process.exit(1);
  }
  console.log('TÉMOIN vert');
  for (const m of MUTATIONS) {
    if (!original.includes(m.avant)) {
      console.error(`✗ ${m.nom} : le texte à muter n’existe plus, la mutation ne prouve rien`);
      echecs++;
      continue;
    }
    fs.writeFileSync(MODULE, original.replace(m.avant, m.apres));
    const { rouges } = jouer();
    if (rouges.some((t) => t.startsWith(m.rougit))) {
      console.log(`✓ ${m.nom} → rouge : ${m.rougit}…`);
    } else {
      console.error(`✗ ${m.nom} : « ${m.rougit}… » est resté vert (rouges : ${JSON.stringify(rouges)})`);
      echecs++;
    }
    fs.writeFileSync(MODULE, original);
  }
} finally {
  fs.writeFileSync(MODULE, original);
}
if (echecs) process.exit(1);
console.log(`${MUTATIONS.length} mutations, toutes vues.`);
