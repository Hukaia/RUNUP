# Le dossier d'examen de Haizo chez Strava

Préparé le 30 décembre 2026. Tant que Strava n'a pas examiné Haizo, son application ne connecte que
10 comptes, et la connexion reste fermée dans l'app (`STRAVA_OUVERT` absent de Vercel, voir
`api/strava/[action].js`, `connexionOuverte`).

## Ce que Charlotte fait, dans l'ordre

1. **L'abonnement Strava** sur le compte qui a créé l'application Haizo (Client ID 310218). Exigé de
   tout développeur de la catégorie Standard depuis juin 2026.
2. **Passer à 10 comptes** : strava.com/settings/api, la capacité de l'application. Immédiat, sans
   examen. Ça permet de faire essayer l'envoi à quelques coureurs avant tout le monde (le bouton
   reste caché dans l'app ; un compte déjà connecté garde tout).
3. **Le formulaire du Developer Program**, lié depuis developers.strava.com/docs/rate-limits
   (« submit your app for review »). Les réponses sont ci-dessous, en anglais, à copier telles
   quelles. Les captures sont celles du workflow « Captures App Store », dossier `diagnostic/`,
   en anglais (`en-US`) : `strava-connexion`, `strava-connecte`, `strava-sortie`.
4. **Le jour où Strava accepte** : écrire `STRAVA_OUVERT=1` dans Vercel. Le bouton apparaît alors
   dans les Réglages de tout le monde, sans nouvelle version de l'app.

Strava ne promet ni l'accord ni un délai. Question : developers@strava.com.

## Les réponses du formulaire

**Application name**
Haizo

**Client ID**
310218

**Website / Support / Privacy policy**
- Support: https://hukaia.github.io/RUNUP/support.html
- Privacy policy: https://hukaia.github.io/RUNUP/privacy.html
- Contact: contact@hukaia.com

**What does your application do?**
Haizo is an iPhone coaching app for runners (road, trail, HYROX, triathlon). It builds a training
plan around the athlete's goal race, records runs with GPS, and adapts the coming sessions to how
each run went. The Strava integration is an export: when an athlete finishes a run in Haizo, Haizo
can create that activity on their Strava account, with a short description of the planned session
it belonged to.

**How does your application use the Strava API?**
Write-first, one activity at a time, only for the connected athlete:
- OAuth 2.0 via https://www.strava.com/oauth/mobile/authorize with the official "Connect with Strava"
  button. Scopes: `activity:write` to create the activity, `read` and `activity:read_all` to check
  whether the same run is already on Strava (recorded by the athlete's watch) before creating it.
- When a run is finished (automatically if the athlete turned the setting on, otherwise on a tap):
  `GET /athlete/activities` limited to a window around the run's start time, then either
  `PUT /activities/{id}` to add Haizo's description to the existing activity, or `POST /uploads`
  (GPX with per-point timestamps) or `POST /activities` (manual activity, no GPS).
- After an upload: a single `GET /uploads/{id}` status check, 20 seconds later. No polling loop, no
  background sync, no backfill of past activities. A 429 response stops the request.
- Tokens live on our server only (the client secret never ships in the app). Disconnecting in the
  app calls `/oauth/deauthorize` and deletes the tokens.

**Where is Strava data displayed?**
Nowhere, apart from the athlete's own connection state. Haizo does not import, display or store
Strava activities. After an export, the app keeps the Strava activity ID on the athlete's phone only,
to show a "View on Strava" link under that run. No Strava data is shown to other users, shared with
third parties, or used in any AI model (Haizo's chat coach never receives data obtained from Strava).

**Branding**
Official "Connect with Strava" button (orange, 48 pt), official "Compatible with Strava" logo in the
Strava settings section, and "View on Strava" in bold underlined text. The Strava name and logos are
never used in Haizo's name or icon.

**Screenshots**
1. Settings, Strava section before connecting: the "Connect with Strava" button and the "Compatible
   with Strava" logo (`strava-connexion`).
2. Settings, Strava section once connected: the export toggle and the disconnect option
   (`strava-connecte`).
3. Run summary after an export: the "View on Strava" link (`strava-sortie`).

**Expected number of athletes**
[À remplir par Charlotte : le nombre de comptes Haizo actifs aujourd'hui, et ce qu'elle vise sur un an.]

## Un point à aligner avant l'envoi

La politique de confidentialité dit « Envoyer mes sorties sur Strava (éteint par défaut) ». C'est vrai
tant que Strava n'est pas connecté, mais la connexion l'allume aussitôt quand l'écriture a été
accordée (`ReglagesStrava.connecterStrava`). Les deux disent la même chose si on lit « connecter
Strava » comme le consentement, mais un examinateur peut lire la phrase autrement. À trancher :
préciser la phrase de la politique, ou laisser l'interrupteur éteint après la connexion.

Et un second : le serveur garde la route d'import des activités Strava (`api/strava/[action].js`,
`handleImportActivities`), que l'app n'appelle plus nulle part. Le dossier dit vrai (l'app n'importe
rien), mais une route qui lit et renvoie des activités Strava sans usage est une surface de trop face à
un examen. La retirer est un changement du serveur, donc une mise en production : à décider par
Charlotte.
