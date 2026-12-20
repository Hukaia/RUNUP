// UNE VRAIE BASE POSTGRES POUR LES BANCS DONT TOUT EST DANS LES REQUÊTES.
//
// Sorti de tests/enDirect.test.js le 20 décembre 2026, quand les cohortes (lib/cohorte.js) en ont
// eu besoin à leur tour. Un faux `sql` qui reconnaît des morceaux de texte répondrait « oui » à une
// requête fausse ; ici `db/schema.sql` est appliqué à une base vide, et le module tourne tel quel.
//
// Il faut un Postgres joignable par `psql` : `HAIZO_PG_HOTE` (hôte ou dossier de la socket) et
// `HAIZO_PG_PORT`. Sans eux, chaque banc se déclare SAUTÉ, jamais vert ; avec `HAIZO_PG_EXIGE`
// (posé par la CI du serveur), l'absence fait échouer au lieu de sauter.
//
// Le pont vers `psql` imite le pilote Neon sur le point qui compte : une colonne horaire revient
// en `Date` JavaScript, à la milliseconde. C'est ce qui a fait tronquer `live_runs.started_at`.
const { execFileSync } = require('node:child_process');
const path = require('node:path');

const HOTE = process.env.HAIZO_PG_HOTE;
const PORT = process.env.HAIZO_PG_PORT || '5432';
const UTILISATEUR = process.env.HAIZO_PG_UTILISATEUR || 'postgres';
const disponible = Boolean(HOTE);

if (!disponible && process.env.HAIZO_PG_EXIGE) {
  throw new Error('HAIZO_PG_EXIGE est posé mais aucun Postgres n’est indiqué (HAIZO_PG_HOTE)');
}

function psql(base, args) {
  return execFileSync('psql', ['-X', '-q', '-v', 'ON_ERROR_STOP=1', '-h', HOTE, '-p', PORT, '-U', UTILISATEUR, '-d', base, ...args], {
    encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'],
  });
}

function litteral(v) {
  if (v === null || v === undefined) return 'NULL';
  if (typeof v === 'number') return String(v);
  if (typeof v === 'boolean') return v ? 'true' : 'false';
  if (v instanceof Date) return `'${v.toISOString()}'`;
  return `'${String(v).replace(/'/g, "''")}'`;
}

const HORAIRE = /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(\.\d+)?([+-]\d\d:\d\d|Z)$/;
function commeNeon(ligne) {
  const sortie = {};
  for (const [cle, valeur] of Object.entries(ligne)) {
    sortie[cle] = typeof valeur === 'string' && HORAIRE.test(valeur) ? new Date(valeur) : valeur;
  }
  return sortie;
}

// Crée la base du banc, y applique le schéma, et branche le faux `lib/db` sur elle. À appeler
// AVANT le premier `require` du module éprouvé, qui charge `lib/db` à son ouverture.
function preparer(test, nom) {
  const options = { skip: disponible ? false : 'aucun Postgres indiqué (HAIZO_PG_HOTE)' };
  if (!disponible) return { disponible, options };

  const base = `haizo_${nom}_${process.pid}`;
  async function sql(chaines, ...valeurs) {
    let requete = chaines[0];
    valeurs.forEach((v, i) => { requete += litteral(v) + chaines[i + 1]; });
    const renvoie = /^\s*(SELECT|WITH)/i.test(requete) || /RETURNING/i.test(requete);
    if (!renvoie) {
      psql(base, ['-c', requete]);
      return { rows: [] };
    }
    const sortie = psql(base, ['-At', '-c', `WITH t AS (${requete}) SELECT coalesce(json_agg(t), '[]') FROM t`]);
    return { rows: JSON.parse(sortie).map(commeNeon) };
  }
  const dbPath = require.resolve('../../lib/db');
  require.cache[dbPath] = { id: dbPath, filename: dbPath, loaded: true, exports: { sql } };
  psql('postgres', ['-c', `DROP DATABASE IF EXISTS ${base}`]);
  psql('postgres', ['-c', `CREATE DATABASE ${base}`]);
  psql(base, ['-f', path.join(__dirname, '..', '..', 'db', 'schema.sql')]);
  test.after(() => { psql('postgres', ['-c', `DROP DATABASE IF EXISTS ${base}`]); });

  const un = (requete) => JSON.parse(psql(base, ['-At', '-c', `WITH t AS (${requete}) SELECT coalesce(json_agg(t), '[]') FROM t`]));
  const faire = (requete) => { psql(base, ['-c', requete]); };
  return { disponible, options, sql, un, faire, litteral };
}

module.exports = { preparer, disponible };
