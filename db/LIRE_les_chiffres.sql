-- À COLLER DANS LA CONSOLE NEON (SQL Editor). LECTURE SEULE : ne modifie rien.
--
-- Les chiffres que le serveur de Haizo connaît, en une seule table (rubrique, mesure, valeur).
-- Ce que ces chiffres NE SONT PAS, pour les lire juste :
--   · Un « compte » n'existe que pour qui s'est connecté au Club. Quelqu'un qui utilise Haizo
--     sans se connecter n'est PAS dans `users`, et ses courses ne remontent pas au serveur.
--   · Une « course » côté serveur est une sortie PUBLIÉE au club ou au fil (activities).
--   · `events` (statistiques d'usage) ne reçoit rien sans un « oui » explicite. Depuis le
--     5 décembre 2026, la question est posée à la fin de l'inscription et une fois sur l'accueil.
--     La part de « oui » = appareils qui envoient (ligne 50) / installations d'App Store Connect.
--   · Les abonnements (lignes 90 et suivantes) viennent des notifications d'Apple, reçues depuis
--     que l'adresse est réglée dans App Store Connect. Rien n'y est rattaché à une personne.
-- Les installations restent dans App Store Connect.
WITH
comptes AS (SELECT id, created_at FROM users),
courses AS (SELECT user_id, created_at FROM activities WHERE type = 'run'),
premiere AS (SELECT user_id, min(created_at) AS t0 FROM courses GROUP BY user_id),
ev AS (SELECT * FROM events WHERE created_at >= now() - interval '90 days'),
-- L'entonnoir des 30 derniers jours : combien d'APPAREILS ont franchi chaque marche.
ent AS (SELECT anonymous_id, name, props FROM events
         WHERE created_at >= now() - interval '30 days' AND anonymous_id IS NOT NULL),
-- Les abonnements, en production seulement (le bac à sable, ce sont nos propres essais).
ab AS (SELECT * FROM abonnements_apple WHERE environnement = 'Production'),
essais AS (SELECT DISTINCT abonnement FROM ab WHERE type = 'SUBSCRIBED' AND offre_remise = 'FREE_TRIAL'),
dernier AS (SELECT DISTINCT ON (abonnement) abonnement, type, expire_le, renouvellement_auto
              FROM ab WHERE abonnement IS NOT NULL ORDER BY abonnement, signee_le DESC),
ouvertures AS (
  SELECT anonymous_id, date_trunc('day', created_at) AS jour
    FROM events WHERE name = 'app_opened' AND anonymous_id IS NOT NULL GROUP BY 1, 2),
premier_jour AS (SELECT anonymous_id, min(jour) AS j0 FROM ouvertures GROUP BY 1),
semaines AS (
  SELECT date_trunc('week', created_at) AS s, count(*) AS n, count(DISTINCT user_id) AS u
    FROM courses WHERE created_at >= now() - interval '8 weeks' GROUP BY 1)
SELECT * FROM (
  SELECT 1 AS ordre, 'Comptes' AS rubrique, 'comptes créés (total)' AS mesure, count(*)::text AS valeur FROM comptes
  UNION ALL SELECT 2, 'Comptes', 'comptes créés, 30 derniers jours', count(*)::text FROM comptes WHERE created_at >= now() - interval '30 days'
  UNION ALL SELECT 3, 'Comptes', 'comptes créés, 7 derniers jours', count(*)::text FROM comptes WHERE created_at >= now() - interval '7 days'
  UNION ALL SELECT 4, 'Comptes', 'comptes vus dans les 7 derniers jours (last_seen_at)', count(*)::text FROM users WHERE last_seen_at >= now() - interval '7 days'
  UNION ALL SELECT 10, 'Activation', 'comptes ayant publié au moins une course', count(*)::text FROM premiere
  UNION ALL SELECT 11, 'Activation', 'part des comptes ayant publié une course (%)',
    CASE WHEN (SELECT count(*) FROM comptes) = 0 THEN 'n/a'
         ELSE round(100.0 * (SELECT count(*) FROM premiere) / (SELECT count(*) FROM comptes), 1)::text END
  UNION ALL SELECT 20, 'Rétention (courses publiées)', 'ont recouru entre J1 et J7 après leur 1re course',
    count(*)::text FROM premiere p WHERE EXISTS (SELECT 1 FROM courses c WHERE c.user_id = p.user_id AND c.created_at >= p.t0 + interval '1 day' AND c.created_at < p.t0 + interval '8 days')
  UNION ALL SELECT 21, 'Rétention (courses publiées)', 'ont recouru entre J8 et J30',
    count(*)::text FROM premiere p WHERE EXISTS (SELECT 1 FROM courses c WHERE c.user_id = p.user_id AND c.created_at >= p.t0 + interval '8 days' AND c.created_at < p.t0 + interval '31 days')
  UNION ALL SELECT 22, 'Rétention (courses publiées)', '… parmi ceux dont la 1re course a plus de 30 jours',
    count(*)::text FROM premiere WHERE t0 < now() - interval '30 days'
  UNION ALL SELECT 30, 'Courses', 'courses publiées (total)', count(*)::text FROM courses
  UNION ALL SELECT 31 + row_number() OVER (ORDER BY s DESC), 'Courses par semaine',
    to_char(s, 'IYYY-"S"IW') || ' : courses / coureurs / par coureur',
    n || ' / ' || u || ' / ' || round(n::numeric / nullif(u, 0), 1) FROM semaines
  UNION ALL SELECT 50, 'Statistiques d''usage (90 j)', 'appareils qui ont dit oui et envoyé quelque chose', count(DISTINCT anonymous_id)::text FROM ev
  UNION ALL SELECT 51, 'Statistiques d''usage (90 j)', 'appareils qui ont ouvert l''app', count(DISTINCT anonymous_id)::text FROM ev WHERE name = 'app_opened'
  UNION ALL SELECT 52, 'Statistiques d''usage (90 j)', 'inscriptions terminées', count(*)::text FROM ev WHERE name = 'onboarding_finished'
  UNION ALL SELECT 53, 'Statistiques d''usage (90 j)', 'premières courses terminées', count(*)::text FROM ev WHERE name = 'first_run_completed'
  UNION ALL SELECT 54, 'Statistiques d''usage (90 j)', 'courses terminées', count(*)::text FROM ev WHERE name = 'run_completed'
  UNION ALL SELECT 55, 'Statistiques d''usage (90 j)', 'paywall affiché', count(*)::text FROM ev WHERE name = 'paywall_shown'
  UNION ALL SELECT 56, 'Statistiques d''usage (90 j)', 'achat commencé / terminé / annulé / échoué',
    (SELECT count(*) FROM ev WHERE name = 'purchase_started') || ' / ' || (SELECT count(*) FROM ev WHERE name = 'purchase_completed') || ' / ' ||
    (SELECT count(*) FROM ev WHERE name = 'purchase_cancelled') || ' / ' || (SELECT count(*) FROM ev WHERE name = 'purchase_failed')
  UNION ALL SELECT 57, 'Statistiques d''usage (90 j)', 'messages au coach', count(*)::text FROM ev WHERE name = 'coach_message_sent'
  UNION ALL SELECT 58, 'Statistiques d''usage (tout)', 'retour J1 : rouvert le lendemain du 1er jour / appareils',
    (SELECT count(*) FROM premier_jour p WHERE EXISTS (SELECT 1 FROM ouvertures o WHERE o.anonymous_id = p.anonymous_id AND o.jour = p.j0 + interval '1 day'))
    || ' / ' || (SELECT count(*) FROM premier_jour WHERE j0 < date_trunc('day', now()) - interval '1 day')
  UNION ALL SELECT 59, 'Statistiques d''usage (tout)', 'retour J7 : rouvert entre J7 et J13 / appareils',
    (SELECT count(*) FROM premier_jour p WHERE EXISTS (SELECT 1 FROM ouvertures o WHERE o.anonymous_id = p.anonymous_id AND o.jour >= p.j0 + interval '7 days' AND o.jour < p.j0 + interval '14 days'))
    || ' / ' || (SELECT count(*) FROM premier_jour WHERE j0 < date_trunc('day', now()) - interval '13 days')
  UNION ALL SELECT 60, 'Statistiques d''usage (tout)', 'retour J30 : rouvert entre J30 et J36 / appareils',
    (SELECT count(*) FROM premier_jour p WHERE EXISTS (SELECT 1 FROM ouvertures o WHERE o.anonymous_id = p.anonymous_id AND o.jour >= p.j0 + interval '30 days' AND o.jour < p.j0 + interval '37 days'))
    || ' / ' || (SELECT count(*) FROM premier_jour WHERE j0 < date_trunc('day', now()) - interval '36 days')
  UNION ALL SELECT 61, 'Statistiques d''usage (tout)', 'dernier événement reçu', coalesce(to_char(max(created_at), 'YYYY-MM-DD HH24:MI'), 'aucun') FROM events
  -- L'ENTONNOIR (30 j), en appareils. Chaque marche se lit par rapport à la précédente.
  UNION ALL SELECT 70, 'Entonnoir (30 j, appareils)', '1. inscription commencée', count(DISTINCT anonymous_id)::text FROM ent WHERE name = 'onboarding_started'
  UNION ALL SELECT 70 + o, 'Entonnoir (30 j, appareils)', (o + 1) || '. écran franchi : ' || e,
    (SELECT count(DISTINCT anonymous_id) FROM ent WHERE name = 'onboarding_step_completed' AND props->>'name' = e)::text
    FROM (VALUES (1, 'name'), (2, 'goal'), (3, 'running_days'), (4, 'level'), (5, 'analytics')) AS m(o, e)
  UNION ALL SELECT 76, 'Entonnoir (30 j, appareils)', '7. inscription terminée (plan créé)', count(DISTINCT anonymous_id)::text FROM ent WHERE name = 'onboarding_finished'
  UNION ALL SELECT 77, 'Entonnoir (30 j, appareils)', '8. offre affichée', count(DISTINCT anonymous_id)::text FROM ent WHERE name = 'paywall_shown'
  UNION ALL SELECT 78, 'Entonnoir (30 j, appareils)', '9. écran du plan ouvert', count(DISTINCT anonymous_id)::text FROM ent WHERE name = 'screen_viewed' AND props->>'screen' = 'plan'
  UNION ALL SELECT 79, 'Entonnoir (30 j, appareils)', '10. première course terminée', count(DISTINCT anonymous_id)::text FROM ent WHERE name = 'first_run_completed'
  UNION ALL SELECT 80, 'Entonnoir (30 j, appareils)', '11. achat terminé dans l''app', count(DISTINCT anonymous_id)::text FROM ent WHERE name = 'purchase_completed'
  -- LES ABONNEMENTS (notifications d'Apple, production).
  UNION ALL SELECT 90, 'Abonnements (Apple)', 'notifications reçues : production / bac à sable',
    (SELECT count(*) FROM abonnements_apple WHERE environnement = 'Production') || ' / ' || (SELECT count(*) FROM abonnements_apple WHERE environnement <> 'Production')
  UNION ALL SELECT 91, 'Abonnements (Apple)', 'essais gratuits commencés', count(*)::text FROM essais
  UNION ALL SELECT 92, 'Abonnements (Apple)', 'abonnements payants dès le départ (sans essai)',
    count(DISTINCT abonnement)::text FROM ab WHERE type = 'SUBSCRIBED' AND coalesce(offre_remise, '') <> 'FREE_TRIAL'
  UNION ALL SELECT 93, 'Abonnements (Apple)', 'essais devenus payants (premier renouvellement)',
    count(DISTINCT a.abonnement)::text FROM ab a JOIN essais e USING (abonnement) WHERE a.type = 'DID_RENEW'
  UNION ALL SELECT 94, 'Abonnements (Apple)', 'renouvellement automatique coupé (résiliation annoncée)',
    count(DISTINCT abonnement)::text FROM ab WHERE type = 'DID_CHANGE_RENEWAL_STATUS' AND sous_type = 'AUTO_RENEW_DISABLED'
  UNION ALL SELECT 95, 'Abonnements (Apple)', 'abonnements expirés (dont échec de paiement)',
    (SELECT count(DISTINCT abonnement) FROM ab WHERE type = 'EXPIRED') || ' (' || (SELECT count(DISTINCT abonnement) FROM ab WHERE type = 'EXPIRED' AND sous_type = 'BILLING_RETRY') || ')'
  UNION ALL SELECT 96, 'Abonnements (Apple)', 'remboursements', count(*)::text FROM ab WHERE type = 'REFUND'
  UNION ALL SELECT 97, 'Abonnements (Apple)', 'abonnements actifs aujourd''hui (dont qui ne se renouvelleront pas)',
    (SELECT count(*) FROM dernier WHERE expire_le > now() AND type NOT IN ('EXPIRED', 'REFUND', 'REVOKE'))
    || ' (' || (SELECT count(*) FROM dernier WHERE expire_le > now() AND type NOT IN ('EXPIRED', 'REFUND', 'REVOKE') AND renouvellement_auto = false) || ')'
  UNION ALL SELECT 98, 'Abonnements (Apple)', 'dernière notification reçue', coalesce(to_char(max(recue_le), 'YYYY-MM-DD HH24:MI'), 'aucune') FROM abonnements_apple
  -- LES NOTIFICATIONS TOUCHÉES (30 j), par genre : la mesure du chantier 7. Le bilan du dimanche
  -- se lit contre le nombre d'appareils qui ont couru (il ne part que pour une semaine courue).
  UNION ALL SELECT 100 + o, 'Notifications touchées (30 j)', k,
    (SELECT count(*) FROM ent WHERE name = 'notification_opened' AND props->>'kind' = k)::text
    || ' (' || (SELECT count(DISTINCT anonymous_id) FROM ent WHERE name = 'notification_opened' AND props->>'kind' = k) || ' appareils)'
    FROM (VALUES (1, 'weekly_recap'), (2, 'session_reminder'), (3, 'inactivity'), (4, 'push'), (5, 'other')) AS m(o, k)
  UNION ALL SELECT 106, 'Notifications touchées (30 j)', 'appareils qui ont terminé une course (repère)',
    count(DISTINCT anonymous_id)::text FROM ent WHERE name = 'run_completed'
  -- LES SIGNALEMENTS (30 j), la mesure du chantier 12, par écran d'origine. Un signalement
  -- « ouvert » n'est pas un message reçu : l'écart avec la boîte de contact dit combien
  -- renoncent au moment d'envoyer. « copied » : pas d'app de courriel sur le téléphone.
  UNION ALL SELECT 107 + o, 'Signalements (30 j)', s,
    (SELECT count(*) FROM ent WHERE name = 'problem_report_opened' AND props->>'screen' = s)::text
    || ' (dont copiés : ' || (SELECT count(*) FROM ent WHERE name = 'problem_report_opened' AND props->>'screen' = s AND props->>'channel' = 'copied') || ')'
    FROM (VALUES (0, 'end_of_run'), (1, 'activity'), (2, 'settings'), (3, 'club')) AS r(o, s)
  -- L'ACCÈS AU COACH (7 j), la mesure du chantier 9. « sans_preuve » doit tomber à 0 avant de
  -- poser COACH_EXIGE_ABONNEMENT=1 sur Vercel : ce sont les versions de l'app qui n'envoient pas
  -- encore la preuve d'abonnement. Après la bascule, les refus s'y comptent sous « preuve_… ».
  UNION ALL SELECT 110 + o, 'Accès au coach (7 j, appels)', m,
    coalesce((SELECT sum(count) FROM coach_usage WHERE key = 'acces:' || m AND day >= CURRENT_DATE - 6), 0)::text
    FROM (VALUES (1, 'abonnement'), (2, 'admin'), (3, 'sans_preuve'), (4, 'preuve_refusee_toleree'),
                 (5, 'preuve_signature'), (6, 'preuve_expire')) AS a(o, m)
  -- LES PALIERS ET LES COURSES PROPOSÉES (30 j), la mesure du chantier C du plan pratique : combien
  -- franchissent un premier 5 km, 10 km, semi ou marathon, à combien on a pu proposer des courses,
  -- et combien de courses proposées ont été ouvertes, depuis l'accueil ou depuis un palier.
  UNION ALL SELECT 120 + o, 'Paliers et courses proposées (30 j)', 'premier ' || d,
    (SELECT count(*) FROM ent WHERE name = 'milestone_reached' AND props->>'distance' = d)::text
    || ' (avec des courses proposées : ' || (SELECT count(*) FROM ent WHERE name = 'milestone_reached' AND props->>'distance' = d AND props->>'races' <> '0') || ')'
    FROM (VALUES (0, '5k'), (1, '10k'), (2, 'semi'), (3, 'marathon')) AS p(o, d)
  UNION ALL SELECT 125 + o, 'Paliers et courses proposées (30 j)', 'courses proposées ouvertes depuis ' || f,
    (SELECT count(*) FROM ent WHERE name = 'suggested_race_opened' AND props->>'from' = f)::text
    FROM (VALUES (0, 'home'), (1, 'milestone')) AS s(o, f)
  -- LE RITUEL DU MATIN (30 j), la mesure du chantier « la signature » : combien de réponses, et
  -- combien de personnes différentes y répondent ; puis, par forme, combien ont allégé la séance.
  UNION ALL SELECT 130, 'Rituel du matin (30 j)', 'réponses',
    (SELECT count(*) FROM ent WHERE name = 'morning_checkin')::text
    || ' (personnes : ' || (SELECT count(DISTINCT anonymous_id) FROM ent WHERE name = 'morning_checkin') || ')'
  UNION ALL SELECT 131 + o, 'Rituel du matin (30 j)', f,
    (SELECT count(*) FROM ent WHERE name = 'morning_checkin' AND props->>'forme' = f)::text
    || ' (séance allégée : ' || (SELECT count(*) FROM ent WHERE name = 'morning_checkin' AND props->>'forme' = f AND props->>'effet' LIKE 'allegee%') || ')'
    FROM (VALUES (0, 'pleine_forme'), (1, 'ca_va'), (2, 'coup_de_mou')) AS m(o, f)
  -- LES MONTRES DÉCLARÉES (30 j), la mesure du plan des montres : combien d'appareils ont déclaré
  -- chaque marque (un appareil qui a changé d'avis compte pour les deux). Elle dit quelle
  -- intégration construire d'abord.
  UNION ALL SELECT 140 + o, 'Montres déclarées (30 j)', b,
    (SELECT count(DISTINCT anonymous_id) FROM ent WHERE name = 'watch_declared' AND props->>'brand' = b)::text
    FROM (VALUES (0, 'appleWatch'), (1, 'garmin'), (2, 'coros'), (3, 'suunto'), (4, 'polar'),
                 (5, 'autre'), (6, 'aucune')) AS w(o, b)
) t
ORDER BY ordre;
