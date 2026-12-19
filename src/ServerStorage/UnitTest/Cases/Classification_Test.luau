local Package = game.ReplicatedStorage.UniversalPerformanceEngine
local Classification = require(Package.Classification)
local Config = require(Package.Config)
local Registry = require(Package.Registry)

local function fixture()
    local host = Instance.new("Part")
    host.Name = "Decoration"
    host.Anchored = true
    host.CanCollide = false
    host.CanTouch = false
    host.CanQuery = false

    local emitter = Instance.new("ParticleEmitter")
    emitter.Rate = 100
    emitter.Parent = host
    host.Parent = workspace

    return host, emitter
end

return function(t)
    t.test("discovers untagged static decoration", function()
        local host, emitter = fixture()
        local classification = Classification.inspect(emitter)

        t.expect.equal(classification.category, "safe")

        host:Destroy()
    end)

    t.test("protects interactive hosts", function()
        local host, emitter = fixture()
        host.CanTouch = true

        t.expect.equal(Classification.inspect(emitter).category, "uncertain")

        host:Destroy()
    end)

    t.test("honors inherited opt out", function()
        local host, emitter = fixture()
        host:SetAttribute("UPE_Exclude", true)

        t.expect.equal(Classification.inspect(emitter).category, "excluded")

        host:Destroy()
    end)

    t.test("monitor discovers without changing the effect", function()
        local host, emitter = fixture()
        local registry = Registry.new(128)
        registry:setActive(true)
        for _ = 1, 100 do
            registry:step(nil, nil, Config.Profiles.Performance, 0, os.clock() + 0.05, false)
            if registry.byInstance[emitter] then
                break
            end
        end

        t.expect.truthy(registry.byInstance[emitter])
        t.expect.equal(emitter.Rate, 100)

        registry:destroy()
        host:Destroy()
    end)

    t.test("automatic optimization restores and respects external writes", function()
        local host, emitter = fixture()
        local registry = Registry.new(128)
        registry:setActive(true)
        registry:enqueue(emitter)
        registry:step(nil, nil, Config.Profiles.Performance, 0, os.clock() + 0.05, false)
        local entry = registry.byInstance[emitter]

        t.expect.truthy(entry)
        registry:evaluate(entry, nil, nil, Config.Profiles.Performance, 1)
        t.expect.near(emitter.Rate, 35)

        emitter.Rate = 71
        registry:evaluate(entry, nil, nil, Config.Profiles.Performance, 2)
        registry:destroy()

        t.expect.near(emitter.Rate, 71)

        host:Destroy()
    end)

    t.test("discovers dynamically added effects and removes departed entries", function()
        local registry = Registry.new(128)
        registry:setActive(true)
        local host, emitter = fixture()
        task.wait()

        for _ = 1, 10 do
            registry:step(nil, nil, Config.Profiles.Performance, 0, os.clock() + 0.05, false)
            if registry.byInstance[emitter] then
                break
            end
        end

        t.expect.truthy(registry.byInstance[emitter])

        host:Destroy()
        task.wait()

        t.expect.falsy(registry.byInstance[emitter])

        registry:destroy()
    end)

    t.test("restores an effect when its host becomes interactive", function()
        local host, emitter = fixture()
        local registry = Registry.new(128)
        registry:setActive(true)
        registry:enqueue(emitter)
        registry:step(nil, nil, Config.Profiles.Performance, 0, os.clock() + 0.05, false)
        local entry = registry.byInstance[emitter]

        registry:evaluate(entry, nil, nil, Config.Profiles.Performance, 1)
        t.expect.near(emitter.Rate, 35)

        host.CanTouch = true
        registry:evaluate(entry, nil, nil, Config.Profiles.Performance, 2)
        t.expect.near(emitter.Rate, 100)

        registry:destroy()
        host:Destroy()
    end)
end
