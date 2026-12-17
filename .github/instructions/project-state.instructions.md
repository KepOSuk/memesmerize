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
      combatant.tscn          Personnage réutilisable (visuel en Polygon2D + HUD barres)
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

- **CombatantData** (Resource) : `display_name`, `max_health`, `max_stamina`, `body_color`, `accent_color`. Données de config uniquement, pas d'état runtime.
- **Combatant** (Node2D) : assigner `data` (obligatoire, vérifié par assert) ; `faces_left` retourne le visuel.
  - État : `current_health`, `current_stamina`.
  - API : `take_damage(amount)`, `spend_stamina(amount) -> bool`.
  - Signaux : `health_changed`, `stamina_changed`, `died`.
  - Les barres de vie (rouge) et stamina (jaune) se mettent à jour via ces signaux.

## Pas encore implémenté

Système de tours, actions/compétences, IA ennemie, fin de combat, régénération de stamina, sprites/animations, audio, sauvegarde, tests.
Aucun autoload, aucune action d'input définie, aucun framework de test.

## Notes

- Personnages dessinés avec des `Polygon2D` (placeholders).
- `project.godot`, `icon.svg` et `icon.svg.import` sont dans `.gitignore` (donc non versionnés, dont la scène principale configurée).
- Godot : `C:\Users\jean-marie.audic\projets\godot\Godot_v4.8-stable_win64.exe`. Un addon `godot-mcp` est activé (outils MCP disponibles ; le runtime bridge n'est pas configuré en autoload).
- Validation utilisée : `godot --headless --path . --editor --quit` (import/erreurs) et `--quit-after 3` (lancement).
