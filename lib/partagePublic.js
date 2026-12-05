// CE QU'UN LIEN PARTAGÉ MONTRE À QUELQU'UN QUI N'A PAS L'APP (chantier 10 du check-up,
// 5 décembre 2026).
//
// Deux pages web, servies sans compte : `/u/<id>`, l'invitation d'une personne, et `/s/<id>`, une
// sortie qu'elle a choisi de partager. Elles existent pour qu'un lien partagé ramène quelqu'un :
// l'invitation menait à une fiche App Store nue, l'invité n'était relié à personne ; l'affiche
// d'une sortie ne portait aucun lien.
//
// Ces fonctions décident CHAMP PAR CHAMP ce qui sort, et rien d'autre ne passe : une liste
// blanche, pas une liste noire. Une colonne ajoutée demain à `users` ou à `activities` ne se
// retrouvera pas sur une page publique par accident.
//
//   • l'invitation : le prénom, et la photo de profil si elle en a une (elle est déjà servie
//     publiquement par le stockage). Ni nom de famille, ni pseudo, ni chiffres.
//   • la sortie : le prénom, la distance, la durée, l'allure, le titre et le jour. Jamais le tracé
//     (un tracé, même rogné, dessine un quartier), ni le cœur, ni les calories, ni la note, ni la
//     photo. Et rien du tout si le profil est privé : une personne qui a fermé son profil n'a pas
//     voulu qu'un lien ouvre ses sorties à qui le reçoit.

function carteDInvitation(row) {
  if (!row || typeof row.name !== 'string' || !row.name.trim()) return null;
  return {
    prenom: row.name.trim(),
    photo: typeof row.avatar_url === 'string' && row.avatar_url.startsWith('https://') ? row.avatar_url : null,
  };
}

function nombre(valeur) {
  const n = Number(valeur);
  return Number.isFinite(n) ? n : null;
}

function carteDeSortie(row) {
  if (!row || row.type !== 'run' || row.is_private === true) return null;
  if (typeof row.name !== 'string' || !row.name.trim()) return null;
  const km = nombre(row.distance_km);
  const duree = nombre(row.duration_seconds);
  const date = row.created_at instanceof Date ? row.created_at : new Date(row.created_at);
  return {
    prenom: row.name.trim(),
    distanceKm: km === null ? null : Math.round(km * 10) / 10,
    dureeSecondes: duree === null ? null : Math.round(duree),
    allure: typeof row.avg_pace === 'string' && /^\d{1,2}:[0-5]\d$/.test(row.avg_pace) ? row.avg_pace : null,
    titre: typeof row.title === 'string' && row.title.trim() ? row.title.trim().slice(0, 80) : null,
    discipline: typeof row.discipline === 'string' ? row.discipline : 'run',
    jour: Number.isNaN(date.getTime()) ? null : date.toISOString().slice(0, 10),
  };
}

// La bourse aux dossards : une annonce, la course qu'elle concerne, et qui la publie (prénom et
// photo, comme sur la page de la course).
function annonceDeDossard(row) {
  return {
    id: row.id,
    kind: row.kind,
    text: row.text,
    createdAt: row.created_at instanceof Date ? row.created_at.toISOString() : row.created_at,
    race: {
      id: row.race_id,
      name: row.race_name,
      city: row.city || null,
      raceDate: row.race_date,
      distanceKm: nombre(row.distance_km),
    },
    author: {
      id: row.author_id,
      name: row.author_name,
      avatarUrl: row.avatar_url || null,
    },
  };
}

module.exports = { carteDInvitation, carteDeSortie, annonceDeDossard };
