-- À COLLER DANS LA CONSOLE NEON (SQL Editor). LECTURE SEULE : ne modifie rien.
--
-- Les chiffres que le serveur de Haizo connaît, en une seule table (rubrique, mesure, valeur).
-- Ce que ces chiffres NE SONT PAS, pour les lire juste :
--   · Un « compte » n'existe que pour qui s'est connecté au Club. Quelqu'un qui utilise Haizo
--     sans se connecter n'est PAS dans `users`, et ses courses ne remontent pas au serveur.
--   · Une « course » côté serveur est une sortie PUBLIÉE au club ou au fil (activities).
--   · `events` (statistiques d'usage) ne reçoit rien sans un « oui » explicite ; depuis la
--     nouvelle inscription, ce « oui » n'est plus demandé qu'au fond des réglages.
-- Les installations, essais, abonnements et résiliations ne sont PAS sur ce serveur : ils se
-- lisent dans App Store Connect.
WITH
comptes AS (SELECT id, created_at FROM users),
courses AS (SELECT user_id, created_at FROM activities WHERE type = 'run'),
premiere AS (SELECT user_id, min(created_at) AS t0 FROM courses GROUP BY user_id),
ev AS (SELECT * FROM events WHERE created_at >= now() - interval '90 days'),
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
) t
ORDER BY ordre;
