#!/usr/bin/env node
// Écrit db/courses_semees.sql et db/A_COLLER_courses_monde.sql — les grandes courses que l'app
// connaît d'avance, avec leurs caractéristiques.
//
// POURQUOI UN GÉNÉRATEUR ET PAS UN FICHIER SQL ÉCRIT À LA MAIN. Chaque course porte un `name_key`,
// le nom replié (accents, casse, traits d'union) sur lequel repose à la fois la recherche et
// l'index UNIQUE (name_key, race_date). Si la clé semée diffère d'un seul caractère de ce que
// `normaliser()` produirait, la course semée devient introuvable ET un doublon créé à la main
// pourra exister à côté d'elle. La clé n'est donc jamais tapée : elle est calculée par la même
// fonction que le serveur.
//
// CE QUI N'EST PAS SEMÉ. Seules les dates réellement annoncées par l'organisateur. Une date
// inventée serait pire qu'une course absente : les courses semées passent AVANT les autres dans
// la recherche (is_seeded DESC), donc elles ont l'air officielles — et quelqu'un construirait un
// plan d'entraînement de seize semaines dessus. UTMB 2027, Grand Raid de La Réunion 2027 et
// Marseille-Cassis 2027 n'y sont pas pour cette seule raison : au moment d'écrire, leur date
// n'était pas publiée.
//
// LA RÈGLE DES CARACTÉRISTIQUES. Pour chaque champ : la valeur PUBLIÉE par l'organisateur (ou, à
// défaut, par une source de référence), sinon rien. Jamais une estimation, jamais « à peu près »,
// jamais l'édition passée recopiée sur la suivante. Un champ absent est un champ que l'app ne
// montre pas. Chaque course porte donc, à côté de ses champs :
//   `source`  l'adresse où la valeur a été lue ;
//   `verifie` le jour où elle l'a été (AAAA-MM-JJ). Il est écrit en base (`verified_on`) : l'app
//             dit « vérifié le … » à côté du statut d'inscription, qui n'est qu'une PHOTO.
// Les distances sont une LISTE de formats (`distancesKm`), du plus court au plus long, et
// `distanceKm` n'est donné que pour une épreuve à format unique. Le dénivelé n'est donné que pour
// un format unique aussi : il n'y a pas de D+ « de l'événement ».
//
// CE QUI N'EST PAS DANS LA LISTE, FAUTE DE SOURCE AU 22 NOVEMBRE 2026 : UTMB Mont-Blanc 2027 et
// Tor des Géants 2027 (dates non publiées), Marseille-Cassis 2027,
// Melbourne 2027, Auckland 2027, Marine Corps 2027, Toronto 2027, Marathon de Mexico 2027 (aucune
// date 2027 annoncée), Ironman Hawaï 2027 (date donnée par les calendriers, pas encore confirmée par
// Ironman), Singapour 2026 (le jour du marathon n'est pas écrit sur la page), Seoul, Kigali, Tel
// Aviv, Buenos Aires, Francfort, MIUT, UTMF (une seule source, ou des sources qui se contredisent),
// Amsterdam 2027 (le site écrit « samedi 30 et dimanche 31 octobre » sans dire quel jour est celui
// du marathon).
// Une course absente se rajoute ; une date fausse se retrouve sur un plan d'entraînement.
// (Le Festival des Templiers 2027 y est entré au relevé du 11 décembre 2026, avec les trails,
// triathlons et HYROX de la saison : voir leurs trois blocs à la fin de la liste.)
//
// LES COURSES DÉJÀ SEMÉES REÇOIVENT LEURS CARACTÉRISTIQUES. Le script est idempotent, et il
// distingue deux sortes de lignes quand la course existe déjà :
//   - une ligne SEMÉE (`is_seeded`) est à lui : il réécrit ses colonnes de caractéristiques, pour
//     qu'un statut d'inscription relevé aujourd'hui remplace celui de la dernière fois ;
//   - une ligne créée par un coureur (même nom replié, même jour) n'est JAMAIS écrasée : il n'y
//     remplit que les caractéristiques qu'elle n'a pas, jamais le statut d'inscription ni la date
//     de vérification, qui sont sa parole à lui et non celle du coureur.
//
// À REFAIRE CHAQUE ANNÉE. Les courses passées ne sont jamais rendues (api/races). Ce fichier est
// donc à relancer quand les éditions suivantes sont annoncées :
//   node db/semer_courses.js   puis coller db/courses_semees.sql dans la console Neon.
// Le INSERT est idempotent : le relancer deux fois ne crée rien en double. La PREMIÈRE fois, coller
// db/A_COLLER_courses_monde.sql (les colonnes, puis les courses) : `db/schema.sql` crée les colonnes
// au déploiement, mais le fichier à coller marche aussi seul dans la console Neon.
const fs = require('fs');
const path = require('path');
const { normaliser } = require('../lib/recherche');
const {
  nettoyerCourse, jourValide, DISCIPLINES, SURFACES, PROFILS, STATUTS_INSCRIPTION,
} = require('../lib/courses');

// Le jour où cette liste a été relue à ses sources. Aucune course d'avant ce jour n'y entre : l'app
// ne montre que les courses dont la date est >= aujourd'hui.
const AUJOURDHUI = '2026-12-11';

// `distanceKm` et `elevationGainM` restent absents pour les événements à plusieurs formats
// (EcoTrail, Marathon du Mont-Blanc) : annoncer une distance quand il y en a six serait faux pour
// cinq personnes sur six, et l'app sait afficher une course sans distance. Les formats vont dans
// `distancesKm` quand l'organisateur les publie.
//
// `website` aussi est souvent absent, et pour une raison plus sérieuse : l'app en fait un LIEN
// TAPABLE. Un lien officiel vaut mieux qu'une recherche ; un lien deviné vaut moins que rien. Le
// Marathon de Paris change d'organisateur en 2027 et Berlin change de partenaire-titre — leurs
// adresses actuelles peuvent cesser d'être les bonnes. Dans le doute, pas de lien. Un site qui
// figure ici est une adresse d'organisateur LUE le jour de `verifie`.
//
// Les noms sont ceux de l'événement SANS son partenaire-titre quand il change (Chicago, Boston,
// Tokyo…) : la clé de recherche est le nom replié, et « Marathon de Chicago » ne doit pas dépendre
// d'une banque. Les courses déjà semées gardent le leur (la clé de l'index UNIQUE ne change pas).
//
// Les `registrationStatus` sont des PHOTOS du 22 novembre 2026 :
//   ouverte        on peut s'inscrire maintenant ;
//   tirage_au_sort les places sont attribuées par tirage au sort (ouvert ou à venir) ;
//   bientot        pas encore ouverte (avec `registrationOpens` quand le jour est annoncé) ;
//   complete       toutes les places sont prises ;
//   fermee         inscriptions closes, ou tirage déjà passé.
const COURSES = [
  // =============================================== Europe : France ===============================================
  {
    name: 'Marathon des Alpes-Maritimes Nice-Cannes',
    city: 'Nice', country: 'FR', raceDate: '2026-11-08', distanceKm: 42.195, discipline: 'run',
    website: 'https://www.marathon06.com',
  },
  {
    name: 'SaintéLyon',
    // La nuit du 28 au 29 novembre : le départ de Saint-Étienne est donné le 28 au soir.
    city: 'Saint-Étienne', country: 'FR', raceDate: '2026-11-28', distanceKm: 78, elevationGainM: 2000,
    discipline: 'trail', surface: 'trail', website: 'https://www.saintelyon.com',
    source: 'https://www.saintelyon.com/en', verifie: '2026-11-22',
  },
  {
    name: 'Semi-Marathon de Paris',
    city: 'Paris', country: 'FR', raceDate: '2027-03-07', distanceKm: 21.0975, distancesKm: [21.0975],
    discipline: 'run', surface: 'route',
    // Inscriptions par tirage au sort du 8 au 30 septembre 2026, résultats à partir du 1er octobre.
    registrationStatus: 'fermee',
    source: 'https://reference-trail.fr/semi-marathon-de-paris-2027-inscriptions-des-le-8-septembre-et-nouvelle-loterie/',
    verifie: '2026-11-22',
  },
  {
    name: 'EcoTrail Paris',
    // Sept formats, du 10 km au 120 km, départ Rambouillet pour le plus long, arrivée à la tour Eiffel.
    // Le 80 km et le 120 km le 20 mars 2027 (pages officielles de chaque format).
    city: 'Paris', country: 'FR', raceDate: '2027-03-20', distancesKm: [10, 20, 30, 35, 45, 80, 120],
    discipline: 'trail', surface: 'trail', registrationStatus: 'ouverte',
    website: 'https://en.ecotrailparis.com',
    source: 'https://en.ecotrailparis.com/course/trail-80-km', verifie: '2026-11-22',
  },
  {
    name: 'Marathon de Paris',
    // 50e édition, nouvel organisateur (Cadence), tirage au sort du 8 au 30 septembre 2026.
    city: 'Paris', country: 'FR', raceDate: '2027-04-04', distanceKm: 42.195, distancesKm: [42.195],
    discipline: 'run', surface: 'route', registrationStatus: 'fermee',
    source: 'https://stadion-actu.fr/marathon-de-paris-2027-date-tirage-au-sort-inscriptions-comment-decrocher-son-dossard-pour-le-4-avril/',
    verifie: '2026-11-22',
  },
  {
    name: 'Marathon du Mont-Blanc',
    // L'événement court du 24 au 27 juin ; le marathon lui-même est le dimanche. Sept formats, dont
    // les distances réelles bougent d'une édition à l'autre (43,6 km annoncés pour le marathon) :
    // ni distance ni dénivelé tant que l'organisateur ne les fige pas.
    city: 'Chamonix', country: 'FR', raceDate: '2027-06-27', discipline: 'trail', surface: 'trail',
    profile: 'montagneux', website: 'https://www.marathonmontblanc.fr',
    // Dossards train et bus le 20 novembre, tirage au sort du 23 au 30 novembre.
    registrationStatus: 'tirage_au_sort',
    source: 'https://reference-trail.fr/inscriptions-au-marathon-du-mont-blanc-2027-calendrier-prix-et-programme-du-24-au-27-juin/',
    verifie: '2026-11-22',
  },
  {
    name: 'MaXi-Race Annecy',
    // Du 28 au 30 mai ; le Tour du Lac en solo est le samedi 29. L'organisateur publie des FOURCHETTES
    // (100 à 103 km, 5 300 à 5 500 m de D+) parce que le tracé n'est pas figé : pas de distance.
    city: 'Annecy', country: 'FR', raceDate: '2027-05-29', discipline: 'trail', surface: 'trail',
    profile: 'montagneux', registrationStatus: 'fermee', website: 'https://www.maxi-race.org/en/',
    source: 'https://www.maxi-race.org/en/', verifie: '2026-11-22',
  },
  // =============================================== Europe : Royaume-Uni ===============================================
  {
    name: 'TCS London Marathon',
    // Édition en deux jours, une seule fois : samedi 24 et dimanche 25 avril. Le dimanche est le
    // jour historique de la course. Tirage au sort du 24 avril au 1er mai 2026, il ne rouvrira pas.
    city: 'London', country: 'GB', raceDate: '2027-04-25', distanceKm: 42.195, distancesKm: [42.195],
    discipline: 'run', surface: 'route', registrationStatus: 'fermee',
    website: 'https://www.tcslondonmarathon.com',
    source: 'https://www.londonmarathonevents.co.uk/london-marathon', verifie: '2026-11-22',
  },
  {
    name: 'Edinburgh Marathon',
    // Le week-end du 29 et 30 mai ; le marathon est le dimanche 30 à 10 h, le semi à 8 h, le 10 km et
    // le 5 km le samedi. Le site ne dit pas si les inscriptions sont ouvertes : pas de statut.
    city: 'Edinburgh', country: 'GB', raceDate: '2027-05-30', distancesKm: [5, 10, 21.0975, 42.195],
    discipline: 'run', surface: 'route', startTime: '10:00', website: 'https://www.edinburghmarathon.com',
    source: 'https://www.edinburghmarathon.com/', verifie: '2026-11-22',
  },
  {
    name: 'Great North Run',
    // Le semi-marathon de Newcastle à South Shields. Tirage de septembre 2026 passé ; un second
    // tirage en janvier, dates non annoncées.
    city: 'Newcastle', country: 'GB', raceDate: '2027-09-12', distancesKm: [21.0975], discipline: 'run',
    surface: 'route', registrationStatus: 'fermee', website: 'https://www.greatrun.org/events/great-north-run/',
    source: 'https://www.greatrun.org/events/great-north-run/', verifie: '2026-11-22',
  },
  // =============================================== Europe : Allemagne, Pays-Bas, Autriche, Italie, Espagne... ===============================================
  {
    name: 'Generali Berlin Marathon',
    // Generali remplace BMW comme partenaire-titre à partir de 2027. Tirage au sort ouvert.
    city: 'Berlin', country: 'DE', raceDate: '2027-09-26', distanceKm: 42.195, distancesKm: [42.195],
    discipline: 'run', surface: 'route', registrationStatus: 'tirage_au_sort',
    source: 'https://www.bmw-berlin-marathon.com/en/', verifie: '2026-11-22',
  },
  {
    name: 'Berlin Half Marathon',
    city: 'Berlin', country: 'DE', raceDate: '2027-04-04', distancesKm: [21.0975], discipline: 'run',
    surface: 'route', registrationStatus: 'fermee', website: 'https://www.generali-berliner-halbmarathon.de',
    source: 'https://www.generali-berliner-halbmarathon.de/en/preparation/event-faq', verifie: '2026-11-22',
  },
  {
    name: 'DATEV Challenge Roth',
    // Triathlon longue distance. Les places en ligne sont parties en juillet 2026 ; le tirage de
    // rattrapage existe. Les trois distances (3,8 / 180 / 42,2 km) ne sont pas une liste de formats.
    city: 'Roth', country: 'DE', raceDate: '2027-07-04', discipline: 'triathlon',
    registrationStatus: 'complete', website: 'https://www.challenge-roth.com',
    source: 'https://www.challenge-roth.com/en/news-area/der-termin-fur-den-datev-challenge-roth-2027-steht-fest-kopie.html',
    verifie: '2026-11-22',
  },
  {
    name: 'Rotterdam Marathon',
    // « Due to the flat course, one of the fastest marathons in the world » (l'organisateur). Le
    // quart de marathon fait 10,55 km. Marathon et quart complets.
    city: 'Rotterdam', country: 'NL', raceDate: '2027-04-11', distancesKm: [10.55, 42.195],
    discipline: 'run', surface: 'route', profile: 'plat', registrationStatus: 'complete',
    website: 'https://www.nnmarathonrotterdam.nl/en/',
    source: 'https://www.nnmarathonrotterdam.nl/en/', verifie: '2026-11-22',
  },
  {
    name: 'Vienna City Marathon',
    // Marathon, semi et relais : liste d'attente seulement ; le 10 km et le 5 km restent ouverts.
    city: 'Vienna', country: 'AT', raceDate: '2027-04-18', distancesKm: [5, 10, 21.0975, 42.195],
    discipline: 'run', surface: 'route', registrationStatus: 'complete', website: 'https://www.vienna-marathon.com',
    source: 'https://www.vienna-marathon.com/', verifie: '2026-11-22',
  },
  {
    name: 'Prague Marathon',
    city: 'Prague', country: 'CZ', raceDate: '2027-05-02', distancesKm: [42.195], discipline: 'run',
    surface: 'route', website: 'https://www.runczech.com',
    source: 'https://www.finishers.com/en/course/marathon-de-prague', verifie: '2026-11-22',
  },
  {
    name: 'Copenhagen Marathon',
    // Les dossards passent au tirage au sort à partir de cette édition ; il a eu lieu au printemps
    // 2026 (plus de 80 000 candidats). Départ à 9 h 30.
    city: 'Copenhagen', country: 'DK', raceDate: '2027-05-09', distancesKm: [42.195], discipline: 'run',
    surface: 'route', startTime: '09:30', registrationStatus: 'fermee', website: 'https://copenhagenmarathon.dk',
    source: 'https://copenhagenmarathon.dk/en/entries-for-copenhagen-marathon-2027-will-be-allocated-through-a-lottery/',
    verifie: '2026-11-22',
  },
  {
    name: 'Rome Marathon',
    // Départ « vers 8 h 30 » selon le règlement officiel.
    city: 'Rome', country: 'IT', raceDate: '2027-03-14', distancesKm: [42.195], discipline: 'run',
    surface: 'route', startTime: '08:30', registrationStatus: 'ouverte',
    website: 'https://www.runromethemarathon.com',
    source: 'https://www.runromethemarathon.com/wp-content/uploads/2026/04/RRTM27-regolamento-inglese-23-4-2026.pdf',
    verifie: '2026-11-22',
  },
  {
    name: 'Florence Marathon',
    // 42e Estra Firenze Marathon, départ à 8 h 30 piazza del Duomo.
    city: 'Florence', country: 'IT', raceDate: '2026-11-29', distancesKm: [42.195], discipline: 'run',
    surface: 'route', startTime: '08:30', registrationStatus: 'complete',
    website: 'https://www.firenzemarathon.it/en/',
    source: 'https://www.firenzemarathon.it/en/', verifie: '2026-11-22',
  },
  {
    name: 'Barcelona Marathon',
    city: 'Barcelona', country: 'ES', raceDate: '2027-03-14', distancesKm: [42.195], discipline: 'run',
    surface: 'route', profile: 'plat', registrationStatus: 'complete',
    website: 'https://www.zurichmaratobarcelona.es/en',
    source: 'https://www.zurichmaratobarcelona.es/en', verifie: '2026-11-22',
  },
  {
    name: 'Valencia Marathon',
    // « The world's fastest and flattest circuit » (l'organisateur).
    city: 'Valencia', country: 'ES', raceDate: '2026-12-06', distancesKm: [42.195], discipline: 'run',
    surface: 'route', profile: 'plat',
    website: 'https://www.valenciaciudaddelrunning.com/en/marathon/',
    source: 'https://www.valenciaciudaddelrunning.com/en/marathon/', verifie: '2026-11-22',
  },
  {
    name: 'Seville Marathon',
    // Pas de site d'organisateur lu : date de Finishers (« événement validé par l'organisateur »)
    // et de la presse locale, qui s'accordent.
    city: 'Seville', country: 'ES', raceDate: '2027-02-21', distancesKm: [42.195], discipline: 'run',
    surface: 'route', source: 'https://www.finishers.com/es/evento/maraton-de-sevilla', verifie: '2026-11-22',
  },
  {
    name: 'Madrid Marathon',
    // À partir de 2027 il n'y a plus de 10 km : marathon et semi seulement (règlement officiel).
    city: 'Madrid', country: 'ES', raceDate: '2027-04-25', distancesKm: [21.0975, 42.195], discipline: 'run',
    surface: 'route', website: 'https://rocknrollmadridrun.com',
    source: 'https://rocknrollmadridrun.com/official-rules/?lang=en', verifie: '2026-11-22',
  },
  // =============================================== Europe : trail ===============================================
  {
    name: 'Lavaredo Ultra Trail',
    // Du 23 au 27 juin ; le 120K est le vendredi 25 (site officiel). Cinq formats. Tirage au sort
    // pour les quatre plus longs (résultats publiés), le 10K en premier arrivé, premier servi.
    city: "Cortina d'Ampezzo", country: 'IT', raceDate: '2027-06-25', distancesKm: [10, 20, 50, 80, 120],
    discipline: 'trail', surface: 'trail', profile: 'montagneux', registrationStatus: 'tirage_au_sort',
    website: 'https://lavaredo.utmb.world', registrationUrl: 'https://lavaredo.utmb.world/registration',
    source: 'https://lavaredo.utmb.world/registration', verifie: '2026-11-22',
  },
  {
    name: 'Zegama-Aizkorri',
    // 26e édition le 6 juin. La pré-inscription ouvre le 11 janvier (annonce de l'organisateur,
    // l'année n'y est pas écrite : c'est le 11 janvier qui suit), tirage des dossards ensuite.
    city: 'Zegama', country: 'ES', raceDate: '2027-06-06', distancesKm: [42], discipline: 'trail',
    surface: 'trail', profile: 'montagneux', registrationStatus: 'bientot', registrationOpens: '2027-01-11',
    website: 'https://www.zegama-aizkorri.com/en/',
    source: 'https://www.zegama-aizkorri.com/en/', verifie: '2026-11-22',
  },
  {
    name: 'Sierre-Zinal',
    // « Samedi 7 août » 2027 sur le site officiel ; 31 km, 2 200 m de montée et 1 100 m de descente.
    city: 'Sierre', country: 'CH', raceDate: '2027-08-07', distanceKm: 31, distancesKm: [31],
    elevationGainM: 2200, discipline: 'trail', surface: 'trail', profile: 'montagneux',
    website: 'https://www.sierre-zinal.com',
    source: 'https://www.sierre-zinal.com/en/sierre-zinal-2026-dates-2840.html', verifie: '2026-11-22',
  },
  {
    name: 'Grand Raid de La Réunion',
    // Du jeudi 14 au dimanche 17 octobre 2027 (annonce de l'organisateur). Ni distances, ni D+, ni
    // ouverture des inscriptions publiés au 22 novembre : on ne met que la date.
    city: 'Saint-Pierre', country: 'RE', raceDate: '2027-10-14', discipline: 'trail', surface: 'trail',
    website: 'https://www.grandraid-reunion.com',
    source: 'https://www.grandraid-reunion.com/', verifie: '2026-11-22',
  },
  {
    name: 'Transvulcania',
    // Du 6 au 8 mai ; l'ultra de 73 km (phare de Fuencaliente aux Llanos de Aridane) est le samedi 8.
    city: 'Fuencaliente (La Palma)', country: 'ES', raceDate: '2027-05-08', distancesKm: [73],
    discipline: 'trail', surface: 'trail', registrationStatus: 'ouverte', website: 'https://transvulcania.com/en/',
    source: 'https://transvulcania.com/en/transvulcania-adidas-2027-opens-registration-following-a-historic-event-that-set-eight-records/',
    verifie: '2026-11-22',
  },
  // =============================================== Amérique du Nord ===============================================
  {
    name: 'TCS New York City Marathon',
    // Toujours le premier dimanche de novembre.
    city: 'New York', country: 'US', raceDate: '2027-11-07', distanceKm: 42.195, distancesKm: [42.195],
    discipline: 'run', surface: 'route', website: 'https://www.nyrr.org',
    source: 'https://www.nyrr.org', verifie: '2026-11-22',
  },
  {
    name: 'Boston Marathon',
    // Le lundi 19 avril 2027 (Patriots' Day), de Hopkinton à Boston. Inscription sur qualification :
    // la fenêtre de septembre 2026 est passée.
    city: 'Boston', country: 'US', raceDate: '2027-04-19', distancesKm: [42.195], discipline: 'run',
    surface: 'route', registrationStatus: 'fermee', website: 'https://www.baa.org/races/boston-marathon',
    source: 'https://www.baa.org/races/boston-marathon', verifie: '2026-11-22',
  },
  {
    name: 'Chicago Marathon',
    city: 'Chicago', country: 'US', raceDate: '2027-10-10', distancesKm: [42.195], discipline: 'run',
    surface: 'route', registrationStatus: 'fermee', website: 'https://www.chicagomarathon.com',
    source: 'https://www.chicagomarathon.com/', verifie: '2026-11-22',
  },
  {
    name: 'Los Angeles Marathon',
    // Inscription générale ouverte sur la page de l'organisateur ; elle se remplit vite.
    city: 'Los Angeles', country: 'US', raceDate: '2027-03-07', distancesKm: [42.195], discipline: 'run',
    surface: 'route', registrationStatus: 'ouverte',
    registrationUrl: 'https://www.mccourtfoundation.org/event/los-angeles-marathon/register',
    source: 'https://www.mccourtfoundation.org/event/los-angeles-marathon/register', verifie: '2026-11-22',
  },
  {
    name: 'Houston Marathon',
    city: 'Houston', country: 'US', raceDate: '2027-01-17', distancesKm: [21.0975, 42.195],
    discipline: 'run', surface: 'route', registrationStatus: 'complete',
    website: 'https://www.chevronhoustonmarathon.com',
    source: 'https://www.chevronhoustonmarathon.com/registration/', verifie: '2026-11-22',
  },
  {
    name: 'Honolulu Marathon',
    // Départ à 5 h, sans temps limite (page officielle des épreuves).
    city: 'Honolulu', country: 'US', raceDate: '2026-12-13', distancesKm: [42.195], discipline: 'run',
    surface: 'route', startTime: '05:00', registrationStatus: 'ouverte', website: 'https://www.honolulumarathon.org',
    source: 'https://www.honolulumarathon.org/our-events', verifie: '2026-11-22',
  },
  {
    name: 'Western States 100',
    // 100,2 miles (161,3 km) d'Olympic Valley à Auburn, du 26 au 27 juin. Tirage au sort : demande
    // du 1er au 21 novembre 2026, tirage le 5 décembre. « Plus de 18 000 pieds » de montée est une
    // borne basse, pas un dénivelé : pas de D+.
    city: 'Olympic Valley', country: 'US', raceDate: '2027-06-26', distancesKm: [161.3], discipline: 'trail',
    surface: 'trail', profile: 'montagneux', registrationStatus: 'tirage_au_sort', website: 'https://www.wser.org',
    source: 'https://www.wser.org/', verifie: '2026-11-22',
  },
  {
    name: 'IRONMAN 70.3 World Championship',
    // Les 28 et 29 août 2027, à Chattanooga (communiqué d'Ironman). Pas d'adresse de la page de la
    // course lue : pas de lien.
    city: 'Chattanooga', country: 'US', raceDate: '2027-08-28', discipline: 'triathlon',
    source: 'https://www.slowtwitch.com/triathlon/its-back-to-chattanooga-2027-ironman-70-3-world-championship-host-announced/',
    verifie: '2026-11-22',
  },
  // =============================================== Amérique du Sud ===============================================
  {
    name: 'Santiago Marathon',
    // Le dimanche 16 mai ; vente générale ouverte depuis le 15 octobre (10K et 21K épuisés début
    // novembre, 42K encore disponible).
    city: 'Santiago', country: 'CL', raceDate: '2027-05-16', distancesKm: [10, 21.0975, 42.195],
    discipline: 'run', surface: 'route', registrationStatus: 'ouverte', website: 'https://www.maratondesantiago.cl',
    source: 'https://www.radioagricultura.cl/noticias/dato-practico/maraton-de-santiago-2027-abre-inscripciones-revisa-precios-distancias-y-como-participar_20261015/',
    verifie: '2026-11-22',
  },
  {
    name: 'Sao Paulo Marathon',
    // 31e édition, le 4 avril (règlement officiel).
    city: 'São Paulo', country: 'BR', raceDate: '2027-04-04', distancesKm: [42.195], discipline: 'run',
    surface: 'route',
    source: 'https://www.yescom.com.br/maratonasp/2027/img/Regulamento-ING_31aMaratonaSP2027_atualizadoem25-06-2026.pdf',
    verifie: '2026-11-22',
  },
  {
    name: 'Corrida de São Silvestre',
    // 101e édition, 15 km sur l'avenue Paulista, le 31 décembre 2026.
    city: 'São Paulo', country: 'BR', raceDate: '2026-12-31', distancesKm: [15], discipline: 'run',
    surface: 'route', website: 'https://www.saosilvestre.com.br',
    source: 'https://www.saosilvestre.com.br', verifie: '2026-11-22',
  },
  // =============================================== Asie ===============================================
  {
    name: 'Tokyo Marathon',
    // Le dimanche 7 mars 2027. Tirage au sort général passé (résultats le 11 septembre 2026).
    city: 'Tokyo', country: 'JP', raceDate: '2027-03-07', distancesKm: [42.195], discipline: 'run',
    surface: 'route', registrationStatus: 'fermee', website: 'https://www.marathon.tokyo/en/',
    source: 'https://www.marathon.tokyo/en/about/', verifie: '2026-11-22',
  },
  {
    name: 'Osaka Marathon',
    city: 'Osaka', country: 'JP', raceDate: '2027-02-28', distancesKm: [42.195], discipline: 'run',
    surface: 'route', registrationStatus: 'fermee', website: 'https://www.osaka-marathon.com',
    source: 'https://www.osaka-marathon.com/2027/en/info/gist', verifie: '2026-11-22',
  },
  {
    name: 'Hong Kong Marathon',
    // Dimanche 17 janvier 2027 ; inscription du 11 au 20 septembre 2026.
    city: 'Hong Kong', country: 'HK', raceDate: '2027-01-17', distancesKm: [10, 21.0975, 42.195],
    discipline: 'run', surface: 'route', registrationStatus: 'fermee', website: 'https://www.hkmarathon.com',
    source: 'https://www.hkmarathon.com/race-information', verifie: '2026-11-22',
  },
  {
    name: 'Tata Mumbai Marathon',
    city: 'Mumbai', country: 'IN', raceDate: '2027-01-17', distancesKm: [10, 21.0975, 42.195],
    discipline: 'run', surface: 'route', registrationStatus: 'fermee',
    website: 'https://tatamumbaimarathon.procam.in',
    source: 'https://tatamumbaimarathon.procam.in/race-categories/marathon/faqs', verifie: '2026-11-22',
  },
  {
    name: 'Dubai Marathon',
    // 26e édition, dimanche 17 janvier 2027. L'organisateur : inscription ouverte.
    city: 'Dubai', country: 'AE', raceDate: '2027-01-17', distancesKm: [4, 10, 42.195], discipline: 'run',
    surface: 'route', registrationStatus: 'ouverte', website: 'https://www.dubaimarathon.org',
    source: 'https://www.dubaimarathon.org/', verifie: '2026-11-22',
  },
  {
    name: 'Great Wall Marathon',
    // Départ de la vieille forteresse de Huangyaguan, le samedi 15 mai 2027 (site de l'organisateur).
    // Statut d'inscription : la page d'accueil et celle des épreuves se contredisent, donc aucun.
    city: 'Huangyaguan (Tianjin)', country: 'CN', raceDate: '2027-05-15', distancesKm: [8.5, 21.0975, 42.195],
    discipline: 'run', website: 'https://great-wall-marathon.com',
    source: 'https://great-wall-marathon.com/', verifie: '2026-11-22',
  },
  {
    name: 'HYROX World Championships',
    // PUMA HYROX World Championships, du 10 au 13 juin 2027 à AsiaWorld-Expo : la première fois en Asie-Pacifique.
    city: 'Hong Kong', country: 'HK', raceDate: '2027-06-10', discipline: 'hyrox',
    website: 'https://hyrox.com/event/puma-hyrox-world-championships-hong-kong/',
    source: 'https://hyrox.com/event/puma-hyrox-world-championships-hong-kong/', verifie: '2026-11-22',
  },
  // =============================================== Afrique ===============================================
  {
    name: 'Comrades Marathon',
    // 100e édition, la « Down Run » de Pietermaritzburg à Durban, dimanche 13 juin 2027. La distance
    // officielle n'est fixée qu'après la mesure du parcours (travaux en cours) : pas de distance.
    // Plus de places : tirage général passé (42 802 demandes pour 14 519 places).
    city: 'Pietermaritzburg', country: 'ZA', raceDate: '2027-06-13', discipline: 'run', surface: 'route',
    registrationStatus: 'complete', website: 'https://www.comrades.com',
    source: 'https://www.comrades.com/', verifie: '2026-11-22',
  },
  {
    name: 'Two Oceans Marathon',
    // Le semi (21,1 km) le samedi 3 avril, l'ultra (56 km) le dimanche 4. Fenêtres d'inscription closes.
    city: 'Cape Town', country: 'ZA', raceDate: '2027-04-04', distancesKm: [21.1, 56], discipline: 'run',
    surface: 'route', registrationStatus: 'fermee', website: 'https://www.twooceansmarathon.org.za',
    source: 'https://www.twooceansmarathon.org.za/?p=9246', verifie: '2026-11-22',
  },
  {
    name: 'Cape Town Marathon',
    // Huitième des World Marathon Majors : sa première édition « Major » est celle-ci.
    city: 'Cape Town', country: 'ZA', raceDate: '2027-05-23', distancesKm: [42.195], discipline: 'run',
    surface: 'route', registrationStatus: 'fermee', website: 'https://capetownmarathon.com',
    source: 'https://capetownmarathon.com/FAQ/', verifie: '2026-11-22',
  },
  {
    name: 'Marrakech Marathon',
    // 37e édition, le dimanche 31 janvier 2027 (le titre du site de l'organisateur ; son programme
    // écrit aussi « 30 » à un endroit, le 31 est la date des horaires d'inscription).
    city: 'Marrakech', country: 'MA', raceDate: '2027-01-31', distancesKm: [21.0975, 42.195],
    discipline: 'run', surface: 'route', website: 'https://marathonmarrakech.ma',
    source: 'https://marathonmarrakech.ma/?lang=en', verifie: '2026-11-22',
  },
  // =============================================== Océanie ===============================================
  {
    name: 'Sydney Marathon',
    // Le dimanche 29 août 2027. Tirage au sort clos ; résultats envoyés le 3 novembre.
    city: 'Sydney', country: 'AU', raceDate: '2027-08-29', distancesKm: [42.195], discipline: 'run',
    surface: 'route', registrationStatus: 'fermee', website: 'https://www.tcssydneymarathon.com',
    source: 'https://www.tcssydneymarathon.com/ballot-information', verifie: '2026-11-22',
  },
  {
    name: 'Gold Coast Marathon',
    // Le week-end des 3 et 4 juillet ; le marathon est le dimanche 4, le semi et les 5 et 10 km le samedi.
    city: 'Gold Coast', country: 'AU', raceDate: '2027-07-04', distancesKm: [5, 10, 21.0975, 42.195],
    discipline: 'run', surface: 'route', website: 'https://goldcoastmarathon.com.au',
    source: 'https://goldcoastmarathon.com.au/?p=431', verifie: '2026-11-22',
  },
  // =============================================== Trail, saison 2027 (relevé du 11 décembre 2026) ===============================================
  // Chaque date lue sur le site de l'organisateur (pour l'UTMB World Series, la page de l'épreuve sur
  // utmb.world, qui est le site de l'organisateur). Un événement de trail dure souvent plusieurs
  // jours : `raceDate` est le jour du format le plus long, dit « jour phare », la plage est en
  // commentaire. Statut « complete » seulement là où la page écrit « Full » sur ce format.
  // Pas dans la liste, faute de date sûre : UTMB Mont-Blanc (programme complet annoncé en décembre,
  // horaires affichés à « 12:00 AM »), UT4M et Swiss Canyon Trail (week-end publié, pas le jour de
  // chaque course), Transgrancanaria Classic, Marathon des Sables, Tor des Géants et Hardrock (sites
  // illisibles), Infernal Trail des Vosges et Ceven' Trail (sources qui se contredisent).
  {
    name: 'Grand Raid Ventoux by UTMB',
    // Du 23 au 25 avril 2027 ; jour phare : départ de l'Ultra Géant de Provence (125 km, 5700 m D+) le vendredi 23. Tous les formats affichent « Full ».
    city: 'Malaucène', country: 'FR', raceDate: '2027-04-23', distancesKm: [26, 51, 87, 125],
    discipline: 'trail', surface: 'trail', profile: 'montagneux',
    registrationStatus: 'complete', website: 'https://ventoux.utmb.world/',
    source: 'https://ventoux.utmb.world/', verifie: '2026-12-11',
  },
  {
    name: 'Trail Alsace by UTMB',
    // Du 13 au 16 mai 2027 ; jour phare : Ultra-Trail des Chevaliers (158 km, 5100 m D+) le vendredi 14. Toutes les courses adultes sont « Full » ; seul le Trail des Ecuyers (10,5 km, 14-19 ans) est encore ouvert.
    city: 'Obernai', country: 'FR', raceDate: '2027-05-14', distancesKm: [10.5, 18, 29, 47, 108, 158],
    discipline: 'trail', surface: 'trail',
    registrationStatus: 'complete', website: 'https://alsace.utmb.world/',
    source: 'https://alsace.utmb.world/', verifie: '2026-12-11',
  },
  {
    name: 'Trail du Saint-Jacques by UTMB',
    // Du 18 au 20 juin 2027 ; jour phare : Ultra du Saint-Jacques (140 km, 6000 m D+) le vendredi 18, encore ouvert. Le Grand Trail (88 km, samedi 19) et les autres formats sont « Full ».
    city: 'Le Puy-en-Velay', country: 'FR', raceDate: '2027-06-18', distancesKm: [12, 28, 55, 88, 140],
    discipline: 'trail', surface: 'trail',
    registrationStatus: 'ouverte', website: 'https://saint-jacques.utmb.world/',
    source: 'https://saint-jacques.utmb.world/', verifie: '2026-12-11',
  },
  {
    name: 'Restonica Trail by UTMB',
    // Du 6 au 10 juillet 2027 ; jour phare : UTC100M (110 km, 7200 m D+) le jeudi 8. Inscriptions ouvertes sur tous les formats.
    city: 'Corte', country: 'FR', raceDate: '2027-07-08', distancesKm: [17, 33, 52, 69, 110],
    discipline: 'trail', surface: 'trail', profile: 'montagneux',
    registrationStatus: 'ouverte', website: 'https://restonica.utmb.world/',
    source: 'https://restonica.utmb.world/', verifie: '2026-12-11',
  },
  {
    name: 'Baie du Mont-Saint-Michel by UTMB',
    // Du 14 au 17 octobre 2027 ; jour phare : Ultra-Trail Baie du Mont-Saint-Michel (153 km) le vendredi 15. Édition 2027 annoncée « sold out », des dossards solidaires sont prévus.
    city: 'Granville', country: 'FR', raceDate: '2027-10-15', distancesKm: [25, 50, 111, 153],
    discipline: 'trail', surface: 'trail',
    registrationStatus: 'complete', website: 'https://montsaintmichel.utmb.world/',
    source: 'https://montsaintmichel.utmb.world/', verifie: '2026-12-11',
  },
  {
    name: 'Festival des Templiers',
    // Du 21 au 24 octobre 2027 ; jour phare : le Grand Trail des Templiers (80 km, 3497 m D+), annoncé le dimanche, soit le 24. Plus de 15 courses, sans statut d'inscription affiché.
    city: 'Millau', country: 'FR', raceDate: '2027-10-24', distancesKm: [7.7, 13.2, 17.8, 23, 31.5, 33.5, 33.6, 46.5, 50.5, 60.1, 80, 100.5],
    discipline: 'trail', surface: 'trail',
    website: 'https://www.festivaldestempliers.com/',
    source: 'https://www.festivaldestempliers.com/courses/', verifie: '2026-12-11',
  },
  {
    name: 'Grand Raid des Pyrénées',
    // Du 18 au 22 août 2027 ; jour phare : Ultra Tour (160 km, 10000 m D+) le vendredi 20 à 5 h. Pré-inscriptions au tirage au sort « fin janvier », sans date précise.
    city: 'Vielle-Aure', country: 'FR', raceDate: '2027-08-20', distancesKm: [40, 50, 60, 80, 120, 160],
    discipline: 'trail', surface: 'trail', profile: 'montagneux',
    registrationStatus: 'tirage_au_sort', website: 'https://www.grandraidpyrenees.com/',
    source: 'https://www.grandraidpyrenees.com/', verifie: '2026-12-11',
  },
  {
    name: 'La 6000D',
    // Du 29 au 31 juillet 2027 ; jour phare : La 6000D (69 km, 3400 m D+) le samedi 31, avec le 6D Marathon (43 km) le même jour.
    city: 'La Plagne', country: 'FR', raceDate: '2027-07-31', distancesKm: [5, 11, 21, 30, 43, 69],
    discipline: 'trail', surface: 'trail', profile: 'montagneux',
    website: 'https://www.la6000d.com/',
    source: 'https://www.la6000d.com/', verifie: '2026-12-11',
  },
  {
    name: 'Volvic Volcanic Experience',
    // Du 6 au 8 mai 2027 (week-end de l'Ascension) ; jour phare : Chaîne des Puys-Faille de Limagne (114 km) et Impluvium (46 km) le vendredi 7. Pas de dénivelé publié ; le Trail Patrimoine (21 ou 23 km selon l'endroit de la page) est laissé de côté.
    city: 'Volvic', country: 'FR', raceDate: '2027-05-07', distancesKm: [17, 46, 114],
    discipline: 'trail', surface: 'trail',
    website: 'https://www.volvic-vvx.com/',
    source: 'https://www.volvic-vvx.com/', verifie: '2026-12-11',
  },
  {
    name: 'Ultra Marin Grand Raid du Golfe du Morbihan',
    // Du 23 au 27 juin 2027 ; jour phare : Le Grand Raid (175 km) le vendredi 25. Le Raid (100 km) part le jeudi 24.
    city: 'Vannes', country: 'FR', raceDate: '2027-06-25', distancesKm: [13, 34, 60, 70, 100, 175],
    discipline: 'trail', surface: 'trail',
    website: 'https://www.ultra-marin.fr/',
    source: 'https://www.ultra-marin.fr/', verifie: '2026-12-11',
  },
  {
    name: 'Ultra Tour du Beaufortain',
    // Les 17 et 18 juillet 2027 : course unique sur deux jours (solo ou relais), départ le samedi 17. Ouverture des inscriptions le 5 janvier à 18 h.
    city: 'Queige', country: 'FR', raceDate: '2027-07-17', distanceKm: 110, elevationGainM: 7800,
    discipline: 'trail', surface: 'trail', profile: 'montagneux',
    registrationStatus: 'bientot', registrationOpens: '2027-01-05', website: 'https://www.ultratour-beaufortain.fr/',
    source: 'https://www.ultratour-beaufortain.fr/', verifie: '2026-12-11',
  },
  {
    name: 'Grand Raid de Camargue',
    // Samedi 25 septembre 2027 ; phare : 100 km solo d'Aigues-Mortes à Salin-de-Giraud, départ 4 h 30, « D+ faible ».
    city: 'Salin-de-Giraud', country: 'FR', raceDate: '2027-09-25', distancesKm: [12, 21, 30, 42, 100],
    discipline: 'trail', surface: 'trail', profile: 'plat',
    website: 'https://grandraidcamargue.fr/',
    source: 'https://grandraidcamargue.fr/courses/', verifie: '2026-12-11',
  },
  {
    name: 'Trail hivernal du Sancy Oxsitis GR Invest',
    // Dimanche 10 janvier 2027, départs à 8 h 30 et 9 h, au Guéry : 23 km (870 m D+) et 33 km (1540 m D+). « Les compétitions sont désormais complètes. » Distances lues sur la fiche de l'office de tourisme : https://www.sancy.com/fr/fiche/fete-et-manifestation/trail-hivernal-du-sancy-mont-dore_TFO4828791/
    city: 'Le Mont-Dore', country: 'FR', raceDate: '2027-01-10', distancesKm: [23, 33],
    discipline: 'trail', surface: 'trail', profile: 'montagneux',
    registrationStatus: 'complete', website: 'http://www.xttr63.com/nos-evenements/trail-hivernal-sancy-mont-dore/',
    source: 'http://www.xttr63.com/nos-evenements/trail-hivernal-sancy-mont-dore/', verifie: '2026-12-11',
  },
  {
    name: 'Trail du Cirque du Fer à Cheval',
    // Samedi 20 mars 2027 ; phare : 85 km (3500 m D+), départ 6 h. Certaines courses sont complètes, une bourse aux dossards est ouverte.
    city: 'Arbois', country: 'FR', raceDate: '2027-03-20', distancesKm: [10, 22, 32, 46, 85],
    discipline: 'trail', surface: 'trail',
    website: 'https://tcfc.fr/',
    source: 'https://tcfc.fr/', verifie: '2026-12-11',
  },
  {
    name: 'Trail Verbier St-Bernard by UTMB',
    // Du 9 au 11 juillet 2027 ; jour phare : X-Alpine (140 km, 9300 m D+) le vendredi 9.
    city: 'Verbier', country: 'CH', raceDate: '2027-07-09', distancesKm: [28, 43, 47, 77, 140],
    discipline: 'trail', surface: 'trail', profile: 'montagneux',
    website: 'https://verbier.utmb.world/',
    source: 'https://verbier.utmb.world/', verifie: '2026-12-11',
  },
  {
    name: 'Eiger Ultra Trail by UTMB',
    // Du 14 au 18 juillet 2027 ; jour phare retenu : E101 (101 km, 6700 m D+) le samedi 17 à 4 h. L'E250 (261 km) part le mercredi 14.
    city: 'Grindelwald', country: 'CH', raceDate: '2027-07-17', distancesKm: [15, 16, 35, 51, 101, 261],
    discipline: 'trail', surface: 'trail', profile: 'montagneux',
    website: 'https://eiger.utmb.world/',
    source: 'https://eiger.utmb.world/', verifie: '2026-12-11',
  },
  {
    name: 'Wildstrubel by UTMB',
    // Du 9 au 12 septembre 2027 ; jour phare : Wild 110 Crans-Montana (113 km, 6600 m D+) le vendredi 10.
    city: 'Crans-Montana', country: 'CH', raceDate: '2027-09-10', distancesKm: [10, 26, 41, 55, 72, 113],
    discipline: 'trail', surface: 'trail', profile: 'montagneux',
    website: 'https://wildstrubel.utmb.world/',
    source: 'https://wildstrubel.utmb.world/', verifie: '2026-12-11',
  },
  {
    name: 'Jungfrau-Marathon',
    // Samedi 11 septembre 2027 (événement les 10 et 11). Marathon de montagne, une partie sur route. Inscriptions le 14 février 2027 à 8 h ; 4000 places, premier arrivé premier servi.
    city: 'Interlaken', country: 'CH', raceDate: '2027-09-11', distanceKm: 42.195,
    discipline: 'trail', surface: 'trail', profile: 'montagneux',
    registrationStatus: 'bientot', registrationOpens: '2027-02-14', website: 'https://www.jungfrau-marathon.ch/',
    source: 'https://www.jungfrau-marathon.ch/', verifie: '2026-12-11',
  },
  {
    name: 'Chianti Ultra Trail by UTMB',
    // Du 18 au 21 mars 2027 ; jour phare : Ultra Trail Chianti Castles (123 km, 5200 m D+) le samedi 20, avec le 73 km le même jour.
    city: 'Radda in Chianti', country: 'IT', raceDate: '2027-03-20', distancesKm: [10, 20, 46, 73, 123],
    discipline: 'trail', surface: 'trail', profile: 'vallonne',
    website: 'https://chianti.utmb.world/',
    source: 'https://chianti.utmb.world/', verifie: '2026-12-11',
  },
  {
    name: 'Dolomiti Extreme Trail',
    // Du 11 au 13 juin 2027 ; jour phare : DXT 103K (102 km, ±6500 m) le vendredi 11. Les distances sont les kilomètres réels publiés.
    city: 'Val di Zoldo', country: 'IT', raceDate: '2027-06-11', distancesKm: [13, 21, 38, 58, 76, 102],
    discipline: 'trail', surface: 'trail', profile: 'montagneux',
    website: 'https://www.dolomitiextremetrail.com/',
    source: 'https://www.dolomitiextremetrail.com/', verifie: '2026-12-11',
  },
  {
    name: 'Ultrabericus',
    // Samedi 20 mars 2027, départ Piazza dei Signori. Phare : l'Integrale (66,7 km, 2120 m D+), aussi courue en duo. « Iscrizioni aperte ».
    city: 'Vicenza', country: 'IT', raceDate: '2027-03-20', distancesKm: [23.9, 46.7, 66.7],
    discipline: 'trail', surface: 'trail', profile: 'vallonne',
    registrationStatus: 'ouverte', website: 'https://www.ultrabericus.it/',
    source: 'https://www.ultrabericus.it/', verifie: '2026-12-11',
  },
  {
    name: 'Valtellina Wine Trail',
    // Samedi 6 novembre 2027 ; phare : 42 km (1750 m D+) dans les vignes. Date d'inscription affichée périmée, donc non reprise.
    city: 'Sondrio', country: 'IT', raceDate: '2027-11-06', distancesKm: [13, 21, 42],
    discipline: 'trail', surface: 'trail',
    website: 'https://www.valtellinawinetrail.com/',
    source: 'https://www.valtellinawinetrail.com/', verifie: '2026-12-11',
  },
  {
    name: "Val d'Aran by UTMB",
    // Du 7 au 11 juillet 2027 ; jour phare : Torn dera Val d'Aran (163 km, 10000 m D+) le vendredi 9.
    city: 'Vielha', country: 'ES', raceDate: '2027-07-09', distancesKm: [10, 18, 32, 55, 75, 110, 163],
    discipline: 'trail', surface: 'trail', profile: 'montagneux',
    website: 'https://valdaran.utmb.world/',
    source: 'https://valdaran.utmb.world/', verifie: '2026-12-11',
  },
  {
    name: 'Tenerife Bluetrail by UTMB',
    // Du 8 au 10 avril 2027 ; jour phare : Bluetrail 110k (6250 m D+) le vendredi 9.
    city: 'Puerto de la Cruz', country: 'ES', raceDate: '2027-04-09', distancesKm: [6.5, 24, 47, 68, 82, 110],
    discipline: 'trail', surface: 'trail', profile: 'montagneux',
    website: 'https://tenerife.utmb.world/',
    source: 'https://tenerife.utmb.world/', verifie: '2026-12-11',
  },
  {
    name: 'FUGA Penyagolosa Trails',
    // Samedi 24 avril 2027 : CSP (106 km, 5600 m D+) et MiM (60 km, 3300 m D+). Le tirage au sort courait du 19 novembre au 8 décembre.
    city: 'Castelló de la Plana', country: 'ES', raceDate: '2027-04-24', distancesKm: [60, 106],
    discipline: 'trail', surface: 'trail', profile: 'montagneux',
    website: 'https://www.penyagolosatrails.com/',
    source: 'https://www.penyagolosatrails.com/', verifie: '2026-12-11',
  },
  {
    name: 'Salomon Ultra Pirineu',
    // Du 1er au 3 octobre 2027 ; jour phare : Ultra Pirineu 100K (6600 m D+) le samedi 2 à 5 h 30, à Bagà. « Properament inscripcions ».
    city: 'Bagà', country: 'ES', raceDate: '2027-10-02', distancesKm: [10, 21, 42, 100],
    discipline: 'trail', surface: 'trail', profile: 'montagneux',
    registrationStatus: 'bientot', website: 'https://www.ultrapirineu.com/',
    source: 'https://ultrapirineu.com/curses/ultra-pirineu-100k/', verifie: '2026-12-11',
  },
  {
    name: 'Legends Trail',
    // Départ le jeudi 25 février 2027 à 18 h : 350 km non-stop et en autonomie dans les Ardennes belges, en hiver.
    city: 'Ferrières', country: 'BE', raceDate: '2027-02-25', distanceKm: 350,
    discipline: 'trail', surface: 'trail', profile: 'vallonne',
    website: 'https://www.legendstrail.be/',
    source: 'https://www.legendstrail.be/', verifie: '2026-12-11',
  },
  {
    name: 'Arc of Attrition by UTMB',
    // Du 22 au 24 janvier 2027 ; jour phare : Arc 100M (174,4 km, 5534 m D+) le vendredi 22, sur le sentier côtier de Cornouailles.
    city: 'Perranporth', country: 'GB', raceDate: '2027-01-22', distancesKm: [24.4, 47.3, 83.8, 174.4],
    discipline: 'trail', surface: 'trail', profile: 'vallonne',
    website: 'https://arcofattrition.utmb.world/',
    source: 'https://arcofattrition.utmb.world/', verifie: '2026-12-11',
  },
  {
    name: 'Eryri by UTMB',
    // Du 14 au 16 mai 2027 ; jour phare : Eryri 100M (163 km, 9200 m D+) le vendredi 14. Le 100K part le samedi 15.
    city: 'Llanberis', country: 'GB', raceDate: '2027-05-14', distancesKm: [25, 56, 78, 108, 163],
    discipline: 'trail', surface: 'trail', profile: 'montagneux',
    website: 'https://eryri.utmb.world/',
    source: 'https://eryri.utmb.world/', verifie: '2026-12-11',
  },
  {
    name: 'Skyline Scotland by UTMB',
    // Du 17 au 19 septembre 2027 ; jour phare : samedi 18, avec le Ben Nevis Skyline (38 km, 2100 m D+) et le Grand Tour of The Ben (90 km).
    city: 'Fort William', country: 'GB', raceDate: '2027-09-18', distancesKm: [6, 7, 21, 38, 63, 90],
    discipline: 'trail', surface: 'trail', profile: 'montagneux',
    website: 'https://skylinescotland.utmb.world/',
    source: 'https://skylinescotland.utmb.world/', verifie: '2026-12-11',
  },
  {
    name: 'Montane Lakeland 50 & 100',
    // Du 23 au 25 juillet 2027 : le 100 miles part le vendredi 23 à 18 h de Coniston, le 50 miles le samedi 24 de Dalemain. « Full and closed ». Pas de distance : la page les donne en miles, une conversion n'est pas une valeur publiée.
    city: 'Coniston', country: 'GB', raceDate: '2027-07-23',
    discipline: 'trail', surface: 'trail', profile: 'montagneux',
    registrationStatus: 'complete', website: 'https://www.lakeland100.com/',
    source: 'https://lakeland100.com/thelakeland50100/', verifie: '2026-12-11',
  },
  {
    name: 'West Highland Way Race',
    // Samedi 19 juin 2027 : 41e édition, de Milngavie à Fort William, 300 coureurs. Distance non affichée sur la page, donc absente.
    city: 'Milngavie', country: 'GB', raceDate: '2027-06-19',
    discipline: 'trail', surface: 'trail',
    website: 'https://westhighlandwayrace.org/',
    source: 'https://westhighlandwayrace.org/', verifie: '2026-12-11',
  },
  {
    name: 'Tarawera Ultra-Trail by UTMB',
    // Les 13 et 14 février 2027 ; jour phare : TMiler (163 km) et T102 le samedi 13.
    city: 'Rotorua', country: 'NZ', raceDate: '2027-02-13', distancesKm: [14, 23, 52, 102, 163],
    discipline: 'trail', surface: 'trail',
    website: 'https://tarawera.utmb.world/',
    source: 'https://tarawera.utmb.world/', verifie: '2026-12-11',
  },
  {
    name: 'Canyons Endurance Runs by UTMB',
    // Du 22 au 25 avril 2027 ; jour phare retenu : 100M (161 km, 5550 m D+) le vendredi 23. Le 100K et le 50K partent le samedi 24.
    city: 'Auburn', country: 'US', raceDate: '2027-04-23', distancesKm: [25, 50, 100, 161],
    discipline: 'trail', surface: 'trail',
    website: 'https://canyons.utmb.world/',
    source: 'https://canyons.utmb.world/', verifie: '2026-12-11',
  },
  {
    name: 'Ultra-Trail Australia by UTMB',
    // Du 13 au 16 mai 2027 ; jour phare : UTA100 (101 km, 4400 m D+) le samedi 15. L'UTAMiler (161 km) part le vendredi 14.
    city: 'Katoomba', country: 'AU', raceDate: '2027-05-15', distancesKm: [11.4, 22, 51, 101, 161.1],
    discipline: 'trail', surface: 'trail',
    website: 'https://uta.utmb.world/',
    source: 'https://uta.utmb.world/', verifie: '2026-12-11',
  },
  // =============================================== Triathlon (relevé du 11 décembre 2026) ===============================================
  // Chaque date lue sur le site de l'organisateur. Le format est en commentaire : l'app le DEMANDE
  // au moment de « Je prépare cette course » (le calendrier n'a pas de colonne pour lui). Pas d'IRONMAN :
  // ironman.com n'a pas pu être lu, et les dates relayées ailleurs se contredisent (Nice : juin ou
  // septembre 2027). Pas d'épreuve réservée aux qualifiés.
  {
    name: 'Embrunman',
    // Longue distance (3,8 / 188 / 42 km), dimanche 15 août à 6 h ; le Quart le même jour. Inscriptions le 15 décembre 2026.
    city: 'Embrun', country: 'FR', raceDate: '2027-08-15', discipline: 'triathlon',
    registrationStatus: 'bientot', registrationOpens: '2026-12-15', website: 'https://www.embrunman.com/',
    source: 'https://www.embrunman.com/', verifie: '2026-12-11',
  },
  {
    name: "Triathlon de l'Alpe d'Huez (L)",
    // Half montagne (2,2 / 118 km, 3 200 m D+ / 20 km), mercredi 28 juillet ; le M le lendemain.
    city: "Alpe d'Huez", country: 'FR', raceDate: '2027-07-28', discipline: 'triathlon',
    website: 'https://www.alpetriathlon.com/',
    source: 'https://www.alpetriathlon.com/triathlon-de-lalpe-dhuez-l/', verifie: '2026-12-11',
  },
  {
    name: "Triathlon de l'Alpe d'Huez (M)",
    // Format M (1,5 / 28 km, 1 415 m D+ / 6,4 km), jeudi 29 juillet.
    city: "Alpe d'Huez", country: 'FR', raceDate: '2027-07-29', discipline: 'triathlon',
    website: 'https://www.alpetriathlon.com/',
    source: 'https://www.alpetriathlon.com/triathlon-de-lalpe-dhuez-m/', verifie: '2026-12-11',
  },
  {
    name: 'Altriman',
    // Longue distance (3,8 / 193 km, environ 4 940 m D+ / 42 km), samedi 10 juillet ; Half le même jour, M et S le dimanche.
    city: 'Matemale', country: 'FR', raceDate: '2027-07-10', discipline: 'triathlon',
    website: 'https://www.altriman.fr/',
    source: 'https://altriman.fr/programme-2027/', verifie: '2026-12-11',
  },
  {
    name: 'Médoc Atlantique Frenchman',
    // Longue distance (3,8 / 180 / 42 km), samedi 8 mai ; M et XS le jeudi 6, L le vendredi 7.
    city: 'Carcans', country: 'FR', raceDate: '2027-05-08', discipline: 'triathlon',
    website: 'https://www.frenchmantriathlon.com/',
    source: 'https://www.frenchmantriathlon.com/', verifie: '2026-12-11',
  },
  {
    name: 'Natureman Var',
    // Half nature (2 / 90 km, 1 900 m D+ / 19,5 km de trail), samedi 25 septembre ; un M le dimanche.
    city: 'Les Salles-sur-Verdon', country: 'FR', raceDate: '2027-09-25', discipline: 'triathlon',
    website: 'https://www.natureman-var.fr/',
    source: 'https://www.natureman-var.fr/', verifie: '2026-12-11',
  },
  {
    name: 'VentouxMan',
    // Half (2 / 104 km, 2 200 m D+ / 18 km), dimanche 19 septembre ; un S le samedi.
    city: 'Monteux', country: 'FR', raceDate: '2027-09-19', discipline: 'triathlon',
    registrationStatus: 'ouverte', website: 'https://www.ventouxman.com/',
    source: 'https://www.ventouxman.com/races/triathlon-l-solo', verifie: '2026-12-11',
  },
  {
    name: 'Triathlon de Deauville (Longue distance)',
    // Half (1,9 / 90 / 21 km), samedi 19 juin ; l'olympique le dimanche 20.
    city: 'Deauville', country: 'FR', raceDate: '2027-06-19', discipline: 'triathlon',
    website: 'https://triathlondeauville.com/',
    source: 'https://triathlondeauville.com/', verifie: '2026-12-11',
  },
  {
    name: 'Triathlon de Deauville (Distance olympique)',
    // Olympique (1,5 / 40 / 10 km), dimanche 20 juin.
    city: 'Deauville', country: 'FR', raceDate: '2027-06-20', discipline: 'triathlon',
    website: 'https://triathlondeauville.com/',
    source: 'https://triathlondeauville.com/', verifie: '2026-12-11',
  },
  {
    name: 'OPENLAKES Champagne',
    // Longue distance (3,8 / 180 / 42 km) et Half le samedi 19 juin ; olympique le dimanche 20.
    city: 'Lac du Der', country: 'FR', raceDate: '2027-06-19', discipline: 'triathlon',
    registrationStatus: 'ouverte', website: 'https://www.openlakes.eu/openlakeschampagne',
    source: 'https://www.openlakes.eu/openlakeschampagneepreuves', verifie: '2026-12-11',
  },
  {
    name: 'OPENLAKES Lyon Métropole',
    // Half (1,9 / 93 / 21 km) et olympique le samedi 15 mai, Grand Parc Miribel Jonage.
    city: 'Lyon', country: 'FR', raceDate: '2027-05-15', discipline: 'triathlon',
    registrationStatus: 'ouverte', website: 'https://www.openlakes.eu/openlakeslyonm%C3%A9tropole',
    source: 'https://www.openlakes.eu/openlakeslyonepreuves', verifie: '2026-12-11',
  },
  {
    name: 'OPENLAKES Atlantique',
    // Half (1,9 / 93 / 21 km), samedi 4 septembre ; olympique le dimanche 5.
    city: 'Royan', country: 'FR', raceDate: '2027-09-04', discipline: 'triathlon',
    registrationStatus: 'ouverte', website: 'https://www.openlakes.eu/openlakesatlantique',
    source: 'https://www.openlakes.eu/openlakesatlantiqueepreuves', verifie: '2026-12-11',
  },
  {
    name: 'Challenge Vieux-Boucau',
    // Half au format Challenge (2 / 80 / 18 km), 2 octobre ; olympique et sprint le même week-end.
    city: 'Vieux-Boucau-les-Bains', country: 'FR', raceDate: '2027-10-02', discipline: 'triathlon',
    website: 'https://challengefamily.com/races/challenge-vieux-boucau/',
    source: 'https://challengefamily.com/races/challenge-vieux-boucau/', verifie: '2026-12-11',
  },
  {
    name: 'OPENLAKES Belgium',
    // Half (1,9 / 92 / 21 km), samedi 18 septembre ; olympique le dimanche 19. La page dit « Hainaut » sans ville.
    city: 'Hainaut', country: 'BE', raceDate: '2027-09-18', discipline: 'triathlon',
    registrationStatus: 'ouverte', website: 'https://www.openlakes.eu/openlakesbelgium',
    source: 'https://www.openlakes.eu/openlakesbelgiumepreuves', verifie: '2026-12-11',
  },
  {
    name: 'Challenge Almere-Amsterdam',
    // Longue distance (3,8 / 180 / 42,2 km), 11 septembre ; Middle le même week-end.
    city: 'Almere', country: 'NL', raceDate: '2027-09-11', discipline: 'triathlon',
    website: 'https://challengefamily.com/races/challenge-almere-amsterdam/',
    source: 'https://challengefamily.com/races/challenge-almere-amsterdam/', verifie: '2026-12-11',
  },
  {
    name: 'Challenge Kaiserwinkl-Walchsee',
    // Half au format Challenge (2 / 80 / 18 km), 27 juin.
    city: 'Walchsee', country: 'AT', raceDate: '2027-06-27', discipline: 'triathlon',
    website: 'https://challengefamily.com/races/challenge-kaiserwinkl-walchsee/',
    source: 'https://challengefamily.com/races/challenge-kaiserwinkl-walchsee/', verifie: '2026-12-11',
  },
  {
    name: 'Challenge Salou-Costa Daurada',
    // Half au format Challenge (2 / 80 / 18 km), 9 mai ; un « Standard » le même week-end.
    city: 'Salou', country: 'ES', raceDate: '2027-05-09', discipline: 'triathlon',
    website: 'https://challengefamily.com/races/challenge-salou-costa-daurada/',
    source: 'https://challengefamily.com/races/challenge-salou-costa-daurada/', verifie: '2026-12-11',
  },
  {
    name: 'Challenge Cesenatico',
    // Half au format Challenge, 16 mai ; sprint le même week-end.
    city: 'Cesenatico', country: 'IT', raceDate: '2027-05-16', discipline: 'triathlon',
    website: 'https://challengefamily.com/races/challenge-cesenatico/',
    source: 'https://challengefamily.com/races/challenge-cesenatico/', verifie: '2026-12-11',
  },
  {
    name: 'Anfi Challenge Mogán-Gran Canaria',
    // Half au format Challenge (2 / 80 / 18 km), samedi 17 avril.
    city: 'Mogán', country: 'ES', raceDate: '2027-04-17', discipline: 'triathlon',
    website: 'https://challengefamily.com/races/challenge-mogan-gran-canaria/',
    source: 'https://challengefamily.com/races/challenge-mogan-gran-canaria/', verifie: '2026-12-11',
  },
  {
    name: 'Challenge Gdańsk',
    // Half au format Challenge (2 / 80 / 18 km), 20 juin ; sprint le même week-end.
    city: 'Gdańsk', country: 'PL', raceDate: '2027-06-20', discipline: 'triathlon',
    website: 'https://challengefamily.com/races/challenge-gdansk/',
    source: 'https://challengefamily.com/races/challenge-gdansk/', verifie: '2026-12-11',
  },
  {
    name: 'Challenge Peguera-Mallorca',
    // Half au format Challenge (2 / 80 / 18 km), 16 octobre.
    city: 'Peguera', country: 'ES', raceDate: '2027-10-16', discipline: 'triathlon',
    website: 'https://challengefamily.com/races/challenge-peguera-mallorca/',
    source: 'https://challengefamily.com/races/challenge-peguera-mallorca/', verifie: '2026-12-11',
  },
  {
    name: 'Challenge Forte Village',
    // Half au format Challenge (2 / 80 / 18 km), 24 octobre ; sprint le même week-end.
    city: 'Santa Margherita di Pula', country: 'IT', raceDate: '2027-10-24', discipline: 'triathlon',
    website: 'https://challengefamily.com/races/challenge-forte-village/',
    source: 'https://challengefamily.com/races/challenge-forte-village/', verifie: '2026-12-11',
  },
  {
    name: 'Norseman Xtreme Triathlon',
    // Longue distance extrême, samedi 7 août au départ d'Eidfjord ; tirage au sort clos le 11 octobre 2026.
    city: 'Eidfjord', country: 'NO', raceDate: '2027-08-07', discipline: 'triathlon',
    registrationStatus: 'fermee', website: 'https://www.nxtri.com/',
    source: 'https://www.nxtri.com/', verifie: '2026-12-11',
  },
  {
    name: 'INFERNO Triathlon',
    // Longue distance extrême de Thoune à Mürren (5 500 m D+), samedi 21 août ; inscriptions ouvertes.
    city: 'Mürren', country: 'CH', raceDate: '2027-08-21', discipline: 'triathlon',
    registrationStatus: 'ouverte', website: 'https://inferno.ch/',
    source: 'https://inferno.ch/assets/2027_inferno_ausschreibung_de.pdf', verifie: '2026-12-11',
  },
  {
    name: 'OstseeMan',
    // Longue distance et Middle, 1er août ; complet, bourse aux dossards seulement.
    city: 'Glücksburg', country: 'DE', raceDate: '2027-08-01', discipline: 'triathlon',
    registrationStatus: 'complete', website: 'https://www.ostseeman.de/startseite.html',
    source: 'https://www.ostseeman.de/startseite.html', verifie: '2026-12-11',
  },
  {
    name: 'Challenge Wānaka',
    // Half au format Challenge (2 / 80 / 18 km), 20 février.
    city: 'Wānaka', country: 'NZ', raceDate: '2027-02-20', discipline: 'triathlon',
    website: 'https://challengefamily.com/races/challenge-wanaka/',
    source: 'https://challengefamily.com/races/challenge-wanaka/', verifie: '2026-12-11',
  },
  {
    name: 'Escape From Alcatraz Triathlon',
    // Format proche de l'olympique (2,4 / 29 / 13 km), dimanche 6 juin ; tirage clos, liste d'attente seulement.
    city: 'San Francisco', country: 'US', raceDate: '2027-06-06', discipline: 'triathlon',
    registrationStatus: 'fermee', website: 'https://www.escapealcatraztri.com/',
    source: 'https://www.escapealcatraztri.com/frequently-asked-questions', verifie: '2026-12-11',
  },
  {
    name: 'Gold Coast T100 Triathlon',
    // Half au format T100 (2 / 80 / 18 km), dimanche 21 mars, inscriptions ouvertes ; olympique le samedi 20.
    city: 'Gold Coast', country: 'AU', raceDate: '2027-03-21', discipline: 'triathlon',
    registrationStatus: 'ouverte', website: 'https://t100triathlon.com/gold-coast/participate/',
    source: 'https://t100triathlon.com/gold-coast/participate/', verifie: '2026-12-11',
  },
  // =============================================== HYROX, saison 2026-2027 (relevé du 11 décembre 2026) ===============================================
  // Chaque date lue sur la page de l'épreuve sur hyrox.com, recoupée avec la liste « find my race ». Une
  // épreuve HYROX dure plusieurs jours : `raceDate` est le PREMIER jour de compétition, la plage est en
  // commentaire. Statut seulement là où la page écrit « Ticket sales start soon! » (bientot). Málaga
  // n'y est pas : sa date n'a été lue que sur la liste, pas sur sa page.
  {
    name: 'HYROX Paris',
    // Du 12 au 20 décembre 2026, Paris Expo Porte de Versailles.
    city: 'Paris', country: 'FR', raceDate: '2026-12-12', discipline: 'hyrox',
    website: 'https://hyrox.com/event/hyrox-paris-s26-27/',
    source: 'https://hyrox.com/event/hyrox-paris-s26-27/', verifie: '2026-12-11',
  },
  {
    name: 'HYROX Toulouse',
    // Du 3 au 7 février 2027, MEETT Parc des Expositions.
    city: 'Toulouse', country: 'FR', raceDate: '2027-02-03', discipline: 'hyrox',
    registrationStatus: 'bientot', website: 'https://hyrox.com/event/hyrox-toulouse-s26-27/',
    source: 'https://hyrox.com/event/hyrox-toulouse-s26-27/', verifie: '2026-12-11',
  },
  {
    name: 'HYROX Paris Grand Palais',
    // Du 8 au 12 avril 2027, Grand Palais.
    city: 'Paris', country: 'FR', raceDate: '2027-04-08', discipline: 'hyrox',
    registrationStatus: 'bientot', website: 'https://hyrox.com/event/hyrox-paris-grand-palais-s26-27/',
    source: 'https://hyrox.com/event/hyrox-paris-grand-palais-s26-27/', verifie: '2026-12-11',
  },
  {
    name: 'HYROX Lyon',
    // Du 12 au 16 mai 2027, Eurexpo, Chassieu (2e édition).
    city: 'Lyon', country: 'FR', raceDate: '2027-05-12', discipline: 'hyrox',
    registrationStatus: 'bientot', website: 'https://hyrox.com/event/hyrox-lyon-s26-27/',
    source: 'https://hyrox.com/event/hyrox-lyon-s26-27/', verifie: '2026-12-11',
  },
  {
    name: 'HYROX Gent',
    // Du 17 au 20 décembre 2026, Flanders Expo.
    city: 'Ghent', country: 'BE', raceDate: '2026-12-17', discipline: 'hyrox',
    website: 'https://hyrox.com/event/hyrox-gent/',
    source: 'https://hyrox.com/event/hyrox-gent/', verifie: '2026-12-11',
  },
  {
    name: 'HYROX Manchester',
    // Du 20 au 31 janvier 2027, Manchester Central.
    city: 'Manchester', country: 'GB', raceDate: '2027-01-20', discipline: 'hyrox',
    website: 'https://hyrox.com/event/hyrox-manchester/',
    source: 'https://hyrox.com/event/hyrox-manchester/', verifie: '2026-12-11',
  },
  {
    name: 'HYROX Amsterdam',
    // Du 22 au 24 puis du 27 au 31 janvier 2027, RAI Amsterdam.
    city: 'Amsterdam', country: 'NL', raceDate: '2027-01-22', discipline: 'hyrox',
    website: 'https://hyrox.com/event/hyrox-amsterdam/',
    source: 'https://hyrox.com/event/hyrox-amsterdam/', verifie: '2026-12-11',
  },
  {
    name: 'HYROX Verona',
    // Du 28 au 31 janvier 2027, Fiera di Verona.
    city: 'Verona', country: 'IT', raceDate: '2027-01-28', discipline: 'hyrox',
    website: 'https://hyrox.com/event/hyrox-verona/',
    source: 'https://hyrox.com/event/hyrox-verona/', verifie: '2026-12-11',
  },
  {
    name: 'HYROX Basel',
    // Du 12 au 14 février 2027, Messe Basel.
    city: 'Basel', country: 'CH', raceDate: '2027-02-12', discipline: 'hyrox',
    website: 'https://hyrox.com/event/hyrox-basel/',
    source: 'https://hyrox.com/event/hyrox-basel/', verifie: '2026-12-11',
  },
  {
    name: 'HYROX Vienna',
    // Du 19 au 21 février 2027, Vienna Congress and Convention Center.
    city: 'Vienna', country: 'AT', raceDate: '2027-02-19', discipline: 'hyrox',
    website: 'https://hyrox.com/event/hyrox-vienna/',
    source: 'https://hyrox.com/event/hyrox-vienna/', verifie: '2026-12-11',
  },
  {
    name: 'HYROX Glasgow',
    // Du 10 au 14 mars 2027, Scottish Event Campus.
    city: 'Glasgow', country: 'GB', raceDate: '2027-03-10', discipline: 'hyrox',
    website: 'https://hyrox.com/event/hyrox-glasgow-2/',
    source: 'https://hyrox.com/event/hyrox-glasgow-2/', verifie: '2026-12-11',
  },
  {
    name: 'HYROX Madrid',
    // Du 17 au 21 mars 2027, Barajas.
    city: 'Madrid', country: 'ES', raceDate: '2027-03-17', discipline: 'hyrox',
    website: 'https://hyrox.com/event/hyrox-madrid/',
    source: 'https://hyrox.com/event/hyrox-madrid/', verifie: '2026-12-11',
  },
  {
    name: 'HYROX Copenhagen',
    // Du 25 au 28 mars 2027, Bella Center.
    city: 'Copenhagen', country: 'DK', raceDate: '2027-03-25', discipline: 'hyrox',
    website: 'https://hyrox.com/event/hyrox-copenhagen/',
    source: 'https://hyrox.com/event/hyrox-copenhagen/', verifie: '2026-12-11',
  },
  {
    name: 'HYROX Rotterdam',
    // Du 1er au 4 avril 2027, Ahoy Rotterdam.
    city: 'Rotterdam', country: 'NL', raceDate: '2027-04-01', discipline: 'hyrox',
    registrationStatus: 'bientot', website: 'https://hyrox.com/event/hyrox-rotterdam/',
    source: 'https://hyrox.com/event/hyrox-rotterdam/', verifie: '2026-12-11',
  },
  {
    name: 'HYROX Warsaw',
    // Du 7 au 11 avril 2027, stade national.
    city: 'Warsaw', country: 'PL', raceDate: '2027-04-07', discipline: 'hyrox',
    website: 'https://hyrox.com/event/hyrox-warsaw-26-27/',
    source: 'https://hyrox.com/event/hyrox-warsaw-26-27/', verifie: '2026-12-11',
  },
  {
    name: 'HYROX Cologne',
    // Du 8 au 11 avril 2027, Koelnmesse (FIBO).
    city: 'Cologne', country: 'DE', raceDate: '2027-04-08', discipline: 'hyrox',
    website: 'https://hyrox.com/event/all-inclusive-fitness-hyrox-cologne/',
    source: 'https://hyrox.com/event/all-inclusive-fitness-hyrox-cologne/', verifie: '2026-12-11',
  },
  {
    name: 'HYROX London Olympia',
    // Du 24 avril au 2 mai 2027, Olympia London.
    city: 'London', country: 'GB', raceDate: '2027-04-24', discipline: 'hyrox',
    website: 'https://hyrox.com/event/hyrox-london-olympia-2/',
    source: 'https://hyrox.com/event/hyrox-london-olympia-2/', verifie: '2026-12-11',
  },
  {
    name: 'HYROX Hong Kong',
    // Du 7 au 10 janvier 2027, AsiaWorld-Expo (épreuve de saison, pas les championnats du monde).
    city: 'Hong Kong', country: 'HK', raceDate: '2027-01-07', discipline: 'hyrox',
    website: 'https://hyrox.com/event/hyrox-hong-kong/',
    source: 'https://hyrox.com/event/hyrox-hong-kong/', verifie: '2026-12-11',
  },
  {
    name: 'HYROX Chicago',
    // Du 11 au 15 février 2027, Navy Pier.
    city: 'Chicago', country: 'US', raceDate: '2027-02-11', discipline: 'hyrox',
    website: 'https://hyrox.com/event/hyrox-chicago-26-27/',
    source: 'https://hyrox.com/event/hyrox-chicago-26-27/', verifie: '2026-12-11',
  },
  {
    name: 'HYROX Las Vegas',
    // Du 12 au 14 mars 2027, Las Vegas Convention Center.
    city: 'Las Vegas', country: 'US', raceDate: '2027-03-12', discipline: 'hyrox',
    website: 'https://hyrox.com/event/hyrox-las-vegas-26-27/',
    source: 'https://hyrox.com/event/hyrox-las-vegas-26-27/', verifie: '2026-12-11',
  },
];

// Ce qui sort en SQL, dans l'ordre des colonnes de l'INSERT.
function litteral(valeur) {
  if (valeur === null || valeur === undefined) return 'NULL';
  if (typeof valeur === 'number') return String(valeur);
  // Une seule façon d'échapper une chaîne SQL, et elle s'applique aussi aux apostrophes des noms
  // de ville. Ce fichier est généré, pas concaténé depuis une entrée d'utilisateur.
  return "'" + valeur.replace(/'/g, "''") + "'";
}

function litteralDeListe(liste) {
  if (!liste) return 'NULL';
  return "'{" + liste.map((n) => String(n)).join(',') + "}'";
}

// Les champs qui, s'ils sont donnés et que la validation du serveur les refuse, doivent faire
// ÉCHOUER le script : une valeur qui disparaît en silence est une donnée perdue sans que personne le
// sache. Le serveur, lui, les efface sans bruit — c'est sa règle, pas celle de ce fichier.
const CHAMPS_CONTROLES = [
  'country', 'distancesKm', 'surface', 'profile', 'startTime', 'registrationStatus',
  'registrationUrl', 'registrationOpens', 'website',
];

// LES COURSES SUR ROUTE DE TOUTES DISTANCES (25 novembre 2026) : semis, 10 km, 5 km, 15 km, 20 km,
// 10 miles… 166 courses de 40 pays, dans db/courses_route.json plutôt qu'ici, parce qu'elles
// portent chacune deux champs de plus que les autres : `dateCitee`, la phrase EXACTE de la source
// qui donne la date, et `controle`, ce qui l'a confirmée. Chaque source a été retéléchargée et la
// date retrouvée écrite sur la page (163 par un contrôle automatique, 3 relues à la main : une date
// en chinois, « 24-OCT-2027 », « DO 31.12. » sous « PROGRAMM 2026 »). Mêmes règles que plus haut :
// une date seulement publiée par un agrégateur, ou un week-end sans le jour de la course, n'entre
// pas ; un format repris de l'édition passée non plus (Sydney et Perth n'ont donc pas de distance).
// Le calendrier de la FFA n'a pas été lu : son robots.txt interdit la lecture automatique.
COURSES.push(...require('./courses_route.json').courses);

const vues = new Set();
const lignes = [];
const passees = [];
const ecrites = [];
for (const brute of COURSES) {
  // Même porte que le serveur : si une entrée de cette liste ne passerait pas `create`, elle ne
  // doit pas entrer par la porte de service.
  const { erreur, course } = nettoyerCourse(brute, '1970-01-01');
  if (erreur) throw new Error(`« ${brute.name} » refusée : ${erreur}`);
  if (course.nameKey !== normaliser(brute.name)) throw new Error('clé incohérente');
  if (!DISCIPLINES.includes(course.discipline)) throw new Error('discipline inconnue');
  for (const champ of CHAMPS_CONTROLES) {
    const donne = brute[champ];
    const vide = donne === undefined || donne === null;
    if (!vide && course[champ] === null) throw new Error(`« ${brute.name} » : ${champ} refusé`);
  }
  if (brute.surface && !SURFACES.includes(brute.surface)) throw new Error(`surface inconnue : ${brute.name}`);
  if (brute.profile && !PROFILS.includes(brute.profile)) throw new Error(`profil inconnu : ${brute.name}`);
  if (brute.registrationStatus && !STATUTS_INSCRIPTION.includes(brute.registrationStatus)) {
    throw new Error(`statut inconnu : ${brute.name}`);
  }

  // Les courses déjà passées ne sont pas rendues par l'app : y en avoir une serait une ligne morte.
  // Deux cas à ne pas confondre. Une course dont la date était DÉJÀ passée le jour où elle a été
  // relue (`verifie`) est une erreur de saisie (2026 tapé pour 2027) : le script s'arrête. Une
  // course passée DEPUIS son relevé a simplement vieilli : elle reste ici, avec sa source, mais
  // n'est plus écrite dans le SQL (sa ligne en base est gardée par l'index UNIQUE). La seule
  // exception est Nice-Cannes, semée avant cette liste.
  if (brute.name !== 'Marathon des Alpes-Maritimes Nice-Cannes') {
    const relue = jourValide(brute.verifie) || AUJOURDHUI;
    if (course.raceDate < relue) throw new Error(`« ${brute.name} » était déjà passée le ${relue} : ${course.raceDate}`);
  }
  const vieillie = course.raceDate < AUJOURDHUI && brute.name !== 'Marathon des Alpes-Maritimes Nice-Cannes';
  const doublon = `${course.nameKey}|${course.raceDate}`;
  if (vues.has(doublon)) throw new Error(`doublon dans la liste : ${brute.name}`);
  vues.add(doublon);

  // Une caractéristique sans source n'a pas sa place : `source` et `verifie` vont ensemble, et dès
  // qu'une course porte autre chose que son nom, sa date, sa ville et son pays, il lui faut les deux.
  const verifie = jourValide(brute.verifie);
  if (brute.verifie && !verifie) throw new Error(`date de vérification invalide : ${brute.name}`);
  if (verifie && !/^https?:\/\/[^\s]+$/.test(brute.source || '')) {
    throw new Error(`« ${brute.name} » : une vérification sans adresse de source`);
  }
  if (verifie && verifie > AUJOURDHUI) throw new Error(`« ${brute.name} » vérifiée dans le futur`);
  const porteDesCaracteristiques = ['distancesKm', 'surface', 'profile', 'startTime', 'registrationStatus',
    'registrationUrl', 'registrationOpens'].some((c) => course[c] !== null);
  if (porteDesCaracteristiques && !verifie) throw new Error(`« ${brute.name} » : caractéristiques sans source`);
  // Une ouverture d'inscription annoncée n'a de sens que pour une inscription pas encore ouverte.
  if (course.registrationOpens && course.registrationStatus !== 'bientot') {
    throw new Error(`« ${brute.name} » : registrationOpens sans statut « bientot »`);
  }
  if (vieillie) { passees.push(`${brute.name} (${course.raceDate})`); continue; }

  ecrites.push(course);
  lignes.push('  (' + [
    litteral(course.name), litteral(course.nameKey), litteral(course.city),
    litteral(course.raceDate), litteral(course.distanceKm), litteral(course.elevationGainM),
    litteral(course.discipline), litteral(course.website),
    litteral(course.country), litteralDeListe(course.distancesKm), litteral(course.surface),
    litteral(course.profile), litteral(course.startTime), litteral(course.registrationStatus),
    litteral(course.registrationUrl), litteral(course.registrationOpens), litteral(verifie),
  ].join(', ') + ')');
}

// Ce que la requête de vérification doit retrouver : les courses écrites dont la date n'est pas
// passée (Nice-Cannes, gardée pour l'index, l'est).
const aVenir = ecrites.filter((c) => c.raceDate >= AUJOURDHUI);
const parDiscipline = {};
for (const c of aVenir) parDiscipline[c.discipline] = (parDiscipline[c.discipline] || 0) + 1;
const resume = Object.entries(parDiscipline).sort((a, b) => b[1] - a[1]).map(([k, v]) => `${k} ${v}`).join(', ');

// Comment une ligne qui existe DÉJÀ reçoit ses caractéristiques. `races.is_seeded` : la ligne est à
// ce script, qui réécrit ; sinon c'est celle d'un coureur, dont on ne complète que le vide.
const STABLES = ['country', 'distances_km', 'surface', 'profile', 'start_time'];
const INSTANTANES = ['registration_status', 'registration_url', 'registration_opens', 'verified_on'];
const miseAJour = [
  ...STABLES.map((c) => `  ${c} = CASE WHEN races.is_seeded THEN EXCLUDED.${c} ELSE COALESCE(races.${c}, EXCLUDED.${c}) END`),
  ...INSTANTANES.map((c) => `  ${c} = CASE WHEN races.is_seeded THEN EXCLUDED.${c} ELSE races.${c} END`),
  // Le site d'une course semée n'est jamais effacé ni remplacé ; il est seulement complété s'il manque.
  '  website = COALESCE(races.website, EXCLUDED.website)',
].join(',\n');

const COLONNES = 'name, name_key, city, race_date, distance_km, elevation_gain_m, discipline, website,\n'
  + '                   country, distances_km, surface, profile, start_time, registration_status,\n'
  + '                   registration_url, registration_opens, verified_on, created_by, is_seeded';

const instruction = `INSERT INTO races (${COLONNES})
SELECT v.name, v.name_key, v.city, v.race_date::date, v.distance_km::numeric, v.elevation_gain_m::int,
       v.discipline, v.website, v.country, v.distances_km::numeric[], v.surface, v.profile, v.start_time,
       v.registration_status, v.registration_url, v.registration_opens::date, v.verified_on::date, NULL, true
FROM (VALUES
${lignes.join(',\n')}
) AS v (name, name_key, city, race_date, distance_km, elevation_gain_m, discipline, website,
        country, distances_km, surface, profile, start_time, registration_status,
        registration_url, registration_opens, verified_on)
ON CONFLICT (name_key, race_date) DO UPDATE SET
${miseAJour};
`;

const corps = `-- GÉNÉRÉ PAR db/semer_courses.js — NE PAS MODIFIER À LA MAIN.
-- Relancer \`node db/semer_courses.js\` après avoir mis la liste à jour dans ce script.
--
-- Les ${ecrites.length} courses que l'app connaît d'avance, avec leurs caractéristiques relevées à la
-- source de l'organisateur le ${AUJOURDHUI} (adresse et jour de chaque relevé : dans le script). Tout le
-- reste se crée depuis l'app, par les coureurs eux-mêmes : une page de course n'a pas besoin d'un
-- catalogue mondial pour servir, elle a besoin que la course que TOI tu prépares existe.
--
-- \`created_by\` reste NULL : personne n'a créé ces pages, elles étaient là. \`is_seeded\` les fait
-- passer avant les saisies approximatives du même événement dans la recherche.
--
-- IDEMPOTENT. Une course qui existe déjà (même nom replié, même jour) n'est jamais dupliquée :
--   - si elle est SEMÉE, ses colonnes de caractéristiques sont réécrites (le statut d'inscription
--     d'aujourd'hui remplace celui de la dernière fois) ;
--   - si c'est la saisie d'un coureur, on ne complète que ce qui lui manque, jamais son statut
--     d'inscription ni sa date de vérification. Rien de ce qu'il a tapé n'est écrasé.
${instruction}`;

// Le fichier à coller d'un seul bloc dans la console Neon : les colonnes (les mêmes que
// db/schema.sql, idempotentes), puis les courses.
const colonnes = `-- À COLLER DANS LA CONSOLE NEON (SQL Editor), EN UNE FOIS.
-- GÉNÉRÉ PAR db/semer_courses.js — NE PAS MODIFIER À LA MAIN.
--
-- Deux temps : les colonnes des caractéristiques d'une course (pays, formats, surface, profil,
-- heure de départ, statut d'inscription), puis les ${ecrites.length} courses que l'app connaît d'avance.
-- Tout est idempotent — \`ADD COLUMN IF NOT EXISTS\`, \`ON CONFLICT … DO UPDATE\` limité aux colonnes
-- nouvelles — donc le relancer ne crée rien en double, n'efface rien, et ne touche à aucune valeur
-- qu'un coureur a saisie.
--
-- Il suppose que la table \`races\` existe (db/A_COLLER_courses.sql, ou db/schema.sql). Les colonnes
-- sont aussi dans db/schema.sql, que le déploiement applique : coller ce fichier avant ou après
-- revient au même.

-- ===== 1. LES COLONNES =====

ALTER TABLE races ADD COLUMN IF NOT EXISTS country TEXT;
ALTER TABLE races ADD COLUMN IF NOT EXISTS distances_km NUMERIC[];
ALTER TABLE races ADD COLUMN IF NOT EXISTS surface TEXT;
ALTER TABLE races ADD COLUMN IF NOT EXISTS profile TEXT;
ALTER TABLE races ADD COLUMN IF NOT EXISTS start_time TEXT;
ALTER TABLE races ADD COLUMN IF NOT EXISTS registration_status TEXT;
ALTER TABLE races ADD COLUMN IF NOT EXISTS registration_url TEXT;
ALTER TABLE races ADD COLUMN IF NOT EXISTS registration_opens DATE;
ALTER TABLE races ADD COLUMN IF NOT EXISTS verified_on DATE;
CREATE INDEX IF NOT EXISTS idx_races_country ON races (country);

-- ===== 2. LES COURSES =====

${instruction}
-- ===== 3. VÉRIFICATION (facultatif) =====
-- Le nombre de courses semées à venir, par discipline. Ce fichier en écrit ${aVenir.length} à partir du
-- ${AUJOURDHUI} : ${resume}.
-- La base peut en avoir un peu plus (courses semées les fois précédentes et pas reprises ici),
-- jamais moins.
SELECT discipline, count(*) AS courses
FROM races
WHERE is_seeded AND race_date >= DATE '${AUJOURDHUI}'
GROUP BY discipline
ORDER BY courses DESC;
`;

const cible = path.join(__dirname, 'courses_semees.sql');
const aColler = path.join(__dirname, 'A_COLLER_courses_monde.sql');
fs.writeFileSync(cible, corps, 'utf8');
fs.writeFileSync(aColler, colonnes, 'utf8');

const parPays = {};
for (const c of ecrites) parPays[c.country] = (parPays[c.country] || 0) + 1;
process.stdout.write(`${ecrites.length} courses écrites dans ${cible}\n`);
if (passees.length) process.stdout.write(`${passees.length} passées depuis leur relevé, gardées ici mais pas écrites : ${passees.join(', ')}\n`);
process.stdout.write(`et dans ${aColler}\n`);
process.stdout.write(`${Object.keys(parPays).length} pays : ${Object.entries(parPays).map(([k, v]) => `${k} ${v}`).join(', ')}\n`);
