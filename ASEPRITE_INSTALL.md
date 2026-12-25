# Aseprite — Installation locale

- **Version :** `Aseprite 1.x-d961cbb-dev`
- **Exécutable :** `C:\Users\jean-marie.audic\Apps\aseprite-src\build\bin\aseprite.exe`
- **Sources :** `C:\Users\jean-marie.audic\Apps\aseprite-src`
- **Raccourci Bureau :** `Aseprite (compilé)`
- **Commande terminal :** `aseprite`

## Compilation

```powershell
cd C:\Users\jean-marie.audic\Apps\aseprite-src
git pull
git submodule update --init --recursive
```

La compilation et la dépendance Skia sont conservées respectivement dans :

- `C:\Users\jean-marie.audic\Apps\aseprite-src\build`
- `C:\Users\jean-marie.audic\Apps\deps\skia`

Vérification de l'installation :

```powershell
aseprite --version
```

## Intégration MCP

Le serveur [aseprite-mcp](https://github.com/diivi/aseprite-mcp) est installé dans :

- `C:\Users\jean-marie.audic\Apps\aseprite-mcp`
- Dépendances Python gérées par `uv` dans le dossier `.venv` du serveur.

La configuration du workspace est définie dans `.vscode\mcp.json`. Le serveur est
lancé avec le binaire absolu `uv.exe` et reçoit explicitement le chemin
`ASEPRITE_PATH`, afin de ne dépendre ni du `PATH` de VS Code ni du profil
PowerShell.

Mise à jour du serveur :

```powershell
cd C:\Users\jean-marie.audic\Apps\aseprite-mcp
git pull --ff-only
uv sync --locked
```

Validation :

```powershell
$env:ASEPRITE_PATH = "C:\Users\jean-marie.audic\Apps\aseprite-src\build\bin\aseprite.exe"
uv run --locked pytest -q
```
