local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Panel = {}

local colors = {
    background = Color3.fromRGB(20, 25, 35), surface = Color3.fromRGB(35, 44, 60),
    border = Color3.fromRGB(57, 74, 99), text = Color3.fromRGB(239, 246, 255),
    accent = Color3.fromRGB(147, 220, 206), secondary = Color3.fromRGB(172, 189, 211),
}

local function make(className, parent, properties)
    local instance = Instance.new(className)
    for name, value in properties do
        instance[name] = value
    end
    instance.Parent = parent
    return instance
end

local function corner(parent, pixels)
    make("UICorner", parent, { CornerRadius = UDim.new(0, pixels) })
end

local function label(parent, value, size, position, fontSize, color)
    return make("TextLabel", parent, {
        BackgroundTransparency = 1, Text = value, Size = size, Position = position,
        Font = Enum.Font.GothamMedium, TextSize = fontSize, TextColor3 = color or colors.text,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
    })
end

local function button(parent, value, size, position, callback)
    local control = make("TextButton", parent, {
        Text = value, Size = size, Position = position, Font = Enum.Font.GothamMedium,
        TextSize = 13, TextColor3 = colors.text, BackgroundColor3 = colors.surface,
        AutoButtonColor = true, BorderSizePixel = 0,
    })
    corner(control, 6)
    control.Activated:Connect(callback)
    return control
end

local function fmt(value, decimals)
    return if value == nil then "—" else string.format("%." .. decimals .. "f", value)
end

function Panel.mount(playerGui, controller, diagnostics)
    local gui = make("ScreenGui", playerGui, {
        Name = "UPE_Profiler", ResetOnSpawn = false, DisplayOrder = 40, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    })
    local frame = make("Frame", gui, {
        AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12),
        Size = UDim2.new(1, -24, 0, 430), BackgroundColor3 = colors.background, BorderSizePixel = 0,
        Visible = false,
    })
    make("UISizeConstraint", frame, { MaxSize = Vector2.new(365, 430) })
    make("UIStroke", frame, { Color = colors.border, Thickness = 1 })
    corner(frame, 10)
    local toggle
    local function show(open)
        frame.Visible = open
        toggle.Visible = not open
    end
    toggle = button(gui, "Profiler", UDim2.fromOffset(82, 32), UDim2.new(1, -12, 0, 12), function()
        show(true)
    end)
    toggle.AnchorPoint = Vector2.new(1, 0)
    label(frame, "Performance profiler", UDim2.new(1, -62, 0, 30), UDim2.fromOffset(14, 8), 18)
    button(frame, "×", UDim2.fromOffset(30, 28), UDim2.new(1, -42, 0, 10), function()
        show(false)
    end)
    local status = label(frame, "", UDim2.new(1, -28, 0, 22), UDim2.fromOffset(14, 40), 12, colors.accent)
    local metrics = label(frame, "", UDim2.new(1, -28, 0, 84), UDim2.fromOffset(14, 69), 13)
    metrics.TextYAlignment = Enum.TextYAlignment.Top
    local profile, mode
    local modes = { Off = "Monitor", Monitor = "Adaptive", Adaptive = "Off" }
    local preferences = { Auto = "Fidelity", Fidelity = "Balanced", Balanced = "Performance", Performance = "Auto" }
    profile = button(frame, "Profile", UDim2.new(0.5, -18, 0, 29), UDim2.fromOffset(14, 158), function()
        controller:SetProfile(preferences[controller:GetSnapshot().preference] or "Auto")
    end)
    mode = button(frame, "Mode", UDim2.new(0.5, -18, 0, 29), UDim2.new(0.5, 4, 0, 158), function()
        controller:SetMode(modes[controller:GetSnapshot().mode] or "Monitor")
    end)
    local graphicsProfiles = { "Performance", "Balanced", "Realistic", "Cinematic", "Ultra" }
    local graphics = button(frame, "Graphics", UDim2.new(0.5, -18, 0, 29), UDim2.fromOffset(14, 194), function()
        local snapshot = controller:GetGraphicsSnapshot()
        local index = table.find(graphicsProfiles, snapshot.profile) or 2
        controller:SetGraphicsProfile(graphicsProfiles[index % #graphicsProfiles + 1])
        controller:SetGraphicsEnabled(true)
    end)
    local graphicsToggle = button(frame, "GFX", UDim2.new(0.5, -18, 0, 29), UDim2.new(0.5, 4, 0, 194), function()
        controller:SetGraphicsEnabled(not controller:GetGraphicsSnapshot().enabled)
    end)
    local output = make("TextBox", frame, {
        Text = "", PlaceholderText = "Audit and benchmark results", TextEditable = false, ClearTextOnFocus = false,
        MultiLine = true, TextWrapped = true, TextSize = 12, Font = Enum.Font.Code, BackgroundColor3 = colors.surface,
        BorderSizePixel = 0, Position = UDim2.fromOffset(14, 303), Size = UDim2.new(1, -28, 0, 113),
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = colors.secondary,
    })
    corner(output, 6)
    make("UIPadding", output, { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 7) })
    if diagnostics then
        button(frame, "Export", UDim2.fromOffset(58, 28), UDim2.new(1, -104, 0, 10), function()
            output.Text = diagnostics.export and diagnostics.export() or "Export unavailable"
        end)
    end
    local tab, lastReport, lastResult = "Audit", nil, nil
    button(frame, "Run audit", UDim2.new(0.5, -18, 0, 29), UDim2.fromOffset(14, 230), function()
        tab, lastReport = "Audit", nil
        output.Text = "Scanning loaded instances…"
        controller:StartAudit()
    end)
    if diagnostics then
        button(frame, "Run A/B benchmark", UDim2.new(0.5, -18, 0, 29), UDim2.new(0.5, 4, 0, 230), function()
            tab, lastResult = "Benchmark", nil
            local accepted = diagnostics.start({ scenario = "Particles" })
            output.Text = if accepted then "Starting benchmark…" else "Benchmark already in progress"
        end)
    end
    local input = UserInputService.InputBegan:Connect(function(event, handled)
        if not handled and event.KeyCode == Enum.KeyCode.F8 then
            show(not frame.Visible)
        end
    end)
    local age = 0
    local update = RunService.Heartbeat:Connect(function(dt)
        age += dt
        if not frame.Visible or age < 0.4 then
            return
        end
        age = 0
        local s = controller:GetSnapshot()
        local graphicsSnapshot = s.graphics or controller:GetGraphicsSnapshot()
        status.Text = ("%s  ·  %s  ·  %d FPS target  ·  GFX %s%s"):format(s.mode, s.profile, s.targetFPS, graphicsSnapshot.enabled and graphicsSnapshot.profile or "Off", if s.fallback then "  ·  fallback" else "")
        local capabilities = s.capabilities or {}
        metrics.Text = ("%s FPS   P95 %s ms   P99 %s ms\nGPU %s ms   Render CPU %s ms\n%s draws   %s triangles   %s MB\n%d effects   %d jobs   %s ms UPE\n%s · %s · %dx%d"):format(fmt(s.frame.fps, 1), fmt(s.frame.p95, 2), fmt(s.frame.p99, 2), fmt(s.render.gpuMs, 2), fmt(s.render.cpuMs, 2), fmt(s.render.drawCalls, 0), fmt(s.render.triangles, 0), fmt(s.render.memoryMb, 0), s.effects or 0, s.workloads or 0, fmt(s.workMs, 3), capabilities.device or "Unknown", capabilities.preferredInput or "input unavailable", capabilities.viewport and capabilities.viewport.X or 0, capabilities.viewport and capabilities.viewport.Y or 0)
        profile.Text, mode.Text = "Profile  " .. s.preference, "Mode  " .. s.mode
        graphics.Text = "Graphics  " .. (graphicsSnapshot.enabled and graphicsSnapshot.profile or "Off")
        graphicsToggle.Text = graphicsSnapshot.enabled and "GFX On" or "GFX Off"
        if tab == "Benchmark" and diagnostics then
            local result, phase = diagnostics.read()
            if result and result ~= lastResult then
                lastResult = result
                if result.error then
                    output.Text = result.error
                else
                    output.Text = ("Baseline → optimized\nFPS  %.1f → %.1f   P95  %.2f → %.2f ms\nTriangles  %.0f → %.0f\nEmission/s  %.0f → %.0f"):format(result.baseline.fps, result.optimized.fps, result.baseline.p95, result.optimized.p95, result.baseline.triangles, result.optimized.triangles, result.baseline.emissionRate or 0, result.optimized.emissionRate or 0)
                end
            elseif not result then
                output.Text = phase
            end
        elseif tab == "Audit" then
            local report = controller:GetAuditReport()
            if report and report ~= lastReport then
                lastReport = report
                if report.error then
                    output.Text = report.error
                else
                    local streaming = report.streaming.enabled
                    output.Text = ("%d instances inspected%s\nStreaming %s   %d tagged   %d emitters\n%s"):format(report.visited, if report.capped then " (scan limit)" else "", if streaming == nil then "unavailable" elseif streaming then "on" else "off", report.tagged, report.emitters, report.recommendations[1] or "No native configuration changes suggested by this scan.")
                end
            elseif not report and s.audited then
                output.Text = ("%d instances inspected…"):format(s.audited)
            end
        end
    end)
    gui.Destroying:Connect(function()
        input:Disconnect()
        update:Disconnect()
    end)
    return gui
end

return Panel
