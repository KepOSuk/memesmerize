---
description: État actuel du projet Memesmerize (architecture, contenu existant, prochaines étapes). À lire avant toute tâche.
applyTo: '**'
---

# Memesmerize — État du projet

RPG 2D tour par tour, Godot 4.8 (GL Compatibility), GDScript typé. Projet au tout début : seule une scène de combat statique existe.
Conventions générales : voir `base.instructions.md`.

## Architecture (par feature)

```
features/
  main_menu/
    main_menu.tscn / .gd      Écran d'accueil (scène principale)
  combat/
    scenes/
      battle.tscn             Scène de combat fixe : décor + Hero + Enemy
      combatant.tscn          Personnage réutilisable (Sprite2D ou Polygon2D + HUD barres)
    scripts/
      combatant.gd            class_name Combatant : état vie/stamina, signaux
      combatant_data.gd       class_name CombatantData (Resource) : stats et couleurs
    resources/
      hero_data.tres          Héros (100 PV, 60 stamina)
      goblin_data.tres        Gobelin (70 PV, 40 stamina)
```

## Flux actuel

`main_menu.tscn` → bouton « Nouvelle partie » → `change_scene_to_file(battle.tscn)`. « Quitter » ferme le jeu.

## Composants clés

- **CombatantData** (Resource) : `display_name`, `max_health`, `max_stamina`, `body_color`, `accent_color`, `texture` et animations d'approche et d'attaque optionnelles. Données de config uniquement, pas d'état runtime.
- **Combatant** (Node2D) : assigner `data` (obligatoire, vérifié par assert) ; `faces_left` retourne le visuel.
  - État : `current_health`, `current_stamina`.
  - API : `take_damage(amount)`, `spend_stamina(amount) -> bool`.
  - Signaux : `health_changed`, `stamina_changed`, `died`.
  - `CombatantHud` affiche les PV (rouge), l'énergie (ambre) et l'ATB (turquoise) dans une fiche sous chaque personnage. Les PV et l'énergie se mettent à jour via les signaux du combattant.
  - Le héros utilise la première pose de sa planche d'attaque comme texture de repos, avec les pieds ancrés au sol et une hauteur de 108 px. Un Tween anime `SpriteVisual.scale.y` entre 1,00 et 1,03 (cycle 2,4 s), uniquement au repos ; les actions suspendent la respiration, la mort l'arrête.

## Combat ATB — mode Attente

Les deux jauges démarrent chacune à une valeur aléatoire entre 0 et 1. Depuis 0, elles se remplissent en 1 seconde par défaut (`CombatantData.atb_fill_seconds`). La première jauge pleine donne la main ; en cas d'égalité exacte, le héros choisit en premier. Les deux jauges restent figées pendant son choix et pendant la résolution d'une action (défense et contre-attaque comprises). Seule la jauge de celui qui agit revient à zéro. « Passer » consomme la jauge du héros et lui rend 5 points d'énergie.

`battle.gd` (Battle) orchestre. L'équipement du héros est configuré dans `CombatantData` avec des Resources `CombatEquipment` ; `EquipmentGrid` affiche les emplacements sur 8 colonnes × 7 lignes. Les utilisations restantes appartiennent au combat, pas aux Resources partagées :

- Bâton (3 × 1) : lance l'attaque existante pour 10 points d'énergie.
- Bouclier (2 × 2) : permet passivement la garde avec Q, sans clic.
- Cannette (1 × 2) : rend 20 points d'énergie, trois utilisations ; elle reste visible lorsqu'elle est vide.
- Pomme (1 × 1) : rend 20 PV et 10 points d'énergie, puis libère sa case.

Attaquer ou utiliser un consommable consomme la jauge du héros. Gobelin (aléatoire) : double coup (jaune puis bleu) ou coup puissant (rouge). Les attaques sont des Resources `AttackData` (`resources/*.tres` : dégâts, aura, télégraphe).

Défense du héros pendant le tour ennemi (`defense_controller.gd`, actions d'input enregistrées en code par `register_inputs()` car project.godot n'est pas versionné) :
- Aura jaune : esquive seulement. Rouge : esquive ou garde (coût 30), pas de parade. Bleue : esquive, garde (coût 10) ou parade.
- Garde : Q maintenu. Esquive : Espace (5 stamina, fenêtre 350 ms avant l'impact). Parade : E (8 stamina, fenêtre 150 ms). Priorité parade > esquive > garde. Garde sans assez de stamina = brisée (stamina à 0, coups subis).
- Garde du héros : `florida_man_block.png` (3 × 2 cases de 416 × 320). La première pose est le repos ; `guard_frames` contient les cinq suivantes (30 ms par pose). Au relâchement de Q ou à la fin de la défense, les poses défilent en sens inverse depuis la pose affichée. Un blocage réussi lève immédiatement le couvercle. Sans ces poses, le bouclier polygonal reste utilisé.
- Parade réussie sur aura bleue → fenêtre de contre-attaque (touche F, 5 stamina, anneau qui se referme, ±150 ms) → `hero_counter`.
- `Combatant.strike(target, attack)` anime le héros : approche au sol avec les 12 poses d'élan, attaque image par image avec impact synchronisé, puis retour. Sans poses d'approche configurées, la pose de repos est conservée ; les combattants sans animation d'attaque conservent aura, saut et fente. `receive_attack` passe par `hit_resolver` (Callable) pour laisser un contrôleur défendre. Feedbacks visuels : `combat_feedback.gd` (textes flottants, anneau de contre).
## Pas encore implémenté

Régénération passive de stamina, autres animations de déplacement, audio, sauvegarde.
Aucun autoload, aucune action d'input définie, aucun framework de test.

## Notes

- Héros en `Sprite2D` (FloridaMan), gobelin en `Polygon2D` (placeholder).
- Décor de combat : illustration 2D d'une rue après manifestation, affichée en arrière-plan avec conservation des proportions et recadrage pour remplir l'écran.
- Variante statique de `FloridaMan2.png` avec tonfa de policier : `features/combat/assets/florida_man_tonfa.png` (291 × 338, fond transparent). Source éditable : `florida_man_tonfa.aseprite`, avec le modèle original intact sur un calque et le tonfa sur un calque séparé. Asset disponible sans modifier les animations ni la texture de repos actuelles.
- `project.godot`, `icon.svg` et `icon.svg.import` sont dans `.gitignore` (donc non versionnés, dont la scène principale configurée).
- Godot : `C:\Users\jean-marie.audic\projets\godot\Godot_v4.8-stable_win64.exe`. Un addon `godot-mcp` est activé (outils MCP disponibles ; le runtime bridge n'est pas configuré en autoload).
- Validation utilisée : `godot --headless --path . --editor --quit` (import/erreurs) et `--quit-after 3` (lancement).
- Test de l'attaque et de la contre-attaque : `godot --headless --path . --fixed-fps 60 --script res://tests/hero_attack_test.gd`.
- Test de l'équipement : `godot --headless --path . --fixed-fps 60 --script res://tests/equipment_grid_test.gd`.
- Test de l'ATB : `godot --headless --path . --fixed-fps 60 --script res://tests/atb_test.gd`.
