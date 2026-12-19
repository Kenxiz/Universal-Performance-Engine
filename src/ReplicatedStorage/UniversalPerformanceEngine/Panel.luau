local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Panel = {}

local colors = {
    sidebar = Color3.fromRGB(23, 26, 30),
    selected = Color3.fromRGB(53, 61, 70),
    text = Color3.fromRGB(228, 232, 237),
    secondary = Color3.fromRGB(166, 174, 184),
}

local function fmt(value, decimals)
    return if value == nil then "Unavailable" else string.format("%." .. decimals .. "f", value)
end

local function child(parent, name)
    return parent:WaitForChild(name)
end

function Panel.mount(playerGui, controller, diagnostics)
    local gui = child(playerGui, "UPEDashboard")
    local frame = child(gui, "Main")
    local header = child(frame, "Header")
    local navigation = child(frame, "Navigation")
    local content = child(frame, "Content")
    local resizeHandle = child(frame, "ResizeHandle")
    local toggle = child(gui, "Toggle")
    local minimize = child(header, "Minimize")
    local close = child(header, "Close")
    local sections = {
        Overview = child(content, "Overview"),
        Graphics = child(content, "Graphics"),
        Optimization = child(content, "Optimization"),
        Diagnostics = child(content, "Diagnostics"),
        Settings = child(content, "Settings"),
    }
    local tabs = {
        Overview = child(navigation, "Overview"),
        Graphics = child(navigation, "Graphics"),
        Optimization = child(navigation, "Optimization"),
        Diagnostics = child(navigation, "Diagnostics"),
        Settings = child(navigation, "Settings"),
    }
    local overviewState = child(sections.Overview, "Status")
    local overviewMetrics = child(sections.Overview, "Metrics")
    local overviewEngine = child(sections.Overview, "Engine")
    local graphicsToggle = child(sections.Graphics, "GraphicsToggle")
    local graphicsProfile = child(sections.Graphics, "GraphicsProfile")
    local graphicsState = child(sections.Graphics, "GraphicsState")
    local optimizationMode = child(sections.Optimization, "OptimizationMode")
    local optimizationProfile = child(sections.Optimization, "OptimizationProfile")
    local optimizationState = child(sections.Optimization, "OptimizationState")
    local diagnosticsSection = sections.Diagnostics
    local auditButton = child(diagnosticsSection, "RunAudit")
    local benchmarkButton = child(diagnosticsSection, "RunBenchmark")
    local exportButton = child(diagnosticsSection, "Export")
    local diagnosticOutput = child(diagnosticsSection, "DiagnosticOutput")
    local settingsState = child(sections.Settings, "SettingsState")
    local restoreButton = child(sections.Settings, "RestoreWindow")
    local settingsNote = child(sections.Settings, "SettingsNote")

    local activeTab = "Overview"
    local minimized = false
    local expandedSize = frame.Size
    local diagnosticView = "None"
    local lastReport, lastResult
    local connections = {}

    local function show(open)
        gui.Enabled = true
        frame.Visible = open
        toggle.Visible = not open
    end

    local function setMinimized(value)
        minimized = value
        frame.Size = if minimized then UDim2.fromOffset(frame.AbsoluteSize.X, 44) else expandedSize
        navigation.Visible = not minimized
        content.Visible = not minimized
        resizeHandle.Visible = not minimized
        minimize.Text = if minimized then "+" else "—"
    end

    local function selectTab(name)
        activeTab = name
        for sectionName, section in sections do
            section.Visible = sectionName == name
        end

        for tabName, tab in tabs do
            tab.BackgroundColor3 = if tabName == name then colors.selected else colors.sidebar
            tab.TextColor3 = if tabName == name then colors.text else colors.secondary
        end
    end

    local function updateDrag(input, dragStart, startPosition)
        if not dragStart or not startPosition then
            return
        end

        local delta = input.Position - dragStart

        frame.Position = UDim2.new(startPosition.X.Scale, startPosition.X.Offset + delta.X, startPosition.Y.Scale, startPosition.Y.Offset + delta.Y)
    end

    local function updateResize(input, resizeStart, startSize)
        if not resizeStart or not startSize then
            return
        end

        local delta = input.Position - resizeStart
        local width = math.clamp(startSize.X.Offset + delta.X, 520, 780)
        local height = math.clamp(startSize.Y.Offset + delta.Y, 340, 560)

        expandedSize = UDim2.fromOffset(width, height)
        frame.Size = expandedSize
    end

    gui.Enabled = true
    toggle.Visible = true
    selectTab(activeTab)

    toggle.Activated:Connect(function()
        show(true)
    end)

    close.Activated:Connect(function()
        show(false)
    end)

    close.MouseButton1Click:Connect(function()
        show(false)
    end)

    minimize.Activated:Connect(function()
        setMinimized(not minimized)
    end)

    restoreButton.Activated:Connect(function()
        frame.Position = UDim2.fromScale(0.5, 0.5)
        expandedSize = UDim2.fromOffset(650, 450)
        if not minimized then
            frame.Size = expandedSize
        end

        settingsNote.Text = "Window restored to the default position and size. F8 remains the global show/hide shortcut."
    end)

    for name, tab in tabs do
        tab.Activated:Connect(function()
            selectTab(name)
        end)
    end

    graphicsToggle.Activated:Connect(function()
        controller:SetGraphicsEnabled(not controller:GetGraphicsSnapshot().enabled)
    end)

    graphicsProfile.Activated:Connect(function()
        local snapshot = controller:GetGraphicsSnapshot()
        local profiles = { "Performance", "Balanced", "Realistic", "Cinematic", "Ultra" }
        local index = table.find(profiles, snapshot.profile) or 2

        controller:SetGraphicsProfile(profiles[index % #profiles + 1])
    end)

    optimizationMode.Activated:Connect(function()
        local modes = { Off = "Monitor", Monitor = "Automatic", Automatic = "Advanced", Advanced = "Off" }

        controller:SetMode(modes[controller:GetSnapshot().mode] or "Monitor")
    end)

    optimizationProfile.Activated:Connect(function()
        local preferences = { Auto = "Fidelity", Fidelity = "Balanced", Balanced = "Performance", Performance = "Auto" }

        controller:SetProfile(preferences[controller:GetSnapshot().preference] or "Auto")
    end)

    if diagnostics then
        auditButton.Activated:Connect(function()
            diagnosticView, lastReport = "Audit", nil
            diagnosticOutput.Text = "Scanning loaded instances..."
            controller:StartAudit()
        end)

        benchmarkButton.Activated:Connect(function()
            diagnosticView, lastResult = "Benchmark", nil
            local accepted = diagnostics.start({ scenario = "Particles" })

            diagnosticOutput.Text = if accepted then "Starting benchmark..." else "Benchmark already in progress."
        end)

        exportButton.Activated:Connect(function()
            diagnosticView = "Export"
            diagnosticOutput.Text = diagnostics.export and diagnostics.export() or "Export unavailable."
        end)
    else
        auditButton.Visible = false
        benchmarkButton.Visible = false
        exportButton.Visible = false
        diagnosticOutput.Text = "Diagnostics are unavailable outside Studio."
    end

    local dragInput, dragStart, startPosition
    local resizing = false
    local dragging = false
    local resizeInput, resizeStart, startSize

    table.insert(connections, header.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragInput, dragStart, startPosition = input, input.Position, frame.Position
        end
    end))

    table.insert(connections, header.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
            dragInput, dragStart, startPosition = nil, nil, nil
        end
    end))

    table.insert(connections, header.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end))

    table.insert(connections, resizeHandle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            resizing = true
            resizeInput, resizeStart, startSize = input, input.Position, frame.Size
        end
    end))

    table.insert(connections, resizeHandle.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            resizing = false
            resizeInput, resizeStart, startSize = nil, nil, nil
        end
    end))

    table.insert(connections, resizeHandle.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            resizeInput = input
        end
    end))

    table.insert(connections, UserInputService.InputChanged:Connect(function(input)
        if dragging and input == dragInput then
            updateDrag(input, dragStart, startPosition)
        elseif resizing and input == resizeInput then
            updateResize(input, resizeStart, startSize)
        end
    end))

    table.insert(connections, UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
            dragInput, dragStart, startPosition = nil, nil, nil
            resizing = false
            resizeInput, resizeStart, startSize = nil, nil, nil
        end
    end))

    table.insert(connections, UserInputService.InputBegan:Connect(function(input, handled)
        if not handled and input.KeyCode == Enum.KeyCode.F8 then
            show(not frame.Visible)
        end
    end))

    local age = 0

    table.insert(connections, RunService.Heartbeat:Connect(function(dt)
        age += dt
        if not frame.Visible or minimized or age < 0.4 then
            return
        end

        age = 0
        local snapshot = controller:GetSnapshot()
        local graphicsSnapshot = snapshot.graphics or controller:GetGraphicsSnapshot()
        local frameData = snapshot.frame or {}
        local render = snapshot.render or {}
        local capabilities = snapshot.capabilities or {}
        local graphicsStateName = if graphicsSnapshot.enabled then graphicsSnapshot.profile else "Off"

        overviewState.Text = ("Engine %s  |  Graphics %s  |  Target %d FPS"):format(snapshot.mode or "Unavailable", graphicsStateName, snapshot.targetFPS or 0)
        overviewMetrics.Text = ("FPS                 %s\nFrame P95 / P99      %s ms / %s ms\nGPU / Render CPU     %s ms / %s ms\nDraw calls / tris    %s / %s\nMemory               %s MB\nUPE work             %s ms"):format(fmt(frameData.fps, 1), fmt(frameData.p95, 2), fmt(frameData.p99, 2), fmt(render.gpuMs, 2), fmt(render.cpuMs, 2), fmt(render.drawCalls, 0), fmt(render.triangles, 0), fmt(render.memoryMb, 0), fmt(snapshot.workMs, 3))
        overviewEngine.Text = ("Mode: %s    Profile: %s    Device: %s\nCandidates: %d    Optimized: %d    Errors: %d\nInput: %s    Viewport: %dx%d"):format(snapshot.mode or "Unavailable", snapshot.preference or "Unavailable", capabilities.device or "Unavailable", snapshot.eligible or 0, snapshot.optimized or 0, snapshot.effectErrors or 0, capabilities.preferredInput or "Unavailable", capabilities.viewport and capabilities.viewport.X or 0, capabilities.viewport and capabilities.viewport.Y or 0)
        graphicsToggle.Text = "Graphics: " .. (graphicsSnapshot.enabled and "On" or "Off")
        graphicsProfile.Text = "Profile: " .. (graphicsSnapshot.profile or "Unavailable")
        graphicsState.Text = ("State: %s\nOwned instances: %d    Conflicts: %d    Errors: %d"):format(graphicsStateName, graphicsSnapshot.owned or 0, graphicsSnapshot.conflicted or 0, graphicsSnapshot.errors or 0)
        optimizationMode.Text = "Mode: " .. (snapshot.mode or "Unavailable")
        optimizationProfile.Text = "Profile: " .. (snapshot.preference or "Unavailable")
        optimizationState.Text = ("Inspected: %d    Candidates: %d    Optimized: %d\nExcluded: %d    Uncertain: %d    Failures: %d\nUPE work: %s ms    Peak: %s ms"):format(snapshot.inspected or 0, snapshot.eligible or 0, snapshot.optimized or 0, snapshot.excluded or 0, snapshot.uncertain or 0, snapshot.effectErrors or 0, fmt(snapshot.workMs, 3), fmt(snapshot.peakWorkMs, 3))
        settingsState.Text = ("Configured target FPS: %s\nConfigured budget: %s ms\nAuto audit: %s\nStudio panel: %s\nGraphics default: %s\n\nInterface\nF8 shortcut: active    Window: %s"):format(tostring(script.Parent:GetAttribute("TargetFPS") or "default"), tostring(script.Parent:GetAttribute("BudgetMs") or "default"), tostring(script.Parent:GetAttribute("AutoAudit") == true), tostring(script.Parent:GetAttribute("StudioPanel") ~= false), tostring(script.Parent:GetAttribute("GraphicsProfile") or "Balanced"), if minimized then "minimized" else "normal")
        if diagnosticView == "Audit" then
            local report = controller:GetAuditReport()

            if report and report ~= lastReport then
                lastReport = report
                diagnosticOutput.Text = if report.error then report.error else ("%d instances inspected%s\nStreaming: %s    Tagged: %d    Emitters: %d\n%s"):format(report.visited, if report.capped then " (scan limit)" else "", if report.streaming.enabled == nil then "unavailable" elseif report.streaming.enabled then "on" else "off", report.tagged, report.emitters, report.recommendations[1] or "No recommendations.")
            elseif not report and snapshot.audited then
                diagnosticOutput.Text = ("%d instances inspected..."):format(snapshot.audited)
            end
        elseif diagnosticView == "Benchmark" and diagnostics then
            local result, phase = diagnostics.read()

            if result and result ~= lastResult then
                lastResult = result
                diagnosticOutput.Text = if result.error then result.error else ("Baseline -> optimized\nFPS  %.1f -> %.1f    P95  %.2f -> %.2f ms\nTriangles  %.0f -> %.0f\nEmission/s  %.0f -> %.0f"):format(result.baseline.fps, result.optimized.fps, result.baseline.p95, result.optimized.p95, result.baseline.triangles, result.optimized.triangles, result.baseline.emissionRate or 0, result.optimized.emissionRate or 0)
            elseif not result then
                diagnosticOutput.Text = phase
            end
        end
    end))

    gui.Destroying:Connect(function()
        for _, connection in connections do
            connection:Disconnect()
        end
    end)

    return gui
end

return Panel
