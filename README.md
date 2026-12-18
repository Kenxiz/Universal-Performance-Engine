# Universal Performance Engine (UPE)
Universal Performance Engine (UPE) is a Roblox graphics and optimization framework designed to improve rendering efficiency, reduce unnecessary resource usage, and give developers more control over their game's appearance.

UPE includes adaptive optimization, five graphics profiles, scene analysis, and a built-in performance dashboard. It works alongside existing Roblox experiences without requiring major changes to gameplay systems.

**Version:** 3.1.0  
**Developer:** 21_v0id  
**Language:** Luau

## Features
- **Adaptive Optimization:** Adjusts supported effects based on distance, visibility, and performance budgets.
- **Graphics Engine:** Five profiles with configurable lighting, shadows, atmosphere, clouds, and post-processing.
- **Performance Monitoring:** Tracks FPS, frame times, memory usage, and available rendering statistics.
- **Scene Analysis:** Inspects environments for rendering complexity and potential optimization opportunities.
- **Workload Management:** Uses spatial indexing and scheduling to manage supported effects efficiently.
- **Developer Dashboard:** A pre-built, editable Studio interface with graphics controls, benchmarking, diagnostics, and settings.
- **Safe Integration:** Uses opt-in tags and reversible changes to help preserve existing systems.

## Installation
1. Download the UPE model from the [Creator Store](https://create.roblox.com/store/asset/114902254857808).
2. Place `UniversalPerformanceEngine` inside `ReplicatedStorage`.
3. Place `UPEBootstrap` inside `StarterPlayer > StarterPlayerScripts`.
4. For v3.1.0, place `UPEDashboard` inside `StarterGui`.
5. Start a play session.

UPE starts in Monitor mode and will not automatically modify your existing effects.

**Note:** The v3.1.0 model package is pending an update. The current source, including the dashboard asset, is available on GitHub.

## Configuration
Select `ReplicatedStorage > UniversalPerformanceEngine` and configure its attributes.

| Attribute | Description |
|---|---|
| `Mode` | `Monitor`, `Adaptive`, or `Off` |
| `Profile` | `Auto`, `Fidelity`, `Balanced`, or `Performance` |
| `GraphicsEnabled` | Enables graphics enhancements; disabled by default |
| `GraphicsProfile` | `Performance`, `Balanced`, `Realistic`, `Cinematic`, or `Ultra` |
| `TargetFPS` | Target FPS, between 24 and 144 |
| `BudgetMs` | Processing budget, between 0.15 and 2 ms |
| `AutoAudit` | Enables automatic scene analysis |
| `StudioPanel` | Controls dashboard availability in Studio |
| `PlayerPanel` | Controls dashboard availability outside Studio |

To enable adaptive optimization, set `Mode` to `Adaptive` and apply the `UPE_AdaptiveEffect` tag to supported objects.

## Graphics Engine
UPE includes five graphics profiles:

| Profile | Purpose |
|---|---|
| Performance | Prioritizes rendering efficiency |
| Balanced | Balances visuals and performance |
| Realistic | Improves lighting and environmental appearance |
| Cinematic | Adds film-style atmosphere and post-processing |
| Ultra | Prioritizes supported visual quality settings |

Graphics enhancements are disabled by default and can be enabled through configuration or the developer dashboard.

Supported features include lighting adjustments, shadow softness, atmosphere, clouds, bloom, color correction, depth of field, and optional tagged material tinting.

## Supported Optimizations
| Instance | Optimization |
|---|---|
| ParticleEmitter | Adaptive emission rate |
| Light | Shadow management |
| Beam / Trail | Quality-based visibility |
| PostEffect | Quality-based enable/disable |
| Decal / Texture | Transparency adjustments |
| Model | Supported LOD adjustments |

Terrain, MeshParts, Unions, and additional environment components are included in scene analysis.

UPE does not automatically modify terrain geometry, gameplay scripts, physics ownership, or networking.

## Developer Dashboard
Press **F8** during a play session to open the dashboard.

The interface includes five sections:

- **Overview:** Performance statistics and engine status.
- **Graphics:** Graphics profiles and visual settings.
- **Optimization:** Adaptive optimization and performance configuration.
- **Diagnostics:** Scene analysis, benchmarks, and reporting.
- **Settings:** General engine and dashboard settings.

The dashboard supports dragging, resizing, minimizing, and restoring.

## Performance Results
Results from a controlled 48-emitter benchmark in Roblox Studio:

| Metric | Before | After |
|---|---:|---:|
| Draw calls | 51 | 27 |
| Triangles | 33,600 | 14,800 |
| FPS | ~59.9 | ~59.9 |

The benchmark recorded approximately 47% fewer draw calls and 56% fewer triangles. FPS remained effectively unchanged.

These measurements come from the v3.0.0 test environment and are not new v3.1.0 performance results.

### Validation
- 35/35 regression tests passed.
- 0 Selene errors or warnings.
- Successful Rojo build and synchronization.
- Pre-built dashboard verified in Studio Edit mode.
- Dashboard navigation and controls verified.

Results may vary depending on the experience and hardware.

## Development
The source code is maintained through VS Code and Rojo.

## Limitations
UPE does not replace experience-specific asset optimization, server performance management, or physics and networking improvements.

The graphics engine uses Roblox's supported rendering features and cannot provide custom shaders, hardware ray tracing, or direct GPU pipeline control.

Mobile and live multiplayer performance still require separate validation.

## Links
[Roblox Creator Store](https://create.roblox.com/store/asset/114902254857808)
[GitHub Repository](https://github.com/Kenxiz/Universal-Performance-Engine)

## Credits

**Developed and maintained solely by 21_v0id.**

UPE is an independent project and is not affiliated with Roblox Corporation.