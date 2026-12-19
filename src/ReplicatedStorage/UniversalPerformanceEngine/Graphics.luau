local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Graphics = {}
Graphics.__index = Graphics

local function readProperty(instance, property)
    return instance[property]
end

local function writeProperty(instance, property, value)
    instance[property] = value
end

Graphics.Profiles = table.freeze({
    Performance = table.freeze({
        exposure = 0,
        brightness = 2,
        diffuse = 0.8,
        specular = 0.7,
        shadowSoftness = 0.35,
        atmosphereDensity = 0.08,
        atmosphereHaze = 0.4,
        atmosphereGlare = 0.05,
        cloudCover = 0.2,
        cloudDensity = 0.25,
        bloom = false,
        bloomIntensity = 0,
        bloomSize = 12,
        colorCorrection = false,
        contrast = 0,
        saturation = 0,
        depthOfField = false,
    }),
    Balanced = table.freeze({
        exposure = 0,
        brightness = 2,
        diffuse = 0.9,
        specular = 0.9,
        shadowSoftness = 0.5,
        atmosphereDensity = 0.12,
        atmosphereHaze = 0.7,
        atmosphereGlare = 0.08,
        cloudCover = 0.3,
        cloudDensity = 0.35,
        bloom = true,
        bloomIntensity = 0.08,
        bloomSize = 18,
        colorCorrection = true,
        contrast = 0.03,
        saturation = 0.02,
        depthOfField = false,
    }),
    Realistic = table.freeze({
        exposure = -0.05,
        brightness = 2,
        diffuse = 1,
        specular = 1,
        shadowSoftness = 0.65,
        atmosphereDensity = 0.18,
        atmosphereHaze = 1,
        atmosphereGlare = 0.12,
        cloudCover = 0.4,
        cloudDensity = 0.45,
        bloom = true,
        bloomIntensity = 0.12,
        bloomSize = 22,
        colorCorrection = true,
        contrast = 0.06,
        saturation = 0.04,
        depthOfField = false,
    }),
    Cinematic = table.freeze({
        exposure = -0.2,
        brightness = 1.9,
        diffuse = 1,
        specular = 1,
        shadowSoftness = 0.8,
        atmosphereDensity = 0.25,
        atmosphereHaze = 1.4,
        atmosphereGlare = 0.18,
        cloudCover = 0.55,
        cloudDensity = 0.55,
        bloom = true,
        bloomIntensity = 0.2,
        bloomSize = 28,
        colorCorrection = true,
        contrast = 0.12,
        saturation = -0.03,
        depthOfField = true,
    }),
    Ultra = table.freeze({
        exposure = -0.1,
        brightness = 2.1,
        diffuse = 1,
        specular = 1,
        shadowSoftness = 1,
        atmosphereDensity = 0.3,
        atmosphereHaze = 1.7,
        atmosphereGlare = 0.2,
        cloudCover = 0.65,
        cloudDensity = 0.65,
        bloom = true,
        bloomIntensity = 0.25,
        bloomSize = 32,
        colorCorrection = true,
        contrast = 0.1,
        saturation = 0.08,
        depthOfField = true,
    }),
})

local function isSupportedProfile(profile)
    return Graphics.Profiles[profile] ~= nil
end

local function lerpNumber(current, target, alpha)
    return current + (target - current) * alpha
end

function Graphics.new()
    return setmetatable({
        enabled = false,
        profile = "Balanced",
        records = {},
        byInstance = {},
        errors = 0,
        timeCycle = false,
        timeCycleSpeed = 0.02,
    }, Graphics)
end

function Graphics:_record(instance, created, parent)
    local record = self.byInstance[instance]

    if record then
        return record
    end

    record = {
        instance = instance,
        parent = parent or instance.Parent,
        created = created,
        original = {},
        last = {},
        target = {},
        conflicted = {},
        immediate = {},
    }
    self.byInstance[instance] = record
    table.insert(self.records, record)

    return record
end

function Graphics:_ensure(parent, className, name)
    local existing = parent:FindFirstChild(name)

    if existing then
        return if existing:IsA(className) then self:_record(existing, false, parent) else nil
    end

    local created = Instance.new(className)
    created.Name = name
    created.Parent = parent

    return self:_record(created, true, parent)
end

function Graphics:_target(record, property, value)
    if record.conflicted[property] then
        return
    end

    if record.original[property] == nil then
        local ok, current = pcall(readProperty, record.instance, property)

        if not ok then
            record.conflicted[property] = true
            self.errors += 1

            return
        end

        record.original[property] = current
    end

    record.target[property] = value
end

function Graphics:_write(record, property, value)
    if record.conflicted[property] then
        return
    end

    local instance = record.instance
    local okRead, current = pcall(readProperty, instance, property)

    if not okRead then
        record.conflicted[property] = true
        self.errors += 1

        return
    end

    if record.last[property] ~= nil and current ~= record.last[property] then
        record.conflicted[property] = true

        return
    end

    local okWrite = pcall(writeProperty, instance, property, value)

    if not okWrite then
        record.conflicted[property] = true
        self.errors += 1

        return
    end

    local okApplied, applied = pcall(readProperty, instance, property)
    record.last[property] = if okApplied then applied else value
end

function Graphics:_applyProfile()
    local profile = Graphics.Profiles[self.profile]
    local lightingRecord = self:_record(Lighting, false, game)
    self:_target(lightingRecord, "Brightness", profile.brightness)
    self:_target(lightingRecord, "ExposureCompensation", profile.exposure)
    self:_target(lightingRecord, "EnvironmentDiffuseScale", profile.diffuse)
    self:_target(lightingRecord, "EnvironmentSpecularScale", profile.specular)
    self:_target(lightingRecord, "ShadowSoftness", profile.shadowSoftness)
    self:_target(lightingRecord, "GlobalShadows", true)

    local atmosphere = self:_ensure(Lighting, "Atmosphere", "UPE_Atmosphere")

    if atmosphere then
        self:_target(atmosphere, "Density", profile.atmosphereDensity)
        self:_target(atmosphere, "Haze", profile.atmosphereHaze)
        self:_target(atmosphere, "Glare", profile.atmosphereGlare)
        self:_target(atmosphere, "Color", Color3.fromRGB(199, 221, 255))
        self:_target(atmosphere, "Decay", Color3.fromRGB(106, 112, 125))
    end

    local terrain = Workspace:FindFirstChildOfClass("Terrain")
    local clouds = terrain and self:_ensure(terrain, "Clouds", "UPE_Clouds")

    if clouds then
        self:_target(clouds, "Enabled", self.profile ~= "Performance")
        self:_target(clouds, "Cover", profile.cloudCover)
        self:_target(clouds, "Density", profile.cloudDensity)
        self:_target(clouds, "Color", Color3.fromRGB(230, 235, 245))
    end

    local bloom = self:_ensure(Lighting, "BloomEffect", "UPE_Bloom")

    if bloom then
        self:_target(bloom, "Enabled", profile.bloom)
        self:_target(bloom, "Intensity", profile.bloomIntensity)
        self:_target(bloom, "Size", profile.bloomSize)
        self:_target(bloom, "Threshold", 1)
    end

    local colorCorrection = self:_ensure(Lighting, "ColorCorrectionEffect", "UPE_ColorCorrection")

    if colorCorrection then
        self:_target(colorCorrection, "Enabled", profile.colorCorrection)
        self:_target(colorCorrection, "Brightness", 0)
        self:_target(colorCorrection, "Contrast", profile.contrast)
        self:_target(colorCorrection, "Saturation", profile.saturation)
        self:_target(colorCorrection, "TintColor", Color3.new(1, 1, 1))
    end

    local depthOfField = self:_ensure(Lighting, "DepthOfFieldEffect", "UPE_DepthOfField")

    if depthOfField then
        self:_target(depthOfField, "Enabled", profile.depthOfField)
        self:_target(depthOfField, "FarIntensity", if profile.depthOfField then 0.12 else 0)
        self:_target(depthOfField, "NearIntensity", if profile.depthOfField then 0.04 else 0)
        self:_target(depthOfField, "InFocusRadius", if profile.depthOfField then 18 else 100000)
    end

    for _, instance in CollectionService:GetTagged("UPE_RealisticMaterial") do
        local tint = instance:GetAttribute("UPE_ColorTint")

        if typeof(tint) == "Color3" and (instance:IsA("SurfaceAppearance") or instance:IsA("BasePart")) then
            local record = self:_record(instance, false)
            record.immediate.Color = true
            self:_target(record, "Color", tint)
        end
    end
end

function Graphics:setProfile(profile)
    assert(isSupportedProfile(profile), "Unknown graphics profile")
    if self.profile == profile then
        return
    end

    self.profile = profile
    if self.enabled then
        self:_applyProfile()
    end
end

function Graphics:setEnabled(enabled)
    assert(type(enabled) == "boolean", "Graphics enabled state must be boolean")
    if self.enabled == enabled then
        return
    end

    self.enabled = enabled
    if enabled then
        self:_applyProfile()
    else
        self:restore()
    end
end

function Graphics:setTimeCycle(enabled, speed)
    self.timeCycle = enabled == true
    self.timeCycleSpeed = math.clamp(tonumber(speed) or self.timeCycleSpeed, -1, 1)
end

function Graphics:step(deltaTime, camera)
    if not self.enabled then
        return
    end

    local alpha = 1 - math.exp(-math.clamp(deltaTime, 0, 0.25) * 8)
    local lightingRecord = self.byInstance[Lighting]

    if self.timeCycle and lightingRecord then
        local currentClock = Lighting.ClockTime
        self:_target(lightingRecord, "ClockTime", (currentClock + deltaTime * self.timeCycleSpeed) % 24)
    end

    local depthOfField = self.byInstance[Lighting:FindFirstChild("UPE_DepthOfField")]

    if depthOfField and camera then
        self:_target(depthOfField, "FocusDistance", math.max(0.1, (camera.Focus.Position - camera.CFrame.Position).Magnitude))
    end

    for _, record in self.records do
        if record.instance.Parent then
            for property, target in record.target do
                local ok, current = pcall(readProperty, record.instance, property)

                if ok then
                    local value = target

                    if type(current) == "number" and type(target) == "number" then
                        value = lerpNumber(current, target, alpha)
                    elseif typeof(current) == "Color3" and typeof(target) == "Color3" and not record.immediate[property] then
                        value = current:Lerp(target, alpha)
                    end

                    self:_write(record, property, value)
                end
            end
        end
    end
end

function Graphics:restore()
    for _, record in self.records do
        local instance = record.instance

        for property, original in record.original do
            if not record.conflicted[property] then
                local ok, current = pcall(readProperty, instance, property)

                if ok and current == record.last[property] then
                    pcall(writeProperty, instance, property, original)
                end
            end
        end

        if record.created and instance.Parent == record.parent then
            instance:Destroy()
        end
    end

    table.clear(self.records)
    table.clear(self.byInstance)
end

function Graphics:getSnapshot()
    return {
        enabled = self.enabled,
        profile = self.profile,
        owned = #self.records,
        errors = self.errors,
        timeCycle = self.timeCycle,
    }
end

function Graphics:destroy()
    self.enabled = false
    self:restore()
end

return Graphics
