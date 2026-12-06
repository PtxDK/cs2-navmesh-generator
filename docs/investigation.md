# Investigation notes — 2026-12-06

## Observed results

- The server-side package audit found a 247-byte version-35 NAV with zero areas on Naruto, Helms Deep, and Mines of Moria. No NAV was found in the inspected Dark Souls package. This does not classify every configured ZE map.
- CS2-Bot-Nav native MoveTo resolved on the ZE server. On Naruto, the zombie stayed active with native path length zero during fixed-goal and follow tests. Small displacements occurred, but successful directed navigation was not demonstrated.
- On Mirage, the same test produced a two-point native path and reached the fixed target in about five seconds. Follow mode later stalled and was not validated as reliable.
- These observations strongly support missing navigation data as Naruto's immediate limitation. Admin waypoint coordinates alone do not replace a native nav mesh.
- Linux server nav_generate/nav_auto_generate commands were not available during inspection. Private native generation interfaces were investigated statically, but no usable Linux generation workflow was established.
- Windows Naruto extraction completed: 1,150 files, including 1,117 worldnode files and 30 physics-surface files. The source Workshop files were not edited.

## Pending work

1. Install Workshop Tools and exporter build prerequisites.
2. Build and test the pinned exporter, then validate its signatures/layouts against installed game modules. Do not bypass failed compatibility checks.
3. Generate Naruto NAV and inspect actual coverage. Add walkable seeds for disconnected stages where required.
4. Verify deployment path and Workshop override precedence on Linux; do not assume copying a loose NAV is sufficient.
5. Retest zombie movement on Naruto, then fixed waypoint sequences, visible-human pursuit, and jump/crouch actions separately.

CS2-Bot-Nav supplies native navigation goals and path inspection, not a route editor, mesh generator, or explicit jump/crouch control API. The existing ZR Tools enforcement keeps bots infected and blocks human conversion; this Windows workflow does not modify that plugin.

## Sources

- https://github.com/Kroytz/cs2-hammer-nav-exporter
- https://github.com/ed0ard/CS2-Bot-Nav
- https://github.com/ValveResourceFormat/ValveResourceFormat

## Build prerequisites installed

Visual Studio Build Tools 2022 (17.14.45), MSVC 19.44, CMake, and Windows SDK 10.0.26100 were installed on 2026-12-06. The pinned exporter built successfully and all five upstream CTest checks passed. This validates the build and synthetic tests, not runtime compatibility with Hammer or Naruto mesh generation. Steam Workshop Tools installation remains user-operated.


## Installed Workshop Tools preflight

On 2026-12-06, Hammer was found at game/bin/win64/tools/hammer.dll. The native preflight passed without starting Hammer or CS2. All three required patterns resolved uniquely:

- nav_gen_island_removal: RVA 0x134bb0
- nav_gen_island_removal_all_hulls: RVA 0x134af0
- save_nav_mesh_to_buffer: RVA 0x18d4df0

Installed SHA-256 values:

- hammer.dll: 32C72C7A62B6719E646E6EC7AA29D630C58EC2DB1B03F49179CAD33C2ACDBE40
- navsystem.dll: 7D9B616AFCE494379206FE3C4BAD6CE994952E4795FD854961B2FDF5EBCA6D77
- resourcecompiler.dll: 9FFE5BB8D1D5F67972113070E22A2716AB550CD8B472123AE5F38850B9C1BC68

These differ from the pinned exporter's recorded hashes. Its signature compatibility mode permits proceeding only with the additional runtime layout checks. Preflight success does not prove those runtime checks or generation will succeed. No hashes were changed to bypass verification. No mesh has been generated yet.

Use `./tools/Invoke-NavMesh.ps1 -Mode Validate` to repeat the native preflight. Generation reuses the already extracted VMap rather than decompiling it again. The operator launches generation explicitly because Hammer uses cs2.exe and the user retains control of CS2.

## First successful Naruto mesh

Generation completed on 2026-12-06. The first UI dispatch attempt failed (code 8); the second reached Navigation and Nav Preview and succeeded after loading. The official export contains 29,728 areas and 5 ladders, independently parsed using Source2Viewer CLI 21.2 as NAV version 36 (Analyzed: True). File size: 3,163,899 bytes. See maps/naruto-generation.json for source and output hashes.

All 64 seeds were derived from the map's player spawns. No explicit seeds were added. Nonzero area count does not establish coverage of all stages or working teleport links. Linux deployment/override precedence and zombie navigation remain untested. Generated binary and detailed local logs remain under ignored nav-output/ze_naruto_z/.

## First Linux deployment test

Uploaded the 3,163,899-byte NAV to ZE on 2026-12-06 and verified SHA-256 against the Windows export. Installed as cs2server:cs2server, mode 0644, at /home/cs2server/serverfiles/game/csgo/maps/ze_naruto_z.nav. There was no prior loose file at this location; the packaged Workshop NAV was not changed. Rollback/deployment record: /var/backups/zombie-escape/navmesh/20261206T013033Z.

Returned the server from Mirage to Naruto using host_workshop_map 3361027839. ZR Tools reported ready. No NAV parse failure appeared in the captured load log. This is not yet proof that the engine selected the loose mesh over the Workshop package: the live movement/path test remains necessary. The map emitted the engine's generation-parameters warning, also observed on stock Mirage.

## Confirmed standalone NAV selection

The next Naruto test still reported zero path length. Inspection found nav_ignore_vpk_navdata=false. Enabled it temporarily (nav_ignore_vpk_navdata 1) and reloaded Naruto with fs_report_sync_opens=1 for diagnostics. The server explicitly logged:

Open( /home/cs2server/serverfiles/game/csgo/maps/ze_naruto_z.nav )

The setting remained true after reload. File-open reporting was restored to 0 immediately afterward. This confirms selection/opening of the generated standalone file, not yet successful bot pathfinding. Workshop archives remain unmodified. The override setting is currently a live test only, not a persistent Ansible change. Restore nav_ignore_vpk_navdata 0 and reload to return to packaged nav data after testing. It applies globally, so a permanent solution must scope it to maps with supplied standalone meshes and set it early enough before nav loading.

Engine setting reference: https://s2v.app/SchemaExplorer/cs2/convars

## First positive Naruto movement result

After enabling standalone NAV loading, test bot Orin generated native paths of 4–10 points and demonstrated sustained movement, including three consecutive late samples at 220–250 units/second. It remained alive on team 2 (zombie) throughout the 19 samples and was cleaned up normally. The operator reported the test seemed fairly successful.

The fixed-goal phase stalled well short of its target, and follow mode had intermittent zero-path/stationary periods before sustained movement resumed. This proves native pathfinding and movement are possible with the generated mesh; it does not validate reliable end-to-end route traversal, all-stage coverage, obstacle handling, or jump/crouch controls.

## Task and endpoint replay

Replayed the previous one-call target (470.5027, -12312.925, 36.872955), placing one zombie Juuvy at the previous first sampled position (-246.4332, -11771.182, 116.09938). This was a reproduction attempt, not an identical replay of player movement or complete AI history.

The bot followed a six-node native path whose endpoint was within 2 units of the target. At second 8 its position was about 31 units from the requested target; the active path then changed to a distant endpoint. The reported task remained SEEK_AND_DESTROY (0), with no task entity or goal entity, throughout. This establishes that a single native MoveTo can deliver the bot to the destination area in this case, followed by autonomous navigation elsewhere. It does not explain the earlier prolonged stalls or prove reliability across runs. Arrival detection needs more frequent sampling and a tolerance aligned with the engine's behavior before chaining route points.

## Arrival detection and Hold test

Repeated the same one-call target with zombie Vypa, checking arrival at 10 Hz (48-unit horizontal and vertical tolerance). Arrival was detected at 7.3 seconds, with horizontal distance 40.1 units; the next whole-second sample was 13.0 units from the target. BotNav Hold was then applied for ten seconds without freezing or teleporting the bot. Hold did not keep a fixed position: maximum drift from the arrival position was 204.5 units, and native paths continued switching to distant destinations. The task remained SEEK_AND_DESTROY. Cleanup removed the test bot and left quota zero.

This supports using arrival detection to advance route points, but the upstream Hold API is not demonstrated as a dependable stationary hold in this ZR setup. No successful multi-point route has been established yet.

## Two-point route success

One zombie Comb completed an out-and-back route on Naruto using exactly one native MoveTo per leg and 10 Hz arrival detection (48-unit horizontal/vertical tolerance). Point A was reached at 7.1 seconds and point B at 14.1 seconds. Both computed path endpoints matched their intended destinations, the bot stayed on team 2, and cleanup left quota zero. No Hold, repeating goal override, freezing, or teleport between legs was used. The bot was teleported to the initial test position only before the route began. This demonstrates this two-point route, not arbitrary map routes, jump/crouch actions, or pursuit-to-route transitions.

## User-authored 23-point route test prepared

Loaded the user's Naruto draft containing 23 points, in recorded order. Added the temporary root-admin !zrnavroute test command. It snapshots the draft on start, spawns exactly one zombie, teleports it to point 1 only, and sends one native MoveTo per subsequent point. Arrival detection runs at 10 Hz with 48-unit horizontal and vertical tolerances. It stops after 60 seconds on a single leg or 10 minutes overall, and cleans up the bot on completion, cancellation, or map end. The saved draft itself is never changed by playback. Standalone NAV selection was restored and confirmed via file-open logging after the restart. Runtime result pending.

## Pursuit pass-through correction

The 23-point run reached point 5, then remained logically on point 6 despite native pursuit carrying the bot through later parts of the map. At second 56 it passed roughly 93 units from point 6, outside the old 48-unit threshold. Later it stalled near (1115, -7821, 100), consistent with the operator reporting jump trouble; the log alone does not establish a missing jump link.

The updated live diagnostic accepts the current point within 128 horizontal units and 64 vertical units. Native IsEnemyVisible plus a living CT enemy identifies pursuit, with a two-second lost-sight grace. Passing points updates the route counter without issuing MoveTo during pursuit; guidance resumes when pursuit ends, and per-leg timeout pauses during pursuit. The code and configurable settings are preserved under tools/botnav-diagnostics in the ZR Tools repository. Compiled and loaded successfully; the updated behavior still requires live validation. Jump/crouch assistance remains unimplemented.

## Collision-triggered jump and forward-skip results

Implemented native-button jump recovery and verified open-floor takeoff (~56-unit height gain), with no forced velocity. Stuck detection uses no-progress duration, intended direction, ground contact, forward hull collision and clearance/landing checks. Recovery holds movement inputs through the jump, with crouch-before-jump and short backoff on retries. Early pulse-only trials failed at the recorded snag. Sustained movement and collision-check refinements subsequently cleared it in live probes; the last Firwood probe gained 53.8 units and crossed from around (1463,-7189,224) to beyond (1896,-7258,208). The operator confirmed seeing the crossing. Some initial waiting/stalling remained; arbitrary obstacle recovery has not been validated. All probes cleaned up to quota zero.

Also implemented requested forward progress: entering the radius of a later route point accepts that point and logs preceding points as skipped, including during pursuit. Matching uses the furthest eligible remaining index, 128-unit horizontal radius and 64-unit vertical tolerance. The route playback change is compiled/loaded but needs another full live route run.

Source and operating notes are preserved under tools/botnav-diagnostics in cs2fixes-zr-tools. No GitHub release or Ansible deployment version was changed in this investigation.

## Recovery outside route tests and alternating side steps

The latest complaint involved manually spawned Litmow, with no route test running, so the previous route-only recovery was not executing. General recovery now covers living zombie bots independently of route playback, keeps per-pawn state, and uses native path direction instead of gaze/visible-enemy direction when a path exists. It alternates short sidesteps both ways, then holds forward through a jump; retries reverse the initial side and can crouch before takeoff. Native input SEQUENCE and AIRBORNE were observed immediately on the existing Litmow after deployment. No extra bot was spawned for this activation.
