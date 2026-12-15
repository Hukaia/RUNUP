# Les demandes d'accès Garmin et COROS, prêtes à copier-coller (15 décembre 2026)

Complète `PLAN_MONTRES.md`. Les formulaires sont en anglais : les réponses aussi. Ce qui est entre
`[crochets]` ne peut venir que de toi (raison sociale, adresse, nom). Relevé des formulaires le
15 décembre 2026 : à revérifier d'un coup d'œil au moment de déposer.

---

## 1. Garmin : programme développeur Garmin Connect, palier Starter

**Pourquoi Starter** : c'est le premier palier qui ouvre la *Training API* (envoyer la séance sur
la montre). *Personal* ne lit que tes propres données. *Enterprise* se demande ensuite, depuis le
portail, une fois Starter obtenu. Starter est gratuit, avec un nombre d'utilisateurs limité
(environ 1 000 selon la presse ; la page de Garmin dit seulement « Limited »).

**Où** : https://www.garmin.com/en-US/forms/StarterGarminConnectDeveloperAccess/

| Champ | À mettre |
| --- | --- |
| Company Name | `[raison sociale exacte]` |
| Company Website URL | `https://hukaia.github.io/RUNUP/support.html` (la page d'assistance publiée, ou le domaine de Haizo s'il existe d'ici là) |
| Company Privacy Policy URL | `https://hukaia.github.io/RUNUP/privacy.html` (**publie d'abord la version du 15 décembre**, voir plus bas) |
| Contact Name | `[ton nom]` |
| Job Title | `Founder & CEO` |
| Email address | `[l'adresse de la société]` |
| Adresse postale | `[adresse de la société, pays, région]` |
| Primary business service | **Coaching & Training Programs** |
| Industry | **Fitness & Wellness** |
| APIs | **Training** et **Activity**. Ne coche ni Health, ni Courses, ni Women's Health : on n'en a pas l'usage, et demander moins rassure. |
| Utilisateurs attendus sur 12 mois | **100-1000** (honnête pour une app en lancement) |
| Déjà en contact avec Garmin ? | **No** |

**Présentation de l'app et usage des API** (texte long) :

> Haizo is an iOS training app for running, trail running, triathlon and HYROX. It builds an
> adaptive training plan for each athlete (structured sessions, target paces, weekly load) from
> their completed activities and how they feel each morning.
>
> We want to use the Training API to send the structured sessions of the athlete's plan
> (warm-up, intervals with target pace or heart-rate zone, recoveries, cool-down) to their Garmin
> Connect calendar, so the session of the day is on their watch and guides them without their
> phone. Sessions are sent only after the athlete explicitly connects their Garmin account and
> turns on "Send my sessions to my Garmin" in the app, and are removed when they disconnect.
>
> We want to use the Activity API to receive the activities the athlete records with their
> Garmin (distance, duration, pace, heart rate, elevation, laps) so the plan adapts to what they
> actually ran. We only use these activities to adapt that athlete's own plan and show them their
> own statistics.

**Modèle économique** (texte long) :

> Freemium. The app is free to download and use for tracking runs. Haizo Plus, an auto-renewable
> subscription sold through the App Store (EUR 6.99 per month or EUR 39.99 per year, 7-day free
> trial), unlocks the adaptive plan and the AI coach. No advertising, and no data is ever sold.

**Sous-traitants qui traitent ou stockent des données** (texte long). Garmin demande d'y inclure
l'IA : le coach de Haizo envoie à Anthropic un résumé des sorties des deux dernières semaines.
Une sortie venue d'une Garmin y entrerait, donc il faut le dire, et dire aussi que rien ne sert à
entraîner un modèle (Garmin l'interdit) :

> - Vercel (United States, Washington D.C. region): hosting of our API server, which receives Garmin data and pushes
>   sessions.
> - Neon (PostgreSQL, [REGION]): database storing the athlete's Garmin connection tokens
>   (encrypted) and the sessions sent.
> - Anthropic (Claude API): when the athlete chats with the in-app coach, a short summary of their
>   last two weeks of activities (date, sport, distance, duration, perceived effort; never GPS
>   tracks, heart rate or calories) is sent to generate the reply. Anthropic does not train models
>   on API data, messages are not stored by our server, and Garmin data is never used to train any
>   AI model.
> - Apple (App Store, HealthKit on device): activities are stored on the athlete's iPhone.
>
> No analytics or advertising provider receives Garmin data. Our usage statistics are first-party
> and contain no Garmin data.

**Vercel : vérifié le 15 décembre 2026.** Chaque réponse du serveur porte l'en-tête `x-vercel-id`,
qui nomme la région où la fonction a tourné : `iad1`, c'est-à-dire Washington, aux États-Unis.
`vercel.json` ne fixe aucune région, c'est donc celle par défaut.

**Neon : pas encore vérifié, `[REGION]` reste à remplir.** La chaîne de connexion est un secret
rangé chez Vercel ; elle ne passe ni par le dépôt ni par une conversation. Mesure faite depuis
l'extérieur : une requête en base ajoute environ 100 ms à une réponse du serveur (12 essais,
minimum 217 ms contre 118 ms sans base). C'est la distance de l'Atlantique, pas celle d'un même
centre de données. La base n'est donc pas à côté du serveur, et l'Europe (Francfort) est le plus
probable, mais une mesure n'est pas une preuve : la région se lit dans la console Neon, en haut
de la page du projet. Écrire alors par exemple `EU, Frankfurt (AWS eu-central-1)`.

---

## 2. COROS : API partenaire

**Une réserve honnête d'abord** : COROS demande une société enregistrée avec une plateforme
« établie, ayant une base d'utilisateurs démontrée ». Une app encore en TestFlight risque d'être
renvoyée vers leur serveur MCP en libre-service, qui ne pousse pas de séance. Le mieux est sans
doute de déposer Garmin maintenant et COROS juste après la sortie sur l'App Store, avec les
premiers chiffres d'utilisateurs. Ta décision.

**Autre limite connue** (d'après Terra, 25 novembre 2026, à faire confirmer par COROS) : les plans
poussés vers une COROS durent de 4 à 16 semaines et ne couvrent que la course sur route, le trail
et le vélo. La natation, le multisport et HYROX ne passeraient pas.

**Où** : l'article « Submit an API Application » sur support.coros.com (le formulaire est lié
depuis l'article), **et** un courriel à api@coros.com. Je n'ai pas pu lire les champs du
formulaire (le site refuse les lectures automatiques) : ouvre-le dans un navigateur, les réponses
ci-dessous couvrent ce qu'il demande d'après les guides publiés (société, plateforme, contact
technique, adresse de redirection OAuth, acceptation des conditions).

**Courriel à api@coros.com** :

> Subject: Partner API application – Haizo (structured workouts and activity sync)
>
> Hello COROS team,
>
> I am the founder of Haizo, an iOS training app for running, trail running, triathlon and HYROX
> that builds an adaptive plan for each athlete. We have just submitted the API application form
> and would like to integrate the COROS Partner API to:
>
> 1. push the structured sessions of the athlete's plan (warm-up, intervals with target pace,
>    recoveries, cool-down) to their COROS watch, only after they connect their COROS account and
>    turn the feature on, and remove them when they disconnect;
> 2. receive the activities they record (FIT files via webhook) so their plan adapts to what they
>    actually ran.
>
> We would also like to confirm two points: which sports can be written (running, trail, cycling,
> swimming, multisport), and whether a partner can delete or update the sessions it has created.
>
> Company: [raison sociale], [pays]
> Technical contact: [nom, adresse]
> OAuth redirect URI: https://runup-nu.vercel.app/api/coros/callback (to be created on our side)
> Privacy policy: https://hukaia.github.io/RUNUP/privacy.html
>
> Thank you,
> [ton nom], Founder, Haizo

L'adresse de redirection n'existe pas encore : elle se crée côté serveur quand l'accès est
accordé. C'est normal de la donner à l'avance.

---

## 3. Avant de déposer : publier la politique de confidentialité

Garmin la demande (« legal requirement ») et la lira. La version du 15 décembre (cartes, partages,
photo, forme du jour) est sur la branche ; la page publiée est servie depuis `main`. Il faut la
recopier sur `main` avant le dépôt.

---

## 4. Ce que je fais pendant l'attente

Écrire et tester la traduction d'une séance Haizo en séance structurée de montre (échauffement,
blocs, allures cibles, retour au calme), sur le format public des séances FIT. Le jour où un accès
arrive, il ne reste qu'à la brancher sur l'API de la marque.
