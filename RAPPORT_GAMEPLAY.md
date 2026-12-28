# Memesmerize — Petit rapport de gameplay

> **Prototype :** les effets actuels des équipements, ainsi que leurs valeurs, sont des exemples utilisés pour tester le combat. Ils ne correspondent pas aux effets prévus à terme. Les autres chiffres de ce rapport décrivent eux aussi la version actuelle.

## Vision du jeu : la stratégie avant les réflexes

Memesmerize vise à être un RPG au tour par tour où la victoire repose d’abord sur la planification et la gestion des ressources. Les points de vie, l’énergie (stamina) et les futures jauges, comme le mana (pas encore implémenté), sont des ressources à gérer sur la durée du combat.

Les esquives, les blocages et les parades sont des moyens supplémentaires de prendre l’avantage, à utiliser avec parcimonie. Selon la situation, il peut être plus judicieux d’encaisser un coup et de garder son énergie pour une action décisive que de chercher à éviter tous les dégâts.

## Fonctionnement du jeu

Memesmerize est un prototype de RPG tactique 2D sous Godot 4.8. Depuis le [menu principal](./features/main_menu/main_menu.tscn), « Nouvelle partie » lance un [duel dans une rue](./features/combat/scenes/battle.tscn) entre le héros (100 PV, 60 énergie) et un officier antiémeute (70 PV). Le combat se termine par une victoire ou une défaite, avec un bouton pour revenir au menu.

## Gameplay

Chaque combattant a une [jauge ATB](./features/combat/scripts/battle.gd) : le premier dont la jauge est pleine agit. Les deux jauges se figent pendant le choix du joueur et pendant la résolution de l’action. À son tour, le héros peut attaquer, utiliser un consommable ou **passer pour récupérer 5 points d’énergie**.

Pendant le tour adverse, la [défense repose sur le timing](./features/combat/scripts/defense_controller.gd). L’officier choisit entre un enchaînement **jaune puis bleu** et un coup puissant **rouge** :

| Aura | Réactions possibles |
| --- | --- |
| **Jaune** | Esquiver avec **Espace** (5 énergie), dans les 350 ms avant l’impact. |
| **Rouge** | Esquiver ou maintenir **Q** pour bloquer avec le bouclier (30 énergie). |
| **Bleue** | Esquiver, bloquer avec **Q** (10 énergie) ou parer avec **E** (8 énergie) dans les 150 ms avant l’impact. Une parade réussie permet de tenter un contre avec **F** (5 énergie, 30 dégâts s’il réussit). |

## Équipement du héros

Les quatre objets sont affichés dans la [grille d’équipement](./features/combat/scripts/equipment_grid.gd). Voici les [effets d’exemple actuellement configurés](./features/combat/resources/hero_data.tres) :

| Équipement | Place | Effet actuel (exemple) |
| --- | --- | --- |
| **Bâton** | 3 × 1 | Inflige **15 dégâts** pour **10 énergie**. |
| **Bouclier** | 2 × 2 | Permet de bloquer avec **Q** pendant le tour adverse, sans cliquer sur l’objet. Si l’énergie manque, la garde se brise et le coup touche. |
| **Cannette** | 1 × 2 | Rend **20 énergie** par utilisation, **3 fois** par combat. |
| **Pomme** | 1 × 1 | Rend **20 PV et 10 énergie**. Usage unique ; elle libère ensuite sa case. |

Le choix tactique principal du prototype est de **dépenser son énergie pour attaquer ou d’en garder pour se défendre**. Utiliser un consommable prend un tour, tandis qu’une parade bien placée permet de riposter pendant le tour adverse.
