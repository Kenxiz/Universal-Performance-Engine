local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local packageFolder = ReplicatedStorage:WaitForChild("UniversalPerformanceEngine")
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local controller = require(packageFolder.Client).start()
local studio = RunService:IsStudio()
local diagnostics

if studio then
    local state = Instance.new("BindableFunction")
    state.Name = "UPE_StudioDiagnostics"

    local lastResult, phase, running = nil, "Ready", false
    local closeFixture

    diagnostics = {
        start = function(options)
            if running or closeFixture then
                return false
            end

            running, lastResult, phase = true, nil, "Starting"
            task.delay(0.25, function()
                local ok, result = pcall(function()
                    return require(packageFolder.Benchmark).run(controller, options, function(i, total, variant)
                        phase = ("%s window %d of %d"):format(variant, i, total)
                    end)
                end)

                lastResult = if ok then result else { error = tostring(result) }
                phase, running = if ok then "Complete" else "Failed", false
            end)

            return true
        end,
        read = function()
            return lastResult, phase
        end,
        export = function()
            local exportData = {
                snapshot = controller:GetSnapshot(),
                audit = controller:GetAuditReport(),
                benchmark = lastResult,
            }

            return HttpService:JSONEncode(exportData)
        end,
    }
    state.OnInvoke = function(action, value, extra)
        if action == "snapshot" then
            return controller:GetSnapshot()
        elseif action == "audit" then
            return controller:GetAuditReport()
        elseif action == "benchmark" then
            return diagnostics.start(value)
        elseif action == "result" then
            return diagnostics.read()
        elseif action == "export" then
            local exportData = {
                snapshot = controller:GetSnapshot(),
                audit = controller:GetAuditReport(),
            }

            return HttpService:JSONEncode(exportData)
        elseif action == "openProfilerFixture" and not running and not closeFixture then
            running, phase = true, "Opening profiler fixture"
            task.delay(0.25, function()
                local ok, result = pcall(function()
                    return require(packageFolder.Benchmark).openProfilerFixture(controller, value)
                end)

                if ok then
                    closeFixture, phase = result, "Profiler fixture ready"
                else
                    phase = tostring(result)
                end

                running = false
            end)

            return true
        elseif action == "closeProfilerFixture" and closeFixture then
            local close = closeFixture

            closeFixture = nil
            task.delay(0.25, close)
            phase = "Ready"

            return true
        elseif action == "settings" and not running then
            controller:SetMode(value)
            controller:SetProfile(extra)

            return true
        elseif action == "graphics" and not running then
            controller:SetGraphicsProfile(extra or "Balanced")
            controller:SetGraphicsEnabled(value == true)

            return true
        elseif action == "graphicsSnapshot" then
            return controller:GetGraphicsSnapshot()
        end

        return nil
    end

    state.Parent = playerGui
end

if (studio and packageFolder:GetAttribute("StudioPanel") ~= false) or packageFolder:GetAttribute("PlayerPanel") == true then
    require(packageFolder.Panel).mount(playerGui, controller, diagnostics)
end

script.Destroying:Connect(function()
    controller:Destroy()
end)
