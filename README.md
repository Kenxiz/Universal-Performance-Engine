# Universal Performance Engine

Universal Performance Engine (UPE) is an opt-in, client-side optimization framework for Roblox experiences. It is designed to improve decorative workload scaling while preserving gameplay, networking, physics, and authored property changes.

Generated and synchronized with [Rojo](https://rojo.space/docs) 7.8.0.

## Runtime contract

Monitor mode is the default. In Monitor mode UPE measures frame time, render counters, scheduler overhead, and a bounded scene audit without changing tagged objects. Adaptive mode only changes objects carrying the `UPE_AdaptiveEffect` CollectionService tag and only properties supported by an adapter.

The framework is reversible: it records the property value it owns, yields ownership when another system writes the property, and restores its value when an object leaves the world or UPE is destroyed. Dynamic objects are discovered incrementally instead of through repeated full-world scans.

## Supported opt-in adapters

| Adapter | Property | Extra opt-in attributes |
| --- | --- | --- |
| ParticleEmitter | `Rate` | `UPE_Static`, `UPE_DensitySlot`, `UPE_RateFloor`, `UPE_Frustum`, `UPE_Distance` |
| Light | `Shadows` | `UPE_MinTier` |
| PostEffect, Beam, Trail | `Enabled` | `UPE_MinTier` |
| Decal, Texture | `Transparency` | `UPE_Fade` |
| Model containing mesh geometry | `LevelOfDetail` | `UPE_LOD` |

MeshPart `RenderFidelity` is reported by the audit but is not mutated at runtime because Roblox rejects that write during play. Terrain, physics ownership, replication, gameplay scripts, and network state are intentionally observed rather than globally mutated. These areas need experience-specific authoring and must not be changed safely by a universal client framework.

## Configuration

Set attributes on `ReplicatedStorage.UniversalPerformanceEngine`:

- `Mode`: `Monitor` (default), `Adaptive`, or `Off`
- `Profile`: `Auto` (default), `Fidelity`, `Balanced`, or `Performance`
- `TargetFPS`: adaptive target, clamped to 24–144
- `BudgetMs`: maximum UPE work budget, clamped to 0.15–2 ms
- `MaxManagedEffects`: registry capacity
- `StudioPanel`: show the developer panel in Studio
- `PlayerPanel`: show the panel outside Studio
- `AutoAudit`: start the bounded audit automatically

Press F8 to open the profiler panel. It reports FPS percentiles, render counters where available, UPE work time, active systems, device input, audit progress, benchmark output, and JSON export text.

## Rojo workflow

The `src` tree is authoritative. Start the server from the project root and connect the Rojo Studio plugin to the same port:

```bash
rojo serve default.project.json
```

If the default port is occupied, choose another port explicitly and connect Studio to it:

```bash
rojo serve default.project.json --port 34873
```

Build a standalone place when needed:

```bash
rojo build default.project.json -o "Universal Performance Engine.rbxlx"
```

## Tests and benchmarks

The built-in deterministic suite is under `ServerStorage.UnitTest`. `ServerScriptService.UnitTestRunner` is disabled by default. In a Studio play session, run:

```lua
return require(game.ServerStorage.UnitTest.RunUnitTest)(nil, 5)
```

The Studio profiler panel can run the controlled particle A/B benchmark. The benchmark reports per-window FPS, P50/P95/P99 frame time, CPU/GPU counters where available, draw calls, triangles, memory, emission rate, and active emitter count. Compare results on the target device and with the same camera and scene conditions.

## Verified baseline

On the connected Studio client on 2026-12-17, the existing suite passed 26/26 before this refactor and the expanded suite passes 30/30 afterward. The pre-refactor 48-emitter, four-window cohort benchmark measured approximately 51 → 27 draw calls and 36.8k → 14.8k triangles. The post-refactor rerun measured 51 → 27 draw calls and 24.7k → 14.7k triangles, with FPS near 60 in both variants. These are Studio-client measurements for the supplied fixture, not universal hardware claims.

## Limitations and production assessment

UPE cannot access arbitrary GPU pipeline controls, native draw-call batching, custom renderer passes, or reliable hardware-wide GPU telemetry. SceneAnalysisService and Stats counters may be unavailable or view-dependent, so UPE reports unavailable values instead of fabricating them. MicroProfiler analysis must be performed with Studio's LibMP workflow when a fine-grained engine breakdown is required.

The framework is production-oriented for opt-in decorative effects and reversible client-side quality scaling. It is not a drop-in replacement for experience-specific terrain streaming, physics scheduling, asset packaging, server replication design, or authored LOD content. Validate every profile on representative devices before enabling Adaptive mode in a shipped experience.
