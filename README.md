# CS2 NAV Mesh Generator

Windows workflow for extracting CS2 Workshop maps, generating navigation through Hammer, independently validating the output, and staging final meshes into the sibling `cs2fixes-zr-tools/navmeshes` repository. The native exporter remains a separate pinned dependency. This repository is currently local and unpublished.

## Layout

```text
Repos/
  cs2-navmesh-generator/
  cs2-hammer-nav-exporter/
  cs2fixes-zr-tools/navmeshes/
```

Workshop map packages belong in the Windows CS2 Steam library at `C:\Program Files (x86)\Steam\steamapps\workshop\content\730\<workshop-id>`. They are not stored in Git. `maps/ze-catalog.json` covers the enabled ZE maplist plus MapChooser rotation, records verified current workshop IDs and aliases, and excludes Rainbow World at the user's request. Some configured IDs are stale; this download catalog does not change the live server's map IDs.

## Generate a map

Use PowerShell 7 (the WindowsApps `pwsh.exe` alias is supported) with process-only ExecutionPolicy Bypass if scripts are disabled. Requirements: CS2 Workshop Tools/Hammer, Visual Studio 2022 C++ Build Tools, CMake/CTest and the exporter revision in exporter.lock.json. Build the exporter with `tools/Build-Exporter.ps1` when necessary.

```powershell
./tools/Get-NavMeshStatus.ps1
./tools/Invoke-NavMesh.ps1 -MapConfig ./maps/naruto.json -Mode Plan
./tools/Invoke-NavMesh.ps1 -MapConfig ./maps/naruto.json -Mode Extract
./tools/Invoke-NavMesh.ps1 -MapConfig ./maps/naruto.json -Mode Validate
# Close CS2 and Hammer yourself before generation:
./tools/Invoke-NavMesh.ps1 -MapConfig ./maps/naruto.json -Mode Generate -AllowInjection
```

Plan/Extract/Validate do not open Hammer. Generate explicitly launches Hammer and injects the export helper into the tools process; do not use it with a normal game-client session. The wrapper will not force-close existing processes. Generate independently validates and stages its result into ZR Tools automatically. `-SkipRepositoryStage` opts out; `-ZrToolsRoot` overrides the target repository.

Stage an existing output without launching tools:

```powershell
./tools/Invoke-NavMesh.ps1 -MapConfig ./maps/naruto.json -Mode Stage
```

Every downloaded map gets a JSON config with its actual archive/map name and an initially empty explicit seed list. Spawn seeding is only a starting point: teleport-separated stages, disconnected regions, ladders and pool exits need coverage checks and may need extra seeds or route points. Naruto's generated v36 mesh has 29,728 areas and 5 ladders; Linux file-open logging and bot tests confirmed standalone loading and real paths. This does not certify every route or ladder.

## Download/update the catalog

`tools/Download-ZEMaps.py` uses official SteamCMD anonymously, verifies complete VPK directory/segment bounds, preserves valid existing packages and writes receipts with SHA-256 values. Supply `--steamcmd <path> --cache <cache-directory>`; `--workshop-root` can select another CS2 Steam library. Steam's subscription metadata is not fabricated. Downloaded assets can be read by the generator without changing subscriptions. The report and download logs are ignored by Git.

## Final output and deployment

Generated scratch data is in ignored `work/` and `nav-output/`. `Publish-NavMeshToZRTools.ps1` parses the NAV with Source2Viewer, rejects empty/invalid output, checks generation-summary hashes and writes the NAV plus provenance metadata into `cs2fixes-zr-tools/navmeshes/`. ZR Tools packages these as `maps/<map>.nav` in its release ZIP. Its generic navigation plugin chooses the current map's valid custom mesh before resource loading, otherwise packaged/default NAV. Ansible installs the release maps and preserves live settings/routes. No hardcoded map list is required for loading. Map reload is required after replacing loaded NAV data.

No Workshop assets, decompiled map sources, native executable dependencies or credentials belong in either public repository. Finished generated NAVs and provenance belong in ZR Tools. Generation and staging do not commit, push or deploy.
