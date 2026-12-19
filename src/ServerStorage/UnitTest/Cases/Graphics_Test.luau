local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local Graphics = require(game.ReplicatedStorage.UniversalPerformanceEngine.Graphics)
local profileNames = { "Performance", "Balanced", "Realistic", "Cinematic", "Ultra" }

local function clearUpeInstances()
    for _, instance in Lighting:GetChildren() do
        if instance.Name:sub(1, 4) == "UPE_" then
            instance:Destroy()
        end
    end

    local terrain = workspace:FindFirstChildOfClass("Terrain")

    if terrain then
        local clouds = terrain:FindFirstChild("UPE_Clouds")

        if clouds then
            clouds:Destroy()
        end
    end
end

return function(t)
    -- Graphics remains disabled until the caller explicitly enables it.
    t.test("starts disabled with a valid profile", function()
        local graphics = Graphics.new()
        local snapshot = graphics:getSnapshot()

        t.expect.equal(snapshot.enabled, false)
        t.expect.equal(snapshot.profile, "Balanced")
    end)

    -- Every documented graphics profile is selectable through the public controller API.
    t.test("accepts every graphics profile", function()
        local graphics = Graphics.new()

        for _, profile in profileNames do
            graphics:setProfile(profile)
            t.expect.equal(graphics:getSnapshot().profile, profile)
        end
    end)

    -- Enabling a profile changes supported properties and disabling restores them.
    t.test("applies and restores a graphics profile", function()
        clearUpeInstances()
        local graphics = Graphics.new()
        local originalBrightness = Lighting.Brightness

        graphics:setProfile("Ultra")
        graphics:setEnabled(true)
        for _ = 1, 20 do
            graphics:step(0.25, nil)
        end

        t.expect.equal(graphics:getSnapshot().enabled, true)
        t.expect.near(Lighting.Brightness, 2.1, 0.01)

        graphics:setEnabled(false)
        t.expect.near(Lighting.Brightness, originalBrightness, 0.001)

        clearUpeInstances()
    end)

    -- An authored write is preserved instead of being overwritten by restoration.
    t.test("preserves an external lighting write", function()
        clearUpeInstances()
        local graphics = Graphics.new()

        graphics:setEnabled(true)
        graphics:step(1, nil)
        Lighting.Brightness = 9
        graphics:setEnabled(false)

        t.expect.equal(Lighting.Brightness, 9)

        Lighting.Brightness = 2
        clearUpeInstances()
    end)

    -- Tagged surface appearance tints are opt-in and reversible.
    t.test("restores an opt-in material tint", function()
        local meshPart = Instance.new("MeshPart")
        local surfaceAppearance = Instance.new("SurfaceAppearance")
        surfaceAppearance:SetAttribute("UPE_ColorTint", Color3.fromRGB(180, 200, 220))
        surfaceAppearance.Parent = meshPart
        meshPart.Parent = workspace
        CollectionService:AddTag(surfaceAppearance, "UPE_RealisticMaterial")
        local graphics = Graphics.new()

        graphics:setEnabled(true)
        graphics:step(1, nil)
        t.expect.equal(surfaceAppearance.Color, Color3.fromRGB(180, 200, 220))

        graphics:setEnabled(false)
        t.expect.equal(surfaceAppearance.Color, Color3.new(1, 1, 1))

        CollectionService:RemoveTag(surfaceAppearance, "UPE_RealisticMaterial")
        meshPart:Destroy()
    end)
end
