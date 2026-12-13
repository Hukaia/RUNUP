# Haizo sur Garmin, COROS, Suunto et Polar (13 décembre 2026)

Demande de Charlotte : « faire de Haizo une app Garmin, COROS, etc. ».

Une coureuse qui a une Garmin ou une COROS veut deux choses :

1. que ses sorties arrivent dans Haizo sans rien faire ;
2. que la séance du jour soit SUR SA MONTRE : échauffement, fractions, allures cibles. Elle
   veut que sa montre vibre au bon moment, sans téléphone.

## Ce qui est vrai aujourd'hui (lu dans le code)

- **Les sorties arrivent déjà**, par Apple Santé. L'app Garmin Connect, l'app COROS, l'app Suunto
  et Polar Flow savent toutes écrire leurs séances dans Santé. Haizo les lit sans filtre de source
  et dédoublonne sur l'horaire (`HealthKitService`, observateur de séances). Personne ne le sait :
  les réglages ne montrent qu'« Apple Santé », sans dire qu'une Garmin passe par là.
- **La séance ne va sur aucune montre, sauf l'Apple Watch** (`HaizoWatch`). C'est le vrai manque.
- Les lignes Strava et Garmin des réglages ont été retirées tant qu'elles ne marchaient pas
  (`SettingsView.sources`). Strava interdit désormais l'usage qu'on en faisait (`STRAVA_2026.md`).

## Ce que chaque marque permet (relevé du 13 décembre 2026, à reconfirmer au dépôt de la demande)

| Marque | Envoyer la séance sur la montre | Recevoir les sorties directement | Condition |
| --- | --- | --- | --- |
| **Garmin** | Oui : *Training API*, la séance arrive dans le calendrier Garmin Connect puis sur la montre | Oui : *Activity API* (fichiers FIT, webhooks) | Programme développeur **réservé aux entreprises, sur demande et validation**. Fermé aux nouvelles demandes de mars à octobre 2026, rouvert le 21 octobre avec trois paliers : *Personal* (lecture seule, ne peut pas envoyer de séance), *Starter* (gratuit, nombre d'utilisateurs limité, pas d'historique) et *Enterprise* (payant par utilisateur actif). |
| **COROS** | Oui : *Partner API*, séances et plans structurés poussés vers la montre (envoi seul, pas de relecture) | Oui : fichiers FIT | **Demande de partenariat** (formulaire et api@coros.com), examen, conditions standard. |
| **Suunto** | À confirmer dans le contrat partenaire | Oui : webhooks et fichiers FIT | Programme partenaire **réservé aux entreprises**, contrat à signer, limites basses au départ. |
| **Polar** | Non par l'API publique | Oui : *AccessLink*, ouvert à tout compte Polar Flow, gratuit pour l'instant | Libre. Mais les sorties Polar arrivent déjà par Santé. |
| **Une app SUR la montre** | Garmin seulement (*Connect IQ*, langage Monkey C, boutique Garmin) | | COROS, Suunto et Polar n'acceptent pas d'apps tierces sur leurs montres. |

Sources : developer.garmin.com (Training API, Activity API) ; support.coros.com (« Submit an API
Application ») et coros.com/partners ; apizone.suunto.com ; polar.com/accesslink-api ; les
comptes rendus de la réouverture Garmin (the5krunner, openwearables, sahha, octobre 2026).

## Ce que je recommande, dans l'ordre

### Étape 1 : dire ce qui marche déjà (sans attendre personne, une version iOS)

- Dans Réglages › Sources de données, une ligne **« Ta montre »** : Apple Watch, Garmin, COROS,
  Suunto, Polar. Pour chacune, les trois gestes qui font passer ses sorties dans Santé (dans l'app
  de la marque), et la date de la dernière sortie reçue de cette marque, lue dans Santé (la
  source de chaque séance est connue). Rien de promis qui ne marche pas.
- La même question une fois, à l'inscription, après l'autorisation Santé : « Tu cours avec quelle
  montre ? ». La réponse sert aussi à savoir quelle intégration construire en premier.
- Mesure : la marque déclarée (liste fermée), pour compter qui a quoi.

### Étape 2 : la séance sur la montre, Garmin puis COROS (dès que les accès sont accordés)

- Côté serveur (Vercel) : connexion du compte Garmin ou COROS (OAuth), jetons chiffrés en base,
  et à chaque nouvelle semaine du programme, envoi des séances structurées (échauffement, blocs,
  allures ou fréquence cardiaque cibles, retour au calme) dans le calendrier de la montre.
  Suppression à la déconnexion.
- Dans l'app : « Envoyer mes séances sur ma Garmin », un interrupteur, et sur la séance du jour
  « Sur ta montre » quand elle y est.
- La traduction d'une séance Haizo en séance structurée est écrite et testée AVANT les accès, sur
  le format public des séances FIT (le SDK FIT est ouvert). Ensuite, il ne reste qu'à l'adapter
  au format exact de chaque API.
- La politique de confidentialité et la fiche App Store disent ce qui part, et vers qui.

### Étape 3 (plus tard, si les chiffres le justifient) : une app Haizo sur les Garmin

Connect IQ permet une vraie app sur la montre : la séance du jour, les allures en direct, le
coach à l'arrivée. Un autre langage, une autre boutique, plusieurs semaines de travail. Garmin
seulement.

## Ce qui ne peut venir que de Charlotte

Les demandes d'accès se font au nom de l'entreprise, avec ses coordonnées : personne d'autre
ne peut les déposer. Il faut :

1. **Garmin** : demande au Garmin Connect Developer Program, palier *Starter*, sur
   developer.garmin.com/gc-developer-program. Cocher Training API et Activity API.
2. **COROS** : formulaire « Submit an API Application » sur support.coros.com, et un courriel à
   api@coros.com.
3. **Suunto** (facultatif tout de suite) : formulaire partenaire sur suunto.com, sujet Cloud API.

Texte de présentation proposé, à adapter :

> Haizo est une application iOS d'entraînement à la course à pied, au trail, au triathlon et au
> HYROX. Elle construit pour chaque utilisatrice un programme adaptatif (séances, allures, charge
> de la semaine) à partir de ses sorties et de son ressenti. Nous souhaitons envoyer les séances
> structurées du programme dans le calendrier de la montre de l'utilisatrice, à sa demande
> explicite, et recevoir les sorties qu'elle y enregistre pour ajuster la suite du programme.
> Données utilisées : séances planifiées (envoi), activités terminées (distance, durée, allure,
> fréquence cardiaque, dénivelé). Aucune revente, aucune publicité ; déconnexion et suppression
> à tout moment depuis l'app.

## Ce qu'on ne fait pas

- Pas d'agrégateur payant (Terra et autres) : il ferait passer les données de santé par un tiers
  de plus, à déclarer dans la politique, pour un gain de temps qui ne compense pas.
- Pas de « Garmin » ni de « COROS » affiché dans l'app avant que l'intégration marche pour de vrai.
