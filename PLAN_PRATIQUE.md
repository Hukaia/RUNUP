# Haizo, le côté pratique (11 décembre 2026)

Demande de Charlotte : l'app est belle et fonctionne. Il faut maintenant revoir la compréhension,
la pratique et le plaisir d'utilisation. Elle doit devenir indispensable pour la course à pied,
le trail, le triathlon et le HYROX. Toutes les courses de toutes les disciplines doivent se voir.
Ceux qui veulent seulement progresser ou perdre du poids doivent s'y reconnaître, et avoir envie
de courir une course ensuite. Le réseau social passe avant le Run Club : un club se rejoint
comme une course qu'on prépare, sans être en haut et en grand.

## Ce qui est vrai aujourd'hui (relevé dans le code et dans la base)

1. **Le Run Club est en tête.** L'onglet s'appelle « Club ». Il ouvre le fil, titré « Club », dont
   le premier élément est la grande carte du club (`WallView.carteDuClub`). Dans le Profil, la
   liste « Communauté » donne au « Running Club » une entrée à part.
2. **Le triathlon n'a aucune porte.** Explorer filtre Route, Trail, HYROX, Clubs, Itinéraires,
   Dossards (`FiltreDExplorer`), et les catégories de l'accueil sont Route, Trail, HYROX, Clubs,
   Courses. Le triathlon n'apparaît dans aucune des deux.
3. **Le calendrier est presque tout de la route.** 218 courses semées : 205 sur route, 14 trails,
   2 triathlons, 1 HYROX (`db/courses_semees.sql`).
4. **Rien ne mène de « progresser » vers une course.** Un objectif sans date n'est jamais
   invité à en viser une.
5. **Le social est éparpillé.** Les amis se trouvent par le Profil ou le fil, les courses dans
   l'onglet Club (mode caché), les clubs dans Explorer, les itinéraires dans le Profil.

## Les chantiers proposés, dans l'ordre

| # | Chantier | Ce qui change | Comment on saura |
| --- | --- | --- | --- |
| A | **Les onglets** | « Aujourd'hui · Courses · Communauté · Stats · Coach ». *Courses* remplace Explorer : le calendrier de toutes les disciplines, mes courses, les dossards, les itinéraires. *Communauté* remplace Club : le fil des amis et des abonnements, la recherche d'amis en haut, puis « Tes groupes », où un club et une course préparée ont la même carte. Plus de grande carte de club en tête. Le Profil perd sa liste de cinq destinations. | Les gestes pour : trouver un ami (2), préparer une course (3), rejoindre un club (3), changer de programme (2). Un test d'interface les compte. |
| B | **Toutes les disciplines partout** | Triathlon dans les filtres, les catégories et les recherches. Calendrier enrichi de trails, triathlons et HYROX vérifiés sur les sites officiels (saison 2027), comme le catalogue de novembre. | Nombre de courses par discipline ; aucune course sans source. |
| C | **De « progresser » à « ma première course »** | Pour un objectif sans date : une carte « Une course pour toi » sur l'accueil (une distance à sa portée, dans 6 à 16 semaines), « Je la prépare » en un geste, programme calé. Les paliers (premier 5 km, premier 10 km) proposent la course suivante. | Part des objectifs « progresser » ou « poids » qui préparent une course dans les 30 jours. |
| D | **Le plaisir** | Un défi de la semaine, solo ou entre amis, tiré du programme ; les records et paliers célébrés au moment où ils tombent ; une fin de semaine qui récapitule et donne la suivante. Rien qui culpabilise. | Retour J7 et J30 ; défis relevés. |
| E | **L'inscription** | Après « Progresser » ou « Perdre du poids » : « Une course te tenterait un jour ? » (facultatif), qui alimente la carte du chantier C. | Réponses, puis préparation d'une course dans les 30 jours. |

A et B passent en premier : ce sont eux qui changent ce qu'on voit en ouvrant l'app.
C, D et E s'appuient dessus.

## Ce qui ne bouge pas

- La DA : aucun changement de couleurs, de polices ni de composants, seulement leur agencement.
- Le Run Club reste dans l'app, avec ce qui le distingue de Strava (sorties de groupe, défis,
  classement), au même rang qu'une course qu'on prépare.
- Données de santé minimales, textes sans tiret cadratin, états vide, erreur et chargement partout.

## Où on en est (11 décembre, fin de journée)

- **A, les onglets** : fait (Courses, Communauté, Tes groupes, triathlon dans les filtres).
- **B, les disciplines** : fait dans le code ; le calendrier passe à 292 courses à venir (trail 44, triathlon 30, HYROX 21). Il entre en production quand `db/courses_semees.sql` est collé dans Neon.
- **C, une course pour toi** : fait sur l'accueil, et après chaque premier 5 km, 10 km ou semi, l'écran de fin de sortie propose trois courses de la distance suivante.
- **D, le plaisir** : défi de la semaine fait ; défi entre amis pas fait (il demande le serveur).
- **E, la question à l'inscription** : pas ajoutée, volontairement (voir PROGRESS) ; la carte C en tient lieu.

Rien de tout cela n'a été compilé ici : c'est la construction TestFlight qui le dira.
