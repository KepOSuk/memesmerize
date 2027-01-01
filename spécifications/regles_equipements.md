# Memesmerize — Règles de création des équipements

> Document de référence grosse maille pour concevoir les équipements, consommables, synergies d'auras et progressions d'objets. Complète [roadmap1.md](./roadmap1.md) et [personnages_jouables.md](./personnages_jouables.md).

## 1. Direction artistique et ton

- **Style visuel** : design **cartoon**, simple dans les détails, silhouette et lecture immédiates sur la grille d'équipement (8 × 7) comme dans le sac (5 × 4).
- **Ton** : **drôle**, absurde et cohérent avec l'univers du jeu (objets du quotidien détournés, trouvailles de rue, références décalées), tout en restant bienveillant et immédiatement compréhensible.

---

## 2. Catégories de rareté

Tout équipement appartient obligatoirement à l'une des **6 catégories de rareté** suivantes :

| Rareté | Rôle grosse maille |
| --- | --- |
| **Commun** | Socle fiable et lisible : effets simples, polyvalents, faciles à intégrer dans n'importe quelle grille. |
| **Peu commun** | Introduit une spécialisation claire, une première synergie d'aura ou une contrainte/contrepartie intéressante. |
| **Rare** | Pièce structurante d'un archétype de build : effets plus marqués, auras ciblées ou interactions riches entre mots-clés. |
| **Très rare** | Puissant moteur de synergie ou pièce maîtresse capable d'orienter toute la stratégie de la run. |
| **Légendaire** | Objet emblématique à fort impact mécanique, effet signature ou règle unique qui rehausse un build complet. |
| **WTF** | Catégorie à part pour les objets complètement décalés, absurdes ou imprévisibles qui tordent les règles habituelles du jeu de façon mémorable. |

---

## 3. Fiche d'identité d'un équipement et mots-clés

Pour définir un équipement, on renseigne au minimum :

- **Identifiant stable, nom et description courte** (drôle mais sans ambiguïté sur l'effet).
- **Niveau de rareté** (parmi les 6 catégories ci-dessus).
- **Encombrement / empreinte** sur la grille (taille, forme, orientable par rotation).
- **Mots-clés (tags)** : un ou plusieurs mots-clés décrivant sa nature et sa famille (exemples : `arme`, `bouclier`, `canette`, `boisson`, `nourriture`, `consommable`, `explosif`, `toxique`, `récup`, etc.).
- **Persistance** : équipement de run ou pur consommable.
- **Modes d'activation, effets, auras éventuelles et progression de maîtrise**.

Les mots-clés sont le langage commun des synergies : ils servent aux conditions d'auras, aux interactions de famille, aux bonus de babioles et à la compréhension rapide par le joueur.

---

## 4. Persistance, consommables, babioles et Points d'Action

### 4.1. Cycle de vie des objets

- **Équipements standards** : persistent durant **toute la run** (sur la grille 8 × 7 ou dans le sac 5 × 4) et sont réinitialisés entre deux runs.
- **Purs consommables** : disparaissent définitivement une fois utilisés (et libèrent leurs cases sur la grille).
- **Babioles** : objets rares/spéciaux **persistants entre les runs** dans la collection du joueur (hors grille de combat, équipés avant le départ d'une run ; voir [roadmap1.md](./roadmap1.md)).

### 4.2. Point d'action (PA) et Point d'action bonus (PA bonus)

- **PA classique** : 1 PA de base, rechargé à chaque remplissage de la jauge ATB du héros. Sert à activer les équipements à déclenchement actif (généralement les actions les plus puissantes ou décisives).
- **PA bonus** : fonctionne comme le PA classique et se recharge lui aussi **à chaque remplissage de l'ATB du héros**. Par défaut, les **consommables** utilisent ce PA bonus, permettant de consommer un objet sans sacrifier l'action principale du tour.
- **Perspective d'évolution** : certains équipements, artefacts ou objets puissants pourront permettre de dépenser le **PA bonus** pour activer un autre type d'équipement (non consommable).

---

## 5. Modes d'activation et variété d'effets

Un équipement peut reposer sur un ou plusieurs des modes suivants :

| Mode d'activation | Principe |
| --- | --- |
| **Passif** | Effet actif en continu tant que l'objet est placé sur la grille (et que ses conditions sont réunies). |
| **Temporel (toutes les X secondes)** | S'active automatiquement à intervalle régulier sur l'horloge de combat (ATB). |
| **Actif (PA / PA bonus)** | Déclenché volontairement par le joueur en dépensant un PA (ou PA bonus) et éventuellement de l'énergie ; effets souvent plus puissants. |
| **Déclenchement ATB** | S'active automatiquement à chaque fois que la jauge ATB concernée se complète. |
| **Événementiel** | Se déclenche en réaction à un événement précis (impact, garde/parade, activation d'un objet couvert par une aura, etc.). |

### Panorama d'effets (non exhaustif)

- Attaques simples (mono-cible ou de zone), enchaînements à contrepartie ATB.
- Attaques spécialisées ETD (pression ETD, stabilisation de la décroissance).
- Attaques vampiriques (vol de vie sur dégâts infligés).
- Application de statuts : poison périodique (ex. infliger X poison toutes les X secondes), brûlure, aveuglement, réduction de ressources adverses.
- Soin, récupération d'énergie, bonus défensifs (garde, coût de blocage, contre-attaque), manipulation d'ATB ou de PA.

---

## 6. Progression et déblocage sur les équipements

- **Armes à attaques multiples** : une arme peut proposer plusieurs attaques associées, débloquées au fil de son utilisation via une **barre de progression**.
- **Conditions de déblocage variées** : au-delà du simple nombre d'utilisations, les paliers peuvent demander un objectif lié à l'objet (exemple illustratif : pour débloquer « attaque ×2 » sur le bâton, vaincre X ennemis en les achevant avec un coup de bâton).
- **Généralisation hors armes** : cette mécanique de barre de progression et de déblocage d'options ou d'effets peut également s'appliquer aux **autres équipements** (boucliers, boissons, gadgets, objets à aura, etc.).
- **Persistance** : la progression et les déblocages d'un équipement sont conservés d'une run à l'autre dans le profil du joueur.

---

## 7. Auras d'équipement

Chaque aura définit son **motif de cases** relatif à l'objet source (qui pivote avec l'objet lors d'une rotation) et ses conditions d'éligibilité (mots-clés, famille, type d'objet).

### Types d'auras envisagés

1. **Auras de modification de comportement (transformation)** : changent la règle d'application des objets situés dans l'aura.
   - *Exemple* : le poison appliqué par les objets présents dans l'aura ne s'applique plus aux PV ennemis, mais à la jauge d'ETD.
2. **Auras de bonus par objets valides** : renforcent l'objet source ou les objets couverts selon le nombre d'objets admissibles dans le motif.
   - *Exemple* : dégâts supplémentaires par objet d'un mot-clé valide présent dans l'aura, ou réduction de coût défensif.
3. **Auras de cadence / synergie de famille** : accélèrent ou modifient le rythme d'activation selon le voisinage.
   - *Exemple* : un objet s'active 15 % plus vite si un objet de la même famille le colle (ou figure dans son motif).
4. **Auras réactives** : déclenchent un effet bonus à chaque fois qu'un objet couvert par l'aura s'active.

### Garde-fous d'équilibrage

- Un objet couvrant plusieurs cases d'une même aura ne doit pas être compté plusieurs fois par erreur (sauf mention explicite).
- Les réductions de délai ou de coût doivent respecter des planchers et des plafonds de cumul pour éviter les boucles infinies.

---

## 8. Lisibilité en jeu (règle transversale)

Le joueur doit **toujours pouvoir comprendre si un effet ou une aura s'active ou non** en combat comme en préparation :

- **Sur la fiche / infobulle** : rareté, mots-clés, coût (PA, PA bonus, énergie), mode d'activation et état de la barre de progression clairement lisibles.
- **Sur la grille** : affichage clair des cases d'aura, distinction visuelle entre une synergie **active** (objet valide présent) et une condition **non remplie**, et récapitulatif des bonus calculés.
- **En combat** : retour visuel/textuel identifiable dès qu'un effet passif, temporel, ATB ou une aura modifie ou déclenche une action (afin que le joueur relie immédiatement la cause à l'effet).
