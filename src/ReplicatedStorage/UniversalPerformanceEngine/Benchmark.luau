local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Audit = require(script.Parent.Audit)
local Config = require(script.Parent.Config)

local Benchmark = {}
local running = false

local function createStress(container, count, cohort)
    local focus = Vector3.new(0, 320, 0)

    for i = 1, count do
        local x = ((i - 1) % 12 - 5.5) * 4
        local row = math.floor((i - 1) / 12)
        local z = (row % 10 - 4.5) * 4
        local part = Instance.new("Part")
        part.Name = "EmitterHost"
        part.Size = Vector3.one * 0.25
        part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
        part.Transparency = 1
        part.Position = focus + Vector3.new(x, 3 + math.floor(row / 10) * 4, z)
        local emitter = Instance.new("ParticleEmitter")
        emitter.Name = "DecorativeSparks"
        emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
        emitter.Rate = 175
        emitter.Lifetime = NumberRange.new(1.25)
        emitter.Size = NumberSequence.new(1.5)
        emitter.Speed = NumberRange.new(1, 4)
        emitter.SpreadAngle = Vector2.new(180, 180)
        emitter:SetAttribute("UPE_Static", true)
        if cohort then
            emitter:SetAttribute("UPE_DensitySlot", i - 1)
        end

        CollectionService:AddTag(emitter, Config.Tag)
        emitter.Parent = part
        part.Parent = container
        if i % 40 == 0 then
            RunService.Heartbeat:Wait()
        end
    end

    return CFrame.lookAt(focus + Vector3.new(0, 14, 52), focus + Vector3.new(0, 4, 0))
end

function Benchmark.openProfilerFixture(controller, options)
    assert(RunService:IsStudio() and RunService:IsClient(), "Profiler fixture requires a Studio client")
    assert(not running, "Benchmark or profiler fixture already running")
    options = options or {}
    local camera = assert(workspace.CurrentCamera, "No current camera")
    local savedType, savedCFrame, savedFocus = camera.CameraType, camera.CFrame, camera.Focus
    local savedMode, savedProfile = controller:GetSettings()
    local container = Instance.new("Folder")
    container.Name = "PerformanceProfilerFixture"
    container.Parent = workspace
    running = true
    local function close()
        container:Destroy()
        camera.CFrame, camera.Focus, camera.CameraType = savedCFrame, savedFocus, savedType
        controller:SetProfile(savedProfile)
        controller:SetMode(savedMode)
        running = false
    end

    local ok, detail = pcall(function()
        controller:SetMode("Off")
        controller:SetProfile("Performance")
        local count = math.floor(Config.number(options.emitters, 144, 24, 240) / 4) * 4
        local view = createStress(container, count, options.strategy ~= "Rate")
        camera.CameraType, camera.CFrame, camera.Focus = Enum.CameraType.Scriptable, view, CFrame.new(0, 320, 0)
    end)

    if not ok then
        close()
        error(detail)
    end

    return close
end

local function sample(duration, camera)
    local expected = camera.CFrame
    local frames = table.create(math.ceil(duration * 65))
    local elapsed, wall = 0, os.clock()
    local statsCount, gpu, cpu, draws, triangles, memory = 0, 0, 0, 0, 0, 0
    local gpuCount, cpuCount, nextStats = 0, 0, 0

    while elapsed < duration and #frames < 3000 and os.clock() - wall < duration + 8 do
        assert(workspace.CurrentCamera == camera, "CurrentCamera changed during benchmark")
        assert(camera.CameraType == Enum.CameraType.Scriptable and camera.CFrame == expected, "Benchmark camera was moved")
        local dt = RunService.PreRender:Wait()

        if dt > 0 and dt == dt and dt ~= math.huge then
            elapsed += dt
            frames[#frames + 1] = dt * 1000
        end

        if elapsed >= nextStats then
            nextStats = elapsed + 0.5
            local stats = Audit.readStats()
            statsCount += 1
            draws += stats.drawCalls or 0
            triangles += stats.triangles or 0
            memory += stats.memoryMb or 0
            if stats.gpuMs and stats.gpuMs > 0 then
                gpu += stats.gpuMs
                gpuCount += 1
            end

            if stats.cpuMs and stats.cpuMs > 0 then
                cpu += stats.cpuMs
                cpuCount += 1
            end
        end
    end

    assert(#frames >= 10 and statsCount > 0, "Insufficient frames")
    table.sort(frames)
    local count = #frames

    return {
        seconds = elapsed,
        count = count,
        fps = count / elapsed,
        meanMs = elapsed * 1000 / count,
        p50 = frames[math.ceil(count * 0.50)],
        p95 = frames[math.ceil(count * 0.95)],
        p99 = frames[math.ceil(count * 0.99)],
        gpuMs = if gpuCount > 0 then gpu / gpuCount else nil,
        cpuMs = if cpuCount > 0 then cpu / cpuCount else nil,
        drawCalls = draws / statsCount,
        triangles = triangles / statsCount,
        memoryMb = memory / statsCount,
    }
end

local function summarize(windows, name)
    local totals, counts = {}, {}

    for _, window in windows do
        if window.variant == name then
            for metric, value in window.metrics do
                if type(value) == "number" then
                    totals[metric] = (totals[metric] or 0) + value
                    counts[metric] = (counts[metric] or 0) + 1
                end
            end
        end
    end

    for metric, total in totals do
        totals[metric] = total / counts[metric]
    end

    return totals
end

local function settle(controller)
    local started = os.clock()

    repeat
        task.wait(0.1)
    until (not controller.registry.initial and controller.registry.head > controller.registry.tail) or os.clock() - started >= 6

    task.wait(1.5)
end

function Benchmark.run(controller, options, progress)
    assert(RunService:IsStudio() and RunService:IsClient(), "Benchmarks require a Studio client")
    assert(not running, "Benchmark already in progress")
    options = options or {}
    local camera = assert(workspace.CurrentCamera, "No current camera")
    local savedType, savedCFrame, savedFocus = camera.CameraType, camera.CFrame, camera.Focus
    local savedMode, savedProfile = controller:GetSettings()
    local count = math.floor(Config.number(options.emitters, 144, 24, 240) / 4) * 4
    local cohort = options.strategy ~= "Rate"
    local duration = Config.number(options.seconds, 4, 2, 12)
    local scenario = if options.scenario == "Idle" then "Idle" else "Particles"
    local route = if options.order == "BAAB" then { "Optimized", "Baseline", "Baseline", "Optimized" } else { "Baseline", "Optimized", "Optimized", "Baseline" }
    local container = Instance.new("Folder")
    container.Name = "PerformanceBenchmarkFixture"
    running = true
    local success, result = xpcall(function()
        controller:SetMode("Off")
        local view, focus

        if scenario == "Particles" then
            container.Parent = workspace
            view = createStress(container, count, cohort)
            focus = CFrame.new(0, 320, 0)
        else
            view = CFrame.lookAt(Vector3.new(0, 18, 48), Vector3.new(0, 2, 0))
            focus = CFrame.new(0, 2, 0)
        end

        camera.CameraType, camera.CFrame, camera.Focus = Enum.CameraType.Scriptable, view, focus
        controller:SetProfile(Config.preference(options.profile))
        local windows = {}

        for i, variant in route do
            if progress then
                progress(i, #route, variant)
            end

            local mode = if variant == "Optimized" then (if scenario == "Idle" then "Monitor" else "Adaptive") else "Off"
            controller:SetMode(mode)
            if mode == "Off" then
                task.wait(1.5)
            else
                settle(controller)
            end
            local metrics = sample(duration, camera)
            local snapshot = controller:GetSnapshot()
            metrics.controllerMs, metrics.peakControllerMs, metrics.optimized, metrics.profile = snapshot.workMs, snapshot.peakWorkMs, snapshot.optimized, snapshot.profile
            local totalRate, fixtureCount, activeEmitters = 0, 0, 0

            for _, host in container:GetChildren() do
                local emitter = host:FindFirstChildOfClass("ParticleEmitter")

                if emitter then
                    totalRate += emitter.Rate
                    fixtureCount += 1
                    if emitter.Rate > 0 then
                        activeEmitters += 1
                    end
                end
            end

            if fixtureCount > 0 then
                metrics.emissionRate = totalRate
                metrics.activeEmitters = activeEmitters
                local selectedProfile = Config.Profiles[snapshot.profile] or Config.Profiles.Fidelity
                local expectedRate = if variant == "Optimized" then 175 * selectedProfile.rate else 175
                local expectedActive = if cohort and variant == "Optimized" then count / 4 * math.min(selectedProfile.cohort, 4) else count
                assert(fixtureCount == count and math.abs(totalRate / count - expectedRate) < 0.01, ("%s window %d expected %d emitters at %.2f/s, observed %d at %.2f/s"):format(variant, i, count, expectedRate, fixtureCount, totalRate / math.max(fixtureCount, 1)))
                assert(activeEmitters == expectedActive, "Emitter cohort did not reach the expected density")
            end

            table.insert(windows, {
                variant = variant,
                metrics = metrics,
            })
        end

        return {
            scenario = scenario,
            emitters = if scenario == "Particles" then count else 0,
            duration = duration,
            profile = Config.preference(options.profile),
            strategy = if scenario == "Particles" then (if cohort then "Cohort" else "Rate") else nil,
            viewport = {
                width = camera.ViewportSize.X,
                height = camera.ViewportSize.Y,
            },
            windows = windows,
            baseline = summarize(windows, "Baseline"),
            optimized = summarize(windows, "Optimized"),
        }
    end, debug.traceback)
    container:Destroy()
    camera.CFrame, camera.Focus, camera.CameraType = savedCFrame, savedFocus, savedType
    controller:SetProfile(savedProfile)
    controller:SetMode(savedMode)
    running = false
    if not success then
        error(result)
    end

    return result
end

return Benchmark
