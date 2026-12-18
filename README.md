# Universal Performance Engine (UPE)

Universal Performance Engine (UPE) is a Roblox graphics and performance framework designed to improve rendering efficiency, reduce unnecessary resource usage, and enhance visual quality across different experiences.

UPE combines adaptive optimization, configurable graphics presets, scene analysis, and real-time performance monitoring. It supports existing environments built with Parts, MeshParts, Terrain, and other Roblox instances without requiring major changes to gameplay systems.

**Version:** 3.0.0  
**Developer:** 21_v0id  
**Platform:** Roblox

## Features

- **Adaptive Optimization:** Adjusts supported effects based on distance, visibility, and performance budgets.
- **Graphics Engine:** Five visual presets with lighting, atmospheric effects, shadows, and post-processing.
- **Performance Monitoring:** Tracks FPS, frame times, rendering statistics, memory usage, and engine overhead.
- **Scene Analysis:** Inspects environments to identify rendering complexity and potential performance issues.
- **Intelligent Scheduling:** Uses spatial indexing and workload management to reduce unnecessary processing.
- **Developer Dashboard:** Built-in F8 interface for graphics settings, benchmarking, and performance diagnostics.
- **Safe Integration:** Uses opt-in tags and reversible changes to preserve existing gameplay and authored properties.

## Installation

1. Download the UPE model (`.rbxm`) and import it into Roblox Studio.
2. Move the included `UniversalPerformanceEngine` folder into `ReplicatedStorage`.
3. Move `UPEBootstrap` into `StarterPlayer > StarterPlayerScripts`.
4. Start a play session to initialize UPE.

UPE starts in Monitor mode, allowing developers to inspect performance without automatically changing their experience.

## Configuration

Select `ReplicatedStorage > UniversalPerformanceEngine` and configure its attributes.

| Attribute | Default | Description |
|---|---|---|
| `Mode` | `Monitor` | `Monitor`, `Adaptive`, or `Off` |
| `Profile` | `Auto` | `Auto`, `Fidelity`, `Balanced`, or `Performance` |
| `GraphicsEnabled` | `false` | Enables graphics enhancements |
| `GraphicsProfile` | `Balanced` | Selects the graphics preset |
| `TargetFPS` | Configurable | Target frame rate (24–144) |
| `BudgetMs` | Configurable | Maximum UPE processing budget (0.15–2 ms) |
| `AutoAudit` | Configurable | Automatically analyzes the environment |

Adaptive optimization applies only to supported instances tagged `UPE_AdaptiveEffect`.

## Graphics Engine

UPE provides five graphics profiles:

| Profile | Description |
|---|---|
| Performance | Prioritizes frame rate and rendering efficiency |
| Balanced | Balances visual quality and performance |
| Realistic | Enhances lighting, atmosphere, and environmental appearance |
| Cinematic | Uses film-style color grading, depth of field, and atmospheric effects |
| Ultra | Prioritizes the highest supported visual quality |

Graphics enhancements are disabled by default and must be enabled through `GraphicsEnabled` or the developer dashboard.

Supported enhancements include lighting adjustments, shadows, atmosphere, clouds, bloom, color correction, depth of field, and optional material tinting.

For material adjustments, apply the `UPE_RealisticMaterial` tag and configure the `UPE_ColorTint` Color3 attribute.

## Supported Optimizations

| Instance | Optimization |
|---|---|
| ParticleEmitter | Adaptive emission rates |
| Light | Shadow management |
| Beam / Trail | Quality-based visibility |
| PostEffect | Quality-based enable/disable |
| Decal / Texture | Adaptive transparency |
| Model | Supported mesh LOD adjustments |

Terrain, MeshParts, Unions, and other environment components are also included in scene analysis.

UPE does not automatically modify terrain geometry, gameplay scripts, physics ownership, or network replication.

## Developer Dashboard

Press **F8** during a play session to access the UPE dashboard.

The interface includes performance monitoring, graphics profile controls, active optimization statistics, scene analysis, benchmarks, and diagnostic reporting.

Available measurements depend on Roblox's profiling capabilities and the current environment.

## Performance

Results from controlled Roblox Studio testing on December 18, 2026:

| Metric | Before | After |
|---|---:|---:|
| Draw calls | 51 | 27 |
| Triangles | 33,600 | 14,800 |
| FPS | ~59.9 | ~59.9 |

The test used 48 particle emitters and recorded approximately **47% fewer draw calls** and **56% fewer triangles**.

Additional validation:
- 35/35 automated tests passed.
- 0 Selene errors or warnings.
- Successful graphics enable/disable and property restoration.
- Valid MicroProfiler capture.

Results vary by experience, device, and scene complexity. Mobile and live multiplayer performance have not yet been verified.

## Compatibility

UPE uses supported Roblox APIs and is designed to work alongside existing systems. Optimization and graphics adjustments are configurable, with Monitor mode enabled by default.

The graphics engine does not implement custom shaders, hardware ray tracing, or direct GPU rendering modifications. Visual quality also depends on the materials, textures, and geometry already present in an experience.

## Credits

**Developed and maintained solely by 21_v0id.**

Universal Performance Engine is an independent Roblox development project and is not affiliated with Roblox Corporation.