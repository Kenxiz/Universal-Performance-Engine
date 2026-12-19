local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Stats = game:GetService("Stats")

local Config = require(script.Parent.Config)

local Audit = {}
Audit.__index = Audit

local function readProperty(instance, name)
    return instance[name]
end

function Audit:_native(instance, property)
    if self.unavailable[property] then
        return nil
    end

    local ok, value = pcall(readProperty, instance, property)

    if ok then
        return value
    end

    self.unavailable[property] = true

    return nil
end

function Audit.readStats()
    local function read(get)
        local ok, value = pcall(get)

        return if ok and type(value) == "number" and value == value and math.abs(value) < math.huge then value else nil
    end

    return {
        memoryMb = read(function()
            return Stats:GetTotalMemoryUsageMb()
        end),
        drawCalls = read(function()
            return Stats.SceneDrawcallCount
        end),
        triangles = read(function()
            return Stats.SceneTriangleCount
        end),
        gpuMs = read(function()
            return Stats.RenderGPUFrameTime * 1000
        end),
        cpuMs = read(function()
            return Stats.RenderCPUFrameTime * 1000
        end),
    }
end

function Audit.new(limit)
    return setmetatable({
        limit = Config.number(limit, 250000, 1, 1000000),
        visited = 0,
        frames = { { items = { workspace, Lighting }, cursor = 1 } },
        classes = {},
        meshNames = {},
        meshNameCount = 0,
        meshCandidates = 0,
        preciseMeshes = 0,
        meshNameLimit = false,
        streamingModels = 0,
        emitters = 0,
        emissionRate = 0,
        optedIn = 0,
        shadowLights = 0,
        surfaceAppearances = 0,
        materialVariants = 0,
        meshParts = 0,
        unionOperations = 0,
        terrains = 0,
        started = os.clock(),
        done = false,
        capped = false,
        unavailable = {},
    }, Audit)
end

function Audit:step(deadline)
    for _ = 1, 120 do
        if self.done or os.clock() >= deadline then
            break
        end

        local depth = #self.frames
        local frame = self.frames[depth]

        if not frame or self.visited >= self.limit then
            self.done = true
            self.capped = frame ~= nil
            table.clear(self.frames)
            break
        end

        local instance = frame.items[frame.cursor]

        if not instance then
            self.frames[depth] = nil
            continue
        end

        -- Release references to siblings as soon as they are visited.
        frame.items[frame.cursor] = nil
        frame.cursor += 1
        self.visited += 1
        local className = instance.ClassName
        self.classes[className] = (self.classes[className] or 0) + 1
        if instance:IsA("MeshPart") then
            self.meshParts += 1
        elseif instance:IsA("SurfaceAppearance") then
            self.surfaceAppearances += 1
        elseif instance:IsA("MaterialVariant") then
            self.materialVariants += 1
        elseif instance:IsA("UnionOperation") then
            self.unionOperations += 1
        elseif instance:IsA("Terrain") then
            self.terrains += 1
        end

        if instance:IsA("MeshPart") then
            if self:_native(instance, "RenderFidelity") == Enum.RenderFidelity.Precise then
                self.preciseMeshes += 1
            end

            local name = instance.Name
            local id = self:_native(instance, "MeshId")
            local record = self.meshNames[name]

            if id and record and not record.mismatch and record.id ~= id then
                record.mismatch = true
                self.meshCandidates += 1
            elseif id and not record and self.meshNameCount < 512 then
                self.meshNames[name] = { id = id }
                self.meshNameCount += 1
            elseif id and not record then
                self.meshNameLimit = true
            end
        elseif instance:IsA("Model") then
            local lod = self:_native(instance, "LevelOfDetail")

            if lod and lod ~= Enum.ModelLevelOfDetail.Automatic then
                self.streamingModels += 1
            end
        elseif instance:IsA("ParticleEmitter") then
            self.emitters += 1
            if instance.Enabled then
                self.emissionRate += instance.Rate
            end
        elseif instance:IsA("Light") and instance.Shadows and instance.Enabled then
            self.shadowLights += 1
        end

        if CollectionService:HasTag(instance, Config.Tag) then
            self.optedIn += 1
        end

        local children = instance:GetChildren()

        if #children > 0 then
            self.frames[depth + 1] = { items = children, cursor = 1 }
        end
    end

    return self.done
end

function Audit:report()
    local recommendations = {}
    local streaming = self:_native(workspace, "StreamingEnabled")
    local minRadius = self:_native(workspace, "StreamingMinRadius")
    local targetRadius = self:_native(workspace, "StreamingTargetRadius")

    if streaming == false then
        table.insert(recommendations, "Evaluate instance streaming on a duplicate place with spawn, teleport, and persistent-model tests.")
    end

    if self.preciseMeshes > 0 then
        table.insert(recommendations, "Review Precise mesh render fidelity on distant or incidental assets.")
    end

    if self.meshCandidates > 0 then
        table.insert(recommendations, "Compare same-name meshes with different IDs before consolidating assets for native instancing.")
    end

    if self.emitters > 0 or self.shadowLights > 0 then
        table.insert(recommendations, "Profile particle passes and shadow-casting lights. Tag only approved decorative effects.")
    end

    if self.meshParts > 0 and self.surfaceAppearances == 0 then
        table.insert(recommendations, "Review high-value MeshParts for authored SurfaceAppearance PBR maps before adding runtime visual effects.")
    end

    if self.materialVariants > 0 then
        table.insert(recommendations, "Compare MaterialVariant reuse across nearby assets to reduce material variation without changing geometry.")
    end

    if streaming and (self.classes.Model or 0) > 0 then
        table.insert(recommendations, "Evaluate authored SLIM on suitable background models and validate the streamed transition.")
    end

    return {
        scope = "Current DataModel view of Workspace and Lighting. Under streaming, a client sees a partial world.",
        visited = self.visited,
        complete = self.done and not self.capped,
        capped = self.capped,
        seconds = os.clock() - self.started,
        classes = table.clone(self.classes),
        streaming = {
            enabled = streaming,
            minimumRadius = minRadius,
            targetRadius = targetRadius,
            explicitModelLOD = if not self.unavailable.LevelOfDetail then self.streamingModels else nil,
        },
        preciseMeshes = self.preciseMeshes,
        sameNameDifferentMeshId = self.meshCandidates,
        materials = {
            meshParts = self.meshParts,
            surfaceAppearances = self.surfaceAppearances,
            materialVariants = self.materialVariants,
            unionOperations = self.unionOperations,
            terrains = self.terrains,
        },
        meshNameLimit = self.meshNameLimit,
        emitters = self.emitters,
        observedEmissionRate = self.emissionRate,
        shadowLights = self.shadowLights,
        tagged = self.optedIn,
        stats = Audit.readStats(),
        recommendations = recommendations,
        unavailable = table.clone(self.unavailable),
    }
end

return Audit
