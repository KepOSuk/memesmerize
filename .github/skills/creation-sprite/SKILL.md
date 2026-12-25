---
name: creation-sprite
description: Créer des sprites de personnages 2D cartoon et des sprite sheets d'animation cohérentes avec les références visuelles de Memesmerize, sous l'angle de vue voulu (profil, trois-quarts face ou dos, face, dos). Destiné à un RPG tactique au tour par tour sous Godot. Utiliser ce skill pour créer un personnage, animer un sprite existant (marche, course, approche) ou générer des animations de combat expressives.
---

# Création de sprites et sprite sheets — Memesmerize

## 1. Objectif

Créer des personnages et animations 2D destinés à Memesmerize, un RPG tactique au tour par tour avec une direction artistique cartoon, caricaturale et légèrement décalée.

Ce skill couvre deux modes :

- MODE SPRITE : création d'un personnage statique.
- MODE SPRITE SHEET : création d'une animation à partir d'un sprite existant.

La priorité absolue est de conserver une identité visuelle cohérente entre toutes les images d'un même personnage.

Les animations doivent être expressives, théâtrales, lisibles et adaptées au combat au tour par tour.

Il ne s'agit pas de produire des animations minimalistes de jeu de plateforme ou de beat'em up.

Une attaque doit raconter une action avec un début, une préparation, un moment fort et une récupération.

Une animation simple mais cohérente est toujours préférable à une animation complexe qui déforme le personnage.

---

## 2. Outil de génération d'images

Utiliser exclusivement les outils de génération d'images natifs du modèle utilisé, par exemple GPT Image 2.5 Flare via Copilot.

Ne pas dessiner le personnage par script, SVG, code procédural ou dessin pixel par pixel.

Les scripts du dossier `scripts` de ce skill sont autorisés : `pose_guide.py` dessine un mannequin servant uniquement de référence de pose, `normalize_sheet.py` découpe et repositionne les sprites générés. Aucun ne dessine le personnage.

Si aucun outil de génération d'images n'est disponible, le signaler à l'utilisateur.

Pour les sprite sheets, privilégier la génération à partir d'une image de référence existante.

Si le modèle accepte des images de référence, fournir le sprite original du personnage.

Ne pas repartir uniquement d'une description textuelle lorsque le sprite source est disponible.

Le sprite original doit constituer la référence principale et permanente de l'identité visuelle.

---

## 3. Références artistiques

Les images de référence se trouvent dans :

`C:\Users\jean-marie.audic\Pictures\godotImg`

Les consulter avant toute nouvelle création de sprite.

### Bons exemples

- `FloridaMan2.png` : référence principale. Grosse tête, proportions caricaturales, corps compact, peu de détails.
- `Officier antiémeute en armure sombre.png` : référence pour les personnages équipés, les armures et les silhouettes compactes.
- `biggs.png` : référence pour les personnages massifs, les volumes exagérés et les proportions de colosse.

### Mauvais exemple

- `officier_antiémeute_lanceur_02.png` : ne pas utiliser comme référence stylistique. Trop réaliste, trop détaillé, proportions trop conventionnelles.

### Hiérarchie des références

Lors de la création d'une sprite sheet :

1. Le sprite original définit l'identité du personnage.
2. Les références Memesmerize définissent le style artistique.
3. Les instructions utilisateur définissent l'animation et les modifications souhaitées.

Une référence de style ne doit jamais modifier arbitrairement l'identité du personnage.

---

## 4. Direction artistique

### Style général

- Cartoon 2D.
- Gros contours noirs, épais et nets.
- Proportions caricaturales.
- Grosse tête par rapport au corps.
- Corps trapu et compact.
- Membres courts.
- Silhouette immédiatement reconnaissable.
- Formes simples.
- Peu de détails inutiles.
- Volumes exagérés.
- Design légèrement décalé et humoristique.
- Couleurs contrastées et lisibles.
- Rendu illustratif propre.
- Éclairage maîtrisé.

Un personnage massif peut posséder un corps démesuré, comme `biggs.png`.

Ne pas rechercher le réalisme anatomique.

### Angle de vue

L'angle de vue est un paramètre de chaque demande, pas une constante du style.

| Vue | Terme à employer dans le prompt | Usage typique |
|---|---|---|
| Profil | strict side view, profile | marche, course, approche |
| Trois-quarts face | three-quarter front view | idle, attaque |
| Trois-quarts dos | three-quarter back view | ennemi situé en arrière-plan |
| Face | front view | portrait, victoire |
| Dos | back view | éloignement |

Choix de la vue, par priorité :

1. La vue demandée par l'utilisateur.
2. Sinon, profil pour la marche, la course et l'approche (les jambes y sont les plus lisibles).
3. Sinon, la vue du sprite source.

Annoncer la vue et la direction retenues (vers la droite par défaut, là où se trouve l'ennemi).

Dans une même animation : une seule vue, une seule direction, caméra fixe, personnage entier.

Si la vue demandée diffère de celle du sprite source, suivre l'étape « maître de vue » (10.2).

### Jambes et bras : proche ou lointain

Les modèles d'images confondent « jambe gauche » et « jambe droite » et répètent la même jambe. Ne jamais employer ces mots dans un prompt : traduire la demande en **NEAR leg** (devant, côté caméra) et **FAR leg** (derrière, partiellement masquée).

| Direction à l'écran (profil ou trois-quarts) | Jambe et bras NEAR | Jambe et bras FAR |
|---|---|---|
| Vers la droite | droits du personnage | gauches du personnage |
| Vers la gauche | gauches du personnage | droits du personnage |

En vue de face ou de dos, utiliser « screen-left leg » et « screen-right leg » (de face, la jambe droite du personnage est à gauche de l'écran ; de dos, à droite).

Pour que les deux jambes restent distinguables, la jambe FAR est ombrée d'un ton plus sombre que la jambe NEAR dans toutes les frames.

### Lisibilité

Les sprites doivent rester lisibles à petite taille dans le jeu.

Privilégier :
- Une silhouette claire.
- Des volumes distinctifs.
- Des équipements reconnaissables.
- Des expressions faciales marquées.
- Des détails visuels suffisamment grands pour rester visibles.

Éviter les textures fines, les petits motifs complexes et les détails qui se perdent à l'échelle du jeu.

### Fond

- Fond transparent de préférence.
- Fond noir uni uniquement si la transparence réelle n'est pas disponible.
- Aucun décor.
- Aucun texte.
- Aucun élément graphique additionnel.
- Aucune ombre portée détachée du personnage.

Ne jamais simuler une transparence avec un damier.

---

## 5. MODE SPRITE — Création d'un personnage

Lorsqu'un nouveau personnage est demandé :

1. Consulter les références artistiques.
2. Identifier les caractéristiques du personnage.
3. Définir sa silhouette, ses proportions, ses vêtements, ses équipements et sa palette.
4. Générer une image du personnage entier.
5. Vérifier la lisibilité et la conformité au style Memesmerize.
6. Enregistrer le résultat sans écraser un fichier existant.

### Caractéristiques à préserver

Le personnage doit posséder :

- Une silhouette distinctive.
- Une tête caricaturale.
- Des proportions cohérentes.
- Des vêtements reconnaissables.
- Des équipements lisibles.
- Une palette de couleurs stable.
- Une expression adaptée à sa personnalité.

Le sprite statique généré devient la référence maître pour ses futures animations.

Ne pas modifier arbitrairement son apparence lors de la création de nouvelles animations.

---

## 6. MODE SPRITE SHEET — Animation d'un sprite existant

### 6.1. Identité visuelle verrouillée

Lorsqu'un sprite est fourni, il constitue la référence absolue du personnage.

Préserver autant que possible :

- La forme de la tête.
- Les traits du visage.
- La coiffure.
- Les proportions du corps.
- Les vêtements.
- Les accessoires.
- Les armes.
- Les couleurs.
- Les contours noirs.
- Le niveau de détail.
- L'angle de vue choisi, identique sur toutes les frames.
- Le style d'ombrage.
- La silhouette générale.

L'animation doit modifier la pose, pas le design.

Ne pas redessiner librement le personnage dans chaque frame.

Ne pas réinterpréter son apparence.

Ne pas ajouter ou supprimer d'équipement.

Ne pas modifier arbitrairement les couleurs.

Ne pas faire évoluer la taille de la tête ou du corps entre les frames.

### 6.2. Principe de génération

Toujours utiliser le sprite original comme référence visuelle.

Créer une succession de poses du même personnage dans une composition unique.

Éviter de générer chaque frame indépendamment à partir d'une simple description textuelle.

Les frames doivent constituer les différentes étapes d'une même action continue.

Si la cohérence visuelle devient insuffisante :

- Réduire l'amplitude des mouvements.
- Simplifier l'animation.
- Réduire le nombre de frames.
- Séparer l'animation en plusieurs générations si nécessaire.

Ne jamais sacrifier l'identité du personnage à la complexité de l'action.

---

## 7. Animations pour RPG tactique au tour par tour

### 7.1. Philosophie d'animation

Les animations doivent être pensées comme des actions de combat individuelles.

Elles doivent être :

- Expressives.
- Théâtrales.
- Lisibles.
- Exagérées.
- Cartoon.
- Satisfaisantes visuellement.
- Adaptées à une caméra de jeu fixe.

Le personnage n'a pas besoin d'être constamment animé.

Chaque animation doit posséder :
- Un début clairement identifiable.
- Une progression logique.
- Une pose forte ou un moment important.
- Une fin cohérente.

Les attaques doivent bénéficier d'une véritable mise en scène.

Une animation trop rapide ou composée de trop peu de frames risque de perdre son expressivité.

### 7.2. Nombre de frames recommandé

Utiliser les valeurs suivantes comme base de travail.

| Animation | Frames par défaut | Plage recommandée |
|---|---:|---:|
| Idle | 8 | 6–10 |
| Walk | 8 | 8–10 |
| Run (boucle) | 10 | 8 ou 10 |
| Approach (course vers l'ennemi, s'arrête) | 10 | 10 |
| Attack melee | 10 | 8–14 |
| Attack ranged | 10 | 8–14 |
| Attack heavy | 12 | 10–16 |
| Hit | 5 | 4–6 |
| Death | 10 | 8–14 |
| Victory | 8 | 6–12 |
| Special ability | 14 | 12–20 |
| Cast spell | 12 | 10–16 |

Ces valeurs sont indicatives.

Adapter le nombre de frames à la complexité et à l'intention de l'action.

Ne pas réduire automatiquement une attaque à 4 frames.

Ne pas ajouter des frames artificielles uniquement pour augmenter la longueur de l'animation.

Une animation de 10 frames cohérentes est préférable à une animation de 16 frames incohérentes.

### 7.3. Animations Idle

Les animations idle doivent rester discrètes mais expressives.

Exemples :
- Respiration.
- Léger mouvement du torse.
- Oscillation modérée de la tête.
- Mouvement subtil des épaules.
- Ajustement d'une arme.
- Expression faciale légèrement évolutive.

L'animation doit pouvoir boucler naturellement.

Ne pas faire dériver la position du personnage.

Ne pas créer de mouvement excessif.

### 7.4. Animations Walk, Run et Approach

Règle d'alternance, obligatoire : le premier pas est posé avec la jambe NEAR en avant, le suivant avec la jambe FAR en avant. Dans un cycle, la seconde moitié reprend les poses de la première en échangeant les deux jambes.

Décrire chaque frame par ce qui est visible (« NEAR foot lands AHEAD, FAR foot trails behind »), jamais par « next step » ou « other leg ».

L'approche est jouée une seule fois : départ arrêté, anticipation, pas NEAR (lever, lancer, poser), pas FAR (passage, lever, lancer, poser), arrêt. Les descriptions des 10 frames sont fournies par `pose_guide.py`.

Les cycles de déplacement doivent être cohérents.

Pour une marche :
- Alternance logique des jambes.
- Coordination des bras.
- Mouvement du bassin.
- Progression naturelle des poses.
- Respect de la silhouette.

Pour une course :
- Mouvement plus dynamique.
- Inclinaison du corps contrôlée.
- Amplitude supérieure.
- Expression cartoon accentuée.

Si l'animation est destinée à être jouée sur place, conserver une position horizontale globale stable.

Ne pas introduire de déplacement de caméra.

### 7.5. Animations Attack

Les attaques sont les animations prioritaires du jeu.

Elles doivent être particulièrement expressives et lisibles.

Pour une attaque classique, utiliser une structure indicative :

1. Pose initiale.
2. Anticipation.
3. Préparation avancée.
4. Déclenchement.
5. Mouvement offensif.
6. Impact.
7. Réaction ou accentuation de l'impact.
8. Début de récupération.
9. Récupération avancée.
10. Retour à la posture de référence.

Adapter cette structure à l'arme et à l'action.

Une attaque lourde peut nécessiter davantage de frames.

Une attaque rapide peut réduire certaines phases, sans supprimer systématiquement l'anticipation ou l'impact.

### 7.6. Animations Attack melee

Pour une attaque au corps à corps :

- Préserver l'arme et sa forme.
- Respecter la prise en main.
- Maintenir une articulation logique du bras.
- Créer une anticipation lisible.
- Exagérer le mouvement principal.
- Donner une pose d'impact forte.
- Prévoir une récupération.

L'arme ne doit pas changer de taille ou de forme entre les frames.

Ne pas faire apparaître de nouvelles armes.

### 7.7. Animations Attack ranged

Pour une attaque à distance :

- Préparer la visée.
- Maintenir une position logique de l'arme.
- Montrer clairement le déclenchement.
- Créer un recul ou une réaction appropriée.
- Prévoir une récupération.

Les projectiles et effets visuels peuvent être exclus de la sprite sheet si leur gestion est prévue séparément dans Godot.

Ne pas ajouter d'effets spéciaux non demandés.

### 7.8. Animations Attack heavy

Pour les attaques lourdes :

- Anticipation plus longue.
- Préparation corporelle accentuée.
- Mouvement plus ample.
- Pose d'impact puissante.
- Réaction physique plus marquée.
- Récupération plus lente.

L'animation doit donner une sensation de poids.

Utiliser davantage de frames si cela améliore la lisibilité.

### 7.9. Animations Hit

Les animations de hit doivent communiquer clairement qu'un personnage vient de subir un impact.

Exemples :
- Recul du torse.
- Inclinaison de la tête.
- Compression légère du corps.
- Réaction faciale.
- Mouvement contrôlé des bras.

Conserver l'identité visuelle.

Ne pas ajouter de blessures permanentes, de modifications d'équipement ou de détails non demandés.

### 7.10. Animations Death

Les animations de mort doivent être progressives et lisibles.

Exemples :
- Perte d'équilibre.
- Chute.
- Effondrement.
- Pose finale.

Adapter l'animation à la morphologie du personnage.

Ne pas faire disparaître arbitrairement le personnage.

La pose finale doit être cohérente avec l'action.

### 7.11. Animations Victory

Les animations de victoire doivent accentuer la personnalité du personnage.

Exemples :
- Pose triomphale.
- Mouvement de célébration.
- Expression exagérée.
- Gestuelle humoristique.
- Mise en valeur de l'équipement.

Ne pas modifier le design du personnage.

---

## 8. Principes d'animation cartoon

Appliquer lorsque cela est pertinent :

- Anticipation.
- Exagération contrôlée.
- Squash and stretch modéré.
- Arcs de mouvement lisibles.
- Accentuation des poses clés.
- Timing expressif.
- Contraste entre préparation et impact.
- Récupération progressive.
- Sensation de poids.

Le squash and stretch ne doit pas altérer durablement l'identité du personnage.

La tête, les vêtements, les accessoires et les équipements doivent rester cohérents.

Les déformations temporaires doivent être limitées et maîtrisées.

L'exagération doit servir l'action sans rendre le personnage méconnaissable.

---

## 9. Contraintes techniques de sprite sheet

### 9.1. Grille stricte

La sprite sheet doit être organisée dans une grille régulière.

Exemple : une animation de 10 frames organisée en 5 colonnes et 2 lignes.

Contraintes :

- Toutes les cellules doivent avoir exactement les mêmes dimensions.
- Les cellules doivent être alignées horizontalement et verticalement.
- L'ordre de lecture est de gauche à droite, puis de haut en bas.
- Chaque cellule contient une seule frame.
- Une seule pose du personnage par cellule.
- Aucun chevauchement entre les cellules.
- Aucun débordement dans une cellule voisine.
- Aucun séparateur graphique.
- Aucun cadre.
- Aucun numéro de frame.
- Aucun texte.
- Aucun titre.
- Aucun élément décoratif.

Ne pas produire une planche de poses libre.

Il s'agit d'une sprite sheet technique destinée à être découpée dans Godot.

### 9.2. Choix de la disposition

Choisir une grille qui minimise les risques de dérive visuelle.

Privilégier :
- Une grille simple.
- Un nombre de colonnes adapté au nombre de frames.
- Une composition compacte.
- Des cellules carrées lorsque cela est pertinent.

Si l'utilisateur fournit une disposition précise, la respecter.

Ne pas choisir une disposition arbitraire si les contraintes du projet sont connues.

### 9.3. Dimensions

Si les dimensions des cellules sont connues, les respecter.

Si elles ne sont pas connues :
- Utiliser des cellules carrées par défaut.
- Conserver une échelle stable.
- Privilégier une résolution adaptée au personnage entier.
- Éviter les résolutions inutilement élevées.

Ne pas prétendre que les dimensions exactes sont garanties si l'outil ne permet pas de les imposer.

### 9.4. Positionnement et ancrage

Le personnage doit conserver un ancrage stable dans toutes les frames.

Pour les animations au sol :
- Les pieds doivent rester alignés sur une ligne de sol commune.
- La position horizontale globale doit rester constante.
- Le personnage doit rester centré dans chaque cellule.
- Les variations verticales doivent être liées à l'animation.
- Les oscillations doivent rester modérées.

Pour les animations aériennes :
- Conserver un centre de référence stable.
- Ne pas modifier arbitrairement la taille du personnage.
- Ne pas introduire de déplacement de caméra.

Le personnage ne doit pas sembler se téléporter entre les frames.

### 9.5. Contours

Les contours noirs doivent rester :
- Épais.
- Nets.
- Cohérents.
- Continus.
- De largeur visuellement stable.

Ne pas faire varier arbitrairement leur épaisseur.

### 9.6. Transparence

Demander un véritable fond transparent avec canal alpha si le modèle le permet.

Sinon, utiliser un fond uni clairement défini.

Ne jamais demander un damier de transparence.

Le fond ne doit contenir ni décor ni variation de couleur.

---

## 10. Procédure de création d'une sprite sheet

Suivre les étapes dans l'ordre. Les fichiers intermédiaires vont dans le dossier de session, pas dans le projet.

### 10.1. Fiche d'animation

Avant toute génération, fixer :

- La vue et la direction (section 4).
- La correspondance NEAR / FAR.
- L'inventaire : quel objet est tenu par la main NEAR, par la main FAR.
- La liste des frames, avec pour chacune la pose visible et le pied en avant (NEAR, FAR, les deux).

### 10.2. Maître de vue

Obligatoire quand la vue demandée diffère de celle du sprite source : demander directement une planche de profil à partir d'une référence de trois-quarts produit à nouveau du trois-quarts.

1. Générer une seule image du personnage, debout, dans la vue et la direction cibles, à partir du sprite source.
2. L'afficher et vérifier la vue. En profil : nez et pieds pointent vers le bord de l'écran, le torse est vu de côté, un bras et une jambe masquent en partie les autres.
3. Vérifier l'identité et l'inventaire.

Ce maître devient la référence principale de l'animation ; le sprite source reste la référence d'identité.

### 10.3. Guide de poses

Pour `approach`, `run` et `walk` :

```powershell
python .github\skills\creation-sprite\scripts\pose_guide.py approach <session>\guide.png --facing right
```

Le script écrit la liste des descriptions de frames (à recopier dans le prompt) et une planche de mannequins : jambe NEAR en magenta, jambe FAR en cyan. Afficher le guide avant de l'utiliser.

Le guide est dessiné de profil : en trois-quarts, il fixe l'ordre des jambes et le rythme, pas la caméra. Il ne s'utilise pas pour les vues de face ou de dos.

Pour les autres animations, rédiger une description par frame sur le même principe.

### 10.4. Génération

Toutes les instructions au modèle sont en anglais ; les échanges avec l'utilisateur restent en français.

Fournir les images dans cet ordre : maître de vue (ou sprite source si la vue est identique), sprite source s'il diffère, guide de poses.

```text
Create a 2D cartoon sprite sheet for a turn-based tactical RPG.

REFERENCE IMAGES
Image 1: master reference for the character design and the camera view.
[Image 2: original design, for identity only. Do not copy its camera angle.]
Last image: pose guide. Copy the leg poses cell by cell. Magenta is the NEAR leg, cyan is the FAR leg.
Never render the mannequin, its colors or its shapes.

VIEW
[strict side view] of the character, facing [screen right]. Same camera angle in every frame.

CHARACTER
Same head, face, proportions, clothes, colors and thick black outlines in every frame.
NEAR hand always holds [object]. FAR hand always holds [object].
The FAR leg and FAR arm are drawn behind the body and shaded one tone darker than the NEAR ones.

LAYOUT
Exactly [N] full-body frames in [C] equal columns and [R] rows, read left to right, then top to bottom.
Wide empty gaps between sprites; nothing touches or crosses into another cell.
Same character scale in all cells, common ground line in each row.
Fully transparent background. No shadows, text, numbers, lines or borders.

ANIMATION
[One-shot: starts still, ends still. / Seamless loop.]
[Paste the "Frame 1: ..." to "Frame N: ..." list]

The legs must alternate exactly as listed. Never repeat a step with the same leg.
```

Retirer les lignes sans objet et remplacer tous les crochets.

### 10.5. Normalisation

```powershell
python .github\skills\creation-sprite\scripts\normalize_sheet.py <brut.png> <planche.png> --layout 5x2 --gif <apercu.gif> --once
```

Le script nettoie le canal alpha, produit des cellules identiques avec un sol commun et refuse d'écraser un fichier. Retirer `--once` pour une boucle. Indiquer à l'utilisateur la taille de cellule affichée, nécessaire au découpage dans Godot.

S'il échoue (fond opaque, nombre de sprites incorrect), la planche brute n'est pas conforme : appliquer 11.2.

---

## 11. Contrôle qualité

### 11.1. Vérification obligatoire

Afficher la planche finale et noter pour chaque frame le pied en avant **observé**, puis le comparer à la fiche. Se fier à l'image, pas au prompt envoyé.

La planche est conforme seulement si :

- Les jambes alternent : à la pose du premier pas, la jambe claire (NEAR) est devant ; à celle du second, la jambe sombre (FAR) est devant.
- La vue et la direction demandées sont respectées sur toutes les frames.
- Les objets restent dans les mêmes mains.
- Le nombre de frames est exact, sans pose dupliquée.
- L'identité, l'échelle et les contours sont stables.

### 11.2. En cas d'échec

Deux nouvelles tentatives au maximum, en changeant quelque chose à chaque fois :

1. Nommer dans le prompt les frames fautives et la pose attendue.
2. Générer en deux demi-séquences (`pose_guide.py ... --range 1-5` puis `--range 6-10`), la première servant aussi de référence à la seconde, puis les assembler : `normalize_sheet.py demi1.png demi2.png planche.png --layout 5x1`.

Au-delà, livrer le meilleur résultat en annonçant qu'il n'est pas conforme, avec les frames fautives. Ne jamais présenter une planche non vérifiée comme réussie.