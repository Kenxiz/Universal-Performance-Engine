# Universal Performance Engine (UPE)
Universal Performance Engine (UPE) is a Roblox graphics and optimization framework designed to improve rendering efficiency, reduce unnecessary resource usage, and give developers more control over their game's appearance.

UPE includes automatic object discovery, adaptive optimization, five graphics profiles, scene analysis, and a built-in performance dashboard. It's designed to work with existing experiences without requiring developers to rewrite their scripts or manually configure every object.

**Version:** 3.2.0  
**Developer:** 21_v0id  
**Language:** Luau

## Features
- **Automatic Discovery:** Finds supported objects in Workspace, including objects added during gameplay, without requiring tags.
- **Adaptive Optimization:** Adjusts eligible decorative particle effects based on performance settings and object classification.
- **Graphics Engine:** Five profiles with configurable lighting, shadows, atmosphere, clouds, and post-processing.
- **Performance Monitoring:** Tracks FPS, frame times, memory usage, rendering statistics, and UPE's own processing overhead.
- **Scene Analysis:** Inspects Parts, MeshParts, Terrain, Unions, and other supported instances for potential optimization opportunities.
- **Workload Management:** Uses spatial indexing, incremental discovery, and scheduling to manage supported objects efficiently.
- **Developer Dashboard:** Built-in F8 interface for graphics controls, optimization settings, benchmarking, and diagnostics.
- **Safe Integration:** Supports exclusions, reversible changes, and external property-write detection to avoid interfering with existing systems.
- **Studio Tools:** Includes an editor workflow for analyzing models, reviewing native LOD opportunities, and applying approved changes.

## Installation
1. Download UPE from the [Roblox Creator Store](https://create.roblox.com/store/asset/114902254857808).
2. Move `UniversalPerformanceEngine` into `ReplicatedStorage`.
3. Move `UPEBootstrap` into `StarterPlayer > StarterPlayerScripts`.
4. Move `UPEDashboard` into `StarterGui`.
5. Move `StudioWorkflow` into `ServerStorage`.
6. Start a play session.

UPE starts in Monitor mode, which analyzes your experience without modifying existing objects.

The `StudioWorkflow` ModuleScript provides additional editor tools. It's not required for normal client optimization, but is included for developers who want to review and apply supported Studio-side improvements.

**Note:** The Creator Store model may not contain the latest development changes. The current source code is available on GitHub and can be synchronized using Rojo.

## Configuration
Select `ReplicatedStorage > UniversalPerformanceEngine` and configure its attributes.

| Attribute | Description |
|---|---|
| `Mode` | `Monitor`, `Automatic`, `Advanced`, or `Off`. Legacy `Adaptive` maps to `Automatic`. |
| `Profile` | `Auto`, `Fidelity`, `Balanced`, or `Performance` |
| `GraphicsEnabled` | Enables graphics enhancements; disabled by default |
| `GraphicsProfile` | `Performance`, `Balanced`, `Realistic`, `Cinematic`, or `Ultra` |
| `TargetFPS` | Target FPS, between 24 and 144 |
| `BudgetMs` | UPE processing budget, between 0.15 and 2 ms |
| `AutoAudit` | Enables automatic scene analysis |
| `StudioPanel` | Controls dashboard availability in Studio |
| `PlayerPanel` | Controls dashboard availability outside Studio |

### Optimization Modes
- **Monitor:** Discovers and analyzes supported objects without changing them.
- **Automatic:** Optimizes eligible decorative particle effects without requiring manual tags.
- **Advanced:** Uses the automatic optimization system alongside existing explicit tags. Additional optimization categories are planned.
- **Off:** Stops active discovery and restores compatible properties previously modified by UPE.

To exclude an object, set its `UPE_Exclude` attribute to `true` or apply the `UPE_Exclude` tag. Exclusions can also be applied to ancestors.

The existing `UPE_AdaptiveEffect` tag remains supported for developers who want to explicitly manage eligible objects.

When using `Auto`, UPE may select Fidelity if your experience already has enough performance headroom. In that case, the engine may leave objects unchanged rather than applying unnecessary optimizations.

## Graphics Engine
UPE includes five graphics profiles:

| Profile | Purpose |
|---|---|
| Performance | Prioritizes rendering efficiency |
| Balanced | Balances visual quality and performance |
| Realistic | Improves lighting and environmental appearance |
| Cinematic | Adds film-style atmosphere and post-processing |
| Ultra | Prioritizes supported visual quality settings |

Graphics enhancements are disabled by default and can be enabled through configuration or the F8 dashboard.

Supported adjustments include lighting, shadow softness, atmosphere, clouds, bloom, color correction, depth of field, and optional material tinting.

Material tinting requires the `UPE_RealisticMaterial` tag and a `UPE_ColorTint` Color3 attribute. Existing PBR textures are preserved.

Graphics enhancements are separate from automatic optimization, allowing developers to enable one without enabling the other.

## Supported Optimizations
| Instance | Optimization |
|---|---|
| ParticleEmitter | Automatic emission-rate scaling for eligible decorative effects |
| Light | Opt-in shadow management |
| Beam / Trail | Opt-in quality-based visibility |
| PostEffect | Opt-in quality-based enable/disable |
| Decal / Texture | Opt-in transparency adjustments |
| Model | Supported LOD adjustments |

UPE automatically discovers supported objects, but that doesn't mean every discovered object is automatically modified.

Automatic optimization currently focuses on particle effects attached to clearly noninteractive, static objects. Moving, interactive, scripted, and uncertain objects are excluded from untagged changes.

Terrain, MeshParts, Unions, materials, and streaming settings are included in scene analysis, but geometry and gameplay-critical systems aren't automatically modified.

The discovery system also supports objects created or destroyed during gameplay, including objects entering or leaving the currently loaded area when StreamingEnabled is active.

All supported automatic changes are designed to be reversible. UPE also tracks external property changes to reduce conflicts with other scripts.

## Developer Dashboard
Press **F8** during a play session to open the dashboard.

The interface includes five sections:

- **Overview:** FPS, frame times, memory usage, and engine status.
- **Graphics:** Graphics profiles and visual settings.
- **Optimization:** Optimization modes, managed effects, and performance configuration.
- **Diagnostics:** Scene analysis, benchmarks, and reporting.
- **Settings:** General configuration and dashboard preferences.

The dashboard supports dragging, resizing, minimizing, and restoring.

It also reports discovered objects, eligible candidates, active optimizations, exclusions, uncertain classifications, failures, and UPE processing time.

The dashboard is built using editable Roblox Studio GUI instances, so developers can customize its appearance without rewriting a runtime interface generator.

## Studio Optimization Workflow
UPE includes a separate Studio-side workflow for reviewing native model LOD opportunities.

The workflow is provided through the `StudioWorkflow` ModuleScript located in `ServerStorage`.

In Roblox Studio Edit mode, access it through the Command Bar or a local plugin:

```luau
local studioWorkflow = require(game.ServerStorage.StudioWorkflow)
local report = studioWorkflow.analyze()
```

The workflow supports:

- `analyze()` to inspect the place and identify potential optimization candidates.
- `apply(report, approvedPaths)` to apply approved changes.
- `rollback()` to restore compatible changes made during the current editor session.

For example, to approve a specific model:

```luau
local approvedPaths = {
    ["Workspace.Scenery"] = true,
}

studioWorkflow.apply(report, approvedPaths)
```

The workflow only attempts supported native SLIM changes on eligible static models when instance streaming is enabled.

Save a backup of your place before applying changes. Rollback information is limited to the current editor session, and native SLIM availability depends on Roblox's supported environment and configuration.

This is an editor workflow rather than a standalone Studio plugin.

## Performance Results
The following results come from an earlier controlled 48-emitter benchmark in Roblox Studio.

| Metric | Before | After |
|---|---:|---:|
| Draw calls | 51 | 27 |
| Triangles | 33,600 | 14,800 |
| FPS | ~59.9 | ~59.9 |

The benchmark recorded approximately **47% fewer draw calls and 56% fewer triangles**.

One thing worth mentioning is that I forgot to change my FPS cap from 60 during these tests. I also have a fairly capable PC, so the benchmark wasn't necessarily pushing my hardware very hard.

Because of that, these results don't establish an exact FPS increase. The rendering reductions were measurable in that test, but actual performance improvements still need more testing.

### v3.2.0 Validation
- 43/43 regression and classification tests passed.
- 0 Selene errors or warnings.
- Successful Rojo build and synchronization.
- Automatic discovery and reversible optimization verified.
- Dynamic object creation, destruction, and external property changes tested.
- Eight different synthetic environment types tested in Roblox Studio.
- Repeated A/B/A benchmarks performed with warmup and performance monitoring.
- Graphics and optimization controls verified through the dashboard.
- Studio-side model LOD analysis, approved changes, and rollback tested.

Automatic optimization correctly leaves effects unchanged when the Auto profile selects Fidelity and there is sufficient performance headroom.

Explicit Performance mode was verified to optimize all 24 eligible benchmark emitters, reducing the tested emission rate from 175 to 61.25.

The repeated environment tests did not establish a consistent FPS improvement. Some measurements varied significantly between benchmark runs, so those results were considered inconclusive rather than successful performance gains.

## Development
UPE is developed in Luau using VS Code, Rojo, and Roblox Studio.

The source project includes automated tests, coding standards, and development tools. Runtime code follows the formatting rules in `CODE_STYLE.md`.

The repository also contains the dashboard asset and Studio workflow source for developers working directly with UPE.

## Limitations
UPE isn't a replacement for proper asset optimization, efficient gameplay scripts, physics management, or server-side networking.

Automatic optimization currently supports a limited set of safe decorative changes. Other instance types may be analyzed or require explicit configuration rather than being automatically optimized.

The graphics engine uses Roblox's supported rendering features and doesn't provide custom shaders, hardware ray tracing, or direct GPU pipeline modifications.

Mobile hardware and live multiplayer environments have not yet been fully tested. Most validation has been performed using synthetic Roblox Studio environments.

UPE is still being developed toward broader compatibility. Performance improvements will depend on the experience, hardware, and which features are enabled.

I haven't fully verified how well UPE will perform as a universal system across different experiences yet. Feedback, bug reports, and performance results are appreciated because they'll help improve compatibility and make UPE more universal over time.

## Links
[Roblox Creator Store](https://create.roblox.com/store/asset/114902254857808)

[GitHub Repository](https://github.com/Kenxiz/Universal-Performance-Engine)

## Credits
**Developed and maintained solely by 21_v0id.**

UPE is an independent project and is not affiliated with Roblox Corporation.