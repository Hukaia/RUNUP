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
Enregistre tes courses, rejoins le Club, garde tes stats — gratuitement, sans limite de temps. Et essaie ton programme sur mesure et ton coach pendant 7 jours.
```

## Description (4000 caractères max)
```
Enregistre tes courses, retrouve tes amis, suis tes progrès — gratuitement, sans limite de temps. Et quand tu veux un vrai programme, Haizo le construit sur mesure, et ton ressenti après chaque sortie règle la suite.

GRATUIT, POUR TOUJOURS
Le suivi GPS de tes courses : distance, allure, tracé, dénivelé, fréquence cardiaque. Ton historique complet et tes statistiques. Tes trois objectifs du jour et ta série. Ton bilan de la semaine. Apple Santé, l'Apple Watch, les widgets et l'écran verrouillé. Et tout le Club : classements, défis, fil d'activité, amis, itinéraires partagés. Sans compte à rebours et sans publicité.

Haizo PLUS — 7 JOURS OFFERTS
Le programme périodisé et son adaptation, le coach écrit et vocal, la préparation d'une date de course, tes temps prévus et ta charge d'entraînement.

TON COACH IA — Haizo PLUS
Un coach IA qui connaît ton objectif, ton programme, ta forme du jour et tes dernières sorties. Pose-lui une question avant ta séance ou parle-lui après une sortie difficile. Pendant l'effort, pose ta question à voix haute : il te répond dans les écouteurs. C'est une IA (Anthropic), pas un avis médical : l'app te demande ton accord avant le premier message.

UN PROGRAMME QUI VIT AVEC TOI — Haizo PLUS
Après chaque course, donne ton ressenti (RPE) — le programme ajuste la difficulté des semaines suivantes. Base, spécifique, affûtage : un vrai plan périodisé calé sur la date de ta course, de 4 à 20 semaines selon le temps qu'il te reste. Sans date de course (progresser, perdre du poids, reprendre en douceur, rester en forme), il tourne en continu avec ses semaines de décharge. Nuit trop courte ou séance de la veille trop dure ? La séance du jour s'allège d'elle-même.

HYROX, ULTRA, TRIATHLON — Haizo PLUS
Trois préparations entières, pas des variantes du plan de course. HYROX : les huit stations et leurs transitions. Ultra : dénivelé, marche rapide, nuit. Triathlon : natation, vélo et enchaînements, du sprint à la longue distance.

SUIVI DE COURSE EN DIRECT
Carte et tracé en temps réel, allure, fréquence cardiaque, calories. Chaque sortie part dans Apple Santé, s'exporte en GPX, et se partage en carte avec ton tracé.

APPLE WATCH
Lance ta course depuis ta montre, sans emporter ton iPhone : fréquence cardiaque au poignet, distance et calories en direct. Chaque course terminée au poignet revient sur le téléphone avec son bilan. Avec Haizo Plus, ta séance du jour est poussée sur la montre.

STATS QUI COMPTENT VRAIMENT
Tendance d'allure, records personnels, carte de tes parcours, usure des chaussures. Avec Haizo Plus : prédictions sur 5 km, 10 km, semi et marathon, et charge d'entraînement sur 8 semaines.

OÙ COURIR QUAND TU NE CONNAIS PAS L'ENDROIT
Tu débarques dans une ville et tu ne sais pas où courir ? La carte montre les itinéraires publiés autour de toi, avec distance, dénivelé et souvent une photo. Partage les tiennes en deux gestes : les 300 premiers et derniers mètres sont retirés avant l'envoi, personne ne verra d'où tu pars ni où tu rentres.

CLUB & COMMUNAUTÉ
Classements de la semaine et général, défis de club, sorties de groupe, fil d'activité et badges. Et si tu préfères suivre quelques personnes plutôt qu'un club entier, un fil d'amis fait exactement ça.

FIN DE PROGRAMME, PAS FIN DE L'HISTOIRE — Haizo PLUS
À la fin : récupération encadrée, puis nouvel objectif ou course libre sans plan fixe.

La connexion à Apple Santé est optionnelle, mais affine la forme du jour. Le Club demande un compte ; tout le reste de l'app fonctionne sans.

ABONNEMENT Haizo PLUS
Haizo fonctionne sans abonnement. Haizo Plus débloque le programme et le coach, après 7 jours d'essai gratuit.
• Mensuel — 6,99 € par mois
• Annuel — 39,99 € par an (soit 3,33 € par mois)
Renouvellement automatique, résiliable à tout moment depuis les réglages de ton compte Apple.
Conditions d'utilisation : https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Politique de confidentialité : https://hukaia.github.io/RUNUP/privacy.html
```

## Nouveautés de cette version (4000 caractères max — obligatoire pour une mise à jour)
```
Haizo, c'est le nouveau nom de l'app. Et presque tout a changé.

UN NOUVEAU NOM, UN NOUVEAU DESSIN
L'app change de nom et devient Haizo. Chaque écran a été redessiné : fond clair, une seule couleur d'accent, des chiffres qui se lisent d'un coup d'œil. La montre, le widget et l'activité en direct suivent le même dessin.

EXPLORER : TA PROCHAINE COURSE
Un nouvel onglet pour la trouver parmi plus de 200 courses dans 39 pays, du 5 km au marathon et à l'ultra, avec un filtre par distance. Chaque course donne sa date, ses distances, son dénivelé et le lien pour s'inscrire. Choisis celle que tu prépares : ton programme compte les semaines jusqu'au départ.

CLUBS ET ITINÉRAIRES
Rejoins un club, ouvert, sur demande ou avec un code : c'est son créateur qui choisit. Sorties proposées, fil d'activité, classement. Et des itinéraires partagés par d'autres coureurs, près de chez toi.

UN VRAI PROGRAMME HYROX
Une séance par station, le travail de force et de gainage autour, et une progression semaine après semaine.

TES ALLURES VIENNENT DE QUELQUE PART
Footing, marathon, seuil, VMA : tes quatre allures se calculent sur les tables VDOT de Jack Daniels, celles des entraîneurs depuis 1979. Sans chrono donné, ton plan part d'une hypothèse prudente.

LA VOIX DIT LA SÉANCE
« Première répétition : vise 4:30, foulée relâchée. » Tu l'entends sans sortir le téléphone. La montre et le widget parlent ta langue.

TON CYCLE, SUR TA LONGUEUR DE CYCLE
L'ovulation se calcule sur ta longueur de cycle, plus au milieu d'un cycle de 28 jours.

LA FIN DE COURSE
Tu peux arrêter sans enregistrer. Supprimer une sortie la retire aussi d'Apple Santé et du club.

TU CHOISIS CE QUI PART
Les statistiques d'usage se refusent, à l'inscription ou dans les réglages.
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
Track your runs, join the Club, keep your stats — free, with no time limit. Then try your custom plan and your coach for 7 days.
```

## Description (4000 characters max)
```
Track your runs, find your friends, follow your progress — free, with no time limit. And when you want a real plan, Haizo builds it around your goal, and how each run felt shapes what comes next.

FREE, FOREVER
GPS tracking for every run: distance, pace, route, elevation, heart rate. Your full history and your stats. Today's three goals and your streak. Your weekly recap. Apple Health, Apple Watch, widgets and the Lock Screen. And the whole Club: leaderboards, challenges, activity feed, friends, shared routes. No countdown, no ads.

Haizo PLUS — 7 DAYS FREE
The periodised plan and its adaptation, the coach by text and by voice, race-day preparation, your predicted times and your training load.

YOUR AI COACH — Haizo PLUS
An AI coach that knows your goal, your plan, how today is going and your runs from the last two weeks. Ask a question before a session, get advice on pace or recovery, or talk it through after a run that hurt. Mid-run you can even talk to it: press, ask out loud, hear the answer in your headphones. It is an artificial intelligence (Anthropic), not medical advice: the app asks for your consent before the first message.

A PLAN THAT LIVES WITH YOU — Haizo PLUS
After every run, rate how hard it felt (RPE) — the plan adjusts the difficulty of the weeks ahead. Base, specific, taper: a genuinely periodised plan built around your race date, 4 to 20 weeks depending on how long you have. With no race date (getting faster, losing weight, easing back in, staying fit), it runs continuously with built-in cutback weeks. Short night, or yesterday's session too brutal? Today's session eases off on its own.

HYROX, ULTRA, TRIATHLON — Haizo PLUS
Three full preparations, not variations on the running plan. HYROX: the eight stations and their transitions. Ultra: elevation, fast hiking, running at night. Triathlon: swimming, cycling and brick sessions, from sprint to long distance.

LIVE RUN TRACKING
Real-time map and route, pace, heart rate, calories. Every run is saved to Apple Health, exports as GPX, and shares as a card with your route on it.

APPLE WATCH
Start a run from your watch and leave your iPhone at home: wrist heart rate, live distance and calories. Every run you finish on your wrist comes back to the phone with its debrief. With Haizo Plus, today's session is pushed to the watch.

STATS THAT ACTUALLY MEAN SOMETHING
Pace trend, personal records, a map of every route you've run, and shoe mileage tracking. With Haizo Plus: finish-time predictions for 5K, 10K, half and marathon, and eight weeks of training load.

WHERE TO RUN WHEN YOU DON'T KNOW THE PLACE
New city, no idea where to run? The map shows routes published by other runners around you, with distance, elevation and often a photo of the spot. Filter by length, keep the ones you like, open the start in Maps. Sharing your own runs takes two taps — and the first and last 300 metres are stripped before anything is sent, so nobody sees where you set off from or came home to.

CLUB & COMMUNITY
Weekly and all-time leaderboards, club challenges, group runs, an activity feed and badges. And if you'd rather follow a handful of people than a whole club, a friends feed does exactly that.

THE END OF A PLAN ISN'T THE END — Haizo PLUS
When your plan finishes: a guided recovery block, then a new goal or free-run mode with no fixed plan at all.

Connecting Apple Health is optional but recommended for a more accurate daily readiness score. The Club needs an account; everything else works without one.

Haizo PLUS SUBSCRIPTION
Haizo works without a subscription, with no time limit. Haizo Plus unlocks the plan and the coach, after a 7-day free trial.
• Monthly — €6.99 per month
• Yearly — €39.99 per year (€3.33 per month)
Auto-renewing, cancellable at any time from your Apple account settings.
Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy Policy: https://hukaia.github.io/RUNUP/privacy.html
```

## What's New in This Version (4000 characters max — required for an update)
```
Haizo is the app's new name. And almost everything has changed.

A NEW NAME, A NEW LOOK
The app has a new name: Haizo. Every screen has been redrawn: light background, a single accent colour, numbers you read at a glance. The watch, the widget and the Live Activity follow the same design.

EXPLORE: YOUR NEXT RACE
A new tab to find it among more than 200 races in 39 countries, from 5K to marathon and ultra, with a distance filter. Each race shows its date, distances, elevation and where to sign up. Pick the one you're training for: your plan counts the weeks to the start line.

CLUBS AND ROUTES
Join a club, open, on request or with a code: its creator decides. Planned runs, activity feed, leaderboard. And routes shared by other runners near you.

A REAL HYROX PROGRAMME
One session per station, the strength and core work around them, and week-by-week progression.

YOUR PACES COME FROM SOMEWHERE
Easy, marathon, threshold, VO2max: your four paces are computed from Jack Daniels' VDOT tables, used by coaches since 1979. Without a race time, your plan starts from a cautious assumption.

THE VOICE CALLS THE SESSION
"First rep: aim for 4:30, stay relaxed." You hear it without taking your phone out. The watch and the widget speak your language.

YOUR CYCLE, ON YOUR CYCLE LENGTH
Ovulation is computed from your own cycle length, no longer from the middle of a 28-day cycle.

THE END OF A RUN
You can stop without saving. Deleting a run also removes it from Apple Health and from your club.

YOU CHOOSE WHAT LEAVES
Usage statistics can be declined, at sign-up or in settings.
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
Registra tus carreras, únete al Club y guarda tus estadísticas: gratis y sin límite de tiempo. Y prueba tu plan a medida y tu entrenador 7 días.
```

## Descripción (4000 caracteres máx.)
```
Registra tus carreras, encuentra a tus amigos, sigue tu progreso: gratis y sin límite de tiempo. Y cuando quieras un plan de verdad, Haizo lo construye a partir de tu objetivo, y tus sensaciones tras cada salida marcan lo que viene.

GRATIS, PARA SIEMPRE
El seguimiento GPS de cada carrera: distancia, ritmo, recorrido, desnivel y frecuencia cardiaca. Tu historial completo y tus estadísticas. Tus tres objetivos del día y tu racha. Tu resumen semanal. Apple Salud, Apple Watch, widgets y pantalla bloqueada. Y todo el Club: clasificaciones, retos, muro de actividad, amigos y rutas compartidas. Sin cuenta atrás y sin publicidad.

Haizo PLUS — 7 DÍAS GRATIS
El plan periodizado y su adaptación, el entrenador por escrito y por voz, la preparación de una carrera, tus tiempos previstos y tu carga de entrenamiento.

TU ENTRENADOR IA — Haizo PLUS
Un entrenador IA que conoce tu objetivo, tu plan, cómo llevas el día y tus últimas salidas. Pregúntale antes de la sesión o háblale después de una salida dura. Mientras corres, pulsas, preguntas en voz alta y te responde en los auriculares. Es una IA (Anthropic), no un consejo médico: te pide tu consentimiento antes del primer mensaje.

UN PLAN QUE VIVE CONTIGO — Haizo PLUS
Después de cada salida, valora lo dura que te resultó (RPE) — el plan ajusta la dificultad de las semanas siguientes. Base, específico, puesta a punto: un plan realmente periodizado alrededor de la fecha de tu carrera, de 4 a 20 semanas según el tiempo que te quede. Sin fecha de carrera (progresar, perder peso, volver poco a poco, mantenerte en forma), sigue de forma continua con sus semanas de descarga. ¿Mala noche, o sesión de ayer demasiado dura? La sesión de hoy se aligera sola.

HYROX, ULTRA, TRIATLÓN — Haizo PLUS
Tres preparaciones enteras, no variantes del plan de carrera. HYROX: las ocho estaciones y sus transiciones. Ultra: desnivel, marcha rápida, noche. Triatlón: natación, ciclismo y transiciones, del sprint a la larga distancia.

SEGUIMIENTO EN DIRECTO
Mapa y recorrido en tiempo real, ritmo, frecuencia cardíaca y calorías. Cada salida se guarda en Apple Salud, se exporta en GPX y se comparte como tarjeta con tu recorrido.

APPLE WATCH
Empieza a correr desde el reloj y deja el iPhone en casa: frecuencia cardíaca en la muñeca, distancia y calorías en directo. Cada carrera que termines en la muñeca vuelve al teléfono con su balance. Con Haizo Plus, tu sesión del día se envía al reloj.

ESTADÍSTICAS QUE SIRVEN PARA ALGO
Tendencia de ritmo, récords personales, un mapa con todos tus recorridos y control del desgaste de tus zapatillas. Con Haizo Plus: predicciones de tiempo en 5 km, 10 km, media y maratón, y ocho semanas de carga de entrenamiento.

DÓNDE CORRER CUANDO NO CONOCES EL SITIO
¿Llegas a una ciudad nueva y no sabes por dónde correr? El mapa muestra las rutas publicadas a tu alrededor, con distancia, desnivel y muchas veces una foto. Comparte las tuyas en dos toques: los primeros y últimos 300 metros se recortan antes de enviar, nadie verá de dónde saliste ni dónde volviste.

CLUB Y COMUNIDAD
Clasificación semanal y general, retos de club, quedadas, muro de actividad e insignias. Y si prefieres seguir a unas pocas personas en vez de a un club entero, hay un muro de amigos.

QUE ACABE EL PLAN NO ES EL FINAL — Haizo PLUS
Al terminar: un bloque de recuperación guiado y, después, un nuevo objetivo o carrera libre sin plan fijo.

Conectar Apple Salud es opcional, pero afina la forma del día. El Club necesita una cuenta; todo lo demás funciona sin ella.

SUSCRIPCIÓN Haizo PLUS
Haizo funciona sin suscripción y sin límite de tiempo. Haizo Plus desbloquea el plan y el entrenador, tras 7 días de prueba gratis.
• Mensual — 6,99 € al mes
• Anual — 39,99 € al año (3,33 € al mes)
Renovación automática, cancelable cuando quieras desde los ajustes de tu cuenta de Apple.
Términos de uso: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Política de privacidad: https://hukaia.github.io/RUNUP/privacy.html
```

## Novedades de esta versión (4000 caracteres máx. — obligatorio para una actualización)
```
Haizo es el nuevo nombre de la app. Y casi todo ha cambiado.

UN NOMBRE NUEVO, UN DISEÑO NUEVO
La app cambia de nombre y pasa a llamarse Haizo. Cada pantalla se ha rediseñado: fondo claro, un solo color de acento, cifras que se leen de un vistazo. El reloj, el widget y la actividad en directo siguen el mismo diseño.

EXPLORAR: TU PRÓXIMA CARRERA
Una pestaña nueva para encontrarla entre más de 200 carreras en 39 países, del 5K al maratón y al ultra, con un filtro por distancia. Cada carrera muestra su fecha, sus distancias, su desnivel y dónde inscribirse. Elige la que preparas: tu plan cuenta las semanas hasta la salida.

CLUBES E ITINERARIOS
Únete a un club, abierto, bajo solicitud o con un código: decide quien lo creó. Salidas propuestas, actividad, clasificación. E itinerarios compartidos por otros corredores cerca de ti.

UN PROGRAMA HYROX DE VERDAD
Una sesión por estación, el trabajo de fuerza y core alrededor, y una progresión semana a semana.

TUS RITMOS VIENEN DE ALGÚN SITIO
Rodaje, maratón, umbral, VO2máx: tus cuatro ritmos se calculan con las tablas VDOT de Jack Daniels, las de los entrenadores desde 1979. Sin una marca, tu plan parte de una hipótesis prudente.

LA VOZ DICE LA SESIÓN
«Primera repetición: apunta a 4:30, zancada suelta.» La oyes sin sacar el móvil. El reloj y el widget hablan tu idioma.

TU CICLO, SOBRE LA LONGITUD DE TU CICLO
La ovulación se calcula sobre la longitud de tu ciclo, ya no sobre la mitad de un ciclo de 28 días.

EL FINAL DE UNA CARRERA
Puedes parar sin guardar. Borrar una salida también la quita de Apple Salud y del club.

TÚ ELIGES LO QUE SALE
Las estadísticas de uso se pueden rechazar, al registrarte o en los ajustes.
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
  Sign in with e-mail (not "Sign in with Apple") using the credentials in the fields above.
  The account already has a generated training plan, a few logged runs and one club, so the
  app is populated on first launch.

FREE TIER AND SUBSCRIPTION
  Most of the app is free with no time limit and no account required beyond the Club: GPS run
  tracking, history, stats, daily goals, the weekly recap, Apple Health, Apple Watch, widgets,
  and the whole social side (leaderboards, challenges, feed, friends, shared routes).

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

THE COACH IS AN AI
  The coach is an AI model made by Anthropic, called through our own server. The Coach screen
  says so. Before the first message, the app shows what is sent (the messages, a summary of the
  profile, and the last two weeks of activities: day, discipline, distance, duration, perceived
  effort; never the route or heart rate) and to whom, and asks for consent: nothing is sent without it, and it can be
  withdrawn in Settings > More settings. The coach gives no medical advice, and on alarm
  symptoms (chest pain, dizziness, abnormal breathlessness) tells the user to stop and call
  emergency services.

SEEING A RUN WITHOUT GOING FOR A RUN
  On the Home tab, next to the START button, the "+" logs an already-completed session: enter
  a distance and a duration and confirm. This fills the stats, the weekly plan, the streak and
  the club feed exactly as a real GPS run would, and needs neither location nor movement.
  Use it if you would rather not walk around with the device.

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
  HealthKit reads heart rate during a run and workout history, and writes each completed run
  back to Health as a workout. Nothing read from Health is stored on our server or shown to
  other users.

USER-GENERATED CONTENT (guideline 1.2)
  The club feed, comments and shared routes are user-generated. In the app: a blocklist filter
  runs server-side on every submission; any member can be reported or blocked from their
  profile and from the leaderboard (blocking hides content in both directions); and an account
  can be deleted from Settings → More settings → Delete my account, which cascades and removes
  the user's runs, comments, routes and club memberships.
```
