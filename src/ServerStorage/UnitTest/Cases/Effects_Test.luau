local Package = game.ReplicatedStorage.UniversalPerformanceEngine
local Effects = require(Package.Effects)
local Config = require(Package.Config)
local View = require(Package.View)

local function withFixture(run)
    local host = Instance.new("Part")
    host.Anchored, host.CanQuery, host.CanCollide, host.CanTouch = true, false, false, false
    host.Position = Vector3.new(0, 0, -100)

    local emitter = Instance.new("ParticleEmitter")
    emitter.Rate = 100
    emitter.Parent = host
    host.Parent = workspace

    local camera = {
        CFrame = CFrame.identity,
        ViewportSize = Vector2.new(1200, 800),
        FieldOfView = 60,
    }
    local view = View.capture(camera, Vector3.zero)
    local ok, detail = xpcall(run, debug.traceback, emitter, host, camera, view)

    host:Destroy()

    if not ok then
        error(detail)
    end
end

return function(t)
    t.test("skips unchanged profiles without owned state", function()
        withFixture(function(emitter)
            local entry = Effects.create(emitter)

            t.expect.equal(Effects.shouldEvaluate(entry, Config.Profiles.Fidelity), false)
            t.expect.equal(Effects.shouldEvaluate(entry, Config.Profiles.Performance), true)
        end)
    end)

    -- Downgrading a decorative emitter does not stop scripted bursts.
    t.test("scales only the owned emission rate and restores it", function()
        withFixture(function(emitter, host, camera, view)
            local entry = Effects.create(emitter)

            Effects.update(entry, camera, view, Config.Profiles.Performance, 0)
            t.expect.near(emitter.Rate, 35)
            t.expect.equal(emitter.Enabled, true)
            t.expect.equal(host.CanCollide, false)

            Effects.restore(entry)
            t.expect.near(emitter.Rate, 100)
        end)
    end)

    -- A float rounded by Roblox still belongs to the controller.
    t.test("restores rates after Roblox rounds the applied value", function()
        withFixture(function(emitter, _, camera, view)
            emitter.Rate = 175
            local entry = Effects.create(emitter)

            Effects.update(entry, camera, view, Config.Profiles.Performance, 0)
            Effects.update(entry, camera, view, Config.Profiles.Performance, 1)
            Effects.restore(entry)

            t.expect.near(emitter.Rate, 175)
        end)
    end)

    -- An authored write takes precedence over an active quality change.
    t.test("relinquishes ownership after an external write", function()
        withFixture(function(emitter, _, camera, view)
            local entry = Effects.create(emitter)

            Effects.update(entry, camera, view, Config.Profiles.Performance, 0)

            emitter.Rate = 71
            Effects.update(entry, camera, view, Config.Profiles.Balanced, 1)
            Effects.restore(entry)

            t.expect.near(emitter.Rate, 71)
        end)
    end)

    -- Cohorts preserve the requested total emission budget with fewer emitting instances.
    t.test("preserves the aggregate rate across four interchangeable emitter slots", function()
        withFixture(function(emitter, host, camera, view)
            local total, active = 0, 0

            for slot = 0, 3 do
                local member = if slot == 0 then emitter else emitter:Clone()
                member.Rate = 100
                member:SetAttribute("UPE_DensitySlot", slot)
                member.Parent = host

                Effects.update(Effects.create(member), camera, view, Config.Profiles.Performance, 0)
                total += member.Rate

                if member.Rate > 0 then
                    active += 1
                end
            end

            t.expect.equal(active, 2)
            t.expect.near(total, 140)
        end)
    end)

    -- A transient offscreen sample cannot suppress emission.
    t.test("applies a dwell before frustum suppression and wakes when visible", function()
        withFixture(function(emitter, host, camera, view)
            emitter:SetAttribute("UPE_Frustum", true)
            host.Position = Vector3.new(0, 0, 100)
            local entry = Effects.create(emitter)

            Effects.update(entry, camera, view, Config.Profiles.Fidelity, 0)
            Effects.update(entry, camera, view, Config.Profiles.Fidelity, 0.2)
            t.expect.near(emitter.Rate, 100)

            Effects.update(entry, camera, view, Config.Profiles.Fidelity, 0.36)
            t.expect.near(emitter.Rate, 0)

            host.Position = Vector3.new(0, 0, -100)
            Effects.update(entry, camera, view, Config.Profiles.Fidelity, 0.5)
            t.expect.near(emitter.Rate, 100)
        end)
    end)

    -- A rate floor is honored even out of view.
    t.test("honors the author's minimum emission ratio", function()
        withFixture(function(emitter, host, camera, view)
            emitter:SetAttribute("UPE_Frustum", true)
            emitter:SetAttribute("UPE_RateFloor", 0.6)
            host.Position = Vector3.new(0, 0, 100)
            local entry = Effects.create(emitter)

            Effects.update(entry, camera, view, Config.Profiles.Performance, 0)
            Effects.update(entry, camera, view, Config.Profiles.Performance, 1)
            t.expect.near(emitter.Rate, 60)
        end)
    end)

    -- Geometry stays out of the decorative effect adapter.
    t.test("rejects parts as managed effects", function()
        local part = Instance.new("Part")
        local result = Effects.create(part)

        part:Destroy()

        t.expect.equal(result, nil)
    end)

    -- A shadow downgrade keeps the light available and restores author settings.
    t.test("changes light shadows without changing illumination", function()
        withFixture(function(_, host, camera, view)
            local light = Instance.new("PointLight")
            light.Shadows, light.Brightness = true, 3
            light.Parent = host
            local entry = Effects.create(light)

            Effects.update(entry, camera, view, Config.Profiles.Performance, 0)
            t.expect.equal(light.Shadows, false)
            t.expect.equal(light.Enabled, true)
            t.expect.near(light.Brightness, 3)

            Effects.restore(entry)
            t.expect.equal(light.Shadows, true)
        end)
    end)

    -- Globally applied post effects obey their opt-in tier and restore safely.
    t.test("restores a tiered Lighting post effect", function()
        local effect = Instance.new("BloomEffect")
        effect.Enabled = true
        effect:SetAttribute("UPE_MinTier", 3)
        effect.Parent = game:GetService("Lighting")

        local ok, detail = xpcall(function()
            local entry = Effects.create(effect)

            Effects.update(entry, nil, nil, Config.Profiles.Balanced, 0)
            t.expect.equal(effect.Enabled, false)

            Effects.restore(entry)
            t.expect.equal(effect.Enabled, true)
        end, debug.traceback)

        effect:Destroy()

        if not ok then
            error(detail)
        end
    end)

    -- Model LOD remains opt-in and restores the authored setting after downgrading.
    t.test("applies and restores opt-in model LOD", function()
        local model = Instance.new("Model")
        local part = Instance.new("Part")
        part.Parent = model
        model:SetAttribute("UPE_LOD", true)
        model.Parent = workspace
        local entry = Effects.create(model)

        Effects.update(entry, nil, nil, Config.Profiles.Performance, 0)
        t.expect.equal(model.LevelOfDetail, Enum.ModelLevelOfDetail.StreamingMesh)

        Effects.restore(entry)
        t.expect.equal(model.LevelOfDetail, Enum.ModelLevelOfDetail.Automatic)

        model:Destroy()
    end)
end
