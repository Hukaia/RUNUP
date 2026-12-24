// Real Strava OAuth connect/disconnect/import — client_secret never leaves this server (see
// lib/strava.js). Not functional until STRAVA_CLIENT_ID/STRAVA_CLIENT_SECRET are set in Vercel,
// from a Strava API application (https://www.strava.com/settings/api) — see lib/strava.js.
const { sql } = require('../../lib/db');
const { requireAuth } = require('../../lib/auth');
const { withErrorHandling } = require('../../lib/http');
const { exchangeCodeForTokens, validAccessToken, fetchRecentRuns, revoquer } = require('../../lib/strava');
const { partager, suivre, sortieValide, ErreurStrava } = require('../../lib/stravaPartage');
const { underDailyCap } = require('../../lib/rateLimit');

module.exports = withErrorHandling(async function handler(req, res) {
  const userId = await requireAuth(req, res);
  if (!userId) return res.status(401).json({ error: 'unauthorized' });

  switch (req.query.action) {
    case 'connect':
      if (req.method !== 'POST') return res.status(405).json({ error: 'method_not_allowed' });
      return handleConnect(req, res, userId);
    case 'disconnect':
      if (req.method !== 'POST') return res.status(405).json({ error: 'method_not_allowed' });
      return handleDisconnect(req, res, userId);
    case 'status':
      if (req.method !== 'GET') return res.status(405).json({ error: 'method_not_allowed' });
      return handleStatus(req, res, userId);
    // L'envoi d'une sortie sur Strava, et le suivi d'un envoi encore en traitement : voir
    // lib/stravaPartage.js.
    case 'share':
      if (req.method !== 'POST') return res.status(405).json({ error: 'method_not_allowed' });
      return handleShare(req, res, userId);
    case 'shareStatus':
      if (req.method !== 'GET') return res.status(405).json({ error: 'method_not_allowed' });
      return handleShareStatus(req, res, userId);
    case 'importActivities':
      if (req.method !== 'POST') return res.status(405).json({ error: 'method_not_allowed' });
      return handleImportActivities(req, res, userId);
    default:
      return res.status(404).json({ error: 'not_found' });
  }
});

// Completes the OAuth handshake the app kicked off via ASWebAuthenticationSession — exchanges the
// one-time authorization code for real tokens and stores them (upsert: reconnecting replaces the
// old pair rather than erroring).
async function handleConnect(req, res, userId) {
  const { code, scope } = req.body || {};
  if (!code) return res.status(400).json({ error: 'bad_request' });
  // Ce que Strava a rendu dans l'adresse de retour : les permissions réellement accordées.
  const scopes = typeof scope === 'string' ? scope.slice(0, 200) : null;

  let tokens;
  try {
    tokens = await exchangeCodeForTokens(code);
  } catch {
    return res.status(502).json({ error: 'strava_unreachable' });
  }
  if (!tokens.access_token || !tokens.athlete?.id) return res.status(502).json({ error: 'strava_invalid_response' });

  await sql`
    INSERT INTO strava_connections (user_id, strava_athlete_id, access_token, refresh_token, expires_at, scopes)
    VALUES (${userId}, ${tokens.athlete.id}, ${tokens.access_token}, ${tokens.refresh_token}, to_timestamp(${tokens.expires_at}), ${scopes})
    ON CONFLICT (user_id) DO UPDATE SET
      strava_athlete_id = EXCLUDED.strava_athlete_id,
      access_token = EXCLUDED.access_token,
      refresh_token = EXCLUDED.refresh_token,
      expires_at = EXCLUDED.expires_at,
      scopes = EXCLUDED.scopes
  `;
  res.status(200).json({ ok: true });
}

async function handleDisconnect(req, res, userId) {
  // La révocation chez Strava d'abord (voir `revoquer`), au mieux : si Strava ne répond pas, la
  // déconnexion se fait quand même chez nous. Haizo n'a plus de jeton, donc plus aucun accès
  // utilisable, et la personne peut retirer Haizo elle-même dans strava.com/settings/apps.
  try {
    const jeton = await validAccessToken(sql, userId);
    if (jeton) await revoquer(jeton);
  } catch (e) {
    console.error('strava deauthorize:', e.message);
  }
  await sql`DELETE FROM strava_connections WHERE user_id = ${userId}`;
  res.status(200).json({ ok: true });
}

async function handleStatus(req, res, userId) {
  const { rows } = await sql`SELECT connected_at, scopes FROM strava_connections WHERE user_id = ${userId}`;
  res.status(200).json({
    connected: rows.length > 0,
    connectedAt: rows[0]?.connected_at || null,
    // Peut-on envoyer des sorties ? Seulement si l'écriture a été accordée.
    canShare: peutEcrire(rows[0]?.scopes),
    // La connexion est-elle proposée à qui n'est pas encore connecté ? Voir `connexionOuverte`.
    open: connexionOuverte(process.env),
  });
}

// LA CONNEXION À STRAVA, FERMÉE TANT QUE STRAVA N'A PAS VALIDÉ Haizo (21 décembre 2026).
//
// Strava limite une app non validée à dix comptes. Au-delà, sa page d'autorisation affiche une
// erreur (« Limit of connected athletes exceeded »). Un examinateur d'Apple qui toucherait le
// bouton tomberait dessus, et une fonction qui mène à une page d'erreur est un motif de refus
// (règle 2.1). L'app ne montre donc le bouton que si ce drapeau est levé ; une personne déjà
// connectée garde tout, puisque sa connexion existe déjà.
//
// Fermée par défaut : il faut écrire STRAVA_OUVERT=1 dans Vercel pour l'ouvrir, le jour où Strava
// a levé la limite. Toute autre valeur, ou rien, la laisse fermée.
function connexionOuverte(env) {
  return env.STRAVA_OUVERT === '1';
}

function peutEcrire(scopes) {
  return typeof scopes === 'string' && scopes.split(/[ ,]/).includes('activity:write');
}

// Le jeton, et le droit d'écrire. Rend `{ erreur: [statut, code] }` quand ce n'est pas possible.
async function jetonPourEcrire(userId) {
  const { rows } = await sql`SELECT scopes FROM strava_connections WHERE user_id = ${userId}`;
  if (!rows[0]) return { erreur: [409, 'not_connected'] };
  if (!peutEcrire(rows[0].scopes)) return { erreur: [403, 'write_not_granted'] };
  let jeton;
  try {
    jeton = await validAccessToken(sql, userId);
  } catch {
    return { erreur: [502, 'strava_unreachable'] };
  }
  if (!jeton) return { erreur: [409, 'not_connected'] };
  return { jeton };
}

function repondreErreurStrava(res, e) {
  if (e instanceof ErreurStrava) {
    if (e.statut === 401 || e.statut === 403) return res.status(403).json({ error: 'write_not_granted' });
    if (e.statut === 429) return res.status(429).json({ error: 'strava_rate_limited' });
    return res.status(502).json({ error: e.code });
  }
  return res.status(502).json({ error: 'strava_unreachable' });
}

async function handleShare(req, res, userId) {
  const sortie = sortieValide(req.body);
  if (!sortie) return res.status(400).json({ error: 'bad_request' });
  // Strava limite chaque application à quelques milliers d'appels par jour, pour TOUS ses
  // utilisateurs : un envoi en coûte jusqu'à six. Trente par jour et par personne est très
  // au-delà d'un usage réel.
  if (!(await underDailyCap('strava-share:' + userId, 30))) return res.status(429).json({ error: 'too_many_requests' });
  const { jeton, erreur } = await jetonPourEcrire(userId);
  if (erreur) return res.status(erreur[0]).json({ error: erreur[1] });
  try {
    return res.status(200).json(await partager({ jeton, sortie }));
  } catch (e) {
    return repondreErreurStrava(res, e);
  }
}

async function handleShareStatus(req, res, userId) {
  const uploadId = Number(req.query.uploadId);
  if (!Number.isSafeInteger(uploadId) || uploadId <= 0) return res.status(400).json({ error: 'bad_request' });
  const description = typeof req.query.description === 'string' ? req.query.description.slice(0, 1800) : '';
  const { jeton, erreur } = await jetonPourEcrire(userId);
  if (erreur) return res.status(erreur[0]).json({ error: erreur[1] });
  try {
    return res.status(200).json(await suivre(fetch, jeton, uploadId, description,
      { attendre: (ms) => new Promise((r) => setTimeout(r, ms)) }));
  } catch (e) {
    return repondreErreurStrava(res, e);
  }
}

// Pulls recent running history from Strava and hands it back normalized — the app inserts each
// as a local RunRecord (see `StravaService.importActivities`), deduped by `stravaActivityId`
// against runs already imported, so calling this again (to pick up new Strava activity) is
// always safe.
async function handleImportActivities(req, res, userId) {
  let accessToken;
  try {
    accessToken = await validAccessToken(sql, userId);
  } catch {
    return res.status(502).json({ error: 'strava_unreachable' });
  }
  if (!accessToken) return res.status(409).json({ error: 'not_connected' });

  let runs;
  try {
    runs = await fetchRecentRuns(accessToken);
  } catch {
    return res.status(502).json({ error: 'strava_unreachable' });
  }

  res.status(200).json({
    items: runs.map((a) => ({
      stravaActivityId: a.id,
      title: a.name,
      distanceKm: a.distance / 1000,
      durationSeconds: a.moving_time,
      date: a.start_date,
      elevationGainM: Math.round(a.total_elevation_gain || 0),
      avgHeartRate: Math.round(a.average_heartrate || 0),
    })),
  });
}
