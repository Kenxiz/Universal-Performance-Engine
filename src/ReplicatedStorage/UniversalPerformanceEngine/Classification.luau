local CollectionService = game:GetService("CollectionService")

local Config = require(script.Parent.Config)

local Classification = {}

local function excluded(instance)
    local current = instance

    while current and current ~= workspace do
        if current:GetAttribute("UPE_Exclude") == true or CollectionService:HasTag(current, "UPE_Exclude") or current.Name:sub(1, 4) == "UPE_" then
            return true
        end

        if current:IsA("Humanoid") or current:IsA("Tool") then
            return true
        end

        current = current.Parent
    end

    return false
end

function Classification.inspect(instance)
    if excluded(instance) then
        return {category = "excluded", confidence = 1, benefit = 0, risk = "protected"}
    end

    if CollectionService:HasTag(instance, Config.Tag) then
        return {category = "approved", confidence = 1, benefit = 0.8, risk = "developer approved"}
    end

    if instance:IsA("ParticleEmitter") then
        local host = instance.Parent

        if host and host:IsA("Attachment") then
            host = host.Parent
        end

        if not host or not host:IsA("BasePart") or not host.Anchored or host.CanCollide or host.CanTouch or host.CanQuery then
            return {category = "uncertain", confidence = 0.3, benefit = 0.5, risk = "interactive or moving host"}
        end

        local model = host:FindFirstAncestorOfClass("Model")

        if model and (model:FindFirstChildOfClass("Humanoid") or model:FindFirstChildOfClass("VehicleSeat") or model:FindFirstChildWhichIsA("ProximityPrompt", true) or model:FindFirstChildWhichIsA("ClickDetector", true) or model:FindFirstChildWhichIsA("BaseScript", true)) then
            return {category = "protected", confidence = 0.9, benefit = 0, risk = "gameplay component"}
        end

        for _, child in host:GetChildren() do
            if child:IsA("ProximityPrompt") or child:IsA("ClickDetector") or child:IsA("Constraint") or child:IsA("BaseScript") then
                return {category = "protected", confidence = 0.9, benefit = 0, risk = "interactive host"}
            end
        end

        if instance.Rate <= 0 or not instance.Enabled then
            return {category = "uncertain", confidence = 0.4, benefit = 0, risk = "burst or disabled effect"}
        end

        return {category = "safe", confidence = 0.9, benefit = math.min(instance.Rate / 100, 1), risk = "visual density"}
    end

    if instance:IsA("Light") or instance:IsA("Beam") or instance:IsA("Trail") or instance:IsA("Decal") or instance:IsA("Texture") or instance:IsA("PostEffect") or instance:IsA("Model") or instance:IsA("BasePart") or instance:IsA("Terrain") then
        return {category = "uncertain", confidence = 0.2, benefit = 0, risk = "authored scene or gameplay"}
    end

    return nil
end

return Classification
