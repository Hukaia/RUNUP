// ENVOYER UNE SORTIE SUR STRAVA (chantiers Ladder, 20 décembre 2026).
//
// Une sortie Haizo part sur le compte Strava de la personne qui l'a courue, quand elle l'a choisi,
// avec une description qui dit ce que Strava ne sait pas : la séance du plan, la semaine tenue, qui
// l'a encouragée. Trois chemins, choisis dans cet ordre :
//
//   1. ELLE EST DÉJÀ SUR STRAVA. Beaucoup de coureurs ont une montre synchronisée avec Strava : la
//      même sortie y est arrivée avant nous, avec des données souvent meilleures (cardio, cadence).
//      On ne crée rien. On AJOUTE la description de Haizo à cette activité, sous la sienne.
//   2. LE TRACÉ PORTE SES HEURES (sorties enregistrées depuis cette version) : envoi du fichier
//      GPX, carte et vrais temps compris. Strava le traite en quelques secondes ; s'il le juge en
//      double, on retombe sur le chemin 1.
//   3. SINON, une activité « manuelle » : durée, distance, description, sans carte. Jamais un GPX
//      dont on aurait inventé les heures : Strava en tirerait des allures et des temps de segment
//      faux, et ils iraient dans les classements des autres.
//
// Le module reçoit `requete` (fetch) en paramètre pour que le banc puisse lui opposer un faux
// Strava strict. Rien ici ne lit la base : le jeton vient de lib/strava.js.
const API = 'https://www.strava.com/api/v3';
const FENETRE_SECONDES = 30 * 60;
const ECART_TOLERE_SECONDES = 10 * 60;
const ESSAIS_DE_SUIVI = 4;
const PAUSE_DE_SUIVI_MS = 1500;
const DESCRIPTION_MAX = 1800;
const SPORTS = ['Run', 'TrailRun', 'Ride', 'Swim'];

class ErreurStrava extends Error {
  constructor(code, statut) {
    super(code);
    this.code = code;
    this.statut = statut;
  }
}

async function appeler(requete, jeton, chemin, options = {}) {
  const res = await requete(`${API}${chemin}`, {
    ...options,
    headers: { authorization: `Bearer ${jeton}`, ...(options.headers || {}) },
  });
  if (res.status === 401 || res.status === 403) throw new ErreurStrava('strava_refuse', res.status);
  if (res.status === 429) throw new ErreurStrava('strava_limite', 429);
  let corps = null;
  try { corps = await res.json(); } catch { corps = null; }
  return { statut: res.status, ok: res.ok, corps };
}

function sportValide(sport) {
  return SPORTS.includes(sport) ? sport : 'Run';
}

// Les familles qui peuvent désigner la même sortie : une course Haizo peut être une « TrailRun »
// ou une « VirtualRun » sur Strava selon la montre ; un vélo, une « GravelRide ».
function memeFamille(sportHaizo, activite) {
  const type = String(activite.sport_type || activite.type || '');
  if (sportHaizo === 'Ride') return /Ride$/.test(type);
  if (sportHaizo === 'Swim') return /Swim$/.test(type);
  return /Run$/.test(type);
}

// 1. Une activité déjà sur Strava, partie à dix minutes près, de la même famille de sport.
async function activiteDejaLa(requete, jeton, { debut, sport }) {
  const t = Math.floor(new Date(debut).getTime() / 1000);
  const { ok, corps } = await appeler(requete, jeton,
    `/athlete/activities?after=${t - FENETRE_SECONDES}&before=${t + FENETRE_SECONDES}&per_page=10`);
  if (!ok || !Array.isArray(corps)) return null;
  const proches = corps
    .filter((a) => memeFamille(sport, a))
    .map((a) => ({ id: a.id, ecart: Math.abs(new Date(a.start_date).getTime() / 1000 - t) }))
    .filter((a) => a.ecart <= ECART_TOLERE_SECONDES)
    .sort((a, b) => a.ecart - b.ecart);
  return proches[0]?.id ?? null;
}

// Ajoute la description de Haizo SOUS celle qui existe, une seule fois : renvoyer deux fois la même
// sortie ne la répète pas.
async function ajouterLaDescription(requete, jeton, activiteId, description) {
  if (!description) return;
  const { ok, corps } = await appeler(requete, jeton, `/activities/${activiteId}`);
  if (!ok) throw new ErreurStrava('strava_activite_illisible', 502);
  const actuelle = typeof corps?.description === 'string' ? corps.description.trim() : '';
  if (actuelle.includes(description)) return;
  const nouvelle = actuelle ? `${actuelle}\n\n${description}` : description;
  const reponse = await appeler(requete, jeton, `/activities/${activiteId}`, {
    method: 'PUT',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ description: nouvelle }),
  });
  if (!reponse.ok) throw new ErreurStrava('strava_description_refusee', 502);
}

function doublonDe(erreur) {
  const m = /duplicate of(?: activity)? (\d+)/i.exec(String(erreur || ''));
  return m ? Number(m[1]) : null;
}

// Le suivi d'un envoi : prête, doublon (on complète l'activité existante), erreur, ou encore en
// traitement.
async function suivre(requete, jeton, uploadId, description, { attendre }) {
  for (let essai = 0; essai < ESSAIS_DE_SUIVI; essai += 1) {
    const { ok, corps } = await appeler(requete, jeton, `/uploads/${uploadId}`);
    if (!ok) throw new ErreurStrava('strava_suivi_impossible', 502);
    if (corps?.activity_id) return { activiteId: corps.activity_id, mode: 'gps' };
    const doublon = doublonDe(corps?.error);
    if (doublon) {
      await ajouterLaDescription(requete, jeton, doublon, description);
      return { activiteId: doublon, mode: 'completee' };
    }
    if (corps?.error) throw new ErreurStrava('strava_fichier_refuse', 422);
    if (essai < ESSAIS_DE_SUIVI - 1) await attendre(PAUSE_DE_SUIVI_MS);
  }
  return { uploadId, mode: 'enCours' };
}

// L'envoi complet. `sortie` : { gpx?, nom, description, sport, debut (ISO, UTC), debutLocal
// (« 2026-12-20T09:15:00 »), dureeSecondes, distanceMetres, idExterne }.
async function partager({ jeton, sortie, requete = fetch, attendre = (ms) => new Promise((r) => setTimeout(r, ms)) }) {
  const sport = sportValide(sortie.sport);
  const description = String(sortie.description || '').slice(0, DESCRIPTION_MAX);

  const existante = await activiteDejaLa(requete, jeton, { debut: sortie.debut, sport });
  if (existante) {
    await ajouterLaDescription(requete, jeton, existante, description);
    return { activiteId: existante, mode: 'completee' };
  }

  if (sortie.gpx) {
    const formulaire = new FormData();
    formulaire.append('file', new Blob([sortie.gpx], { type: 'application/gpx+xml' }), `${sortie.idExterne}.gpx`);
    formulaire.append('data_type', 'gpx');
    formulaire.append('name', sortie.nom);
    formulaire.append('description', description);
    formulaire.append('sport_type', sport);
    formulaire.append('external_id', sortie.idExterne);
    const { ok, corps } = await appeler(requete, jeton, '/uploads', { method: 'POST', body: formulaire });
    if (!ok || !corps?.id) {
      const doublon = doublonDe(corps?.error);
      if (doublon) {
        await ajouterLaDescription(requete, jeton, doublon, description);
        return { activiteId: doublon, mode: 'completee' };
      }
      throw new ErreurStrava('strava_envoi_refuse', 502);
    }
    return suivre(requete, jeton, corps.id, description, { attendre });
  }

  const formulaire = new URLSearchParams({
    name: sortie.nom,
    sport_type: sport,
    start_date_local: sortie.debutLocal,
    elapsed_time: String(Math.round(sortie.dureeSecondes)),
    distance: String(Math.round(sortie.distanceMetres)),
    description,
  });
  const { ok, corps } = await appeler(requete, jeton, '/activities', {
    method: 'POST',
    headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: formulaire.toString(),
  });
  if (!ok || !corps?.id) throw new ErreurStrava('strava_activite_refusee', 502);
  return { activiteId: corps.id, mode: 'manuelle' };
}

// Ce que l'app envoie, vérifié avant tout appel à Strava. Rend null si quelque chose ne va pas.
function sortieValide(corps) {
  if (!corps || typeof corps !== 'object') return null;
  const { gpx, nom, description, sport, debut, debutLocal, dureeSecondes, distanceMetres, idExterne } = corps;
  if (typeof nom !== 'string' || !nom.trim() || nom.length > 200) return null;
  if (typeof idExterne !== 'string' || !/^[A-Za-z0-9-]{8,64}$/.test(idExterne)) return null;
  if (typeof debut !== 'string' || Number.isNaN(new Date(debut).getTime())) return null;
  if (typeof debutLocal !== 'string' || !/^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d$/.test(debutLocal)) return null;
  if (!Number.isFinite(dureeSecondes) || dureeSecondes <= 0 || dureeSecondes > 48 * 3600) return null;
  if (!Number.isFinite(distanceMetres) || distanceMetres < 0 || distanceMetres > 1_000_000) return null;
  if (gpx !== undefined && gpx !== null && (typeof gpx !== 'string' || gpx.length > 3_500_000 || !gpx.includes('<gpx'))) return null;
  return {
    gpx: gpx || null,
    nom: nom.trim(),
    description: typeof description === 'string' ? description : '',
    sport: sportValide(sport),
    debut, debutLocal, dureeSecondes, distanceMetres, idExterne,
  };
}

module.exports = { partager, suivre, sortieValide, ErreurStrava, doublonDe, memeFamille, DESCRIPTION_MAX };
