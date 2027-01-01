# Memesmerize — Spécification de gameplay et feuille de route

> Document de conception pour Godot 4.8. Les règles marquées « première version » fixent le périmètre initial. Les valeurs données en exemple servent à illustrer les mécaniques et restent à équilibrer. La feuille de route décrit le jeu cible, pas les fonctionnalités déjà livrées.

## 1. Vision et boucle de jeu

**Memesmerize** est un RPG tactique 2D au tour par tour à structure roguelite. La victoire repose d'abord sur la préparation, les synergies d'équipement et la gestion des ressources. Le timing des réactions défensives compte, mais encaisser un coup peut être préférable si cela permet de conserver de l'énergie pour une action décisive.

Les **PV** mesurent la santé ; l'**énergie** paie certaines attaques, défenses et compétences ; les **points d'action (PA)** paient les actions d'équipement qui en demandent. L'**ETD** est la jauge d'étourdissement des ennemis et sert à ouvrir une période de vulnérabilité. Le **mana** reste une piste hors du périmètre initial.

1. Le joueur choisit un chemin sur une carte à embranchements.
2. Il résout un événement : combat standard ou élite, événement aléatoire, marchand, repos, récompense spéciale ou boss.
3. En cas de victoire, il reçoit éventuellement de l'or et choisit du loot dans la limite de son budget de sélection.
4. Hors combat, il réorganise ses équipements et son sac, puis reprend sa route.
5. Sur une run, le héros dispose par défaut de **2 morts autorisées (2 jokers)**. S'il tombe à 0 PV alors qu'il lui reste au moins un joker, un joker est consommé et le héros revient immédiatement avec **50 % de ses PV maximum** et **100 % de son énergie**. S'il tombe à 0 PV sans joker restant, la run se termine pour de bon.
6. D'une run à l'autre, seuls les déblocages et améliorations d'attaques ou d'effets liés aux équipements sont conservés dans la première version.

La carte doit rendre les choix de risque, de récompense, de récupération et de synergie significatifs.

## 2. Combat, ATB et déclencheurs

### 2.1. ATB en mode Attente

Chaque combattant possède sa propre jauge ATB. Le premier dont la jauge atteint son maximum obtient la main. Le héros peut notamment attaquer, utiliser un équipement ou un consommable, ou passer son tour pour récupérer de l'énergie.

L'horloge de combat avance uniquement en combat, entre les actions. Elle est suspendue pendant le choix du joueur et pendant toute résolution d'action, animations, défense et contre-attaque comprises. Pendant cette suspension, les jauges ATB et les délais basés sur cette horloge (activations automatiques, statuts à durée, décroissance ETD) n'avancent pas. Les fenêtres de réaction défensive restent utilisables pendant la résolution : elles suivent le déroulement de l'attaque, pas l'horloge ATB.

Un effet déclenché par un événement, comme un impact ou l'activation d'un objet, peut se résoudre pendant une action. Cela ne fait pas avancer les délais temporels.

### 2.2. Points d'action

Dans la première version, le héros a **1 PA maximum**. À chaque fois que **sa propre jauge ATB se remplit**, il retrouve 1 PA. Un PA non dépensé ne s'accumule pas ; le remplissage d'une jauge ennemie ne restaure pas le PA du héros.

Les coûts en PA et en énergie sont distincts. Un équipement peut demander l'un, l'autre ou les deux selon l'action. La limite de PA pourra évoluer dans une version ultérieure.

### 2.3. Modes d'activation des équipements

| Mode | Déclenchement | Exemple |
| --- | --- | --- |
| Action active | Choix volontaire du joueur, avec les coûts de l'action | Attaque au bâton |
| Passif | Tant que l'objet est équipé et que ses conditions sont réunies | Manteau donnant de l'armure |
| Déclenchement ATB | Au remplissage de la jauge désignée par l'effet | Effet automatique au début du tour du héros |
| Déclenchement temporel | Après un délai ou à intervalle régulier sur l'horloge de combat | Orbe qui applique une brûlure toutes les 3 secondes |

Une aura définit **où** un effet s'applique ; elle peut porter un passif ou un effet événementiel. Les déclencheurs doivent éviter les doubles applications.

### 2.4. Attaques alternatives et durée d'ATB

Un équipement peut proposer plusieurs attaques. Exemple pour le bâton :

| Attaque | Rôle | Contrepartie |
| --- | --- | --- |
| Classique | Dégâts standards | Coût de base |
| Pichenette | Stabilise l'ETD | Dégâts faibles |
| ×2 | Enchaînement avec 1 coup supplémentaire | Prochain remplissage de l'ATB du héros allongé, par exemple ×2,3 |
| ×3 | Enchaînement avec 2 coups supplémentaires | Prochain remplissage de l'ATB du héros allongé, par exemple ×3,9 |

Chaque variante adapte l'animation de l'attaque classique pour y intégrer ses coups supplémentaires. À terme, des QTE pendant cette animation permettront d'infliger des dégâts bonus en cas de réussite.

La contrepartie ATB modifie **la durée du prochain remplissage complet de la jauge du héros, une seule fois**. Le multiplicateur ne ralentit pas l'animation de l'enchaînement et n'affecte pas l'ATB des ennemis. Le PA et les effets liés au remplissage du héros sont déclenchés à la fin de ce cycle allongé, pas à l'échéance habituelle. Au cycle suivant, la modification ponctuelle a expiré.

D'autres attaques ou statuts pourront modifier cette durée sur plusieurs cycles, voire de façon permanente si l'effet le prévoit. Exemple : un statut ajoute 0,01 s par cumul tant qu'il reste actif. Les valeurs, limites et règles de combinaison de ces modificateurs sont à équilibrer.

## 3. Résolution des attaques

### 3.1. Défense et précision

Le type d'attaque détermine les réactions autorisées. Les paramètres suivants décrivent le prototype, non l'équilibrage final :

| Aura de l'attaque | Réactions autorisées |
| --- | --- |
| Jaune | Esquive : Espace, 5 énergie, dans les 350 ms avant l'impact |
| Rouge | Esquive ou garde avec Q ; le blocage coûte 30 énergie |
| Bleue | Esquive, garde avec Q (10 énergie) ou parade avec E (8 énergie, dans les 150 ms avant l'impact) |

Une parade réussie peut ouvrir une fenêtre de contre avec F (5 énergie, 30 dégâts dans le prototype).

La résolution d'une attaque ennemie suit cet ordre :

1. Une réaction **autorisée et réussie** (esquive, blocage ou parade) fait forcément échouer le coup. La précision ne peut pas annuler cette défense.
2. Si aucune réaction ne réussit, même si le joueur ne fait rien, l'attaque peut encore rater. On applique alors la probabilité de toucher de l'attaque, ajustée par les effets applicables, comme l'aveuglement.

Exemple : une attaque puissante a **90 %** de chances de toucher. Trois cumuls d'aveuglement retirent chacun **2 points de pourcentage** : sans défense réussie, il reste **84 %** de chances de toucher. Les attaques du héros peuvent aussi avoir une précision propre. Les futurs effets modifiant précision ou esquive doivent rester distincts d'une réaction manuelle réussie.

### 3.2. Ciblage et attaques de zone

Un combat peut opposer le héros à un ou plusieurs ennemis. Une attaque peut viser un ennemi précis ou plusieurs cibles selon sa définition.

Pour une attaque de zone, les dégâts et l'effet ETD sont répartis **uniformément entre les ennemis touchés** avant les ajustements individuels. Chaque cible résout ensuite sa part selon ses propres caractéristiques. La caractéristique déterminante et la formule exacte d'ajustement seront précisées à l'implémentation.

### 3.3. Statuts et attaques spécialisées

Les effets possibles comprennent la brûlure, le poison, l'aveuglement, la réduction de ressources adverses et les attaques capables de contourner certaines défenses. Le système doit représenter les statuts par leurs données : source, intensité, durée, règle de cumul, déclencheur et condition de dissipation. Les intervalles et durées temporels utilisent l'horloge de combat.

## 4. ETD : étourdissement et vulnérabilité

### 4.1. Cycle de base

Chaque ennemi possède ses propres paramètres de gain ETD, de seuil, de stabilisation, de décroissance et de vulnérabilité.

1. **Avant le seuil**, la jauge affiche le remplissage restant et le pic du cycle. Un coup réussi repart du pic et y ajoute son effet ETD. Les dégâts reçus progressent avec le pic depuis la valeur de référence, par exemple de 100 % à l'approche de 150 %.
2. **Au franchissement du seuil**, l'ennemi entre en état ETD et la vulnérabilité gagne d'un coup un bonus configurable, par défaut 100 points de pourcentage. Le coup qui franchit le seuil utilise la valeur d'avant l'impact ; seuls les coups suivants bénéficient du saut.
3. **Pendant l'état ETD**, les coups peuvent faire monter le pic au-delà du seuil et augmenter les dégâts reçus jusqu'au plafond du profil. La jauge secondaire continue de décroître sans se remplir ni renouveler son délai ; les attaques peuvent encore modifier sa vitesse de décroissance.
4. **À zéro**, le pic est effacé, l'état ETD prend fin et le pourcentage de dégâts reçus revient à la valeur de référence de l'ennemi. Un nouveau cycle peut alors commencer.

Le seuil, le bonus initial, le délai avant décroissance, sa vitesse, la progression du bonus et un éventuel plafond sont des paramètres d'équilibrage. Les valeurs peuvent varier d'un ennemi à l'autre.

### 4.2. Familles d'attaques

| Famille | Dégâts directs | Gain ETD | Effet sur la décroissance |
| --- | --- | --- | --- |
| Puissante | Élevés | Faible | Neutre ou légère accélération |
| Pression ETD | Faibles | Élevé | Retombée plus rapide |
| Stabilisation | Très faibles | Faible | Retombée ralentie |

Ces profils sont indicatifs. Un ennemi sensible à l'ETD récompense la préparation de la fenêtre de vulnérabilité, tandis qu'un autre peut encourager les dégâts directs, les statuts ou une combinaison de stratégies.

## 5. Équipements, grille et sac

### 5.1. Placement et dimensions

La grille d'équipement conserve ses dimensions actuelles : **8 colonnes × 7 lignes**. Chaque objet occupe un ensemble de cases selon sa taille et sa forme. La grille sert aux équipements actifs en combat.

Le sac est une grille de stockage distincte de **5 colonnes × 4 lignes**, sans mécanisme d'agrandissement. Chaque objet conserve son encombrement. Les objets du sac n'agissent pas en combat ; les transferts entre le sac et la grille sont réservés à la préparation hors combat.

Le rangement se fait par glisser-déposer. Une rotation d’un quart de tour transforme l’empreinte de l’objet et ses motifs d’aura dans le même sens. La position et l’orientation sont conservées dans la run.

### 5.2. Motifs et effets d'aura

Il n'existe pas de règle globale d'adjacence. Chaque aura définit son **motif de cases**, relatif à l'objet qui la fournit : une seule case, plusieurs cases, un damier sur un côté, une ligne de trois cases devant l'objet, etc. Les diagonales ne comptent que lorsqu'elles figurent dans le motif. La définition d'une aura précise les objets admissibles, la façon de traiter un objet occupant plusieurs cases couvertes et la règle de cumul.

Une aura peut notamment :

- appliquer un passif aux objets couverts, par exemple accélérer leur activation automatique ;
- déclencher un effet au moment où un objet couvert s'active lui-même ;
- modifier les caractéristiques de l'objet source en fonction des objets présents dans son motif.

| Exemple | Effet illustratif |
| --- | --- |
| Bâton et canettes | +1 dégât par canette dans le motif du bâton |
| Canette automatique | S'active toutes les 4 s de combat ; délai réduit de 15 % par autre canette dans son motif |
| Bouclier antiémeute et pavés | Coût du blocage réduit de 10 % par pavé dans les cases visées |

Les effets sont recalculés au placement, au retrait et au déplacement. Les règles de cumul et les planchers de coût ou de délai doivent empêcher les réductions abusives et les activations en boucle.

## 6. Récompenses et sélection de loot

Après une victoire, la récompense peut inclure de l'or et une sélection d'objets. Dans la première version, le budget de loot est **une capacité de sélection**, pas une monnaie dépensée. Les valeurs des objets sont exprimées en équivalent or pour les comparer au budget ; sélectionner un objet ne débite pas la bourse. L'or reçu en récompense est indépendant.

| Objet proposé | Valeur de sélection |
| --- | ---: |
| Pomme | 15 |
| Bouclier antiémeute | 90 |
| Canette de bière sans alcool | 8 |
| Bière d'abbaye en canette | 40 |

Avec un budget de 100, pomme et deux canettes de valeurs 8 et 40 totalisent 63 ; bouclier et canette à 8 totalisent 98 et sont autorisés ; bouclier et pomme totalisent 105 et sont refusés. Le joueur glisse chaque exemplaire souhaité sur un emplacement disponible du sac ou de l’équipement actif avant de confirmer. Chaque exemplaire proposé peut être sélectionné une fois, même si plusieurs exemplaires du même objet sont proposés. Les objets non retenus sont perdus sans compensation.

## 7. Progression entre les runs

La progression persistante comprend les **déblocages d'attaques propres aux équipements** et la **collection de babioles**. L'usage d'un équipement fait progresser sa maîtrise : pour accéder à toutes les attaques d'une arme, le joueur doit s'en servir. Les options acquises restent disponibles entre les runs lorsqu'il utilise à nouveau cet équipement.

L'équipement ordinaire, l'inventaire et l'or restent propres à la run ; ils ne sont pas transférés à la suivante. Les matières premières, en revanche, s'accumulent dans le profil et restent disponibles d'une run à l'autre. Le bâton débloque la pichenette, le ×2 et le ×3 après 1, 3 et 8 utilisations volontaires.

### Hors phase — Babioles

- Une rencontre spéciale ou un boss peut attribuer une babiole unique à la validation de la victoire. Récupérer de nouveau le même identifiant ne donne ni doublon ni niveau. La collection et ses niveaux sont persistants, séparément de la maîtrise.
- Avant une nouvelle run, le joueur peut équiper jusqu'à deux babioles de sa collection. La sélection et leurs niveaux sont figés pour la run en cours et conservés lors d'une reprise. L'amélioration par niveau est prise en charge ; le moyen de la gagner reste à définir.
- Chaque nouvelle run met en avant au hasard deux ou trois babioles possédées parmi celles qui indiquent une matière première associée, ou toutes s'il y en a moins. Le tirage est visible à la préparation ; seules les babioles mises en avant **et équipées** augmentent les chances d'obtenir leur matière. Ce bonus temporaire ne modifie pas les offres d'équipement.
- Les passifs de niveau peuvent bonifier les gains de récupération ou les chances d'une offre d'équipement par tag. Les pourcentages applicables s'additionnent avant arrondi (récupération) ou plafonnement à 100 % (chances). Une chance de 50 % avec un bonus de 20 % devient 60 %. Les offres fixes restent garanties et les matières gagnées ne consomment ni budget ni case.
- Socle sans contenu : le [catalogue](../features/trinkets/reward_profile.gd) et les nouvelles récompenses restent vides dans le jeu. Aucun moyen d'amélioration, aucune recette ni utilisation des matières premières ne sont introduits à ce stade.

## 8. Principes d'implémentation sous Godot

- Réutiliser les `Resource` du prototype pour les définitions d'attaques, d'équipements et de combattants. Y ajouter les données d'effets, de récompenses et d'événements à mesure que les systèmes en ont besoin.
- Séparer les définitions partagées de l'état de combat (jauges, PA, temporisations, statuts), de l'état de run (carte, or, inventaire) et du profil persistant (maîtrise des équipements).
- Étendre l'orchestration de combat existante sans confier les règles à l'interface. Centraliser la résolution du toucher, des dégâts, de l'ETD et des déclencheurs ; laisser le HUD et les animations présenter leurs résultats.
- Faire porter à la grille le placement et l'occupation des cases. Résoudre les auras à partir des motifs et des caractéristiques des objets, sans références directes entre équipements voisins.
- Utiliser des événements de combat explicites pour le remplissage ATB, l'activation d'un objet, l'impact, le franchissement du seuil ETD et les ticks temporels. Ajouter les composants dédiés lorsque la complexité le justifie.
- Tester les formules, les transitions et les interactions critiques avec des scénarios reproductibles.

## 9. Feuille de route de développement

Chaque phase doit laisser une version jouable. Les chantiers du premier jalon peuvent être livrés en sous-ensembles, une fois leurs prérequis disponibles.

### Phase 0 — Stabiliser le prototype

- [x] Documenter l'ATB, l'énergie et les fenêtres de défense existantes.
- [x] Vérifier la séparation des données héros/ennemis et centraliser les calculs de dégâts et de coûts encore dispersés.
- [x] Expliciter les états du combat, ajouter des logs lisibles et vérifier le flux menu → combat → résultat → menu.

**Critère de sortie :** un duel complet est rejouable sans blocage ni coût incorrect.

Le [rapport de gameplay](../RAPPORT_GAMEPLAY.md#vérification-du-duel) décrit les règles du prototype et la commande pour rejouer le test de victoire, défaite et retour au menu.

### Phase 1 — Généraliser les données et l'horloge de combat

- [x] Consolider les définitions d'attaques, d'équipements et d'ennemis avec des identifiants stables, des tags et des descriptions.
- [x] Définir les événements de combat et l'horloge suspendue, sans suspendre les fenêtres de défense.
- [x] Préparer un scénario de test pour essayer différentes données sans changer l'équilibrage du prototype.

**Critère de sortie :** une attaque ou un équipement simple s'ajoute par les données ; le temps de combat ne progresse ni pendant le choix ni pendant les animations.

Le [rapport de gameplay](../RAPPORT_GAMEPLAY.md#ajouter-ou-essayer-des-données-de-combat) documente la configuration, les événements et le scénario isolé.

### Phase 2 — Multi-ennemis et ciblage

- [x] Gérer des collections de combattants, les tours ATB, le ciblage individuel, les attaques de zone et le HUD des cibles.
- [x] Appliquer une répartition de zone uniforme avant les modificateurs individuels et préparer le même traitement pour l'ETD.
- [x] Ne déclarer la victoire qu'une fois tous les ennemis vaincus.

**Critère de sortie :** un combat contre 1 à 3 ennemis fonctionne avec des attaques ciblées et de zone.

Le [rapport de gameplay](../RAPPORT_GAMEPLAY.md#ciblage-et-attaques-de-zone) décrit les combats accessibles depuis le menu et la règle de répartition actuelle.

### Phase 3 — Énergie ennemie et ETD

- [x] Donner une réserve d'énergie aux ennemis et appliquer les coûts de leurs attaques.
- [x] Ajouter l'ETD par ennemi, les trois familles d'attaques et la stabilisation.
- [x] Implémenter le seuil, le bonus de dégâts indépendant de la jauge, la décroissance sur l'horloge de combat et le retour à la valeur de référence à zéro.
- [x] Afficher la jauge et la vulnérabilité ; tester le cycle ETD et la répartition des effets de zone.

**Critère de sortie :** deux ennemis aux profils ETD différents favorisent des stratégies distinctes, et le bonus ne subsiste pas après la sortie d'ETD.

Le héros et les ennemis régénèrent de l'énergie sur l'horloge de combat à un taux configurable. Un ennemi qui ne peut payer aucune séquence complète consomme son tour pour récupérer de l'énergie. La vulnérabilité acquise au seuil s'applique à partir du coup suivant. Voir le [rapport de gameplay](../RAPPORT_GAMEPLAY.md#etd-et-vulnérabilité).

### Phase 4 — Statuts, précision et déclencheurs

- [x] Définir les effets par leurs données et ajouter la brûlure et l'aveuglement comme premiers statuts.
- [x] Résoudre les défenses réussies avant le jet de précision et gérer le cumul, l'expiration, le retrait et les éventuelles immunités.
- [x] Vérifier qu'un jet de précision peut échouer sans défense et que les délais n'avancent qu'entre les actions.

**Critère de sortie :** un nouvel effet simple se définit par les données ; une défense réussie empêche le coup même s'il aurait touché au jet de précision.

Le [rapport de gameplay](../RAPPORT_GAMEPLAY.md#statuts-et-précision) décrit les deux statuts configurés, leurs règles et le scénario de test.

### Phase 5 — Grille et auras à motifs

- [x] Conserver la grille 8 × 7 et formaliser l'occupation des cases et les coordonnées des motifs.
- [x] Détecter les objets couverts, recalculer les auras au placement et couvrir les effets passifs et à l'activation d'un objet.
- [x] Tester une aura non adjacente ou discontinue, la canette temporelle, les règles de cumul et le plancher d'intervalle ; afficher les synergies dans l'interface.
- [x] Afficher sur la fiche de chaque combattant une icône par statut actif avec son nombre de cumuls. Au survol, indiquer l'effet et la durée restante sur l'horloge de combat. Retirer l'icône à l'expiration ou au retrait du statut.

**Critère de sortie :** déplacer un objet modifie les effets selon les cases du motif, sans cumul fantôme ni double déclenchement ; les fiches reflètent les statuts actifs et leurs cumuls.

Le [rapport de gameplay](../RAPPORT_GAMEPLAY.md#grille-et-synergies) décrit le déplacement, les motifs visibles et les synergies jouables.

### Phase 6 — PA et attaques alternatives

- [x] Plafonner les PA à 1 et les restaurer à chaque remplissage ATB du héros.
- [x] Séparer les coûts en PA et en énergie de la durée ATB ; ajouter la classique, la pichenette et les variantes ×2 et ×3.
- [x] Vérifier que la contrepartie des variantes n'affecte que le prochain cycle et que ses déclencheurs s'exécutent à la fin effective de ce cycle.
- [x] Enregistrer l'usage nécessaire à la maîtrise de l'équipement, en préparation de la sauvegarde de profil.

**Critère de sortie :** les variantes d'un même équipement se distinguent par leurs effets et leurs coûts, et la durée ATB revient à sa valeur normale après le cycle modifié, hors autres effets actifs.

Le [rapport de gameplay](../RAPPORT_GAMEPLAY.md#pa-et-attaques-alternatives) décrit les coûts, le cycle ATB modifié et le suivi de maîtrise.

### Phase 7 — Récompenses et sélection de loot

- [x] Définir l'or gagné, les objets proposés et le budget de sélection comme données séparées.
- [x] Présenter les récompenses après une victoire et valider le choix sans dépenser l'or du joueur.
- [x] Préciser le traitement des doublons et des objets non retenus ; assurer le transfert vers l'inventaire disponible.

**Critère de sortie :** le joueur récupère le loot choisi sans dépasser le budget ni débiter sa bourse.

Le [rapport de gameplay](../RAPPORT_GAMEPLAY.md#récompenses-et-sélection-de-loot) décrit la récompense du prototype et la réserve consultable au menu.

### Phase 8 — Sac et préparation hors combat

- [x] Confirmer la capacité initiale du sac avant l'implémentation de son rangement.
- [x] Autoriser les transferts hors combat et interdire l'usage direct des objets du sac en combat.
- [x] Conserver l'inventaire dans l'état de run avec des règles cohérentes de rangement et de consommation.

**Critère de sortie :** le contenu de la grille et du sac reste cohérent après un combat, un transfert ou un changement de scène.

Le [rapport de gameplay](../RAPPORT_GAMEPLAY.md#sac-et-préparation-hors-combat) décrit le rangement, la limite de loot et la reprise de la run.

### Phase 9 — Carte roguelite et événements

- [x] Définir les nœuds et connexions de la carte, puis gérer la sélection du chemin.
- [x] Ajouter des combats standards et élites, un événement aléatoire, un marchand et un point de fin.
- [x] Conserver le nœud courant, les PV, l'or et l'équipement dans l'état de run.

**Critère de sortie :** une run de plusieurs combats et événements peut être terminée de bout en bout.

Le [rapport de gameplay](../RAPPORT_GAMEPLAY.md#carte-roguelite-et-événements) décrit les deux chemins, le marchand et les conditions de fin.

### Phase 10 — Profil et sauvegarde

- [x] Sauvegarder la maîtrise par équipement et ses déblocages d'attaques dans le profil, indépendamment de la run.
- [x] Tester la création d'une nouvelle run et la migration d'un profil sans version ; reprendre la run au dernier point de sauvegarde.

**Critère de sortie :** les options d'équipement acquises par l'usage sont disponibles dans une nouvelle run, sans transfert d'or ni d'objets.

Le [rapport de gameplay](../RAPPORT_GAMEPLAY.md#profil-et-sauvegarde) décrit les seuils et les points de reprise.

### Phase 11 — Lisibilité
- [x] Rendre visibles les coûts, les chances de toucher, les zones d'aura, les fenêtres de défense et la vulnérabilité ETD.

### Phase 12 — Équilibrage et contenu 1
- [ ] Enrichir les profils d'ennemis et d'équipements et équilibrer récompenses, synergies et coûts.

### Phase 13 — Équilibrage et contenu 2
- [ ] Tester des builds dégâts, ETD, défense et statuts ; améliorer les animations et les retours de combat.

**Critère de sortie :** plusieurs builds restent viables et le joueur comprend pourquoi une action réussit ou échoue.

### Premier jalon jouable étendu

Viser une boucle courte : **duel stabilisé → combat multi-ennemis → ETD de base → sélection de loot sans dépense d'or → synergie d'aura simple → petite carte avec combat et marchand**. Livrer les briques d'horloge et de déclenchement nécessaires à ce parcours, sans attendre le catalogue complet de statuts, d'attaques alternatives, la gestion complète du sac ni la sauvegarde de profil.
