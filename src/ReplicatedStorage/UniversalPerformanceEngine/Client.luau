local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Audit = require(script.Parent.Audit)
local DeviceCapabilities = require(script.Parent.DeviceCapabilities)
local Config = require(script.Parent.Config)
local Graphics = require(script.Parent.Graphics)
local Quality = require(script.Parent.Quality)
local Registry = require(script.Parent.Registry)
local Scheduler = require(script.Parent.Scheduler)
local Telemetry = require(script.Parent.Telemetry)
local View = require(script.Parent.View)

local Client = {}
local Controller = {}
Controller.__index = Controller

local singleton

function Controller:_refresh()
    self.mode = self.modeOverride or Config.mode(script.Parent:GetAttribute("Mode"))
    self.preference = self.profileOverride or Config.preference(script.Parent:GetAttribute("Profile"))
    self.target = Config.number(script.Parent:GetAttribute("TargetFPS"), self.defaultTarget, 24, 144)
    self.budget = Config.number(script.Parent:GetAttribute("BudgetMs"), 1, 0.15, 2)
    self.graphicsEnabled = if self.graphicsEnabledOverride == nil then script.Parent:GetAttribute("GraphicsEnabled") == true else self.graphicsEnabledOverride
    local configuredGraphicsProfile = script.Parent:GetAttribute("GraphicsProfile")

    self.graphicsProfile = self.graphicsProfileOverride or (Graphics.Profiles[configuredGraphicsProfile] and configuredGraphicsProfile) or "Balanced"
    self.graphics:setProfile(self.graphicsProfile)
    self.graphics:setEnabled(self.graphicsEnabled)

    if self.mode == "Off" and self.render then
        self.render:Disconnect()
        self.render = nil
        self.telemetry:reset()
    elseif self.mode ~= "Off" and not self.render then
        self.render = RunService.PreRender:Connect(function(dt)
            if self.focused then
                self.telemetry:push(dt)
            end
        end)
    end

    self.snapshot.mode, self.snapshot.preference, self.snapshot.targetFPS = self.mode, self.preference, self.target
end

function Controller:SetMode(mode)
    assert(mode == nil or mode == "Adaptive" or mode == Config.mode(mode), "Expected Off, Monitor, Automatic, or Advanced")
    self.modeOverride = if mode then Config.mode(mode) else nil
    self.failed = false
    self:_refresh()
end

function Controller:SetProfile(preference)
    assert(preference == nil or preference == Config.preference(preference), "Unknown UPE profile")
    self.profileOverride = preference
    self:_refresh()
end

function Controller:GetSettings()
    return self.modeOverride, self.profileOverride
end

function Controller:SetGraphicsEnabled(enabled)
    assert(type(enabled) == "boolean", "Graphics enabled state must be boolean")
    self.graphicsEnabledOverride = enabled
    self.graphicsEnabled = enabled
    self.graphics:setEnabled(enabled)
end

function Controller:SetGraphicsProfile(profile)
    assert(Graphics.Profiles[profile] ~= nil, "Unknown graphics profile")
    self.graphicsProfileOverride = profile
    self.graphicsProfile = profile
    self.graphics:setProfile(profile)
end

function Controller:GetGraphicsSnapshot()
    return self.graphics:getSnapshot()
end

function Controller:GetSnapshot()
    local copy = table.clone(self.snapshot)
    copy.frame = table.clone(copy.frame)
    copy.render = table.clone(copy.render)

    return copy
end

function Controller:StartAudit(limit)
    self.audit = Audit.new(limit)
    self.auditReport = nil
end

function Controller:GetAuditReport()
    return self.auditReport
end

function Controller:RegisterWork(options, callback)
    return self.scheduler:register(options, callback)
end

function Controller:_update(dt)
    self.now += dt
    local camera = workspace.CurrentCamera
    local profileName = if self.preference == "Auto" then Config.Tiers[self.quality.tier] else self.preference
    local profile = Config.Profiles[profileName]

    self.registry:setActive(self.mode ~= "Off" and not self.failed)
    local started = os.clock()
    local view

    if self.registry.active and (#self.registry.entries > 0 or self.registry.initial or self.registry.tail > 0) then
        local position = camera.CFrame.Position
        local predicted = View.predictedPosition(position, self.previousPosition or position, self.now - self.previousTime)

        self.previousPosition, self.previousTime = position, self.now
        view = View.capture(camera, predicted)
    else
        self.previousPosition = nil
    end

    if view or #self.registry.entries > 0 then
        local deadline = started + math.min(self.budget * 0.75, profile.workMs) * 0.001
        self.registry:step(camera, view, profile, self.now, deadline, self.mode == "Automatic" or self.mode == "Advanced")
    end

    if self.mode ~= "Off" and not self.failed and self.scheduler.count > 0 then
        debug.profilebegin("UPE.Work")
        self.scheduler:step(dt, camera and camera.CFrame.Position, profile.tier, started + self.budget * 0.001)
        debug.profileend()
    end

    if self.graphicsEnabled then
        self.graphics:step(dt, camera)
    end

    local workMs = (os.clock() - started) * 1000

    self.workMean += (workMs - self.workMean) * 0.04
    self.workPeak = math.max(self.workPeak, workMs)

    if self.autoAuditAt and self.now >= self.autoAuditAt and self.mode ~= "Off" then
        self.autoAuditAt = nil
        if not self.audit and not self.auditReport then
            self:StartAudit()
        end
    end

    if self.audit then
        debug.profilebegin("UPE.Audit")
        local ok, done = pcall(self.audit.step, self.audit, os.clock() + 0.0004)
        debug.profileend()
        if not ok then
            self.auditReport = { error = tostring(done) }
            self.audit = nil
        elseif done then
            self.auditReport = self.audit:report()
            self.audit = nil
        end
    end

    if self.now - self.lastSample >= 1 then
        local elapsed = self.now - self.lastSample
        self.lastSample = self.now
        local frame = self.telemetry:snapshot()
        self.telemetry:reset()

        if (self.mode == "Automatic" or self.mode == "Advanced") and self.preference == "Auto" and self.focused and not self.failed and (#self.registry.entries > 0 or self.scheduler.count > 0) then
            profileName = Config.Tiers[self.quality:update(frame, self.target, elapsed)]
        end

        local status = self.snapshot

        status.profile, status.frame, status.workMs, status.peakWorkMs = profileName, frame, self.workMean, self.workPeak
        status.effects, status.spatial = #self.registry.entries, self.registry.spatialCount
        status.inspected, status.discovered, status.eligible, status.excluded, status.uncertain = self.registry.inspected, self.registry.discovered, self.registry.eligible, self.registry.excluded, self.registry.uncertain
        local optimized = 0

        for _, entry in self.registry.entries do
            if entry.owned then
                optimized += 1
            end
        end

        status.optimized = optimized
        status.propertyChanges, status.effectErrors, status.skippedEffects = self.registry.changes, self.registry.errors, self.registry.skipped
        status.workloads, status.workloadFailures, status.workloadOverruns = self.scheduler.count, self.scheduler.failures, self.scheduler.overBudget
        status.fallback, status.audited = self.failed, self.audit and self.audit.visited or nil

        if self.now - self.lastCapability >= 5 then
            self.lastCapability = self.now
            self.capabilities = DeviceCapabilities.read(camera)
        end

        status.capabilities = self.capabilities
        status.graphics = self.graphics:getSnapshot()

        if self.mode ~= "Off" and self.now - self.lastStats >= 2 then
            self.lastStats = self.now
            status.render = Audit.readStats()
        end

        self.workPeak = 0
    end
end

function Controller:Destroy()
    if self.heartbeat then
        self.heartbeat:Disconnect()
        self.heartbeat = nil
    end

    if self.render then
        self.render:Disconnect()
        self.render = nil
    end

    for _, connection in self.connections do
        connection:Disconnect()
    end

    table.clear(self.connections)
    self.registry:destroy()
    self.graphics:destroy()
    self.scheduler = Scheduler.new()
    if singleton == self then
        singleton = nil
    end
end

function Client.start()
    assert(RunService:IsClient(), "Use UPE.Scheduler directly on the server")
    if singleton then
        return singleton
    end

    local handheld = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
    local self = setmetatable({
        defaultTarget = if handheld then 30 else 60,
        capabilities = DeviceCapabilities.read(workspace.CurrentCamera),
        quality = Quality.new(3),
        telemetry = Telemetry.new(300),
        graphics = Graphics.new(),
        registry = Registry.new(math.floor(Config.number(script.Parent:GetAttribute("MaxManagedEffects"), 8000, 64, 24000))),
        scheduler = Scheduler.new(),
        focused = true,
        failed = false,
        lastSample = 0,
        lastStats = -2,
        lastCapability = -5,
        now = 0,
        previousTime = 0,
        workMean = 0,
        workPeak = 0,
        autoAuditAt = if RunService:IsStudio() or script.Parent:GetAttribute("AutoAudit") == true then 3 else nil,
        snapshot = {
            frame = {},
            render = {},
            profile = "Starting",
        },
        connections = {},
    }, Controller)
    singleton = self
    self:_refresh()
    for _, name in { "Mode", "Profile", "TargetFPS", "BudgetMs", "GraphicsEnabled", "GraphicsProfile" } do
        table.insert(self.connections, script.Parent:GetAttributeChangedSignal(name):Connect(function()
            self:_refresh()
        end))
    end

    table.insert(self.connections, UserInputService.WindowFocusReleased:Connect(function()
        self.focused = false
        self.telemetry:reset()
    end))

    table.insert(self.connections, UserInputService.WindowFocused:Connect(function()
        self.focused = true
    end))

    self.heartbeat = RunService.Heartbeat:Connect(function(dt)
        if self.mode == "Off" and not self.audit and #self.registry.entries == 0 then
            return
        end

        local ok, detail = pcall(self._update, self, dt)

        if not ok then
            if not self.failed then
                warn("[UPE] Adaptive processing fell back to monitoring: " .. tostring(detail))
            end

            self.failed = true
            self.snapshot.fallback = true
            self.registry:setActive(false)
            -- A failed scan is optional. Discard it so it cannot block restoration.
            self.audit = nil
            self.autoAuditAt = nil
        end
    end)

    return self
end

return Client
