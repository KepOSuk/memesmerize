# Memesmerize — Petit rapport de gameplay

> **Prototype :** les effets actuels des équipements, ainsi que leurs valeurs, sont des exemples utilisés pour tester le combat. Ils ne correspondent pas aux effets prévus à terme. Les autres chiffres de ce rapport décrivent eux aussi la version actuelle.

## Vision du jeu : la stratégie avant les réflexes

Memesmerize vise à être un RPG au tour par tour où la victoire repose d’abord sur la planification et la gestion des ressources. Les points de vie, l’énergie (stamina) et les futures jauges, comme le mana (pas encore implémenté), sont des ressources à gérer sur la durée du combat.

Les esquives, les blocages et les parades sont des moyens supplémentaires de prendre l’avantage, à utiliser avec parcimonie. Selon la situation, il peut être plus judicieux d’encaisser un coup et de garder son énergie pour une action décisive que de chercher à éviter tous les dégâts.

## Fonctionnement du jeu

Memesmerize est un prototype de RPG tactique 2D sous Godot 4.8. Depuis le [menu principal](./features/main_menu/main_menu.tscn), « Nouvelle partie » lance un [duel dans une rue](./features/combat/scenes/battle.tscn) entre le héros (100 PV, 60 énergie) et un officier antiémeute (70 PV). Le combat se termine par une victoire ou une défaite, avec un bouton pour revenir au menu.

Le menu propose aussi des combats contre [deux](./features/combat/scenes/battle_duo.tscn) ou [trois](./features/combat/scenes/battle_trio.tscn) patrouilleurs (27 PV par ennemi). La victoire exige de vaincre tous les adversaires.

## Gameplay

Chaque combattant a une [jauge ATB](./features/combat/scripts/battle.gd) : le premier dont la jauge est pleine agit. Toutes les jauges se figent pendant le choix du joueur et pendant la résolution de l’action. À son tour, le héros peut attaquer, utiliser un consommable ou **passer pour récupérer 5 points d’énergie**.

Les jauges démarrent chacune à une valeur aléatoire entre 0 et 100 %. Depuis zéro, elles se remplissent en une seconde par défaut (3,5 s pour un patrouilleur). En cas d’égalité exacte, le héros joue en premier, puis les ennemis dans l’ordre du groupe. Seule la jauge du combattant qui agit est consommée ; les ennemis vaincus ne chargent plus et ne jouent plus. Le choix du joueur, les animations, la défense et le contre suspendent tous la charge.

Le héros et les ennemis vivants récupèrent **1 point d’énergie par seconde de charge ATB** par défaut, sans dépasser leur maximum ni accumuler de réserve au plafond. L’officier paie 8 points par coup dans son enchaînement, ou 18 pour son coup lourd. Le patrouilleur paie 8 points pour son coup simple. Si aucune séquence complète n’est abordable, l’ennemi passe son tour pour récupérer 12 points.

Pendant le tour adverse, la [défense repose sur le timing](./features/combat/scripts/defense_controller.gd). L’officier choisit entre un enchaînement **jaune puis bleu** et un coup puissant **rouge** :

| Aura | Réactions possibles |
| --- | --- |
| **Jaune** | Esquiver avec **Espace** (5 énergie), dans les 350 ms avant l’impact. |
| **Rouge** | Esquiver ou maintenir **Q** pour bloquer avec le bouclier (30 énergie). |
| **Bleue** | Esquiver, bloquer avec **Q** (10 énergie) ou parer avec **E** (8 énergie) dans les 150 ms avant l’impact. Une parade réussie permet de tenter un contre avec **F** (5 énergie, 30 dégâts s’il réussit). |

À l’impact, la priorité est **parade → esquive → garde**, selon l’aura et le timing. L’esquive et la parade coûtent de l’énergie dès la pression de la touche pendant le tour adverse, même si le timing ou l’aura ne permettent pas de réussir. Le coût de la garde n’est appliqué qu’à l’impact d’un coup blocable ; si la réserve est insuffisante, elle tombe à zéro et le coup peut encore rater au jet de précision. Pour le contre, le premier essai payé doit tomber à **700 ms ± 150 ms** après l’apparition du signal.

Le bandeau de défense annonce chaque coup adverse, la couleur de son aura, sa précision en l’absence de défense, puis les touches, les coûts en énergie et les délais applicables. Il indique si le bouclier manque et rappelle la fenêtre du contre pendant que l’anneau se referme.

## Équipement du héros

Les objets sont affichés dans la [grille d’équipement](./features/combat/scripts/equipment_grid.gd). Voici les [effets actuellement configurés](./features/combat/resources/hero_data.tres) :

| Équipement | Place | Effet actuel (exemple) |
| --- | --- | --- |
| **Bâton** | 3 × 1 | Clic gauche : ouvre le choix entre quatre attaques. |
| **Bouclier** | 2 × 2 | Permet de bloquer avec **Q** pendant le tour adverse, sans cliquer sur l’objet. Si l’énergie manque, la garde se brise et le coup passe au jet de précision. |
| **Cannette** | 1 × 2 | Rend **20 énergie** par utilisation, **3 fois** par combat. |
| **Canette temporelle** | 1 × 2 | Rend **4 énergie** toutes les **4 s de charge ATB**, sans consommer de tour. |
| **Pomme** | 1 × 1 | Rend **20 PV et 10 énergie**. Usage unique ; elle libère ensuite sa case. |
| **Bâton de balayage** | 3 × 1 | Pression : répartit **27 dégâts et 36 ETD** entre les ennemis vivants pour **12 énergie**. Accélère la retombée. |
| **Bâton de maintien** | 3 × 1 | Stabilisation : **3 dégâts et 3 ETD** pour **4 énergie**. Ralentit la retombée et applique l’aveuglement. |
| **Grenade de dispersion** | 1 × 1 | Inflige **10 dégâts à chaque ennemi vivant**, sans partage ni coût en énergie. Usage unique ; elle prend un tour et libère sa case. |

Le choix tactique principal du prototype est de **dépenser son énergie pour attaquer ou d’en garder pour se défendre**. Utiliser un consommable prend un tour, tandis qu’une parade bien placée permet de riposter pendant le tour adverse.

### PA et attaques alternatives

Le titre de la grille affiche les **PA** : le héros commence à 0, récupère **1 PA maximum** lorsque sa propre jauge se remplit et paie normalement **1 PA** par activation volontaire. Passer, déplacer des objets et réagir en défense ne coûtent pas de PA. Passer et les activations volontaires consomment toujours la jauge ATB, indépendamment de leurs coûts en PA et en énergie.

| Attaque du bâton | Effet de base | Énergie | Prochaine charge ATB du héros |
| --- | --- | --- | --- |
| Classique | 15 dégâts, 5 ETD | 10 | Normale |
| Pichenette | 3 dégâts, 3 ETD, ralentit fortement la décroissance de l’ETD | 4 | Normale |
| Enchaînement ×2 | Deux coups de 15 dégâts et 5 ETD | 20 | Durée ×2,3 |
| Enchaînement ×3 | Trois coups de 15 dégâts et 5 ETD | 30 | Durée ×3,9 |
| Coup de pression | 6 dégâts, 15 ETD, retombée accélérée si répété | 12 | Normale |

Le menu grise les options inabordables. Chaque ligne affiche les PA, l’énergie, l’éventuel multiplicateur de la prochaine charge ATB et la précision par impact (avec la valeur de base si elle est réduite). Les attaques directes montrent ces détails et leur portée dans l’infobulle de l’objet. Les enchaînements rejouent les poses d’attaque sur la même cible entre une seule approche et un seul retour. Chaque impact résout ses propres dégâts et son ETD ; les coups restants sont annulés si la cible tombe. Les coûts, synergies d’activation et usages de maîtrise s’appliquent une seule fois par action. Le multiplicateur s’applique uniquement à la prochaine charge complète du héros : les ennemis, les animations et l’horloge de combat conservent leur rythme. Le PA est restauré avant l’émission de `atb_filled` à la fin effective de cette charge.

Les activations volontaires acceptées font progresser la maîtrise par identifiant d’équipement. Les passifs, activations automatiques et actions refusées ne sont pas comptés. Les variantes verrouillées affichent leur progression dans le menu d’attaque.

Validation : `godot --headless --path . --fixed-fps 60 --script res://tests/attack_options_test.gd`.

## Ciblage et attaques de zone

Au tour du héros, cliquer sur la fiche d’un ennemi pour le cibler : sa bordure devient verte. La première cible vivante est présélectionnée et prend le relais quand la cible actuelle est vaincue. Le bâton frappe la cible choisie ; un contre frappe toujours l’ennemi dont le héros vient de parer le coup.

Le bâton marqué **Zone** touche tous les ennemis vivants au même temps d’impact. L’ETD et les dégâts sont d’abord divisés à parts égales. Chaque cible applique ensuite sa sensibilité ETD et sa vulnérabilité propres. Les dégâts sont arrondis à l’inférieur après le bonus : sans bonus, 27 dégâts donnent 9 par cible à trois, 13 à deux ou 27 à une seule. La grenade conserve ses dégâts non partagés.

## ETD et vulnérabilité

Chaque fiche ennemie affiche le pourcentage de dégâts que recevra le prochain coup. Chez l’officier, ce pourcentage monte de **100 % à 150 %** à mesure que le pic approche du seuil de 32. Le passage du seuil ajoute **100 points** d’un coup : il prépare donc **250 % ou plus** pour l’impact suivant, mais ne renforce pas le coup qui l’a franchi. Le patrouilleur a un seuil de 40 et ne reçoit que 60 % de l’ETD infligé.

La partie claire de la jauge indique l’ETD restant ; la partie sombre montre le pic du cycle et le trait doré marque le seuil. L’infobulle de la fiche rappelle cette légende, même hors du tour du héros. Avant le seuil, un coup réussi repart du pic et y ajoute son gain. Après le seuil, le pic peut dépasser le trait et augmenter les dégâts reçus jusqu’au plafond du profil (300 % pour l’officier), tandis que la jauge claire ne se remplit plus. Quand elle tombe à zéro, le pic et la vulnérabilité sont effacés. Les ratés et les coups défendus ne changent rien.

Avant le seuil, chaque coup qui ajoute de l’ETD renouvelle un bref délai avant la retombée. Après le seuil, les coups peuvent modifier la vitesse de décroissance, mais ne renouvellent plus le délai. Une pichenette ou un coup de maintien réduit cette vitesse à 10 % de la normale chez l’officier. À l’inverse, répéter un coup de pression accélère la retombée. En duel, **pression → pichenette → pression** cumule 33 ETD pour un seuil à 32. **Pression → pression** ne cumule que 30 ETD et les perd avant le prochain tour du héros. La décroissance n’avance que pendant la charge ATB.

Le [test énergie et ETD](./tests/energy_etd_test.gd) couvre les coûts ennemis, la régénération, le partage de zone, la stabilisation et la fin de la vulnérabilité : `godot --headless --path . --fixed-fps 60 --script res://tests/energy_etd_test.gd`.

### Grille et synergies

Au tour du héros, **glissez l’objet vers sa nouvelle case d’ancrage**. Pendant le glissement, **R** le fait pivoter de 90° dans le sens horaire. Le clic droit en deux temps reste disponible pour déplacer sans tourner vers une place libre. Le déplacement ne consomme ni tour ni énergie. Le survol d’un objet à aura encadre en doré les cases du motif dans son orientation actuelle, même quand elles sont occupées. Les infobulles précisent les règles et les bonus actifs.

- Le **bâton** gagne **+1 dégât** par boisson couverte (maximum 2), avant tout partage ou bonus de vulnérabilité.
- La **canette temporelle** réduit son propre intervalle de **15 points de pourcentage** par autre boisson dans son motif (maximum 3, plancher de **1 s**). Son autre motif rend **2 énergie** quand une arme couverte s’active, après paiement du coût. Pour observer les synergies, déplacez la cannette ordinaire d’une case à droite : les deux cases couvertes accélèrent la recharge une seule fois. Placez ensuite le bâton en colonne 5, ligne 1 (numérotation à partir de 1) pour activer le bonus de l’arme.

Les [motifs](./features/combat/scripts/equipment_aura.gd) utilisent des décalages entiers relatifs au coin supérieur gauche de l’objet source ; une case hors grille ou l’objet source lui-même ne compte pas. Une aura compte chaque objet admissible une seule fois, même si plusieurs cases le couvrent. En cas de plafond, les objets sont retenus dans l’ordre des cases du motif ; les contributions de différentes auras s’additionnent. Une case libérée par un objet consommé déclenche le recalcul, mais une cannette vide continue d’occuper ses cases. Déplacer un objet en combat préserve la fraction de recharge acquise et ne déclenche pas d’activation.

Validation : `godot --headless --path . --fixed-fps 60 --script res://tests/equipment_grid_test.gd`.

## Statuts et précision

Une défense réussie annule l’impact avant tout jet. Sinon, chaque cible fait l’objet d’un jet indépendant avec la précision de l’attaque, diminuée par l’aveuglement de **l’attaquant** et bornée de 0 à 100 %. Un raté n’inflige ni dégâts, ni ETD, ni statut. Le coup lourd de l’officier a 90 % de précision ; les autres attaques gardent 100 % de base.

- **Brûlure**, sur le dernier coup de l’enchaînement de l’officier : **2 PV par cumul toutes les 1 s**, pendant 3 s, jusqu’à 2 cumuls. Elle inflige des dégâts directs sans défense, jet de précision ni bonus ETD. Elle peut mettre fin au combat pendant la charge.
- **Aveuglement**, sur le bâton de maintien : **−2 points de pourcentage de précision par cumul**, pendant 3 s, jusqu’à 3 cumuls. Le coup lourd passe ainsi de 90 % à 84 %.

Les durées et ticks n’avancent que pendant la charge ATB. Réappliquer un statut rafraîchit la durée commune, même au plafond, sans décaler le prochain tick. Un tick à l’instant de l’expiration est compté. Le K.-O. retire tous les statuts du combattant.

Pour ajouter un effet du même type sans code, créer une `CombatStatusData` avec un identifiant unique, une intensité, une durée et un plafond de cumul, puis la référencer dans `AttackData.on_hit_statuses` de son attaque source. Le type détermine le déclencheur : intervalle pour les dégâts périodiques, calcul de précision pour l’aveuglement. `CombatantData.status_immunities` liste les identifiants bloqués ; `Combatant.remove_status(id)` retire un statut en cours sans affecter l’impact qui l’a appliqué.

La fiche de chaque combattant affiche un pictogramme par statut actif, avec son nombre de cumuls. L’infobulle indique l’effet cumulé et le temps restant sur l’horloge de combat. L’icône disparaît à l’expiration, au retrait ou au K.-O.

Validation : `godot --headless --path . --fixed-fps 60 --script res://tests/combat_status_test.gd`.

## Récompenses et sélection de loot

En duel comme en groupe, la victoire propose **25 or** et un **budget de sélection de 100**. Le budget n'est pas de l'or à dépenser : bouclier (90) et pomme (15) bloquent la validation, alors que bouclier et cannette (8) passent. Deux cannettes à 8 sont proposées séparément, ainsi qu'une canette temporelle à 40.

Chaque offre affiche son icône et son coût de sélection. Glissez-la dans le **sac** ou l’**équipement actif**, avec **R** pour la faire pivoter. Vous pouvez déplacer ou échanger les offres déposées ; les objets déjà possédés sont verrouillés. Pour retirer une offre déposée et récupérer son budget, cliquez sur **Retirer**. Un dépôt qui dépasse le budget ou ne tient pas dans la grille laisse la sélection intacte.

La validation confirme les placements et accorde le même montant d’or, avec ou sans loot. L’or seul reste récupérable si les grilles sont pleines. Les offres non retenues sont perdues sans compensation ; la défaite ne donne rien.

La ressource `patrol_rewards.tres` configure séparément l'or, le budget et la valeur de chaque offre. Les offres réutilisent les définitions d'équipement du héros, sans modifier leurs statistiques.

## Sac et préparation hors combat

De retour au menu, glissez un objet vers la case qui servira de coin supérieur gauche, dans l’équipement actif (**8 × 7**) ou dans le sac (**5 × 4**). **R** tourne l’objet et ses motifs d’aura ensemble. Seule la grille active fournit des actions, des passifs et des auras en combat.

Au menu, en combat et pour le loot, la surbrillance indique les cases visées : **vert** pour une pose libre, **ambre** pour un échange et **rouge** pour une pose impossible. Si la pose recouvre un seul objet déplaçable, celui-ci passe en main : cliquez pour le poser à son tour. La chaîne n’est validée qu’à la dernière pose libre. Un chevauchement de plusieurs objets, une pose hors grille ou **Échap** rétablit les placements et les orientations de départ.

**Rejouer le combat (même run)** relance la rencontre en conservant l’or, les objets, leurs positions, leurs orientations et leurs utilisations restantes. Une pomme ou une grenade consommée disparaît ; une cannette vide reste rangeable. Les PV, l’énergie et les temporisations de combat repartent de leur valeur initiale. **Nouvelle partie** réinitialise la run et restaure l’équipement de départ. Le contenu n’est pas sauvegardé à la fermeture du jeu.

## Carte roguelite et événements

**Nouvelle run · Carte** lance un itinéraire distinct des combats libres : **duel → événement ou élite → marchand → patrouille → arrivée**. Après le duel, choisissez entre fouiller la rue (10 or ou, si le héros est blessé, une chance sur deux de récupérer jusqu’à 20 PV à la place) et affronter trois patrouilleurs d’élite pour 20 or de plus que la récompense habituelle. Le marchand vend un seul soin de 30 PV maximum pour 15 or ; l’achat est facultatif. La patrouille finale compte deux ennemis. Après sa victoire, sélectionnez **Arrivée** pour terminer la run.

Le nœud courant, les PV, l’or et l’inventaire suivent le héros d’une scène à l’autre ; le sac reste accessible entre les combats. L’énergie, les jauges et les statuts de combat repartent de leurs valeurs initiales. Une défaite clôt la run. La carte ne propose pas encore de boss.

## Profil et sauvegarde

La classique du bâton est disponible immédiatement ; la pichenette se débloque après **1 usage**, le ×2 après **3 usages** et le ×3 après **8 usages**. `user://profile.cfg` garde les compteurs et les déblocages. Les variantes restent acquises si leur seuil augmente, et une nouvelle run ne reprend ni les objets, ni l’or, ni les PV de la précédente.

`user://run.cfg` conserve séparément le dernier point de reprise. Au redémarrage, la carte ou la préparation du combat libre est affichée au menu. La run est enregistrée aux étapes validées, après le soin du marchand, après le rangement confirmé et au retour au menu après le résultat d’un combat. Si le jeu est fermé en combat, la rencontre reprend du début, avec les PV et les consommables du point de reprise ; aucun loot non validé n’est octroyé. Les usages de maîtrise déjà enregistrés restent acquis.

Un ancien profil sans version (`[mastery]`, `uses`) est relu sans perdre les compteurs et réécrit au format actuel lors de l’usage suivant. Une sauvegarde incompatible ou illisible n’est pas écrasée automatiquement.

`user://rewards.cfg` conserve la collection de babioles, leurs niveaux et le stock de matières premières : une nouvelle run ne les efface pas. Le point de reprise conserve séparément les babioles équipées et le tirage de bonus de la run en cours. Le catalogue est encore vide, donc la préparation des babioles reste masquée dans le jeu.

Test du parcours, des soins et de la fin de run : `godot --headless --path . --fixed-fps 60 --script res://tests/run_map_test.gd`.

### Progression par personnage jouable — prévue, non implémentée

Chaque personnage jouable aura sa propre progression permanente entre les runs. Le joueur pourra acheter de petits bonus passifs pour ce personnage, par exemple aux dégâts infligés ou aux dégâts d’ETD.

La progression visée est logarithmique : à investissement égal, les gains deviennent de plus en plus faibles, sans qu’un plafond fixe soit nécessaire. Comme repère d’équilibrage, passer de **+15 % à +16 %** sur un bonus pourrait demander autant de temps que de passer de **0 % à +15 %**. La monnaie d’achat, les coûts et la courbe exacte restent à définir.

## Vérification du duel

Les [données du héros](./features/combat/resources/hero_data.tres) et [celles de l’officier](./features/combat/resources/goblin_data.tres) sont indépendantes des PV, de l’énergie et des usages courants. La console Godot journalise les transitions, les actions, l’énergie dépensée ou récupérée et l’issue des impacts sans journaliser chaque frame.

Le [test de bout en bout](./tests/battle_flow_test.gd) couvre la victoire et la défaite en duel, le rangement hors combat, la reprise de run et le sac plein, ainsi que la sélection d’une cible, les égalités ATB et la répartition des dégâts dans les combats de groupe. Le lancer avec Godot 4.8 : `godot --headless --path . --fixed-fps 60 --script res://tests/battle_flow_test.gd`.

### Ajouter ou essayer des données de combat

- Renseigner un `id` stable (unique parmi les définitions du même type), un nom, des tags et une description. Ne pas renommer un identifiant publié ; les tags sont descriptifs et ne déclenchent pas encore d’effets.
- Créer une `AttackData` puis la référencer dans le champ `attack` d’un équipement d’action `ATTACK` ; ajouter cet équipement au profil du héros avec une icône et une empreinte libre dans la grille. Le champ `target_scope` vaut `SINGLE` par défaut, ou `ALL_ENEMIES` pour une attaque de zone du héros. Pour un adversaire, ajouter un `EtdProfile` et au moins une `AttackSequence` : chaque tour tire une séquence abordable au hasard, puis paie `AttackData.energy_cost` à chaque coup lancé. Une parade sur le dernier coup peut ouvrir le contre configuré dans le profil du héros. Le héros continue de payer le coût de son équipement ou de sa réaction.
- Régler `CombatantData.energy_regen_per_second` pour le taux de base et `CombatantData.enemy_recover_energy` pour l’action de récupération. Un effet peut ajuster le taux courant `Combatant.energy_regen_per_second` sans modifier la ressource partagée.
- Sur [l’orchestrateur de combat](./features/combat/scripts/battle.gd), renseigner `enemies` dans l’ordre voulu. `get_combat_time()` donne le cumul des secondes de charge. `combat_time_advanced` signale chaque avance positive, tronquée au premier remplissage. `atb_filled` se déclenche une fois par jauge remplie, y compris en cas d’égalité. `equipment_activated` suit le paiement et précède l’effet ; `attack_resolved` suit la résolution de l’impact pour chaque cible, y compris si le coup est évité. Ces deux derniers événements n’avancent pas l’horloge. Les fenêtres de défense et de contre reposent toujours sur le temps réel.

Le [scénario de test](./tests/combat_data_test.gd) injecte un [bâton d’essai](./tests/fixtures/training_weapon.tres) et sélectionne un enchaînement adverse sans toucher aux données du duel. Pour essayer d’autres valeurs, modifier la ressource d’essai et adapter les résultats attendus : `godot --headless --path . --fixed-fps 60 --script res://tests/combat_data_test.gd`.
