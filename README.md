# CS2 NAV Mesh Generator

Windows workflow for extracting CS2 Workshop maps, generating navigation through Hammer, independently validating the output, and staging final meshes into the sibling `cs2fixes-zr-tools/navmeshes` repository. The native exporter remains a separate pinned dependency. The generator is published at https://github.com/PtxDK/cs2-navmesh-generator.

## Required native exporter

**This repository requires [PtxDK/cs2-hammer-nav-exporter](https://github.com/PtxDK/cs2-hammer-nav-exporter)**, our fork of [Kroytz's original exporter](https://github.com/Kroytz/cs2-hammer-nav-exporter). The exact source URL and tested commit are declared in [`exporter.lock.json`](exporter.lock.json); generation refuses a different checkout revision. Prepare the sibling dependency reproducibly with:

```powershell
./tools/Initialize-Exporter.ps1 -Build
```

The exporter provides the C++ Hammer injection/generation/export engine. This repository provides downloads, the text queue, batch/resume behavior, validation and release staging. They remain separate to preserve upstream history and attribution and allow independent updates; separation is organizational, not a requirement of CS2. The pinned external source is not bundled or relicensed as this repository's MIT code.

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

## Resumable all-map generation

**Double-click [`Run-NavMesh-Queue.cmd`](Run-NavMesh-Queue.cmd) to start or resume the full queue.** It uses `maps.txt`, keeps completed files in `output/`, reuses existing meshes, and stages validated files into ZR Tools. It checks for an already-running queue and refuses to start alongside CS2/Hammer. The console stays open to show the result.


`maps.txt` is the input queue: one configured map name per line, with `#` comments allowed. Completed NAVs and provenance remain in `output/`. Existing output NAVs are independently validated and reused, never regenerated; existing prior `nav-output/<map>/` results are imported on first run. An invalid existing output is reported as a failure rather than overwritten. Remove the particular output file explicitly to regenerate it.

```powershell
./tools/Invoke-ZEGeneration.ps1 -AllowInjection -PruneCompletedScratch
```

Close normal CS2 and Hammer before starting. The batch opens one owned Hammer tools process at a time, retaining disconnected walkable islands for teleport-separated stages, and closes that process after export. It does not kill a pre-existing game session. `-PruneCompletedScratch` removes only verified batch-created scratch directories to limit disk use; logs, summaries and final NAVs remain. `generation-run/status.json` and per-map logs record progress and failures. Re-run the same command to reuse completed outputs and retry incomplete maps. `-InputFile`, `-OutputDirectory` and `-MapNames` select a custom queue/output/subset.

Validated files are copied to sibling `cs2fixes-zr-tools/navmeshes/`. Commit/publish them there for IaC to import through its verified ZR Tools GitHub release. The generator does not create direct IaC copies or modify the live game server.

The MIT license covers this repository's orchestration code. The external exporter, Source2Viewer, SteamCMD and Workshop content retain their own licenses.

## Community NAV-mesh contributions are very welcome!

**Anyone is highly encouraged to open a pull request with newly generated or improved CS2 NAV meshes.** Contributions for additional ZE maps, better stage coverage, working ladders and improved connectivity are especially welcome. You do not need to be a plugin developer to contribute.

Please include the NAV file, its matching `.nav.metadata.json` provenance, the map name and Workshop link, and a short description of what you generated or tested. Mention any known missing areas. Since generated files in `output/` are ignored by default, explicitly add the contributed NAV and metadata with `git add -f output/<map>.nav output/<map>.nav.metadata.json`. Do not include Workshop VPKs or extracted map assets.

Accepted meshes can be validated and mirrored into `cs2fixes-zr-tools/navmeshes/` for release-based server deployment. PRs improving this generator and its map configurations are equally welcome!

## Exporter dependency

The required native exporter is published as [PtxDK/cs2-hammer-nav-exporter](https://github.com/PtxDK/cs2-hammer-nav-exporter), a fork of [Kroytz/cs2-hammer-nav-exporter](https://github.com/Kroytz/cs2-hammer-nav-exporter). Its upstream history and attribution are preserved. Clone it beside this repository, then check out the exact commit in `exporter.lock.json` before running `tools/Build-Exporter.ps1`. The exporter source is not copied into or relicensed under this generator's MIT license.

```powershell
git clone https://github.com/PtxDK/cs2-hammer-nav-exporter.git ../cs2-hammer-nav-exporter
git -C ../cs2-hammer-nav-exporter checkout b07254a39d099b8ff2a76d3105e24c8ebb2e9852
./tools/Build-Exporter.ps1
```

For slow-loading maps, the batch also accepts `-ReadyTimeoutSeconds 900 -ReadyGraceSeconds 90`. These adjust Hammer startup readiness, not NAV validity checks. Use `-MapNames` to retry selected failures while preserving completed output files.
