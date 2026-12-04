# Project workflow

- Discuss progress and results in Cantonese. Use the `oneforall-zhtw-update` skill for language-pack updates.
- The canonical current addon is `OneForAll_zhTW/` at the repository root. `output/` and the loose legacy root Lua files are historical working artifacts; do not edit those as the current release.
- Keep verified proper names and existing mappings. Leave unverified names in English. Record actual in-game coverage separately from simulated validation.
- Run `powershell.exe -NoProfile -File tools/Release.ps1` to validate and package without uploading. The launchers must work with Windows PowerShell 5.1 without pwsh in PATH. Keep PowerShell source UTF-8 with BOM for 5.1, and read UTF-8 data explicitly. Set the local upstream path in ignored `release.local.json`. Update `release.config.json` only after reviewing the matching upstream source.
- For a new addon build, bump the TOC version, update CHANGES.txt and the matching REVIEW report, and create `releases/<version>.md`. Do not overwrite an existing version's ZIP with changed content.
- `tools/Package.ps1` is adapted from the skill's hash-verifying package script for PowerShell 5.1/7. Preserve its source-to-ZIP checks and explicit forward-slash ZIP entries; .NET Framework CreateFromDirectory uses backslashes.
- CurseForge uploads target project 1835763 and must retain `isMarkedForManualRelease: true`. Installation into the live game and external uploads/pushes require user authorization for that action; a normal translation edit does not itself authorize them.
- Git origin is `https://github.com/alanyu3517/OneForAll_Forever.git`, branch `zhtw-language-pack`. Preserve `main` and `add-zhtw-locale`; do not force-push.
- Never stage `.local/`, `release.local.json`, Token files, generated output, or node_modules. Do not read or print real credentials. Let the user enter CurseForge credentials into the local secure setup prompt.
