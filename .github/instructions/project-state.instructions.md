---
description: État actuel du projet Memesmerize (architecture, contenu existant, prochaines étapes). À lire avant toute tâche.
applyTo: '**'
---

# Memesmerize — État du projet

RPG 2D tour par tour, Godot 4.8 (GL Compatibility), GDScript typé. Prototype jouable : combats ATB contre un à trois ennemis, avec équipement, ciblage, réactions défensives et écran de résultat.
Conventions générales : voir `base.instructions.md`.

## Architecture (par feature)

```
features/
  main_menu/
    main_menu.tscn / .gd      Écran d'accueil (scène principale)
  combat/
    scenes/
      battle.tscn             Scène de duel : décor + Hero + Enemy
      battle_duo/trio.tscn    Variantes héritées pour deux ou trois ennemis
      combatant.tscn          Personnage réutilisable (Sprite2D ou Polygon2D + HUD barres)
    scripts/
      combatant.gd            class_name Combatant : état vie/stamina, signaux
      combatant_data.gd       class_name CombatantData (Resource) : stats et couleurs
    resources/
      hero_data.tres          Héros (100 PV, 60 stamina)
      goblin_data.tres        Gobelin (70 PV, 40 stamina)
```

## Flux actuel

Le menu propose « Nouvelle partie » (duel) et deux combats de groupe. Victoire quand tous les ennemis sont vaincus, défaite quand le héros tombe, puis retour au menu. « Quitter » ferme le jeu.

## Composants clés

- **CombatantData** (Resource) : `display_name`, `max_health`, `max_stamina`, `body_color`, `accent_color`, `texture` et animations d'approche et d'attaque optionnelles. Données de config uniquement, pas d'état runtime.
- **Définitions de combat** : `CombatantData`, `AttackData` et `CombatEquipment` portent un `id` stable, des tags et une description. Un équipement offensif référence son `AttackData` ; le profil adverse définit une liste d'`AttackSequence` et le profil du héros configure le contre.
- **Combatant** (Node2D) : assigner `data` (obligatoire, vérifié par assert) ; `faces_left` retourne le visuel.
  - État : `current_health`, `current_stamina`.
  - API : `take_damage(amount)`, `spend_stamina(amount) -> bool`.
  - Signaux : `health_changed`, `stamina_changed`, `died`.
  - `CombatantHud` affiche les PV (rouge), l'énergie (ambre) et l'ATB (turquoise) dans une fiche sous chaque personnage. Les PV et l'énergie se mettent à jour via les signaux du combattant.
  - Le héros utilise la première pose de sa planche d'attaque comme texture de repos, avec les pieds ancrés au sol et une hauteur de 108 px. Un Tween anime `SpriteVisual.scale.y` entre 1,00 et 1,03 (cycle 2,4 s), uniquement au repos ; les actions suspendent la respiration, la mort l'arrête.

## Combat ATB — mode Attente

Les jauges démarrent chacune à une valeur aléatoire entre 0 et 1. Depuis 0, elles se remplissent en 1 seconde par défaut (`CombatantData.atb_fill_seconds`). La première jauge pleine donne la main ; en cas d'égalité exacte, le héros choisit en premier, puis les ennemis vivants dans l'ordre de `Battle.enemies`. Les jauges restent figées pendant son choix et pendant la résolution d'une action (défense et contre-attaque comprises). Seule la jauge de celui qui agit est consommée. « Passer » consomme la jauge du héros et lui rend 5 points d'énergie.

`Battle.get_combat_time()` cumule uniquement le temps de charge ATB. Les signaux `combat_time_advanced`, `atb_filled`, `equipment_activated` et `attack_resolved` exposent les événements du combat ; les timings de réaction restent indépendants de cette horloge. Au tour du héros, les fiches des ennemis vivants permettent de sélectionner une cible. Une attaque de zone émet un impact par cible au même temps d'animation.

`battle.gd` (Battle) orchestre les phases de charge, de choix, de résolution (héros ou ennemi) et de fin. L'équipement du héros est configuré dans `CombatantData` avec des Resources `CombatEquipment` ; `EquipmentGrid` affiche les emplacements sur 8 colonnes × 7 lignes. `EquipmentLayout` conserve les positions et résout les motifs `EquipmentAura` sans modifier les Resources. Au tour du héros, un clic droit sélectionne un objet, le suivant choisit sa nouvelle case d'ancrage. Le survol montre les cases du motif et les synergies calculées. Les utilisations restantes appartiennent au combat, pas aux Resources partagées :

- Bâton (3 × 1) : propose la classique, la pichenette et les enchaînements ×2/×3. Les enchaînements prolongent uniquement la prochaine charge ATB du héros (×2,3/×3,9).
- Bâton de balayage (3 × 1) : répartit 27 dégâts entre les ennemis vivants pour 12 points d'énergie, avec arrondi inférieur par cible.
- Grenade de dispersion (1 × 1) : inflige 10 dégâts non partagés par ennemi vivant, sans coût en énergie. Usage unique ; elle libère sa case.
- Bouclier (2 × 2) : permet passivement la garde avec Q, sans clic.
- Cannette (1 × 2) : rend 20 points d'énergie, trois utilisations ; elle reste visible lorsqu'elle est vide.
- Canette temporelle (1 × 2) : rend automatiquement 4 énergie toutes les 4 s d'ATB. Ses motifs accélèrent sa recharge avec les boissons et rendent 2 énergie à l'activation des armes couvertes. Un objet plusieurs fois couvert par une même aura ne compte qu'une fois.
- Pomme (1 × 1) : rend 20 PV et 10 points d'énergie, puis libère sa case.

Attaquer ou utiliser un consommable consomme la jauge du héros et normalement 1 PA. Son propre remplissage rend 1 PA (plafond) avant `atb_filled`, même après une charge allongée. `EquipmentMastery` compte les activations volontaires par identifiant d'équipement pour la session. Gobelin (aléatoire) : double coup (jaune puis bleu) ou coup puissant (rouge). Les attaques sont des Resources `AttackData` (`resources/*.tres` : dégâts, aura, télégraphe).

Une défense réussie précède le jet de précision. Un raté n'inflige ni dégâts, ni ETD, ni statut. Le coup lourd a 90 % de précision. Le second coup du combo brûle (2 PV/s par cumul, 2 cumuls max) ; le bâton de maintien aveugle (−2 points de précision par cumul, 3 cumuls max). Les statuts durent 3 s de charge ATB, partagent une durée rafraîchie au cumul et peuvent être retirés ou bloqués par une immunité d'identifiant. Les fiches affichent leurs pictogrammes, cumuls et, au survol, leur effet et leur durée restante. Un K.-O. périodique peut terminer le combat pendant la charge.

Héros et ennemis régénèrent par défaut 1 énergie par seconde de charge ATB. L'ennemi choisit une séquence abordable, paie chaque coup lancé et récupère 12 énergie en passant si aucune séquence n'est abordable. Les ennemis ont chacun un `EtdState` basé sur un `EtdProfile` : la jauge et la vulnérabilité sont affichées dans la fiche. Le balayage met la pression, le bâton de maintien stabilise la jauge pour 4 énergie et le bâton normal privilégie les dégâts directs. Le coup qui franchit le seuil bénéficie du bonus, qui disparaît au retour à zéro sur l'horloge de combat.

Défense du héros pendant le tour ennemi (`defense_controller.gd`, actions d'input enregistrées en code par `register_inputs()`) :
- Aura jaune : esquive seulement. Rouge : esquive ou garde (coût 30), pas de parade. Bleue : esquive, garde (coût 10) ou parade.
- Garde : Q maintenu. Esquive : Espace (5 stamina, fenêtre 350 ms avant l'impact). Parade : E (8 stamina, fenêtre 150 ms). Priorité parade > esquive > garde. Garde sans assez de stamina = brisée (stamina à 0, coups subis).
- Garde du héros : `florida_man_block.png` (3 × 2 cases de 416 × 320). La première pose est le repos ; `guard_frames` contient les cinq suivantes (30 ms par pose). Au relâchement de Q ou à la fin de la défense, les poses défilent en sens inverse depuis la pose affichée. Un blocage réussi lève immédiatement le couvercle. Sans ces poses, le bouclier polygonal reste utilisé.
- Parade réussie sur aura bleue → fenêtre de contre-attaque (touche F, 5 stamina, anneau qui se referme, ±150 ms) → `hero_counter`.
- `Combatant.strike(target, attack)` anime le héros : approche au sol avec les 12 poses d'élan, attaque image par image avec impact synchronisé, puis retour. Sans poses d'approche configurées, la pose de repos est conservée ; les combattants sans animation d'attaque conservent aura, saut et fente. `receive_attack` passe par `hit_resolver` (Callable) pour laisser un contrôleur défendre. Feedbacks visuels : `combat_feedback.gd` (textes flottants, anneau de contre).
## Pas encore implémenté

Autres animations de déplacement, audio, sauvegarde.
`EquipmentMastery` suit la maîtrise en session et `SessionInventory` conserve l'or et le loot de la run dans le passage du combat au menu. Le menu présente la réserve ; lancer un combat depuis le menu démarre une nouvelle run. Le rangement et les transferts restent à implémenter. Aucun framework de test.

## Notes

- Héros en `Sprite2D` (FloridaMan), gobelin en `Polygon2D` (placeholder).
- Décor de combat : illustration 2D d'une rue après manifestation, affichée en arrière-plan avec conservation des proportions et recadrage pour remplir l'écran.
- Variante statique de `FloridaMan2.png` avec tonfa de policier : `features/combat/assets/florida_man_tonfa.png` (291 × 338, fond transparent). Source éditable : `florida_man_tonfa.aseprite`, avec le modèle original intact sur un calque et le tonfa sur un calque séparé. Asset disponible sans modifier les animations ni la texture de repos actuelles.
- `project.godot` est versionné et configure le menu comme scène principale. `icon.svg` et `icon.svg.import` sont dans `.gitignore`.
- Godot : `C:\Users\jean-marie.audic\projets\godot\Godot_v4.8-stable_win64.exe`. Un addon `godot-mcp` est activé (outils MCP disponibles ; le runtime bridge n'est pas configuré en autoload).
- Validation utilisée : `godot --headless --path . --editor --quit` (import/erreurs) et `--quit-after 3` (lancement).
- Test de l'attaque et de la contre-attaque : `godot --headless --path . --fixed-fps 60 --script res://tests/hero_attack_test.gd`.
- Test de l'équipement : `godot --headless --path . --fixed-fps 60 --script res://tests/equipment_grid_test.gd`.
- Test de l'ATB : `godot --headless --path . --fixed-fps 60 --script res://tests/atb_test.gd`.
- Test des données et de l'horloge de combat : `godot --headless --path . --fixed-fps 60 --script res://tests/combat_data_test.gd`.
- Test du flux menu, victoire/défaite et combats de groupe (ATB, ciblage, dégâts de zone) : `godot --headless --path . --fixed-fps 60 --script res://tests/battle_flow_test.gd`.
- Test de l'énergie ennemie, de la régénération et du cycle ETD : `godot --headless --path . --fixed-fps 60 --script res://tests/energy_etd_test.gd`.
- Test des statuts, de la précision et de l'ordre de résolution : `godot --headless --path . --fixed-fps 60 --script res://tests/combat_status_test.gd`.
- Test des PA, des variantes et du suivi de maîtrise : `godot --headless --path . --fixed-fps 60 --script res://tests/attack_options_test.gd`.
