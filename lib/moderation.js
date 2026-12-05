// Le filtre de contenu exigé par la règle 1.2 de l'App Store (« a method for filtering
// objectionable material »), à côté du signalement et du blocage (api/moderation/[action].js) :
// il arrête les cas évidents au moment de l'écriture, le signalement rattrape le reste.
//
// Une liste noire assumée, pas un classifieur. Elle garde les noms (personne, club, itinéraire)
// ET les textes libres que d'autres lisent (commentaires, messages, notes, sorties de club).
//
// # POURQUOI LA COMPARAISON SE FAIT MOT À MOT (5 décembre 2026)
//
// Le filtre retirait d'abord TOUS les espaces, puis cherchait chaque terme comme une sous-chaîne.
// C'était fait pour attraper « f u c k » dans un nom court. Dans une phrase, il collait les mots
// entre eux et trouvait des insultes qui n'y étaient pas : « pas pu te répondre » contient
// « pute » (pas-PU-TE), « Les Computers » aussi, et « je suis en retard » contenait « retard ».
// L'app répondait « Ce message n'est pas autorisé » à des phrases ordinaires.
//
// Le texte est donc découpé en MOTS. Un terme est trouvé s'il est un mot entier, éventuellement
// accordé (pluriel, féminin). Les lettres isolées qui se suivent sont recollées avant la
// comparaison (« f u c k », « s.a.l.o.p.e ») : c'est le seul contournement par espacement qui
// existe vraiment, et il ne fabrique pas de faux mots à partir de mots réels.
//
// Les injures anglaises qui ne sont le début d'aucun mot courant (FORTES) sont aussi cherchées à
// l'intérieur d'un mot (« xXfuckerXx »). Les autres non : « pute » est dans « dispute »,
// « computer », « députée ».
//
// « retard » a été retiré de la liste. En anglais c'est une insulte, en français c'est le mot de
// tous les jours (« en retard ») ; dans une app de course francophone, il bloquait bien plus de
// messages honnêtes qu'il n'en arrêtait de méchants. « retarded », sans ambiguïté, reste.
const FORTES = ['fuck', 'cunt', 'nigger', 'nigga', 'faggot', 'asshole', 'bitch', 'shit'];
const MOTS = [
  'retarded', 'pute', 'salope', 'connard', 'connasse', 'encule', 'batard', 'negre', 'niquer',
];
// Les terminaisons d'accord admises derrière un terme (« connards », « enculée », « bâtardes »).
const ACCORDS = ['', 's', 'e', 'es', 'ee', 'ees', 'x', 'ed', 'er', 'ers', 'ing'];

function replier(texte) {
  return texte
    .toLowerCase()
    .normalize('NFD').replace(/[̀-ͯ]/g, ''); // les accents
}

// Le leetspeak d'un mot : « @ » et « 4 » pour a, « 0 » pour o, « 1 » et « ! » pour i, « 3 » pour
// e, « $ » et « 5 » pour s.
function decoder(mot) {
  return mot
    .replace(/[@4]/g, 'a')
    .replace(/[0]/g, 'o')
    .replace(/[1!]/g, 'i')
    .replace(/[3]/g, 'e')
    .replace(/[$5]/g, 's')
    .replace(/[^a-z0-9]/g, '');
}

// Les mots d'un texte, leetspeak décodé, lettres isolées consécutives recollées.
function mots(texte) {
  const bruts = replier(texte).split(/[^a-z0-9@$!]+/).filter(Boolean).map(decoder).filter(Boolean);
  const sortie = [];
  let lettres = '';
  for (const m of bruts) {
    if (m.length === 1) { lettres += m; continue; }
    if (lettres) { sortie.push(lettres); lettres = ''; }
    sortie.push(m);
  }
  if (lettres) sortie.push(lettres);
  return sortie;
}

function estUnMotInterdit(mot) {
  if (FORTES.some((f) => mot.includes(f))) return true;
  return MOTS.some((t) => mot.startsWith(t) && ACCORDS.includes(mot.slice(t.length)));
}

function containsObjectionableContent(text) {
  if (!text || typeof text !== 'string') return false;
  return mots(text).some(estUnMotInterdit);
}

module.exports = { containsObjectionableContent };
