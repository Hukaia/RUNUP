// LES OUTILS DU COACH : ce que le coach a le droit de changer au programme.
//
// Défini côté serveur et nulle part ailleurs, pour la même raison que `ALLOWED_MODEL` et
// `MAX_TOKENS_CAP` dans `api/coach.js` : l'app peut demander à ne PAS avoir d'outils
// (`allow_actions`), ou une liste plus ANCIENNE (`actions_version`), elle ne peut pas en ajouter. Un client trafiqué ne peut donc pas s'inventer une action que le vrai programme
// n'implémente pas — et surtout, la liste des choses qu'une conversation peut modifier reste
// lisible d'un seul endroit.
//
// Pas de `strict: true`, volontairement : il obligerait à déclarer les champs facultatifs en
// unions nullables, et un schéma que l'API refuserait ne dégraderait pas le coach — il le
// couperait net, pour tout le monde, sur chaque message. La validation réelle est de toute façon
// côté app (`CoachAction.make` et `TrainingEase.sanitized`), qui doit se défier de ces valeurs
// même quand le schéma est respecté.
//
// VERSIONNÉS (21 décembre 2026). Une app ne reçoit que les outils qu'elle sait appliquer : elle
// annonce sa version dans `actions_version`. Une app plus ancienne qui recevrait
// `replace_todays_session` verrait `CoachAction.make` rendre `nil` pendant que le coach écrit
// « c'est changé » : la panne même que ces outils corrigent. Sans version, c'est la liste 1, à
// l'identique de ce que les builds déjà publiés ont toujours reçu.
const OUTILS_V1 = [
  {
    name: 'ease_training_load',
    description:
      "Allège durablement le programme : plafonne la durée des séances et/ou remplace le travail de vitesse par de l'endurance souple, jusqu'à une date. À utiliser quand une gêne, une blessure légère, une fatigue ou une contrainte de temps doit se voir dans le programme des prochains jours — pas pour une seule séance (utilise move_todays_session) ni pour un conseil sans effet sur le plan. Remplace l'allègement en cours s'il y en a un.",
    input_schema: {
      type: 'object',
      properties: {
        max_minutes: {
          type: 'integer',
          description: "Durée maximale d'une séance, en minutes. Omettre s'il n'y a pas de plafond à poser.",
        },
        no_speed_work: {
          type: 'boolean',
          description: "true pour remplacer fractionnés et séances de seuil par de l'endurance souple.",
        },
        until: {
          type: 'string',
          description: "Dernier jour où l'allègement s'applique, inclus, au format AAAA-MM-JJ.",
        },
        reason: {
          type: 'string',
          description: 'Motif court affiché sur les séances concernées, ex. « Tendinite — endurance souple ». Moins de 80 caractères.',
        },
      },
      required: ['no_speed_work', 'until', 'reason'],
    },
  },
  {
    name: 'set_sensitive_area',
    description:
      "Signale une zone du corps sensible, ce qui allège durablement les séances à impact. Utiliser « none » pour lever un signalement devenu inutile.",
    input_schema: {
      type: 'object',
      properties: {
        area: {
          type: 'string',
          enum: ['knee', 'ankle', 'back', 'other', 'none'],
          description: 'Zone concernée, ou « none » pour lever le signalement.',
        },
      },
      required: ['area'],
    },
  },
  {
    name: 'set_running_days',
    description:
      "Change les jours de la semaine où elle court, et éventuellement le jour de la sortie longue. À utiliser quand ses contraintes ont changé pour de bon — pas pour décaler une seule séance.",
    input_schema: {
      type: 'object',
      properties: {
        days: {
          type: 'array',
          items: { type: 'integer' },
          description: 'Jours de course. 0 = lundi, 6 = dimanche. Au moins deux jours.',
        },
        long_run_day: {
          type: 'integer',
          description: 'Jour de la sortie longue, à choisir parmi days. Omettre pour le laisser tel quel.',
        },
      },
      required: ['days'],
    },
  },
  {
    name: 'move_todays_session',
    description:
      "Décale la séance du jour à demain, en l'échangeant avec ce qui y était prévu. Pour un imprévu ponctuel ; sans effet un jour de repos, ou si la séance est déjà faite.",
    input_schema: { type: 'object', properties: {} },
  },
  {
    name: 'resume_normal_training',
    description:
      "Lève tout : l'allègement en cours et le signalement de zone sensible. À utiliser quand elle va mieux et que le programme doit reprendre sa progression normale.",
    input_schema: { type: 'object', properties: {} },
  },
];

// Les deux outils de la version 2 : la coureuse annonce qu'elle fait autre chose que la séance du
// jour (« je fais une sortie longue de 50 min aujourd'hui »). Le coach répondait « ça marche »
// sans rien pouvoir changer, et la séance guidée restait le fractionné du plan.
const REMPLACER = {
  name: 'replace_todays_session',
  description:
    "Remplace la séance du jour par une sortie en endurance fondamentale de la durée qu'elle a choisie (une sortie longue à partir de 45 minutes). À utiliser quand elle annonce qu'elle court autre chose que la séance prévue aujourd'hui, ou qu'elle veut courir un jour de repos. Valable pour aujourd'hui seulement ; sans effet si la séance du jour est déjà faite.",
  input_schema: {
    type: 'object',
    properties: {
      minutes: {
        type: 'integer',
        description: 'Durée de la séance, en minutes, entre 15 et 150.',
      },
    },
    required: ['minutes'],
  },
};

const ECHANGER = {
  name: 'swap_todays_session',
  description:
    "Échange la séance du jour avec celle d'un autre jour de sa semaine : elle fait aujourd'hui la séance de ce jour-là, et ce jour-là reçoit celle d'aujourd'hui. À utiliser quand elle veut faire aujourd'hui une séance prévue un autre jour (sa sortie longue, son fractionné). Refusé si l'un des deux jours est déjà fait.",
  input_schema: {
    type: 'object',
    properties: {
      with_day: {
        type: 'integer',
        description: "Le jour avec lequel échanger, dans la semaine en cours. 0 = lundi, 6 = dimanche.",
      },
    },
    required: ['with_day'],
  },
};

const OUTILS_V2 = [
  ...OUTILS_V1.map((outil) =>
    outil.name === 'ease_training_load'
      ? {
          ...outil,
          description: outil.description.replace(
            'pas pour une seule séance (utilise move_todays_session)',
            'pas pour une seule séance (utilise replace_todays_session, swap_todays_session ou move_todays_session)',
          ),
        }
      : outil,
  ),
  REMPLACER,
  ECHANGER,
];

const VERSION_LA_PLUS_RECENTE = 2;

// La liste d'outils d'une version annoncée par l'app. Tout ce qui n'est pas un entier connu (rien,
// une chaîne, 0, 99) retombe sur la liste la plus sûre pour ce qu'il dit : rien ou n'importe quoi
// d'inférieur à 2, la version 1 ; une version future, la plus récente que ce serveur connaît.
function outilsDuCoach(version) {
  if (Number.isInteger(version) && version >= 2) return OUTILS_V2;
  return OUTILS_V1;
}

module.exports = { outilsDuCoach, OUTILS_V1, OUTILS_V2, VERSION_LA_PLUS_RECENTE };
