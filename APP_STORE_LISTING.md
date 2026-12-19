# Fiche App Store — Haizo

Contenu prêt à copier-coller dans App Store Connect (App Information / Fiche de l'app).

L'app est livrée avec trois localisations réelles (`CFBundleLocalizations: fr, en, es` dans
project.yml, adossées à 1 119 clés traduites dans `Haizo/Resources/Localizable.xcstrings`) — la fiche
doit donc exister dans les trois, sinon App Store Connect n'expose l'app qu'en français et les
recherches anglophones/hispanophones ne la trouvent jamais. Chaque locale a sa propre section
ci-dessous ; les sections communes (catégorie, âge, URLs, copyright) ne se saisissent qu'une fois.

> **Abonnement** : les trois descriptions se terminent par le bloc que la revue exige pour un
> abonnement à renouvellement automatique — titre, durée, prix, conditions de renouvellement, et
> les deux liens. Ce n'est pas de la prose, c'est la guideline 3.1.2 : un de ces éléments manquant
> est un rejet, pas une remarque. Les prix y sont écrits en dur, donc ils doivent être remis à jour
> ici le jour où ils changent dans App Store Connect.

> **Règle de rédaction** : rien ici ne doit décrire une fonctionnalité que le code n'implémente pas
> réellement. Une promesse non tenue dans la fiche est un motif de rejet (App Review Guideline 2.3
> — "Accurate Metadata"), et c'est exactement ce qui s'était glissé dans la version précédente de ce
> fichier (un VO2max estimé, retiré du code depuis — voir le commentaire en tête de
> `Haizo/Views/Stats/StatsView.swift` — un verrouillage d'écran qui n'existe plus, et un programme
> annoncé fixe à 9 semaines quand `AdaptivePlanEngine.ProgramShape` en calcule 4 à 20 selon la date
> de course, ou aucun terme du tout pour les objectifs sans date).

> **Réécrite le 19 décembre 2026, pour la 3.5.** Chaque phrase a été confrontée au code ce jour-là.
> Ce qui était faux et a été retiré : les calories en direct sur l'iPhone (seule la montre les
> affiche en course), le bouton « + » à côté de START dans les notes de revue (retiré de l'accueil ;
> le chemin est Statistiques > Historique > Ajouter), un compte de démonstration qui « porte un
> plan » (le plan vit sur l'appareil), « le Club demande un compte, tout le reste fonctionne sans »
> (les courses et les itinéraires en demandent un aussi), les noms d'onglets Explorer et Club
> (Courses et Communauté depuis le 11 décembre). Ce qui manquait : les affiches et la collection,
> la question du matin, l'affiche de la course, le bandeau du kilomètre, l'année en cases, les
> médailles, « Ta montre », le duathlon, le HYROX refait. La question du matin, l'affiche de la
> course et les dix minutes du repos n'existent qu'avec le programme : elles sont rangées sous
> Haizo Plus. **Non vérifiable depuis le dépôt** : les prix et la durée de l'essai (lus dans App
> Store Connect à l'exécution), et l'existence du compte de démonstration.

---

# 🇫🇷 Français (langue principale)

## Nom de l'app (30 caractères max)
```
Haizo : Coach de Course
```

## Sous-titre (30 caractères max)
```
Plan sur mesure et suivi GPS
```

Les trente caractères précédents — « Ton coach personnel de course » — n'achetaient qu'un seul mot
nouveau. Apple indexe le nom, le sous-titre et les mots-clés comme un seul sac : « coach » et
« course » étaient déjà dans le nom, et il ne restait que « personnel », que personne ne tape. Les
cinq mots ci-dessus sont tous absents du nom ET des mots-clés, et ils annoncent les deux moitiés du
produit — celle qui se paye et celle qui ne se paye pas.

Volontairement pas le mot « gratuit » ici : la 2.3.7 interdit l'information de prix dans les
métadonnées de titre, et il n'y a aucune raison de risquer un rejet pour un mot qui a toute sa
place dans le texte promotionnel et dans la description, où il sera lu de toute façon.

## Texte promotionnel (170 caractères max — modifiable à tout moment sans nouvelle review)
```
Nouveau : chaque sortie devient une affiche, et chaque matin ton plan s'ajuste à ta forme. Suivi GPS, stats et Communauté gratuits, sans limite de temps.
```

## Description (4000 caractères max)
```
Chaque sortie devient une affiche. Chaque matin, ton plan s'ajuste à ta forme. Et le suivi GPS, tes stats et la Communauté restent gratuits, sans limite de temps.

GRATUIT, POUR TOUJOURS
Le suivi GPS de tes sorties : distance, allure, tracé, dénivelé, et ta fréquence cardiaque avec une montre. Ton historique, tes records, ton année case par case, tes médailles, la carte de tes parcours, l'usure de tes chaussures et ton bilan de la semaine. Apple Santé, l'Apple Watch, les widgets et l'écran verrouillé. Et toute la Communauté : clubs, classements, défis, sorties de groupe, amis, et les itinéraires publiés autour de toi. Quand tu partages les tiens, les 300 premiers et derniers mètres sont retirés. Sans publicité.

CHAQUE SORTIE DEVIENT UNE AFFICHE
À la fin de chaque sortie, Haizo compose une affiche unique : ta distance en grand, ton tracé, tes kilomètres un par un, une couleur qui dépend de l'heure ou de la discipline. Elles se rangent dans ta collection. Ajoute une photo : ton tracé se dessine dessus. Partage-la en story, en vidéo ou en GPX.

Haizo PLUS : 7 JOURS OFFERTS
Le programme sur mesure, le coach écrit et vocal, la préparation d'une course, tes temps possibles et ta charge d'entraînement. Après l'inscription, ton programme est ouvert 3 jours.

CHAQUE MATIN, UNE QUESTION (Haizo PLUS)
« Comment tu te sens aujourd'hui ? » Pleine forme, ça va ou coup de mou. Un coup de mou allège ta séance du jour, et le reste de ta semaine ne bouge pas. Tu réponds depuis l'app, la notification ou le widget.

UN PROGRAMME QUI VIT AVEC TOI (Haizo PLUS)
Ton ressenti après chaque sortie règle les semaines suivantes. Base, spécifique, affûtage : un plan périodisé calé sur la date de ta course, de 4 à 20 semaines. Sans date (progresser, reprendre, rester en forme), il tourne en continu avec ses semaines de décharge. Les jours de repos, dix minutes au sol, cinq mouvements choisis pour ton objectif.

TA COURSE SE DESSINE (Haizo PLUS)
L'affiche de ta course se remplit d'une case par jour, jusqu'au départ. Le jour J, elle devient ton affiche de finisher.

TRAIL, TRIATHLON, HYROX (Haizo PLUS)
Trail et ultra : dénivelé, marche rapide, sortie de nuit. Triathlon et duathlon : natation, vélo et enchaînements, du sprint à la longue distance. HYROX : force, circuits de stations et course compromise, adaptés au matériel que tu as.

TON COACH IA (Haizo PLUS)
Il connaît ton objectif, ton programme, ta forme et tes deux dernières semaines. Pose ta question avant la séance, ou à voix haute pendant l'effort : il répond dans tes écouteurs. C'est une IA (Anthropic), pas un avis médical, et l'app te demande ton accord avant le premier message.

EN COURSE, L'ESSENTIEL EN GRAND
Temps, kilomètres et cardio d'un coup d'œil. À chaque kilomètre, un bandeau te donne son temps. Pendant le fractionné, l'écran change de couleur entre l'effort et la récupération, et les vibrations te disent où tu en es.

APPLE WATCH ET AUTRES MONTRES
Lance ta sortie depuis l'Apple Watch, sans ton iPhone : cardio, distance et calories au poignet. Avec Haizo Plus, ta séance du jour est sur la montre. Tu cours avec une Garmin, une COROS, une Suunto ou une Polar ? Tes sorties arrivent par Apple Santé, et l'app te dit quoi activer.

LES COURSES
Plus de 200 courses dans le monde, du 5 km à l'ultra, avec le lien pour s'inscrire. Choisis celle que tu prépares : ton programme compte les semaines jusqu'au départ.

La Communauté, les courses et les itinéraires demandent un compte ; tout le reste fonctionne sans.

ABONNEMENT Haizo PLUS
Haizo Plus débloque le programme et le coach, après 7 jours d'essai gratuit.
• Mensuel : 6,99 € par mois
• Annuel : 39,99 € par an (soit 3,33 € par mois)
Renouvellement automatique, résiliable à tout moment depuis les réglages de ton compte Apple.
Conditions d'utilisation : https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Politique de confidentialité : https://hukaia.github.io/RUNUP/privacy.html
```

## Nouveautés de cette version (4000 caractères max — obligatoire pour une mise à jour)
```
La plus grosse mise à jour de Haizo.

CHAQUE SORTIE DEVIENT UNE AFFICHE
Une affiche unique à la fin de chaque sortie, rangée dans ta collection. Ajoute une photo : ton tracé se dessine dessus. Et une story avec la carte de ta sortie.

CHAQUE MATIN, UNE QUESTION
« Comment tu te sens aujourd'hui ? » Un coup de mou allège ta séance du jour. Tu réponds depuis l'app, la notification ou le widget.

L'AFFICHE DE TA COURSE
Elle se remplit d'une case par jour jusqu'au départ, et devient ton affiche de finisher le jour J.

EN COURSE
Un bandeau à chaque kilomètre, une couleur pour l'effort et une pour la récupération, et des vibrations qui veulent dire quelque chose.

COURSES ET COMMUNAUTÉ
Deux onglets neufs. Après un premier 5 km, 10 km ou semi, Haizo te propose trois courses de la distance suivante. Sans date de course, une course pour toi apparaît sur l'accueil.

HYROX, REFAIT
Un vrai entraînement hybride : force, circuits de stations et course compromise, adaptés au matériel que tu as.

ET AUSSI
Ton année jour par jour dans les stats. Des médailles en couleur. Un vrai mode sombre. La séance du jour sur l'écran verrouillé. Dix minutes au sol les jours de repos. « Ta montre » dans les réglages, pour Garmin, COROS, Suunto et Polar. Trois jours pour découvrir ton programme après l'inscription. Le coach dit qu'il est une IA et te demande ton accord.
```

## Mots-clés (100 caractères max, séparés par des virgules sans espace)
```
running,entrainement,fractionné,gratuit,marathon,semi,10km,trail,ultra,hyrox,debutant,triathlon
```

Aucun de ces mots n'apparaît dans le nom ni dans le sous-titre : Apple indexe déjà tous les mots du
titre et du sous-titre, et les répéter ici ne fait que consommer des caractères sans ajouter une
seule requête. C'est ce que faisait l'ancienne liste — `course`, `coach` et `coureuse` (même racine
que `course`) y étaient tous déjà couverts par « Haizo : Coach de Course » / « Ton coach personnel
de course ». Les caractères récupérés servent à des termes réellement nouveaux. Séparateur : virgule
seule, sans espace — un espace après la virgule compte dans les 100 caractères et n'apporte rien.

`triathlon` a pris la place de `footing` et d'`allure`. C'était le seul des trois nouveaux plans
qu'aucune des trois listes ne portait : quelqu'un qui cherche « triathlon » ne pouvait pas tomber
sur l'app, alors que la préparation existe en entier — quatre formats, de la natation à
l'enchaînement vélo-course. `allure` seul est une requête faible, personne ne cherche « allure »
pour trouver une app, et `footing` recouvre ce que `running` et le mot « Course » du titre
attrapent déjà. En anglais c'est `routes` qui a cédé la place, en espagnol `ritmo` et `rutas` : la
carte d'itinéraires est une vraie fonctionnalité, mais pas une requête, et la description la
décrit mieux qu'un mot-clé ne la cherche.

`ultra` et `hyrox` ont pris la place de `jogging`. Apple assemble lui-même les mots-clés en
expressions, donc `ultra` + `trail` couvre « ultra trail » et « trail ultra » sans qu'il faille
écrire la paire : cinq caractères achètent une requête entière. Et ces deux termes-là désignent
maintenant quelque chose de réel dans l'app — un plan d'ultra qui compte en kilomètres-effort, un
plan HYROX avec ses stations — là où `jogging` faisait doublon avec `running` et `footing`, déjà
présents tous les deux. `hyrox` est en plus une requête à forte intention et à concurrence quasi
nulle : personne ne la cherche par hasard.

---

# 🇬🇧 English

## App name (30 characters max)
```
Haizo: Running Coach
```

## Subtitle (30 characters max)
```
Custom plan, stats and club
```

## Promotional text (170 characters max)
```
New: every run becomes a poster, and every morning your plan adapts to how you feel. GPS tracking, stats and Community stay free, with no time limit.
```

## Description (4000 characters max)
```
Every run becomes a poster. Every morning, your plan adapts to how you feel. And GPS tracking, your stats and the Community stay free, with no time limit.

FREE, FOREVER
GPS tracking of your runs: distance, pace, route, elevation, and your heart rate with a watch. Your history, records, your year square by square, medals, a map of your routes, shoe wear and your weekly recap. Apple Health, Apple Watch, widgets and the Lock Screen. And the whole Community: clubs, leaderboards, challenges, group runs, friends, and routes published around you. When you share yours, the first and last 300 m are removed. No ads.

EVERY RUN BECOMES A POSTER
At the end of every run, Haizo designs a one-of-a-kind poster: your distance in big type, your route, each kilometre, and a colour set by the time of day or the sport. They line up in your collection. Add a photo and your route draws itself over it. Share it as a story, a video or a GPX file.

Haizo PLUS: 7 DAYS FREE
The made-to-measure plan, the coach by text and voice, race preparation, your predicted times and your training load. After sign-up, your plan is open for 3 days.

ONE QUESTION EVERY MORNING (Haizo PLUS)
"How are you feeling today?" Full of energy, fine, or feeling flat. Feeling flat lightens today's session, and the rest of your week stays as it is. Answer in the app, from the notification or on the widget.

A PLAN THAT LIVES WITH YOU (Haizo PLUS)
How each run felt sets the weeks ahead. Base, build, taper: a periodised plan set to your race date, from 4 to 20 weeks. With no date (get faster, come back, stay fit), it runs continuously with its recovery weeks. On rest days, ten minutes on the floor, five moves picked for your goal.

YOUR RACE TAKES SHAPE (Haizo PLUS)
Your race poster fills in one square a day until the start. On race day, it becomes your finisher poster.

TRAIL, TRIATHLON, HYROX (Haizo PLUS)
Trail and ultra: climbing, power hiking, night runs. Triathlon and duathlon: swim, bike and bricks, from sprint to long distance. HYROX: strength, station circuits and compromised running, adapted to the equipment you have.

YOUR AI COACH (Haizo PLUS)
It knows your goal, your plan, your form and your last two weeks. Ask before a session, or out loud mid-run: it answers in your earphones. It is an AI (Anthropic), not medical advice, and the app asks for your consent before the first message.

MID-RUN, THE ESSENTIALS IN BIG TYPE
Time, kilometres and heart rate at a glance. At every kilometre, a banner shows its split. During intervals, the screen changes colour between work and recovery, and the haptics tell you where you are.

APPLE WATCH AND OTHER WATCHES
Start your run from Apple Watch, no iPhone needed: heart rate, distance and calories on your wrist. With Haizo Plus, today's session is on the watch. Running with a Garmin, COROS, Suunto or Polar? Your runs arrive through Apple Health, and the app tells you what to switch on.

RACES
Over 200 races worldwide, from 5K to ultra, with the sign-up link. Pick the one you're training for: your plan counts down the weeks to the start.

The Community, races and routes need an account; everything else works without one.

Haizo PLUS SUBSCRIPTION
Haizo Plus unlocks the plan and the coach, after a 7-day free trial.
• Monthly: €6.99 per month
• Yearly: €39.99 per year (€3.33 per month)
Renews automatically, cancel anytime in your Apple account settings.
Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy Policy: https://hukaia.github.io/RUNUP/privacy.html
```

## What's New in This Version (4000 characters max — required for an update)
```
The biggest Haizo update yet.

EVERY RUN BECOMES A POSTER
A one-of-a-kind poster at the end of every run, kept in your collection. Add a photo and your route draws itself over it. Plus a story with the map of your run.

ONE QUESTION EVERY MORNING
"How are you feeling today?" Feeling flat lightens today's session. Answer in the app, from the notification or on the widget.

YOUR RACE POSTER
It fills in one square a day until the start, and becomes your finisher poster on race day.

MID-RUN
A banner at every kilometre, one colour for work and one for recovery, and haptics that mean something.

RACES AND COMMUNITY
Two new tabs. After your first 5K, 10K or half, Haizo suggests three races at the next distance. With no race date, a race picked for you appears on the home screen.

HYROX, REBUILT
Real hybrid training: strength, station circuits and compromised running, adapted to the equipment you have.

AND ALSO
Your year, day by day, in your stats. Medals in colour. A true dark mode. Today's session on the Lock Screen. Ten minutes on the floor on rest days. "Your watch" in Settings, for Garmin, COROS, Suunto and Polar. Three days to try your plan after sign-up. The coach says it is an AI and asks for your consent.
```

## Keywords (100 characters max, comma-separated, no spaces)
```
run,5k,10k,half,marathon,pace,tracker,gps,interval,free,ultra,hyrox,beginner,race,training,triathlon
```

None of these repeats a word from the name or subtitle — Apple already indexes every word in both,
so repeating them here spends characters and buys nothing.

---

# 🇪🇸 Español

## Nombre de la app (30 caracteres máx.)
```
Haizo: Entrenador Running
```

## Subtítulo (30 caracteres máx.)
```
Plan a medida, stats y club
```

## Texto promocional (170 caracteres máx.)
```
Nuevo: cada carrera se convierte en un póster, y cada mañana tu plan se ajusta a tu forma. Seguimiento GPS, estadísticas y Comunidad gratis, sin límite de tiempo.
```

## Descripción (4000 caracteres máx.)
```
Cada carrera se convierte en un póster. Cada mañana, tu plan se ajusta a tu forma. Y el seguimiento GPS, tus estadísticas y la Comunidad siguen gratis, sin límite de tiempo.

GRATIS, PARA SIEMPRE
El seguimiento GPS de tus carreras: distancia, ritmo, recorrido, desnivel, y tu frecuencia cardiaca con un reloj. Tu historial, tus récords, tu año casilla a casilla, tus medallas, el mapa de tus recorridos, el desgaste de tus zapatillas y tu resumen semanal. Apple Salud, el Apple Watch, los widgets y la pantalla bloqueada. Y toda la Comunidad: clubes, clasificaciones, retos, quedadas, amigos, y las rutas publicadas a tu alrededor. Cuando compartes las tuyas, se quitan los primeros y últimos 300 m. Sin publicidad.

CADA CARRERA SE CONVIERTE EN UN PÓSTER
Al terminar cada carrera, Haizo compone un póster único: tu distancia en grande, tu recorrido, tus kilómetros uno a uno y un color según la hora o la disciplina. Se guardan en tu colección. Añade una foto y tu recorrido se dibuja encima. Compártelo en story, en vídeo o en GPX.

Haizo PLUS: 7 DÍAS GRATIS
El plan a medida, el coach por escrito y por voz, la preparación de una carrera, tus tiempos posibles y tu carga de entrenamiento. Tras el registro, tu plan está abierto 3 días.

UNA PREGUNTA CADA MAÑANA (Haizo PLUS)
«¿Cómo te sientes hoy?» En plena forma, bien o sin fuerzas. Sin fuerzas aligera la sesión del día, y el resto de tu semana no cambia. Respondes en la app, desde la notificación o en el widget.

UN PLAN QUE VIVE CONTIGO (Haizo PLUS)
Cómo te sentiste en cada carrera ajusta las semanas siguientes. Base, específico, puesta a punto: un plan periodizado según la fecha de tu carrera, de 4 a 20 semanas. Sin fecha (mejorar, volver, mantenerte en forma), sigue sin fin con sus semanas de descarga. Los días de descanso, diez minutos en el suelo, cinco ejercicios elegidos para tu objetivo.

TU CARRERA TOMA FORMA (Haizo PLUS)
El póster de tu carrera se llena con una casilla por día hasta la salida. El día D, se convierte en tu póster de finisher.

TRAIL, TRIATLÓN, HYROX (Haizo PLUS)
Trail y ultra: desnivel, marcha rápida, salida nocturna. Triatlón y duatlón: natación, bici y transiciones, del sprint a la larga distancia. HYROX: fuerza, circuitos de estaciones y carrera comprometida, adaptados al material que tienes.

TU COACH IA (Haizo PLUS)
Conoce tu objetivo, tu plan, tu forma y tus dos últimas semanas. Pregúntale antes de la sesión, o en voz alta en pleno esfuerzo: te responde en los auriculares. Es una IA (Anthropic), no un consejo médico, y la app te pide tu consentimiento antes del primer mensaje.

EN CARRERA, LO ESENCIAL EN GRANDE
Tiempo, kilómetros y pulso de un vistazo. En cada kilómetro, un aviso te da su tiempo. En las series, la pantalla cambia de color entre esfuerzo y recuperación, y las vibraciones te dicen en qué punto estás.

APPLE WATCH Y OTROS RELOJES
Empieza tu carrera desde el Apple Watch, sin el iPhone: pulso, distancia y calorías en la muñeca. Con Haizo Plus, la sesión del día está en el reloj. ¿Corres con un Garmin, un COROS, un Suunto o un Polar? Tus carreras llegan por Apple Salud, y la app te dice qué activar.

CARRERAS
Más de 200 carreras en el mundo, del 5K al ultra, con el enlace de inscripción. Elige la que preparas: tu plan cuenta las semanas hasta la salida.

La Comunidad, las carreras y las rutas piden una cuenta; todo lo demás funciona sin ella.

SUSCRIPCIÓN Haizo PLUS
Haizo Plus desbloquea el plan y el coach, tras 7 días de prueba gratis.
• Mensual: 6,99 € al mes
• Anual: 39,99 € al año (3,33 € al mes)
Renovación automática, cancelable cuando quieras desde los ajustes de tu cuenta de Apple.
Condiciones de uso: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Política de privacidad: https://hukaia.github.io/RUNUP/privacy.html
```

## Novedades de esta versión (4000 caracteres máx. — obligatorio para una actualización)
```
La mayor actualización de Haizo.

CADA CARRERA SE CONVIERTE EN UN PÓSTER
Un póster único al terminar cada carrera, guardado en tu colección. Añade una foto y tu recorrido se dibuja encima. Y una story con el mapa de tu carrera.

UNA PREGUNTA CADA MAÑANA
«¿Cómo te sientes hoy?» Sin fuerzas aligera la sesión del día. Respondes en la app, desde la notificación o en el widget.

EL PÓSTER DE TU CARRERA
Se llena con una casilla por día hasta la salida, y el día D se convierte en tu póster de finisher.

EN CARRERA
Un aviso en cada kilómetro, un color para el esfuerzo y otro para la recuperación, y vibraciones que quieren decir algo.

CARRERAS Y COMUNIDAD
Dos pestañas nuevas. Tras tu primer 5K, 10K o media, Haizo te propone tres carreras de la distancia siguiente. Sin fecha de carrera, aparece en el inicio una carrera elegida para ti.

HYROX, REHECHO
Un entrenamiento híbrido de verdad: fuerza, circuitos de estaciones y carrera comprometida, adaptados al material que tienes.

Y ADEMÁS
Tu año, día a día, en las estadísticas. Medallas en color. Un modo oscuro de verdad. La sesión del día en la pantalla bloqueada. Diez minutos en el suelo los días de descanso. «Tu reloj» en los ajustes, para Garmin, COROS, Suunto y Polar. Tres días para descubrir tu plan tras el registro. El coach dice que es una IA y te pide tu consentimiento.
```

## Palabras clave (100 caracteres máx., separadas por comas sin espacios)
```
correr,maraton,10k,media,entrenamiento,gratis,gps,series,principiante,trail,ultra,hyrox,triatlon
```

Ninguna repite una palabra del nombre ni del subtítulo: Apple ya indexa todas las palabras de
ambos, así que repetirlas aquí gasta caracteres sin aportar ninguna búsqueda nueva.

---

# Sections communes (à saisir une seule fois)

## Catégorie
- Principale : **Santé et forme physique** (Health & Fitness)
- Secondaire : **Sport**

## Classification d'âge
Aucun contenu sensible (pas de violence, contenu adulte, jeu d'argent...) → typiquement **4+**. À confirmer via le questionnaire App Store Connect.

Répondre **oui** au contenu généré par les utilisateurs : noms de clubs, messages du fil, photos de
profil, et désormais les itinéraires publiés — leur nom, leurs notes libres, leur photo. La
Guideline 1.2 exige alors quatre choses, toutes présentes, à savoir citer si la revue les demande :
un filtre sur le contenu publié (`lib/moderation.js`, appliqué aux noms et aux notes d'itinéraire),
un signalement dans l'app (`api/moderation/[action].js` accepte `route` comme cible, au même titre
que `user`, `club`, `activity` et `comment`), un blocage entre utilisatrices (`lib/social.js`,
`isBlockedEitherWay`, qui masque les itinéraires dans les deux sens), et un contact — l'URL de
support ci-dessous.

## Confidentialité (App Privacy)

Sept familles de données à déclarer. Une déclaration incomplète est un motif de rejet au même titre
qu'une description inexacte, et la moitié de ce qui suit n'existait pas avant les itinéraires
partagés — les diagnostics, eux, datent du rapport de panne maison.

**Localisation — précise, liée à l'utilisatrice.** Publier un itinéraire envoie un tracé GPS
(`routes.points`, `start_lat`, `start_lng`, `locality`) rattaché au compte et **visible
publiquement**. Les 300 premiers et derniers mètres sont retirés sur l'appareil avant l'envoi
(`RouteGeometry.trimmedForSharing`) : ça protège le domicile, mais ça ne change rien à la
déclaration — c'est bien de la localisation précise, collectée et liée. Usage : **App
Functionality**. À noter pour la revue : rien ne part tant qu'aucun itinéraire n'est publié, le
suivi de course seul reste sur l'appareil et dans Apple Santé.

**Contenu utilisateur — photos, lié à l'utilisatrice.** La photo de profil (`users.avatar_url`) et
la photo facultative d'un itinéraire (`routes.photo_url`), toutes deux stockées dans Vercel Blob et
lisibles par leur URL. Usage : **App Functionality**.

**Santé et forme physique — lié à l'utilisatrice.** Le fil du Club et les classements conservent la
distance et le libellé de chaque sortie (`activities.distance_km`, `activities.text`), ainsi que la
distance, le dénivelé et la durée de chaque itinéraire publié. En revanche, ce qui est lu dans
Apple Santé ne quitte jamais l'appareil. Usage : **App Functionality**.

**Coordonnées et identifiants — liés à l'utilisatrice.** Un compte Club stocke un nom et une adresse
e-mail, ou l'identifiant opaque de Sign in with Apple (`users.name`, `users.email`,
`users.apple_sub`). Usage : **App Functionality**.

**Analytique.** Événements d'usage first-party (voir `api/events.js` et
`Haizo/Services/Analytics.swift`) : **Analytics / Product Interaction**, en **"Data Not Linked to
You"** pour les événements pré-inscription (identifiant anonyme uniquement) et **"Data Linked to
You"** dès qu'un compte Club existe.

**Contacts — liés à l'utilisatrice.** « Trouver mes contacts sur Haizo » lit les adresses e-mail du
carnet d'adresses, les hache **sur l'appareil** (SHA-256 de l'adresse en minuscules, sans espaces —
voir `ContactMatcher`) et n'envoie que les empreintes. Le serveur les compare à la colonne générée
`users.email_sha256`, ne reçoit aucune adresse, n'en stocke aucune et ne conserve pas les empreintes
reçues. Les numéros de téléphone ne sont jamais lus. Usage : **App Functionality**.

À déclarer malgré tout, et c'est un choix délibéré. Apple dispense de déclaration les données qui
ne servent qu'à traiter la requête en cours et ne sont pas conservées — ce qui est exactement notre
cas, et on pourrait donc ne rien déclarer. Mais la dispense se plaide, alors qu'une déclaration se
lit : sur le carnet d'adresses, qui est la donnée la plus sensible qu'une app puisse demander,
déclarer en trop n'a jamais fait rejeter personne et déclarer en moins est un motif de retrait.
Préciser en notes de revue que rien ne quitte l'appareil en clair et que rien n'est conservé.

**Diagnostics — Crash Data et Performance Data, liés à l'utilisatrice.** Les rapports de panne
établis par iOS et récupérés par MetricKit (voir `api/crashes.js` et
`Haizo/Services/Diagnostics.swift`) : pile d'appels non symbolisée, version de l'app, version
d'iOS, modèle d'appareil, cause de l'arrêt. **Crash Data** couvre les plantages ; **Performance
Data** couvre les quatre autres genres du même canal — gel, dépassement de processeur, écriture
disque excessive, lancement trop lent. Usage : **App Functionality** dans les deux cas, pas
Analytics : ces lignes servent à corriger des défauts, pas à mesurer des usages. **Liés**, parce
que `api/crashes.js` écrit l'identifiant anonyme et l'identifiant de compte sur la même ligne.
Rien de ce que la personne écrit, rien d'Apple Santé, aucune position. Conservés 180 jours.

Les deux entrées correspondantes sont dans `Haizo/Resources/PrivacyInfo.xcprivacy`, et
`ci_scripts/check_pannes.py` vérifie qu'elles y restent tant que le service existe. La fiche App
Store Connect doit dire la même chose : une divergence entre le manifeste et la fiche est un motif
de rejet à part entière.

### Le tableau à saisir, dérivé du manifeste

Ce qui suit n'est pas rédigé à la main : `ci_scripts/check_confidentialite.py` le DÉRIVE de
`Haizo/Resources/PrivacyInfo.xcprivacy` et refuse de passer s'il a divergé. Le jour où le
manifeste gagne une ligne, le contrôle rougit et affiche le tableau corrigé.

Il faut le reporter dans **App Store Connect → Mon app → Confidentialité de l'app**, catégorie
par catégorie, dans l'ordre du formulaire. C'est à la main ou rien : l'API d'App Store Connect
ne sait pas écrire cette fiche — vérifié dans la spécification OpenAPI d'Apple (v4.6), 1 027
chemins et aucun pour la confidentialité.

### CE QUI ÉTAIT DÉCLARÉ CHEZ APPLE, ET QUI A ÉTÉ CORRIGÉ LE 8 NOVEMBRE 2026

Relevé ce jour-là sur la fiche elle-même, dans App Store Connect. Dix types déclarés contre
quatorze au manifeste — et la 3.3, publiée le 3 novembre, était partie ainsi.

> « 10 data types collected from this app: Contacts, User ID, Product Interaction, Name,
> Other User Content, Health, Email Address, Precise Location, Fitness, Other Usage Data »

**CINQ TYPES MANQUAIENT.** Chacun est une collecte réelle que la fiche ne déclarait pas :

| Ajouté | Catégorie | Ce que l'app en fait |
| --- | --- | --- |
| **Coarse Location** | Location | la ville et le pays partent avec un itinéraire publié |
| **Photos or Videos** | User Content | la photo de profil et celle d'un itinéraire, stockées sur le CDN |
| **Device ID** | Identifiers | le jeton APNs, et l'identifiant anonyme de mesure d'audience |
| **Crash Data** | Diagnostics | les rapports de panne |
| **Performance Data** | Diagnostics | gels, processeur, disque, lancements lents |

**CINQ TYPES ÉTAIENT DÉCLARÉS « NON LIÉS »** alors que le manifeste les déclare liés : Photos or
Videos, Other User Content, Health, Fitness et Precise Location. C'est l'écart qui pesait le plus,
parce qu'il déclarait MOINS que ce que l'app fait — ces données voyagent rattachées au compte : un
itinéraire publié porte son autrice, une sortie au fil du club aussi.

**UNE FINALITÉ ÉTAIT FAUSSE** : Product Interaction portait « App Functionality » quand le
manifeste dit « Analytics ». Seul écart qu'aucune capture d'écran n'avait montré ; il a fallu lire
la fiche bloc par bloc.

**UN TYPE ÉTAIT DÉCLARÉ EN TROP** : « Other Usage Data », que le manifeste ne porte pas — les
événements d'usage sont couverts par Product Interaction, dont c'est la définition chez Apple
(« taps, clics, défilement, et autres informations sur la façon dont la personne utilise l'app »).
Retiré, pour que la fiche et le manifeste déclarent les mêmes quatorze types.

Vérifié après publication sur la page publique de l'App Store, storefronts français et américain :
les huit catégories sont du côté « Données établissant un lien avec vous », et le bloc « Données
n'établissant aucun lien avec vous » a disparu.

### POURQUOI RIEN N'AVAIT ROUGI

`check_confidentialite.py` était vert pendant tout ce temps, et il avait raison de l'être : il
compare le manifeste et le tableau ci-dessous, deux fichiers de ce dépôt, et les deux étaient
d'accord. Le troisième endroit — la fiche d'Apple, la seule que les gens lisent — n'était dans
aucune comparaison, et aucune API ne sait la relire.

Depuis le 8 novembre 2026, la fiche porte la **date de son dernier relevé à la main** et
l'**empreinte du tableau qui était vrai ce jour-là**, juste sous le tableau. Le manifeste bouge,
l'empreinte ne correspond plus, le contrôle rougit : il ne dit pas « la fiche est fausse », qu'il
ne sait pas, mais « la fiche a été vue contre un autre tableau que celui-ci ». Une fois la saisie
faite chez Apple, `python3 ci_scripts/check_confidentialite.py --releve` repose la date.

<!-- confidentialité: début (tableau dérivé du manifeste par check_confidentialite.py) -->

| Catégorie | Type de donnée | Lié à l'utilisatrice | Suivi | Finalités |
| --- | --- | --- | --- | --- |
| Contact Info | **Email Address** | Oui | Non | App Functionality |
| Contact Info | **Name** | Oui | Non | App Functionality |
| Health & Fitness | **Fitness** | Oui | Non | App Functionality |
| Health & Fitness | **Health** | Oui | Non | App Functionality |
| Location | **Coarse Location** | Oui | Non | App Functionality |
| Location | **Precise Location** | Oui | Non | App Functionality |
| Contacts | **Contacts** | Oui | Non | App Functionality |
| User Content | **Other User Content** | Oui | Non | App Functionality |
| User Content | **Photos or Videos** | Oui | Non | App Functionality |
| Identifiers | **Device ID** | Oui | Non | App Functionality, Analytics |
| Identifiers | **User ID** | Oui | Non | App Functionality |
| Usage Data | **Product Interaction** | Oui | Non | Analytics |
| Diagnostics | **Crash Data** | Oui | Non | App Functionality |
| Diagnostics | **Performance Data** | Oui | Non | App Functionality |

<!-- confidentialité: fin -->
<!-- confidentialité: relevé 2026-11-08 empreinte=b76de973e66f -->

**Tracking : non.** Aucun SDK tiers, aucun IDFA, aucun partage avec un courtier de données — donc
pas d'App Tracking Transparency à afficher.

Tout ce qui précède disparaît à la suppression du compte : `routes` et `route_saves` sont en
`ON DELETE CASCADE` sur `users`, ce que `api/account/[action].js` promet explicitement.

## URLs requises
- **URL de support** : `https://hukaia.github.io/RUNUP/support.html`
  (la page porte l'adresse mail et renvoie à la politique ; voir `ci_scripts/liens.py`,
  qui est ce que `asc.py push-metadata` envoie réellement)
- **URL de politique de confidentialité** : `https://hukaia.github.io/RUNUP/privacy.html`
- **URL marketing** (optionnelle) : —

## Copyright
```
© 2026 Charlotte Grudé
```

## Informations pour la vérification (App Review Information)

Ce champ n'est pas localisé et n'est lu que par Apple : il est donc en anglais, la langue de
l'équipe de revue. Il n'apparaît nulle part dans la fiche publique.

Deux choses le rendent nécessaire ici plutôt que facultatif. L'app entière est derrière un essai
puis un abonnement — un vérificateur qui tombe sur le mur de paiement sans savoir quoi en faire
rejette au titre du 2.1, et c'est le rejet le plus fréquent des apps par abonnement. Et une app de
course ne se vérifie normalement qu'en allant courir, ce qu'un vérificateur ne fera pas : il faut
lui donner le chemin qui montre l'app pleine sans quitter son bureau.

```
DEMO ACCOUNT
  Sign in with e-mail (not "Sign in with Apple") using the credentials in the fields above,
  from the Community tab. The account is a member of a club with activity in its feed.
  The training plan and the run history live on the device, not in the account: the short
  onboarding at first launch (about a minute) generates the plan, and Statistics > History >
  Add logs runs without going outside (see below).

FREE TIER AND SUBSCRIPTION
  Most of the app is free with no time limit: GPS run tracking, history, stats and records,
  the year-in-squares grid, the poster generated after every run and the poster collection,
  story / video / GPX export, the weekly recap, Apple Health, Apple Watch, widgets, and the
  whole social side (Community tab: clubs, leaderboards, challenges, feed, friends, shared
  routes). The Community, the Races tab and shared routes need an account; the rest does not.

  Haizo Plus adds the periodised training plan and its week-to-week adaptation, the coach by
  text and by voice, race-day preparation, predicted race times and training load. A 7-day free
  trial precedes it.

  Two notes that save time:
  - Access is granted by the StoreKit entitlement of the *Apple ID* on the device, NOT by the
    Haizo account, so the demo account above cannot have "used up" the trial for you. On your
    sandbox Apple ID the introductory offer is available and costs nothing.
  - Nothing is behind a wall you cannot get past. Locked features show what they contain and
    offer the trial; declining leaves the rest of the app fully usable. If StoreKit products
    fail to load for any reason, the app deliberately unlocks everything rather than showing a
    paywall it cannot honour.

  Path to the paid features: after onboarding, the plan is open for 3 days. The offer appears
  once, after the first run or at the end of those 3 days, and can be dismissed. The Coach tab
  offers it at any time.

  Features that only exist alongside the plan (so with Plus, or during those 3 days): the
  morning question on the Today tab ("How are you feeling today?" - "Feeling flat" lightens
  today's session; it can also be answered from the session reminder notification and from the
  medium Home Screen widget), the race poster that fills in one square per day until race day,
  and the ten-minute floor routine shown on rest days.

THE COACH IS AN AI
  The coach is an AI model made by Anthropic, called through our own server. The Coach screen
  says so. Before the first message, the app shows what is sent (the messages, a summary of the
  profile, and the last two weeks of activities: day, discipline, distance, duration, perceived
  effort; never the route or heart rate) and to whom, and asks for consent: nothing is sent without it, and it can be
  withdrawn in Settings > More settings. The coach gives no medical advice, and on alarm
  symptoms (chest pain, dizziness, abnormal breathlessness) tells the user to stop and call
  emergency services.

SEEING A RUN WITHOUT GOING FOR A RUN
  Statistics tab > History > Add logs an already-completed run: enter a distance and a
  duration and confirm. It fills the stats, the history and the weekly recap as a GPS run
  would, and needs neither location nor movement. With the plan open, the session sheet on the
  Today tab also offers "I already did it".
  Note: on the Today tab, START is a press-and-hold button (a short tap shows "Keep your finger
  pressed to start"), so a run cannot start by accident in a pocket.

LOCATION
  Requested only when a run is started, and used only for distance, pace and the route trace.
  The background mode exists because tracking must survive the screen locking mid-run.
  Sharing a route is a separate, explicit action; when it happens the first and last 300 m of
  the trace are removed on-device before upload, so a published route cannot point at a home
  address. Nothing about a run leaves the device unless the user publishes it.

CONTACTS
  One opt-in button in the Friends screen ("find my contacts on Haizo"). E-mail addresses are
  hashed on-device (SHA-256, lowercased and trimmed) and only the hashes are sent; the server
  compares them to a generated column of hashes, receives no address, stores none, and keeps
  no hash it was sent. Phone numbers are never read. Declining the permission leaves every
  other feature working.

HEALTH
  HealthKit reads heart rate during a run, workout history and workout routes, sleep, steps,
  active energy and cycling distance (used for the daily form, the daily goals and the history), and writes
  each completed run back to Health as a workout. Nothing read from Health is stored on our
  server or shown to other users. Runs recorded by a Garmin, COROS, Suunto or Polar watch reach
  the app only through Apple Health; Settings > Data sources > "Your watch" explains what to
  switch on in each brand's app. The app does not connect to those brands' services.

PHOTOS
  "Add a photo" on a finished run uses the system photo picker; the photo stays on the device
  and is never uploaded.

USER-GENERATED CONTENT (guideline 1.2)
  The club feed, comments and shared routes are user-generated. In the app: a blocklist filter
  runs server-side on every submission; any member can be reported or blocked from their
  profile and from the leaderboard (blocking hides content in both directions); and an account
  can be deleted from Today tab > profile picture (top) > Settings > More settings > Account >
  Delete my account (shown when signed in), which cascades and removes the user's runs,
  comments, routes and club memberships.
```
