# Check-up de Haizo (5 décembre 2026)

L'objectif n'est pas « pas de bug ». C'est une app qu'on installe, qu'on paie, qu'on rouvre chaque
semaine et qu'on recommande.

Chaque constat renvoie à une preuve :
- un extrait de code (`fichier:ligne`) ;
- une exécution contre une copie locale de la base (Postgres 16, vrais handlers du serveur) ;
- une mesure ;
- ou une source datée.

Les preuves complètes sont dans les rapports d'audit. Ils sont listés en fin de fichier.

**Ce qui n'a PAS pu être prouvé d'ici** est marqué *(à prouver)*, avec le geste qui le prouvera. Cette machine n'a ni Mac, ni iPhone, ni accès à GitHub ou à App Store Connect.

---

## 0. Les chiffres

**État : presque rien n'est mesuré. C'est le premier chantier.**

| Chiffre demandé | Où il devrait être | Mesuré aujourd'hui ? |
| --- | --- | --- |
| Installations | App Store Connect, Analytics | Oui, chez Apple. **En attente de ta capture.** |
| Comptes créés | Neon, `users.created_at` | Oui. `db/LIRE_les_chiffres.sql` les sort. **En attente.** |
| Première course enregistrée | Événement `first_run_completed` | **Non, en pratique** (voir 1). Le serveur ne voit que les courses *publiées* par les comptes Club. |
| Retour à J1, J7, J30 | `events.app_opened` ou App Store Connect (J1, J7, J28) | **Non côté app** (voir 1). Seulement les J1, J7 et J28 d'Apple, limités aux gens qui partagent leurs données d'analyse. |
| Courses par utilisateur actif et par semaine | Neon `activities` | Pour les comptes Club seulement. |
| Vues du paywall | Événement `paywall_shown` | **Non, en pratique** (voir 1). |
| Essais, abonnements, résiliations | App Store Connect | Oui, chez Apple seulement. **Le serveur n'en garde aucune trace.** Il ne reçoit pas les notifications d'Apple sur les abonnements. |

**Pourquoi presque rien ne remonte.**
1. Les statistiques d'usage ne partent qu'après un « oui » explicite (`Analytics.swift:393`, `guard consentement == .accepte`).
2. Depuis la nouvelle inscription (mi-novembre), ce « oui » n'est plus demandé nulle part dans le parcours. Il ne reste qu'un interrupteur dans Réglages, puis Plus de réglages (`MoreSettingsView.swift:587`).
3. Même la mesure du lancement (`launch_measured`) en dépend (`Diagnostics.swift:242-265`).

**Ce qu'il faut pour lire ces chiffres :**
- `db/LIRE_les_chiffres.sql`, à coller dans Neon : lecture seule, testé sur une copie de la base ;
- trois captures d'App Store Connect : Analytics Aperçu, Rétention, Abonnements.

**Note : 1 sur 10.**

**Écart avec Strava ou Runna.** Eux pilotent chaque écran par des cohortes. Nous ne savons pas combien de personnes finissent l'inscription.

---

## 1. Zéro défaut

| Point | État et preuve | Note sur 10 |
| --- | --- | --- |
| Lancement à froid en moins de 2 s | *(à prouver)* Aucun chiffre n'a jamais été relevé. La mesure s'arrête au premier écran, alors que l'accueil arrive environ 1,4 s plus tard (`HZLancement.swift:26-28`). Il y a aussi du travail synchrone au lancement. | 4 |
| Plantages | **Bloquant, ouvert.** Quatre « applaudir » écrivent à un index périmé après une requête réseau : `WallView.swift:611-628`, `PublicProfileView.swift:372-377`, `ClubStore.swift:564-570`. Sanitizers et fuites mémoire : aucun job dans la CI *(à prouver)*. | 4 |
| GPS en conditions réelles | Réglage sain : précision maximale, type fitness, pas de pause iOS (13 tests de filtrage). **Majeur** : avec « Position exacte » désactivée, la distance reste à 0 km. **Majeur** : l'enregistrement de secours est effacé avant la sauvegarde en fin de course. Voix sans mode audio en arrière-plan. Comparaison à une montre, batterie sur 2 h *(à prouver sur iPhone)*. | 5 |
| Hors ligne, connexion lente | Bon : 13 requêtes avec délai, file d'envoi au club idempotente (prouvée sur Postgres : 201, puis 200 doublon, 1 ligne). | 7 |
| Santé et montres, sans doublon | **Majeur** : doublons possibles montre + téléphone et montre + import Santé. Une sortie synchronisée plus de 24 h après la dernière ouverture n'est jamais importée. La montre ne récupère pas une séance après un plantage. | 4 |
| Trois langues | Aucun texte provisoire, 2549 clés traduites. **Majeur** : les alertes vocales d'allure sont dites en français par une voix anglaise ou espagnole (`LiveRunViewModel.swift:702,705`). Titres de séance coupés sur la carte du plan : 12 sur 73 en français, 8 en anglais, 10 en espagnol (mesuré avec la police de l'app). La note « blessure » donne « ta genou ». | 6 |
| DA | Plus d'ancien système, garde des valeurs en dur au vert (mais elle ne lit ni le widget ni la montre). Blanc sur rose : 3,91:1, acceptable seulement à partir de 20 pt gras. **Blanc sur l'accent vert : 3,17:1**, sur le bleu : 4,4988:1, tous deux sous le seuil de 4,5:1 pour du petit texte. DESIGN.md affirme le contraire. | 6 |
| Santé, cycle, confidentialité | **Corrigé le 5 décembre (lot 0)** : la fréquence cardiaque n'est plus stockée ni montrée aux autres (prouvé : `NULL` en base). Les sorties d'un club quitté ne sont plus visibles. Les photos sont effacées à la suppression du compte. La politique est complétée, publication en attente de ton accord. **Ouvert** : le coach est une IA présentée comme « pas un chatbot », avec la consigne de le nier, et sans accord avant l'envoi des données (règle App Store 5.1.2(i) et AI Act). Pas de suppression des données locales dans l'app. Protection des fichiers laissée par défaut. | 5 |
| Head coach | **Deux bloquants ouverts** : la sortie longue saute de +52 % à +250 % au passage base → spécifique (`AdaptivePlanEngine.swift:751-754`), et une débutante peut viser un marathon dans 8 semaines. **Majeurs** : la blessure ne déclenche ni question ni conseil de consulter, aucun jour de course dans le plan, VMA et tempo deux jours de suite, la progression suit le calendrier et pas ce qui a été couru. Sain : décharge toutes les 4 semaines, au plus 2 séances de qualité, allures Daniels, cycle sourcé (McNulty 2020). | 4 |

**Note de la section : 5 sur 10.**

**Écart avec Runna.** Runna recalcule son plan sur la séance réellement courue. Nous suivons le calendrier, et deux défauts peuvent blesser quelqu'un.

---

## 2. Les 60 premières secondes

- **Parcours.** 5 écrans : nom, objectif, jours, niveau, puis compte facultatif (« Plus tard »).
  - 12 gestes et 2 saisies avant de voir son plan.
  - 14 gestes jusqu'à la première course.
  - **Le plan est visible avant tout compte** : c'est bien.
- **Ce qui retarde.**
  - Le nom de famille est obligatoire dès le premier écran.
  - À la fin, l'offre Haizo Plus en plein écran et l'alerte des notifications arrivent ensemble, pile au moment où le plan devrait apparaître.
- **« Ça, Strava ne le fait pas. »** C'est expliqué (paywall), jamais démontré. L'inscription ne parle ni du plan qui s'adapte, ni du cycle, ni des clubs. Le suivi du cycle est même inatteignable : le sexe n'est plus demandé.
- **Fausse première phrase du coach.** « Semaine ajustée d'après ta forme de la semaine passée », dès le premier jour.
- **Permissions.**
  - Notifications à la fin de l'inscription.
  - Localisation au lancement de la course.
  - Santé jamais proposée dans le parcours. Si on la refuse, rien ne le montre : l'interrupteur reste allumé.
  - Les refus de localisation et de notifications sont bien gérés.
- **Première course.**
  - 1 geste depuis l'accueil.
  - L'écran de fin est beau (format story, tracé, chiffre géant), mais il ne raconte rien de Haizo.
- **Chronométrage réel** *(à prouver)* : un test d'interface parcourt déjà l'inscription (`test14Entree`). Il faut le transformer en chronomètre.

**Note : 5 sur 10.**

**Écart avec Runna.** Runna demande plus de questions, mais montre un plan détaillé et argumenté avant de faire payer. Nous montrons l'offre avant le plan.

---

## 3. Le retour

| Raison de rouvrir | Haizo l'a ? | Ce qui manque |
| --- | --- | --- |
| La séance du jour et de demain | Oui : rappels sur toute la semaine à l'heure du créneau (corrigé le 3 décembre, 6 tests), widget, Live Activity, montre | Le widget et la montre affichent la séance d'hier après minuit. Aucun rappel au-delà de la semaine en cours. Le créneau n'est pas modifiable. |
| Ce que font les amis et le club | Oui, si on en a | Pour un nouveau sans ami ni club : **fil vide**, une phrase, aucun bouton (vérifié sur la base). |
| La progression | Série, bilan, records, badges | La série additionne des jours non consécutifs sous « jours de suite » et ne retombe jamais à zéro. Une séance manquée ne change rien au plan, et le palier peut même monter. |
| Notifications | 8 locales, 10 envoyées par le serveur (liste et textes exacts dans `6_complements.md`) | **À retirer** : « Journée bouclée » (passe outre le réglage et part chez tout le club), « Nouvelle semaine », le bilan d'une semaine sans course. « Ça fait un moment » compte depuis la dernière ouverture, pas depuis la dernière course. **Bien** : la pluie sur le créneau, la séance du jour. |
| Sans culpabiliser | Oui | Aucun texte ne culpabilise une semaine ratée (relu). |
| Le bilan du dimanche | Oui, gratuit | **Ouvert le lundi depuis la notification, il affiche 0 km** (`WeeklyRecapView.swift:22`) : le bilan attendu est perdu. |

**Note : 4 sur 10.**

**Écart avec Strava.** Le fil de Strava est toujours vivant : activité publique, segments, défis. Le nôtre est vide pour qui arrive seul.

---

## 4. Le paiement

- **Prix.** 6,99 € par mois ou 39,99 € par an (`APP_STORE_LISTING.md:95-96`). L'essai gratuit dépend du réglage dans App Store Connect *(à lire sur ta capture)*.
- **Comparaison, sources du 5 décembre 2026** (détail dans `prix_concurrents.md`) :

  | Offre | Prix annuel en France | Essai |
  | --- | --- | --- |
  | Runna | 119,99 € (19,99 €/mois) | 7 jours |
  | Strava seul | 59,99 € (9,99 €/mois) | 30 jours |
  | Strava + Runna | 139,99 € | 30 jours |
  | RunMotion Coach | 99 € (17,99 €/mois) | durée non trouvée |
  | Haizo | 39,99 € (6,99 €/mois) | à lire sur ta capture |

  **Haizo est le moins cher des plans d'entraînement, environ trois fois moins cher que Runna.** C'est un atout s'il est dit. Mais à ce prix, un plan qui fait des erreurs se paie en crédibilité.
- **Quand l'offre apparaît.** En plein écran juste après « ton plan est prêt », **avant tout bénéfice vécu**. Le plan est verrouillé sauf la séance du jour, et le coach n'offre aucun message gratuit.
- **Gratuit et payant clairs en trois secondes ?** Pas vraiment. La partie gratuite (suivi, club, courses, bilan) est réelle, mais personne ne la présente.
- **L'écran d'offre.** Conforme à la règle 3.1.2 : prix, durée, renouvellement, conditions, restauration. Chaque issue d'achat est décidée dans un type testé (`check_paiement.py` vert).
  - Il promet un plan « qui se recalcule après chaque sortie », ce que le moteur ne fait pas.
  - Le serveur ne vérifie pas l'abonnement pour le coach.
- **Test en bac à sable** *(à prouver)* : aucun fichier `.storekit` dans le dépôt. Protocole dans `5_social_paiement.md`.

**Note : 5 sur 10.**

**Écart avec Runna.** Runna fait vivre une semaine complète de plan avant de demander. Nous demandons avant.

---

## 5. Le partage

- **L'affiche de fin de course.** Format story, tracé, chiffre géant, marque.
  - 1 geste pour l'ouvrir, environ 4 jusqu'à une story Instagram.
  - L'adresse imprimée répond depuis le lot 0, avec une vraie page. Mais elle affiche encore l'ancien nom de domaine, en petit.
- **Inviter un ami.**
  - C'est un lien App Store nu : l'invité n'est relié à personne.
  - Celui qui invite n'y gagne rien (le parrainage a été retiré).
  - Le lien d'un club sur code ou sur demande affiche maintenant comment y entrer (lot 0, vérifié dans un navigateur).
- **Dossards, partenaires de course, itinéraires.** Ce que les concurrents n'ont pas.
  - Partenaires et itinéraires sont à 2 ou 3 gestes de l'accueil.
  - **Il n'existe pas de bourse aux dossards commune** : il faut ouvrir chaque course.
  - Une réponse à une annonce prévient désormais son autrice (lot 0, prouvé).

**Note : 5 sur 10.**

**Écart avec Strava.** Une activité Strava partagée ramène vers une page qui donne envie de s'inscrire. La nôtre ramène vers une page générique.

---

## 6. L'avis et la note

- **La demande d'avis vient au bon moment** : ressenti positif, par paliers, au plus une fois tous les 90 jours. Rien ne l'empêche après une course techniquement ratée (perte de GPS, par exemple).
- **Signaler un problème** : 4 gestes et un simple courriel, sans version de l'app ni appareil. Rien dans le Club pour qui n'a pas de compte.

**Note : 6 sur 10.**

---

## Les chantiers, classés par effet sur les quatre chiffres

L'ordre suit l'effet attendu. Chaque chantier dit comment on saura qu'il a marché.

| # | Chantier | Chiffre visé | Effort | Impact attendu | Comment on le mesure |
| --- | --- | --- | --- | --- | --- |
| 1 | **La mesure.** Le « oui » aux statistiques demandé à la fin de l'inscription, simple, refusable. Les notifications d'Apple sur les abonnements reçues par le serveur. L'entonnoir inscription, plan, première course, paywall, essai. | tous | M (2 j) | Rend tout le reste pilotable. | `LIRE_les_chiffres.sql` montre une part de « oui » d'au moins 60 %, et un entonnoir complet sur 7 jours. |
| 2 | **Sécurité du plan.** Falaise de la sortie longue, garde-fou débutante marathon, blessure (questions, consulter, vrai allègement), jour de course et affûtage, pas deux séances dures de suite. | rétention J7, réputation | M (2,5 j) | Évite une blessure et un avis à une étoile. Condition pour assumer le prix. | Tests Swift sur les cas rejoués par le head coach (chiffres de `plans_sim/sim.py`). |
| 3 | **Le plan d'abord, l'offre ensuite.** Afficher le plan, laisser vivre 1 à 3 jours (ou la première séance), puis proposer l'offre au moment d'un bénéfice : le premier recalcul, ou le coach. | conversion | S (1 j) | Plus d'essais commencés par personne qui voit l'offre. | `paywall_shown` puis `purchase_started` : taux avant et après. |
| 4 | **Démontrer la différence dans la première minute.** Un aperçu « ton plan bouge » (« si tu rates mardi, voilà ce qui change »). Rendre le sexe et le cycle accessibles. Nom de famille facultatif. Phrase du premier jour juste. | activation | M (1,5 j) | Moins d'abandons dans l'inscription. | `onboarding_step_completed` étape par étape, chronomètre du test d'interface. |
| 5 | **Plus de fil vide.** Clubs proposés près de chez soi, sorties publiques locales, courses à venir, premiers amis via les contacts. | rétention J7 | M (2 j) | Une raison sociale de revenir dès le premier jour. | Retour J7 des gens sans ami ni club, avant et après. |
| 6 | **Le plan qui recule et le dit.** Séance manquée, arrêt, palier qui ne monte pas sans séances faites. Série honnête, qui se remet à zéro sans culpabiliser. | rétention J7 | M (2 j) | La promesse « s'adapte à la vraie vie » devient vraie. | Part des séances manquées suivies d'une séance faite dans les 3 jours. |
| 7 | **Le bilan du dimanche qui reste le bilan.** Le montrer le lundi aussi. Retirer « Journée bouclée », « Nouvelle semaine » et le bilan d'une semaine vide. | rétention J7 | S (0,5 j) | Moins de relances, plus de notifications utiles. | Taux d'ouverture des notifications (événement à l'ouverture depuis une notification). |
| 8 | **Corrections de fiabilité.** Crash du fil, fin de course, position approximative, voix écran verrouillé, doublons Santé et montre, import au-delà de 24 h, widget à minuit, alertes vocales traduites. | rétention J7 | M (2,5 j) | Plus de sortie perdue, plus de distance à 0. | Rapports de panne (MetricKit, déjà en place), tickets « course perdue ». |
| 9 | **Le coach dit qu'il est une IA, et demande l'accord.** Le serveur vérifie l'abonnement pour le coach. | conversion (confiance), conformité | S (1 j) | Retire un motif de rejet App Store et un risque légal. | Prochaine revue Apple sans remarque ; appels au coach sans abonnement à 0. |
| 10 | **Partage qui ramène.** L'affiche dit « haizo » (domaine à nommer), la page d'une sortie partagée donne envie, l'invitation relie l'invité à celui qui invite (et lui rapporte quelque chose). Bourse aux dossards commune. | partage | M (2 j) | Chaque sortie partagée devient une porte d'entrée. | Installations attribuées au lien (paramètre de campagne App Store). |
| 11 | **Contraste.** Petit texte blanc sur vert et bleu, et DESIGN.md à corriger. Titres coupés. | qualité | S (0,5 j) | Lisible pour tous. | Script de contraste (`audit/p6/`) devenu garde de CI. |
| 12 | **Signaler un problème** depuis l'écran concerné, avec version et appareil joints, et pas de demande d'avis après une course ratée. | note App Store | S (0,5 j) | Les plaintes arrivent chez nous, pas en avis. | Nombre de signalements reçus ; note moyenne. |

---

## La section honnête : trois raisons de désinstaller Haizo aujourd'hui

1. **« On m'a demandé de payer avant de me montrer quoi que ce soit. »** L'offre arrive au moment exact où le plan devait apparaître. Ce qui rend Haizo différent n'est jamais montré.
2. **« J'ai raté deux séances et l'app a fait comme si de rien n'était. »** Le plan suit le calendrier, affiche « repos » à la place d'une séance manquée, et peut même monter de palier. La promesse « un coach qui s'adapte à la vraie vie » n'est pas tenue là où ça se voit.
3. **« Je n'ai personne ici. »** Sans ami ni club, le fil est vide et le Club silencieux. Il n'y a aucune raison sociale de rouvrir l'app, et rien à partager qui ramène quelqu'un.

---

## Les preuves

Elles sont dans le dossier `audit/` de la session :
- `1_fiabilite.md` ;
- `2_plans.md`, avec `plans_sim/sim.py` ;
- `3_donnees_coherence.md` ;
- `4_premiere_minute_retention.md` ;
- `5_social_paiement.md` ;
- `6_complements.md`, avec les scripts de `p6/` ;
- `prix_concurrents.md` (18 sources datées).

Le journal des corrections déjà faites (lot 0) est dans PROGRESS.md.
