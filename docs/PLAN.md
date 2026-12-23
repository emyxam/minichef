# miniChef — Plan d'action et de développement

> Document vivant : on le met à jour à chaque fin de phase et dès qu'une décision change.
> Dernière mise à jour : 23/12/2026 (sons et musique, frigos de sauvegarde, 12 armes, fluidité, la brigade).

## 1. Vision

**miniChef** est un **rogue-like de tir en vue de dessus** (vue 3/4), en dessin vectoriel HD riche :
dégradés de volume, reflets, ombres portées douces. Un chef **miniature** descend les étages d'une
cuisine géante tenue par une brigade d'aliments rebelles (mouches, boulettes, petits pois tireurs,
piments kamikazes, oignons pleureurs, carottes tireuses, glaçons fous) et leurs chefs (les boss).

> Décision du 23/12/2026 : virage complet. On quitte le jeu de plateforme de côté pour un rogue-like
> de tir en vue de dessus, dans l'esprit du genre (salles fermées pendant le combat, esquive
> invincible, armes et bonus qui changent chaque partie), avec un univers et des personnages à nous.
> L'ancien jeu de plateforme est rangé dans `legacy/platformer/` (non chargé par Godot).

**Piliers de design**

1. **Tir nerveux et lisible.** Déplacement 8 directions, visée à la souris (ou au stick droit), **glissade** invincible. Les projectiles ennemis sont gros, cernés de sombre et entourés d'un halo rouge-orangé : on doit toujours pouvoir les lire.
2. **Chaque partie est différente.** Étages générés (plan, obstacles, ennemis), armes trouvées, bonus à choisir 1 parmi 3 : chaque partie donne un chef différent.
3. **On perd la partie, pas tout.** La mort arrête la partie, mais les **ingrédients** ramassés sont gardés. En cuisine, ils deviennent des **recettes** qui débloquent des améliorations permanentes (progression entre les parties).
4. **La cuisson devient secondaire.** Le **plat du jour** cuit pendant chaque étage : battre le boss avant qu'il ne brûle rapporte une récompense ; s'il brûle, les ennemis s'énervent. C'est une pression douce, plus le cœur du jeu.
5. **La cuisine vue par un minuscule.** Caisses de tomates, sacs de farine, bocaux, marmites et fourneaux servent d'obstacles ; les armes sont des ustensiles (poivrier, siphon à chantilly, chalumeau…).

**Cibles** : PC (Windows, Linux, macOS) en priorité, clavier + souris et manette. Une version web servira de démo.

---

## 2. Boucle de jeu

```
 [Écran titre] ──► [LA BRIGADE] (hub jouable : râtelier, recettes, mannequins, frigo)
                          │ monte-charge
                          ▼
                nouvelle PARTIE (graine au hasard) ──► ÉTAGE 1 → 2 → 3 (générés)
       ▲                                          │
       │            dans chaque étage :           ▼
       │   salles de combat (portes fermées, vagues d'ennemis) → pièces, cœurs, ingrédients
       │   trésor (cloche : 1 bonus parmi 3 + une arme) · épicerie (pièces → cœur, bonus, arme, rare)
       │   BOSS → trappe vers l'étage suivant (+ bonus, +1 cœur max, ingrédient rare)
       │   plat du jour servi avant le boss : soin complet, pourboire, ingrédient
       │   FRIGOS (avant le boss, et au départ des étages 2 et 3) : sauvegarde, une fois chacun
       │                                          │
       │          KO : reprise au dernier frigo (sauvegarde consommée), sinon fin de partie
       │                        mort / abandon / victoire au 3ᵉ boss
       │                                          ▼
       └──── [La brigade] ◄── ingrédients gardés au GARDE-MANGER → recettes = améliorations permanentes
                              armes prises dans le donjon → râtelier = arme de départ au choix
```

**Règles d'économie** (premiers réglages, à affiner en playtest) :
- **Pièces** : ennemis (25 à 60 % de chances), caisses et bocaux, salles nettoyées, coffres. Elles ne servent que pendant la partie (épicerie : cœur 12, ingrédient rare 26, bonus 30, arme 38).
- **Ingrédients communs** : 5 % par ennemi, 25 % des objets lâchés par les obstacles, coffres, plat servi. **Rares** : un par boss (et à l'épicerie). Ils sont gardés quoi qu'il arrive.
- **Recettes** (une fois chacune) : omelette (+1 cœur au départ), crêpes (glissade plus rapide), pizza (Lance-olives dans le donjon), gratin (20 pièces au départ), risotto (Chalumeau dans le donjon), fondant (un bonus au choix au départ).

---

## 3. Étages et ennemis

| # | Étage | Ambiance | Ennemis | Plat du jour | Boss |
|---|-------|----------|---------|--------------|------|
| 1 | **Le Garde-manger** | parquet, briques, étagères de bocaux | mouche, boulette, cosse sniper, oignon | Tarte à la tomate (240 s) | **Mama Boulette** : couronnes de sauce, charges, renforts |
| 2 | **Les Fourneaux** | damier, carreaux métro, cuisinières | + piment kamikaze, carotte tireuse | Gratin dauphinois (280 s) | **Le Piment Furieux** : spirales, ruées enflammées |
| 3 | **La Chambre froide** | carrelage givré, panneaux d'acier, congélateurs | + glaçon fou | Soufflé glacé (330 s) | **Le Chou Givré** : murs de feuilles à trou, éventails, glaçons |

Pistes pour plus tard : la Cave (champignons, rats), le Four (pain qui lève, chaleur), le Bar (bouchons, bulles), un étage secret.

---

## 4. Architecture technique (Godot 4)

**Choix structurants**
- **Godot 4.8**, **GDScript typé statiquement**, renderer **Compatibility** (OpenGL).
- **Monde en 480×270 unités** (plus de champ de vision pour un jeu de tir), cases de 16 ; rendu à la résolution de la fenêtre (stretch `canvas_items`).
- **Art vectoriel** : `tools/gen_art_td.py` écrit les SVG de `assets/td/` (rastérisés 4× plus fins, affichés à 1/4). `tools/gen_art.py` (ancienne version) produit encore les icônes d'ingrédients et les particules.
- **Tout est construit en code** (scènes minimales, nœuds créés par les scripts) : facile à générer et à tester.

**Organisation**

```
game/autoload/game.gd     Game : partie en cours, statistiques modifiées par les bonus, garde-manger, recettes, armes découvertes, sauvegardes, touches
game/autoload/sound.gd    Sound : bruitages (24 voix, anti-rafale), musique en boucle avec fondu, bus Music / SFX, volumes
game/data/defs.gd         Defs : armes, bonus, ennemis, boss, étages, recettes, prix
game/data/spr.gd          Spr : accès aux planches de assets/td (découpage, cache)
game/world/dungeon_gen.gd DungeonGen : plan de l'étage (arbre de salles) et obstacles de chaque salle
game/world/world.gd       World : construit l'étage (ou la brigade avec hub = true), caméra, plat du jour, récompenses, frigos, transitions
game/world/room.gd        Room : murs, portes, vagues d'ennemis, champ de distances (contournement des obstacles)
game/world/…              Prop (obstacles cassables), Pickup (pièces, cœurs, ingrédients), Interactable (coffre, cloche, arme, épicerie, trappe, frigo, postes de la brigade)
game/actors/              Player, Enemy (7 comportements), Boss (attaques enchaînées, phase 2), Bullet, Dummy (mannequin)
game/ui/                  Hud, ChoiceMenu (bonus), PauseMenu (volumes), KoMenu, RackMenu (râtelier), écran titre, cuisine, fin de partie
tools/gen_audio.py        synthèse des bruitages et des musiques (numpy), assets/audio/
tests/                    smoke_test (compilation, génération en masse, partie simulée), bot_test (robot joueur)
legacy/platformer/        ancienne version (plateforme), ignorée par Godot
```

**Principes**
- **Data-driven** : un ennemi, une arme, un bonus ou un étage = une entrée dans `Defs`.
- **Graine** : le plan, les obstacles, les ennemis et les objets des salles dépendent de la graine de la partie.
- **Couches physiques** : 1 murs (et portes fermées), 2 joueur, 3 ennemis, 4 obstacles.
- **Projectiles** : lancer de rayon contre murs et obstacles (normale connue pour rebondir), test de distance contre les cibles.
- **Sauvegarde** : JSON versionné `user://brigade.json` (garde-manger, recettes, statistiques, armes découvertes, arme de départ). Partie en cours : `user://run.json`, écrite **au frigo** (état de la partie + état de l'étage : salles nettoyées et visitées, objets utilisés, cuisson), effacée quand on la reprend ou que la partie se termine. Volumes : `user://settings.json`.
- **Fluidité** : interpolation physique activée (mouvement fluide quel que soit l'écran), caméra mise à jour au rythme de la physique, planches et sons préchargés.

**Outillage et qualité**
- Git, une branche par ticket (`feature/<n>-<sujet>`, `fix/<n>-<sujet>`), PR vers `main`.
- Tests headless en scènes (les autoloads doivent être chargés) ; robot joueur pour régler la difficulté.
- À venir : gdlint/gdformat, CI GitHub Actions avec exports Windows et Web.

---

## 5. Feuille de route

Chaque phase se termine par une démo jouable et une revue de ce plan.

### Phase 0 sexies — Virage rogue-like en vue de dessus ✅ *(branche `feature/6-virage-roguelike-vue-dessus`)*
Objectif : passer à un rogue-like de tir en vue de dessus jouable du début à la fin, avec des dessins plus riches.

**Décisions du 23/12/2026**
- Vue de dessus, jeu de tir façon rogue-like (référence de genre : Enter the Gungeon ; univers et personnages originaux).
- On ajoute : combats et ennemis, bonus à choisir, progression entre les parties, parties plus longues (étages, boss, épicerie).
- La cuisson devient **secondaire** (plat du jour par étage).
- Dessins : **vectoriel plus riche** (même famille de style, plus de volume et de détails).

| Ticket | Sujet | État |
|---|---|---|
| #24 | **Art vue de dessus** (`tools/gen_art_td.py`) : chef 4 directions + glissade + KO + victoire, 5 armes, 12 projectiles, 7 ennemis animés, 3 boss, 3 thèmes de sol/murs, 12 obstacles, objets, portes, interface, 20 icônes de bonus, chef de l'écran titre | ✅ |
| #25 | **Chef** : 8 directions, visée souris / stick droit, tir automatique, glissade invincible, 2 emplacements d'arme, recul, clignotement après un coup | ✅ |
| #26 | **Donjon** : plan en arbre (9 à 13 salles), boss au bout du plus long chemin, trésor, épicerie ; obstacles en motifs symétriques, accès aux portes dégagés, accessibilité vérifiée | ✅ |
| #27 | **Salles** : portes qui se ferment, vagues annoncées par un cercle, récompense à la sortie, mini-carte, salles révélées au fur et à mesure | ✅ |
| #28 | **Ennemis** (7) avec comportements distincts, contournement des obstacles par champ de distances, brûlure et ralentissement | ✅ |
| #29 | **Boss** (3) : intro, attaques enchaînées (couronnes, spirales, éventails, murs à trou, charges, renforts), phase 2 sous 50 %, barre de vie | ✅ |
| #30 | **Armes** (5) et **bonus** (20, cumulables) ; choix 1 parmi 3 à la cloche, à l'épicerie et après chaque boss | ✅ |
| #31 | **Plat du jour** : jauge de cuisson par étage, plat servi (soin, pourboire, ingrédient) ou brûlé (ennemis +25 % de vitesse) | ✅ |
| #32 | **Méta-progression** : ingrédients gardés même en cas de mort, cuisine avec 6 recettes et améliorations permanentes, statistiques | ✅ |
| #33 | **Écrans** : titre, pause (bonus pris, graine), choix de bonus, fin de partie (bilan, ingrédients rapportés), cuisine | ✅ |
| #34 | **Tests** : `smoke_test` (compilation, 900 étages générés, partie simulée jusqu'au 2ᵉ étage, progression) ; `bot_test` (robot joueur qui mesure les dégâts subis) ; `tools/screenshot.tscn` | ✅ |
| #35 | **Sons et musique** | ✅ (voir phase suivante) |
| #36 | Saisie d'une graine, défi du jour | à faire |

**Mesures**
- Génération : 900 étages (300 graines × 3), 0 problème, ~8 ms par étage, 1,07 essai en moyenne.
- Robot joueur (6 graines par étage, il voit tous les projectiles et esquive parfaitement, donc mieux qu'un humain moyen) : salles presque sans dégâts (0 à 0,1 cœur) ; boss 0,75 cœur (étage 1), 2,1 cœurs (étage 2), 2,9 cœurs (étage 3). Une salle de l'étage 3 n'a pas été finie dans le temps imparti sur 6 graines.

**Suite de cette phase**
- **Playtest à la main** (essentiel) : lisibilité des tirs, difficulté des salles (probablement trop faciles), durée du plat du jour, prix de l'épicerie
- Plus de variété : salles de tailles différentes (doubles, en L), pièges au sol (huile, plaques chauffantes), ennemis d'élite, 2ᵉ boss par étage
- Armes : munitions ou rechargement pour les armes spéciales ? Coffres verrouillés (clés) ?
- Équilibrage des bonus (certains sont nettement plus forts : Double portion, Œil du chef)

### Phase 0 septies — Sons, frigos, armes, fluidité, la brigade ✅ *(branche `feature/7-sons-sauvegarde-armes-hub`)*
Objectif : donner du son au jeu, ne plus tout perdre d'un coup, varier les armes, lisser le rendu, et
commencer chaque partie depuis un lieu jouable.

**Décisions du 23/12/2026** (demande : « sons et musique, points de sauvegarde, plusieurs armes, plus
fluide, un monde de début qui lance une partie aléatoire »)
- Sons et musiques **générés par code** (`tools/gen_audio.py`), comme l'art : aucun fichier extérieur.
- **Frigos** = points de sauvegarde à usage unique : un dans la salle juste avant le boss, un au départ
  des étages 2 et 3. Au KO, on reprend au dernier frigo utilisé (la sauvegarde est alors consommée) ;
  on peut aussi quitter et reprendre plus tard. Le jeu reste un rogue-like : sans frigo, le KO termine la partie.
- **12 armes**, **3 emplacements** (l'arme de départ n'est jamais posée). Les armes prises dans le donjon
  rejoignent le **râtelier** de la brigade, où l'on choisit son arme de départ.
- **La brigade** (hub) : on y entre depuis le titre, on y revient après chaque partie.

| Ticket | Sujet | État |
|---|---|---|
| #35 | **Sons et musique** : 35 bruitages (un son de tir par arme, impacts, explosions, portes, ramassage, frigo, boss, interface) et 5 musiques en boucle sans couture (brigade, un thème par étage, boss) ; autoload `Sound` (bus Music / SFX, anti-rafale, fondus), volumes dans la pause | ✅ |
| #42 | **Frigos** : salle du frigo à côté du boss (nouveau type de salle), frigo au départ des étages 2 et 3, sauvegarde de la partie et de l'étage, menu de reprise après un KO, « Quitter (reprise au frigo) », « Reprendre » à l'écran titre et au frigo de la brigade | ✅ |
| #43 | **Armes** : 7 nouvelles (Batteur électrique à cadence progressive, Lance-œufs explosif, Baguette laser perforante, Couteaux de lancer en éventail, Salière chercheuse, Pistolet à sorbet ralentissant, Wok boomerang), 3 emplacements, touches 1-2-3 et molette dans les deux sens | ✅ |
| #44 | **Fluidité** : interpolation physique, caméra synchronisée, glissade mémorisée (appui jusqu'à 0,15 s en avance), accélération du chef plus vive, préchargement des planches et des sons, hit-stop raccourci | ✅ |
| #45 | **La brigade** (hub jouable) : monte-charge (partie au hasard), râtelier (arme de départ parmi les armes découvertes), livre de recettes, tableau de service (statistiques), frigo (reprise), mannequins d'entraînement (dégâts par seconde) ; décor « brigade » (tomettes, carreaux verts, cuivres) | ✅ |

**Mesures**
- Charge de jeu (26 ennemis, jusqu'à 237 projectiles, chef qui tire en continu) : 1 à 2 ms par image en moyenne, pire image 5 ms (budget à 60 i/s : 16,7 ms). La logique n'était pas la cause des à-coups ; c'était le rythme fixe de la physique sans interpolation et les chargements au premier usage.
- `smoke_test` : 0 échec (900 étages, les 12 armes touchent, wok qui revient, 3 emplacements, frigo, KO puis reprise avec salles restées nettoyées, brigade et mannequins).
- Robot joueur (6 graines par étage) : salles 0,04 / 0,06 / 0,13 cœur perdu ; boss 1,3 / 2,5 / 1,2 cœurs ; aucun temps dépassé. Même fourchette qu'avant (les plans changent : la salle du frigo remplace une salle de combat).

**Suite**
- **Playtest à la main** : mixage des sons (volumes relatifs), musiques (goût), force relative des nouvelles armes (Baguette et Wok à surveiller), générosité des frigos
- Saisie d'une graine et défi du jour (#36) : un poste de la brigade s'y prête
- Brigade qui s'agrandit avec les recettes (décor, nouveaux postes)

### Anciennes phases : la version « jeu de plateforme » *(rangée dans `legacy/platformer/`)*

Pour mémoire, le jeu de plateforme « le niveau cuit en temps réel » a été développé jusqu'au 15/12/2026 :

#### Phase 0 — POC ✅ *(branche `feature/1-poc-prototype`)*
Objectif : valider la boucle *plateforme → récolte → cuisine → amélioration*.
- [x] Chef : course, saut avec coyote time, buffer et hauteur variable, squash & stretch
- [x] Attaque à la louche + écrasement des ennemis par le dessus
- [x] Ennemi « tomate pourrie » (patrouille, demi-tour aux murs et aux bords)
- [x] Pics, chute mortelle, 3 cœurs, invincibilité temporaire
- [x] 4 ingrédients, panier par niveau → garde-manger persistant
- [x] Cuisine : 2 recettes (omelette = +1 cœur, pizza = double saut)
- [x] 2 niveaux, dont une étagère secrète accessible seulement avec le double saut
- [x] Parallaxe, HUD, écran titre
- Limites assumées : niveaux en ASCII, données en dictionnaires, sprites générés par script, pas de son ni de sauvegarde.

#### Phase 0 bis — Pivot « le niveau cuit » ✅ *(branche `feature/2-cuisson-temps-reel`)*
Objectif : valider le concept original et le gameplay nerveux.
- [x] Chef v3 (grande toque, foulard turquoise = dash disponible) ; mouvement rapide, dash 8 directions, glissade et saut muraux, saut pendant un dash
- [x] Mort instantanée, réapparition au drapeau (cure-dent) ; la cuisson continue
- [x] Jauge de cuisson (Cru → Saisi → Doré → Brûlé), démarrage au premier mouvement, teinte et braises qui montent avec la chaleur
- [x] Terrain qui cuit : beurre qui fond, caramel qui durcit, pâte qui lève, brûleurs de plus en plus rapides
- [x] Gros sel (recharge du dash), mouches (tranchées en dash), râpe, baguettes traversables, sucre
- [x] Assiette sous cloche + note en toques ; recettes : omelette = feu doux, pizza = double dash
- [x] Décors miniatures : plan de travail (carrelage, ustensiles et bocaux géants) et fourneau
- [x] 2 niveaux : 1-1 Le Plan de travail (tutoriel), 1-2 La Poêle

#### Phase 0 ter — Graphismes HD ✅ *(branche `feature/3-graphismes-hd`)*
- [x] Abandon du pixel art : tout l'art est redessiné en vectoriel (SVG généré par `tools/gen_art.py`), rastérisé ×4
- [x] Rendu lisse à la résolution de la fenêtre, mise à l'échelle libre (plus de gros pixels)
- [x] Interface arrondie (panneaux, boutons, jauge), polices Fredoka et Nunito (OFL), logo typographique
- [x] Profondeur : plans de fond estompés, vignettage léger

#### Phase 0 quater — Carte, trésors et exploration ✅ *(branche `feature/4-carte-niveaux`)*
- [x] **Carte de la cuisine** : choix du niveau, déblocage progressif (1-4 demande aussi 4 cuillères d'or), note, trésors et ingrédients de chaque étape
- [x] **Un ingrédient rare par niveau** (safran, truffe, vanille, chocolat) et deux nouvelles recettes : risotto (passages secrets visibles), fondant (seconde chance)
- [x] **Secrets** : passages secrets (faux murs et faux sols qui deviennent transparents) et cuillères d'or
- [x] **Nouvelles plateformes** : spatules mobiles horizontales et verticales, biscuits friables, gelée rebondissante, pop-corn qui éclate avec la chaleur
- [x] **Niveaux ouverts dans tous les sens** : 1-1 et 1-2 agrandis (route haute, caves), 1-3 L'Étagère (tour verticale), 1-4 Le Four (labyrinthe sur quatre étages)
- [x] Sauvegarde automatique de la progression (`user://save.json`), « Nouvelle partie » sur l'écran titre
- [x] `tests/level_check.gd` : vérifie par calcul que tout est atteignable et qu'il n'y a pas d'impasse ; `tests/platforms_test.gd` : vraie physique des plateformes

#### Phase 0 quinquies — Niveaux procéduraux, façon rogue-like ✅ *(branche `feature/5-generation-procedurale`)*
Objectif : **chaque partie génère des niveaux différents**. On garde le concept (le niveau cuit) et la précision du gameplay, mais le terrain, les trésors et les secrets se renouvellent à chaque fois.

**Principe retenu : assemblage de salles faites à la main** (comme Spelunky ou Dead Cells), pas du bruit aléatoire pur. Les **salles** (20×12 cases) sont dessinées à la main ; le générateur les choisit, les retourne et les enchaîne selon un chemin tiré au hasard. On garde des passages précis et bien réglés, avec énormément de combinaisons.

**Décisions du 15/12/2026**
- **Tout le jeu est procédural** : les 4 niveaux faits main de la phase 0 quater sont retirés.
- **Vrai rogue-like** : une partie enchaîne 4 étapes ; si un plat brûle (ou si l'on abandonne, ou si l'on quitte le jeu en plein niveau), **toute la partie est perdue**, butin compris. Le butin n'entre au garde-manger qu'à la fin de la 4ᵉ étape.
- **Un ingrédient rare garanti par niveau**, tiré au hasard parmi les 4 rares du monde.

| Ticket | Sujet | État |
|---|---|---|
| #12 | **Graine (seed)** par partie, affichée sur la carte et en pause ; même graine = mêmes niveaux | ✅ (saisie d'une graine : à faire) |
| #13 | **Bibliothèque de salles** (`scripts/gen/rooms.gd`) : 24 salles en ASCII, ouvertures standard (gauche, droite, haut, bas), difficulté 1 à 3, salles annexes, retournement horizontal | ✅ (viser 40+ salles) |
| #14 | **Générateur de chemin** (`scripts/gen/level_gen.gd`) : grille de salles (4×2 à 5×4), chemin qui part à gauche, à droite, monte et descend ; 1 à 3 salles annexes à trésors | ✅ |
| #15 | **Raccords** : portes et trous alignés entre salles, ouvertures inutiles murées, carte recadrée sur les salles utilisées, drapeau dans chaque salle du chemin | ✅ |
| #16 | **Placement des objets** : emplacements `?` (ingrédient possible), `T` (trésor), `!` (départ, assiette, drapeau) ; rare et cuillères en priorité dans les passages secrets et les annexes | ✅ |
| #17 | **Éléments qui cuisent** dans les salles ; seuils de cuisson tirés dans une plage réglée | ✅ |
| #18 | **Validation automatique** : `Reach` (`scripts/gen/reach.gd`, 35× plus rapide que l'ancien vérificateur) contrôle chaque niveau tiré, sinon on retire. `tests/room_check.gd` vérifie chaque salle seule ; `tests/level_check.gd` génère des niveaux en masse | ✅ |
| #19 | **Difficulté progressive** : grille et chemin plus grands, salles plus dures, cuisson plus rapide à chaque étape ; durée selon la longueur du chemin | ✅ |
| #20 | **Structure de partie** : 4 étapes, butin de partie, partie gagnée / perdue / quittée, carte « La tournée du chef », sauvegarde v2 (avec migration de la v1) | ✅ |
| #21 | **Modificateurs de partie** (« plat du jour ») : un effet tiré au hasard par niveau, ex. *feu vif* (cuisson ×1,3), *beurre partout*, *mouches affamées*, *nuit en cuisine* (vision réduite) ; certains donnent plus de trésors | à faire |
| #22 | **Défi du jour** : une graine commune à tous chaque jour, avec meilleur temps local | à faire |
| #23 | **Outils** : captures d'écran et smoke test sur des graines fixes ; test des plateformes sur un niveau de test dédié | ✅ (écran de debug du découpage en salles : à faire) |

**Mesures** (`tests/level_check.gd`) : 1 000 niveaux générés (250 graines × 4 étapes), 0 échec de validation. Génération de 90 ms (étape 1) à 220 ms (étape 4) en moyenne, avec 1 tirage la plupart du temps.

**Suite de cette phase**
- Plus de salles (surtout à étages et annexes) : on voit encore souvent les mêmes salles verticales (« gelée verticale », « étagères »)
- Des salles propres à chaque thème (plan de travail, fourneau), des salles de départ et d'arrivée dédiées
- Un usage pour les cuillères d'or (aujourd'hui seulement comptées) : par exemple acheter des modificateurs ou des recettes
- Playtest de 30 minutes : difficulté de chaque étape, durée de cuisson, intérêt des salles annexes
- Optimiser `Reach` si l'on vise moins de 100 ms par niveau (critère initial)


### Phase 1 — Fondations du rogue-like
| Ticket | Sujet |
|---|---|
| #37 | Données en **Resources** (`.tres`) pour armes, bonus, ennemis, étages, éditables dans l'inspecteur |
| #38 | ~~Audio~~ → fait en #35 |
| #39 | **Options** : plein écran, reconfiguration des touches, aide à la visée manette (les volumes sont faits) |
| #40 | Salles de tailles variées et salles « à thème » faites à la main en plus des motifs |
| #41 | Outillage : gdlint/gdformat, CI GitHub Actions (tests headless, exports Windows et Web) |

### Phase 2 — Vertical slice
*Objectif : 3 étages au niveau de qualité final. C'est la démo à montrer.*
- Animations plus riches (marche 8 directions, tir, impacts), éclairage 2D (fourneaux, braises, givre)
- 4 à 5 ennemis par étage + élites, 2 boss par étage tirés au hasard
- 15 armes, 40 bonus avec synergies, objets actifs (couvercle-bouclier, sifflet de service…)
- Playtests avec 3 à 5 personnes, grille de réglage de la difficulté

### Phase 3 — Contenu
- Étages 4 à 6 (Cave, Four, Bar), étage secret, personnages jouables (pâtissier, commis)
- La brigade (hub, faite en #45) qui s'agrandit avec les recettes

### Phase 4 — Finitions et sortie
- Succès, défis quotidiens, livre de recettes
- Localisation FR/EN, accessibilité (assistance, daltonisme, remappage complet)
- Page Steam / itch.io, trailer, démo jouable

---

## 6. Pistes d'amélioration (backlog d'idées)

*À trier au fil de l'eau : `💡 idée` → `🧪 à prototyper` → `✅ retenue` / `❌ écartée`.*

**Gameplay**
- 💡 Qualité des ingrédients (normal / frais / doré) : un plat cuisiné avec de meilleurs ingrédients donne un meilleur bonus
- 💡 Mini-jeu de cuisson rythmique (QTE) quand on prépare un plat signature
- 💡 Ingrédients périssables : un panier qui « tourne » si le niveau traîne trop (mode difficile ?)
- 💡 Ennemis qui deviennent des ingrédients une fois vaincus (le navet géant donne des navets)
- 💡 Clients à servir : des PNJ commandent des plats contre des récompenses (quêtes annexes)
- 💡 Ustensiles comme armes interchangeables : louche (mêlée), fouet (portée), couteaux (projectiles), poêle (bouclier)
- 💡 Mode coop local à 2 : chef + commis

**Contenu et méta**
- 💡 Livre de recettes illustré (collection)
- 💡 Hub « restaurant » qui s'agrandit et se décore selon les plats découverts
- 💡 Défis de niveau : ne rien perdre, tout récolter, chrono

**Technique**
- 💡 Éditeur de niveau externe (LDtk) si l'éditeur de TileMap devient limitant
- 💡 Rejouer les inputs (replays) pour le debug et les ghosts de speedrun
- 💡 Télémétrie locale de playtest (morts par zone → heatmap)

---

## 7. Risques et parades

| Risque | Parade |
|---|---|
| **Copier le jeu de référence** | Univers, personnages, armes, bonus et règles à nous ; on reprend un genre, pas un jeu |
| **Le périmètre explose** | 3 étages d'abord, au niveau final, avant d'en ajouter |
| **Tirs illisibles** (trop de projectiles) | Projectiles ennemis gros, contour sombre et halo ; limite de renforts des boss ; robot joueur pour mesurer |
| **Difficulté mal réglée** | `bot_test` à chaque changement, playtests, valeurs centralisées dans `Defs` |
| **Progression trop lente ou trop rapide** | Recettes chiffrées en ingrédients, taux de chute réglables ; statistiques de partie pour mesurer |
| **Game feel moyen** | Recul, secousses d'écran, hit-stop, flash des ennemis touchés, sons, interpolation physique en place |
| **Les frigos rendent le jeu trop facile** | Un seul usage par frigo, sauvegarde consommée à la reprise ; à revoir après playtest (frigo payant ?) |

---

## 8. Prochaines décisions à prendre ensemble

1. Le nom définitif (miniChef ?) et le nom du héros
2. Le ton : mignon et léger, ou plus « aventure » avec un scénario (chef rival, recette perdue…) ?
3. Le budget art et audio : tout fait par génération de code, ou packs d'assets / musicien ?
4. Le modèle de sortie : gratuit sur itch.io, ou commercial sur Steam ?
5. ~~La part du procédural~~ → tout est procédural (15/12/2026)
6. ~~À quoi servent les cuillères d'or~~ → retirées avec le virage (23/12/2026) ; la monnaie de partie est la pièce, la progression passe par les ingrédients
7. Armes spéciales : munitions limitées ou non (non pour l'instant, 12 armes sans munitions) ? Combien d'étages pour une partie complète (3 aujourd'hui) ?
8. Les frigos : garder « un usage, reprise consommée », ou les rendre payants / plus rares en difficulté élevée ?
