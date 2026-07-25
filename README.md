# Config history (workspace)

Versioned backups of **live game configs we change**, kept under this workspace so they survive game reinstalls and are explained by **git commits**.

## Layout

```text
config-history/
├── README.md                 ← this file
├── roots.json                ← install alias → absolute root
├── scripts/
│   └── snapshot-config.ps1   ← copy live file → next version + optional git commit
└── {InstallAlias}/           ← mirrors path under that install root
    └── {relative/path/to/file}/
        ├── VERSIONS.md
        └── versions/
            └── vNNN_yyyyMMdd_HHmmss/
                ├── META.json
                └── {original-filename}
```

**Relative path rule:** under `{InstallAlias}/`, directories match the file’s path under the install root, with the **filename as the last folder**.

Example live file:

`D:\Games\EscapeFromTarkov\SPT\SPT_Data\configs\pmc.json`

Workspace history:

`config-history/EscapeFromTarkov/SPT/SPT_Data/configs/pmc.json/versions/v002_.../pmc.json`

## META.json

```json
{
  "version": 2,
  "version_id": "v002_20260713_193306",
  "timestamp_local": "2026-07-13T19:33:06",
  "install": "EscapeFromTarkov",
  "relative_path": "SPT/SPT_Data/configs/pmc.json",
  "source_absolute": "D:\\Games\\EscapeFromTarkov\\SPT\\SPT_Data\\configs\\pmc.json",
  "change_summary": "Interchange customPmcWaves: SpawnMode pve+regular; escorts 1-3",
  "restored_from": null
}
```

## Protocol (before every live config edit)

1. Snapshot current live file into history (new `vNNN_...`) with a clear `change_summary` of **what you are about to change** or **what this snapshot is** (baseline / pre-change / post-change).
2. Prefer **two snapshots** around an edit: `pre` (old live) then `post` (new live).
3. Commit in **this** repo (`config-history/.git`) — subject explains the change; body has WHY/WHAT/IMPACT.
4. Optionally keep a copy under the game’s `_history` folder; **workspace history is canonical**.

## Restore

```powershell
$src = "d:\Work\local\Test\config-history\EscapeFromTarkov\SPT\SPT_Data\configs\pmc.json\versions\v001_...\pmc.json"
$dst = "D:\Games\EscapeFromTarkov\SPT\SPT_Data\configs\pmc.json"
Copy-Item -Force $src $dst
# Restart SPT.Server / client as required for that config
```

## Snapshot helper

```powershell
pwsh -File d:\Work\local\Test\config-history\scripts\snapshot-config.ps1 `
  -Install EscapeFromTarkov `
  -RelativePath "SPT/user/mods/QuestingBots/config.json" `
  -Summary "baseline before PMC spawn tuning" `
  -Commit
```

## Tracked configs

| Config | Versions | What's tracked |
|--------|----------|---------------|
| QuestingBots `config.json` | v001–v012 | PMC pressure tuning, PScav load, max_group_size |
| QuestingBots `com.danw.questingbots.cfg` | v001 | BepInEx client baseline |
| DynamicMaps `com.mpstark.dynamicmaps.cfg` | v001 | BepInEx client baseline |
| `pmc.json` | v001–v002 | SPT PMC config snapshots |

## Git

This folder is its **own** git repository.
