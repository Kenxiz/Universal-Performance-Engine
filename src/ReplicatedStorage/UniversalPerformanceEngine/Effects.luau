local Lighting = game:GetService("Lighting")

local Config = require(script.Parent.Config)
local View = require(script.Parent.View)

local Effects = {}

function Effects.create(instance)
    local property

    if instance:IsA("ParticleEmitter") then
        property = "Rate"
    elseif instance:IsA("Light") then
        property = "Shadows"
    elseif instance:IsA("PostEffect") or instance:IsA("Beam") or instance:IsA("Trail") then
        property = "Enabled"
    elseif instance:IsA("Decal") or instance:IsA("Texture") then
        property = "Transparency"
    elseif instance:IsA("Model") then
        property = "LevelOfDetail"
    else
        return nil
    end

    return {
        instance = instance,
        property = property,
        nextCheck = 0,
    }
end

function Effects.shouldEvaluate(entry, profile)
    if entry.owned then
        return true
    end

    local instance, property = entry.instance, entry.property

    if property == "Rate" then
        return profile.rate < 1 or instance:GetAttribute("UPE_DensitySlot") ~= nil or instance:GetAttribute("UPE_Distance") ~= nil or instance:GetAttribute("UPE_Frustum") == true
    elseif property == "Shadows" or property == "Enabled" then
        return instance[property] and profile.tier < Config.number(instance:GetAttribute("UPE_MinTier"), 2, 1, 3)
    elseif property == "Transparency" then
        return instance:GetAttribute("UPE_Fade") == true and profile.fade > 0
    elseif property == "LevelOfDetail" then
        return instance:GetAttribute("UPE_LOD") == true
    end

    return true
end

function Effects.position(entry)
    local instance = entry.instance
    local host = instance.Parent

    if instance:IsA("Model") then
        local ok, pivot = pcall(instance.GetPivot, instance)

        return if ok then pivot.Position else nil, 0
    elseif instance:IsA("BasePart") then
        return instance.Position, instance.Size.Magnitude * 0.5
    elseif host and host:IsA("Attachment") then
        return host.WorldPosition, 0
    elseif host and host:IsA("BasePart") then
        return host.Position, host.Size.Magnitude * 0.5
    end

    return nil, 0
end

local function release(entry)
    if entry.owned then
        local instance, property = entry.instance, entry.property

        if instance[property] == entry.applied then
            instance[property] = entry.original
        end
    end

    entry.owned, entry.original, entry.applied, entry.requested = false, nil, nil, nil
end

function Effects.restore(entry)
    release(entry)
    entry.hidden, entry.missSince = false, nil
end

local function isLive(entry, camera)
    local instance, property = entry.instance, entry.property

    if property == "Enabled" and instance:IsA("PostEffect") then
        return instance.Parent == Lighting or instance.Parent == camera
    end

    return instance:IsDescendantOf(workspace)
end

local function getDistanceState(entry, view, profile, now)
    local instance = entry.instance

    if not view or (instance:GetAttribute("UPE_Distance") == nil and instance:GetAttribute("UPE_Frustum") ~= true) then
        entry.missSince, entry.hidden = nil, false

        return
    end

    local position, hostRadius = Effects.position(entry)

    if not position then
        entry.missSince, entry.hidden = nil, false

        return
    end

    local radius = hostRadius + Config.number(instance:GetAttribute("UPE_Bounds"), 32, 0, 256)
    local distance = math.min((position - view.cframe.Position).Magnitude, (position - view.predicted).Magnitude)
    local maxDistance = Config.number(instance:GetAttribute("UPE_Distance"), 0, 0, 1024)
    local useFrustum = instance:GetAttribute("UPE_Frustum") == true
    local threshold = math.min(maxDistance, profile.distance)
    local pad = if entry.hidden then 0 else 24
    local tooFar = maxDistance > 0 and distance > math.max(profile.near, threshold + pad) + radius
    local offscreen = useFrustum and distance > profile.near + radius and not View.sphereInFrustum(view, position, radius)

    if tooFar or offscreen then
        entry.missSince = entry.missSince or now
        entry.hidden = now - entry.missSince >= 0.35
    else
        entry.missSince, entry.hidden = nil, false
    end
end

local function desiredFor(entry, original, profile)
    local instance, property = entry.instance, entry.property

    if property == "Rate" then
        local floor = Config.number(instance:GetAttribute("UPE_RateFloor"), 0, 0, 1)
        local ratio = profile.rate
        local slot = Config.number(instance:GetAttribute("UPE_DensitySlot"), -1, -1, 1048576)

        if slot >= 0 and slot % 1 == 0 then
            ratio = if (slot * 3) % 4 < profile.cohort then profile.rate * 4 / profile.cohort else 0
        end

        if entry.hidden then
            ratio = floor
        end

        return original * math.max(ratio, floor)
    elseif property == "Shadows" or property == "Enabled" then
        return original and profile.tier >= Config.number(instance:GetAttribute("UPE_MinTier"), 2, 1, 3)
    elseif property == "Transparency" then
        if instance:GetAttribute("UPE_Fade") ~= true then
            return original
        end

        return math.clamp(original + (1 - original) * profile.fade, 0, 1)
    elseif property == "LevelOfDetail" then
        if instance:GetAttribute("UPE_LOD") ~= true then
            return original
        end

        return Enum.ModelLevelOfDetail[profile.modelLod]
    end

    return original
end

function Effects.update(entry, camera, view, profile, now)
    local instance, property = entry.instance, entry.property

    if not isLive(entry, camera) then
        Effects.restore(entry)

        return
    end

    if entry.conflicted then
        return
    end

    local current = instance[property]

    if entry.owned and current ~= entry.applied then
        entry.owned, entry.conflicted = false, true

        return
    end

    local original = if entry.owned then entry.original else current
    getDistanceState(entry, view, profile, now)
    local desired = desiredFor(entry, original, profile)

    if desired == original then
        release(entry)
    elseif desired ~= current and (not entry.owned or desired ~= entry.requested) then
        instance[property] = desired
        entry.owned, entry.original, entry.applied, entry.requested = true, original, instance[property], desired
    end
end

return Effects
