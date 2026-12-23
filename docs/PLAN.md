# miniChef — Plan d'action et de développement

> Document vivant : on le met à jour à chaque fin de phase et dès qu'une décision change.
> Dernière mise à jour : 23/12/2026 (prochaine séance planifiée : rareté, coffres cachés, objets utilisables, plus d'armes, d'objets et de recettes).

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

### Phase 0 octies — Rareté, coffres, objets utilisables 📋 *(prochaine séance, branche `feature/8-rarete-coffres-objets`)*
Objectif : rendre chaque partie plus riche à fouiller. Plus de choses à trouver (armes, objets, recettes), des
**coffres** qui récompensent l'exploration, une **rareté** qui donne envie d'ouvrir le suivant, et des
**objets utilisables** pour avoir des « cartes à jouer » en combat.

**Demande du 23/12/2026** : « plus d'armes, plus d'objets, plus de recettes ; des coffres dans des salles,
1 par étage + 1 bonus caché, avec un système de rareté, à mettre en place aussi pour les armes et les
objets ; des objets utilisables ».

**Réponses du 23/12/2026**
- **5 niveaux de rareté.**
- **Coffre caché aléatoire** : environ **10 % de chances par étage** (il n'y en a pas toujours un).
- **Mur fissuré** : il s'ouvre avec une **explosion**, ou en tirant avec une arme de la **famille explosive**.
- **Objets utilisables** : recharge par **ennemis tués**.
- **Râtelier** : les armes **légendaires n'y apparaissent pas** (jamais arme de départ).
- **Clés** : les coffres s'ouvrent avec des **clés**, ressource **assez rare** qui tombe au hasard des ennemis tués.
- **Arme de départ = celle du personnage joué.** Un seul personnage aujourd'hui (le chef) ; prévoir **un personnage par poste de la brigade** (le saucier, etc.).
- **Armes de mêlée** : oui. Moins de portée, mais globalement plus fortes, pour récompenser le risque pris.

**1. Système de rareté** (commun à tout : armes, objets passifs, objets utilisables, coffres)

| Rareté | Couleur | Poids de tirage, étage 1 → 3 | Exemples |
|---|---|---|---|
| Commune | crème | 50 → 35 | Poivrier, Siphon, Café serré |
| Peu commune | vert | 28 → 28 | Tire-bouchon, Lance-olives, Sabots de chef |
| Rare | bleu | 15 → 22 | Couteaux, Sorbet, Pâte feuilletée |
| Épique | violet | 6 → 11 | Baguette laser, Wok, Œil du chef |
| Légendaire | doré | 1 → 4 | armes et objets uniques, un seul par partie au plus |

- Chaque entrée de `Defs` reçoit une `rarity`. Un tirage = d'abord la rareté (poids selon l'étage et le coffre), puis l'objet dans cette rareté.
- Visuel : liseré et lueur de la couleur de rareté au sol, dans l'épicerie, sur le râtelier et dans le choix « 1 parmi 3 ». Bruitage d'ouverture différent selon la rareté.
- Prix de l'épicerie selon la rareté (ex. 20 / 30 / 45 / 65 / 95 pièces).
- Bonus « chance » possibles (objet ou recette) qui décalent les poids vers le haut.

**2. Coffres**
- **Coffre d'étage** (1 par étage) : posé dans une salle de combat tirée au hasard, il s'ouvre quand la salle est nettoyée. Rareté tirée (commune à épique), contenu : une arme, un objet passif ou un objet utilisable de cette rareté.
- **Coffre caché** (en bonus, **~10 % de chances par étage**, tiré avec la graine) : dans une **salle secrète** non reliée au plan visible, derrière un mur fissuré (repère discret). Le mur s'ouvre avec une **explosion** (piment kamikaze, objet « bombe de farine ») ou en tirant avec une arme de la **famille explosive** (Lance-œufs, Cocotte-minute…). Rareté au moins rare, chance de légendaire plus forte. N'apparaît pas sur la mini-carte avant d'être trouvé.
- Coffres de couleur selon la rareté (4 nouvelles images), animation d'ouverture plus marquée pour épique et légendaire.
- Les coffres et la salle secrète sont enregistrés au frigo (déjà ouverts ou non).
- **Clés** : il faut **une clé** pour ouvrir un coffre (coffre d'étage comme coffre caché). Elles tombent **au hasard des ennemis tués** (ordre d'idée : ~2 % par ennemi, un peu plus pour les ennemis coûteux et les élites, garantie d'une clé par boss à régler), ressource **rare** : on ne peut pas tout ouvrir, il faut choisir. Compteur de clés dans l'interface, clés gardées d'un étage à l'autre (pas d'une partie à l'autre), enregistrées au frigo. Pistes : clé à l'épicerie (chère), objet « trousseau » qui augmente la chance de clé.

**3. Plus d'armes : une centaine** (12 → ~100, chacune avec sa rareté)

> Décision du 23/12/2026 : viser **environ 100 armes**. À cette échelle, on ne fait plus chaque arme à la
> main : on construit un **système d'armes par familles**, puis on remplit le catalogue.

- **Familles de tir** (~12 comportements codés une fois) : rafale simple, gerbe (fusil), perforant, rebond, explosif, tête chercheuse, boomerang, tir chargé, flamme continue, rayon (laser), poison et flaques au sol, arc électrique entre ennemis, projectiles qui se divisent, mêlée courte (louche, hachoir).
- **Une arme = une entrée de données** : famille + réglages (cadence, dégâts, portée, dispersion, nombre de projectiles…) + effets (brûlure, ralentissement, poison, recul) + rareté + son + image. Les variantes d'une même famille doivent quand même se jouer différemment (pas 100 fois le même pistolet recoloré).
- **Art à l'échelle** : le générateur d'images construit les armes à partir de pièces (corps d'ustensile, canon, réservoir, poignée) et de palettes, avec des dessins dédiés pour les épiques et les légendaires ; sons dérivés par famille (hauteur, timbre, enveloppe).
- **Répartition visée** : ~35 communes, ~25 peu communes, ~20 rares, ~13 épiques, ~7 légendaires ; une partie seulement disponible au départ, le reste débloqué par recettes et découvertes.
- **Râtelier** : la brigade devient une vraie collection (pages, filtres par famille et rareté, compteur « 37 / 100 »). Les légendaires y figurent mais ne sont jamais une arme de départ. Avec les personnages (voir plus bas), **l'arme de départ est celle du personnage joué** : le râtelier ne sert plus à la choisir, il devient la vitrine des armes découvertes.
- **Armes de mêlée** (louche, hachoir, rouleau à pâtisserie, fouet, couperet…) : coup en arc devant le chef, **portée courte mais dégâts nettement plus élevés** que les armes à distance de même rareté (ordre d'idée : +60 à +100 % de dégâts par seconde), pour récompenser le risque. Pistes : un coup de mêlée détruit les projectiles ennemis qu'il touche ; recul sur les ennemis ; associations dédiées (ex. Gant de four + Couperet). Famille à part entière dans le système d'armes.
- **Étalement** : trop gros pour une seule séance. Séance 1 : le système de familles et ~30 armes. Ensuite, par lots de ~25 armes par séance, testées automatiquement (chaque arme tire, touche, ne bloque pas le jeu) et réglées au robot joueur.
- Idées : Râpe à fromage (gerbe de copeaux), Poche à douille (crème qui colle et ralentit), Rouleau à pâtisserie (roule et écrase en ligne), Mandoline (lames qui rebondissent), Cocotte-minute (tir chargé, explosion de vapeur), Seringue à marinade (poison qui se propage), Pistolet à miel (flaques collantes), Canon à pop-corn (grains qui éclatent en deux), Hachoir boomerang, Moulin à piment (flammes en spirale), Fouet électrique (arc entre ennemis proches), **légendaire** : Fusil à champagne (bouchon perforant + pluie de bulles).
- Nouveaux mécanismes de projectile à prévoir : tir chargé, poison, flaques au sol, arc électrique, division.

**4. Plus d'objets passifs** (les « bonus » actuels deviennent des **objets**, 20 → 40 environ)
- Ils gardent le tirage 1 parmi 3 (cloche, boss) et entrent aussi dans les coffres et l'épicerie, avec leur rareté.
- Idées : Gant de four (immunité à la brûlure), Toque étoilée (+1 emplacement d'arme, légendaire), Livre de cuisine de mamie (chance +), Tablier à poches (+1 charge d'objet utilisable), Sel fin (les ennemis lâchent plus de pièces), Bouillon cube (soin à chaque boss), Coquille d'œuf (bouclier qui absorbe un coup par salle)…
- Voir les **associations** ci-dessous.

**4 bis. Associations (synergies)**

> Décision du 23/12/2026 : les associations se font **entre armes et objets**, pas seulement entre objets.

- Trois sortes : **arme + objet** (le cœur du système), **objet + objet**, **arme + arme** (les deux portées en même temps).
- Exemples : Salière chercheuse + Œil du chef → les cristaux se divisent en touchant ; Chalumeau + Gant de four → la flamme devient un cône deux fois plus large ; Lance-œufs + Levure → explosions en chaîne ; Wok boomerang + Aimant à frigo → le wok ramène les pièces ; Siphon + Poche à douille (deux armes) → la crème colle et ralentit ; Pistolet à sorbet + Glaçage → les ennemis ralentis gèlent sur place.
- **Données** : une table d'associations dans `Defs` (éléments requis, nom, effet), vérifiée à chaque changement d'arme ou d'objet. Effet = modificateur de statistiques, nouvel effet de projectile, ou changement de comportement.
- **Lisibilité** : bannière « Association : … » à l'activation, icône sur l'arme ou l'objet concerné ; dans le choix « 1 parmi 3 » et à l'épicerie, un repère quand l'objet proposé crée une association avec ce qu'on porte.
- **Collection** : un « carnet des associations » à la brigade, rempli au fil des découvertes (les associations inconnues restent cachées).
- **Volume visé** : ~40 associations au départ, puis au fil des lots d'armes ; une association au moins pour chaque arme épique ou légendaire.

**5. Objets utilisables** (nouveau)
- Un emplacement d'objet utilisable, nouvelle touche **F** (manette : B). Affiché dans l'interface avec sa jauge de recharge.
- Recharge **par ennemis tués** (de ~8 à ~30 selon la puissance de l'objet ; les boss comptent pour plusieurs), certains à usage unique.
- Idées : Couvercle-bouclier (bloque les tirs devant soi 3 s), Sifflet de service (étourdit les ennemis de la salle), Extincteur (efface les tirs ennemis proches), Bombe de farine (explosion qui ouvre les murs fissurés), Minuteur de cuisine (ralentit le temps 4 s), Trousse de secours (soin d'un cœur, usage unique), Monte-plat de poche (téléporte au début de la salle), Aimant géant (attire tout le butin de l'étage).
- On en trouve dans les coffres, à l'épicerie et sur les boss ; en prendre un nouveau pose l'ancien au sol.

**5 bis. Personnages : un par poste de la brigade**
- Aujourd'hui, un seul personnage jouable : **le chef** (arme de départ : le Poivrier).
- Prévoir un personnage par poste, chacun avec **son arme de départ fixe**, un **trait** passif et un dessin propre. Pistes :
  - **le saucier** : Siphon à chantilly ou Louche (mêlée) ; trait : les sauces ralentissent ;
  - **le pâtissier** : Poche à douille ; trait : +1 cœur, glissade plus lente ;
  - **le rôtisseur** : Chalumeau ; trait : immunisé à la brûlure ;
  - **le poissonnier** : Couperet (mêlée) ; trait : les coups de mêlée renvoient les tirs ;
  - **le boulanger** : Baguette ; trait : plus de pièces ;
  - **le commis** : arme tirée au hasard à chaque partie ; trait : une clé au départ.
- **Choix du personnage dans la brigade** : chaque personnage débloqué se tient à son poste ; on lui parle pour le jouer.
- **Déblocage** : par recettes, ou par exploits (battre un boss, finir une partie avec tel personnage…).
- Le dessin du chef sert de base (même gabarit d'images), avec tenue, accessoire et couleurs propres à chaque poste.

**6. Plus de recettes** (6 → 14 environ)
- Nouveaux ingrédients possibles (beurre, sucre, herbes, sel) pour varier les combinaisons.
- Ce qu'elles débloquent : nouvelles armes et nouveaux objets dans le donjon, un objet utilisable au départ, chance de rareté +, coffre d'étage toujours rare ou mieux, un 2ᵉ frigo par étage, une remise à l'épicerie, une salle secrète indiquée sur la carte…
- Le livre de recettes de la brigade montre les recettes encore cachées sous forme d'énigmes (« un plat sucré, doré, qui se retourne »).

| Ticket | Sujet |
|---|---|
| #46 | **Rareté** (5 niveaux) : champ `rarity` partout, tirage pondéré par étage, couleurs et lueurs, prix de l'épicerie, écran de choix et râtelier (légendaires exclues de l'arme de départ) |
| #47 | **Coffres** : coffre d'étage dans une salle de combat + coffre caché (~10 % par étage) en salle secrète (mur fissuré : explosion ou arme explosive), coffres de 5 couleurs, sauvegarde au frigo |
| #48 | **Objets utilisables** : emplacement, touche F / B, recharge par ennemis tués, 8 objets, interface |
| #49 | **Système d'armes par familles** (~12 comportements, dont tir chargé, poison, flaques, arc, division, mêlée), génération d'images par pièces et palettes, sons par famille |
| #49b | **Catalogue d'armes, par lots** : ~30 armes à la première séance, puis lots de ~25, jusqu'à ~100 ; râtelier en collection (pages, filtres, compteur) |
| #50 | **Objets passifs** : ~20 nouveaux, passage « bonus » → « objets » |
| #50b | **Associations** arme + objet, objet + objet, arme + arme : table de données, activation, bannière, repère dans les choix, carnet à la brigade (~40 au départ) |
| #51 | **Recettes** : ~8 nouvelles, nouveaux ingrédients, nouveaux déblocages, énigmes dans le livre |
| #51b | **Clés** : chute aléatoire sur les ennemis tués (rare), compteur, coût d'ouverture des coffres, sauvegarde au frigo |
| #51c | **Mêlée** : famille d'armes de mêlée (arc, portée courte, dégâts élevés, destruction des tirs ennemis), premières armes |
| #51d | **Personnages** : structure « un personnage = arme de départ + trait + dessin », choix dans la brigade, le chef d'abord puis le saucier comme 2ᵉ personnage ; le râtelier devient une vitrine |
| #52 | Tests (tirages de rareté sur des milliers de graines, salle secrète accessible, objets utilisables) et réglage au robot joueur |

**Questions encore ouvertes**
1. Avec ~100 armes : combien sont trouvables dans le donjon dès la première partie, et comment débloquer les autres (recettes, découvertes, boss) ?
2. Personnages : lesquels en premier, et comment les débloquer (recette, exploit) ?
3. Clés : en vend-on à l'épicerie, et un boss en donne-t-il toujours une ?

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
- 💡 Mode coop local à 2 : chef + commis (à rapprocher des personnages de la brigade)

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
9. ~~Rareté, coffre caché, recharge des objets utilisables, clés, arme de départ, mêlée~~ → tranchés le 23/12/2026 (voir phase 0 octies) ; restent les questions 10 à 12
10. **Armes** : combien des ~100 armes sont trouvables dans le donjon dès la première partie, et comment débloquer les autres (recettes, découvertes, boss) ?
11. **Personnages** : lesquels faire en premier (après le chef), et comment les débloquer (recette, exploit) ?
12. **Clés** : en vend-on à l'épicerie, et un boss en donne-t-il toujours une ?
