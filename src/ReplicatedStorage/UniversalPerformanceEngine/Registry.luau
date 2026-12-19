local Classification = require(script.Parent.Classification)
local Effects = require(script.Parent.Effects)
local Octree = require(script.Parent.Octree)

local Registry = {}
Registry.__index = Registry

function Registry.new(limit)
    return setmetatable({
        limit = limit,
        entries = {},
        byInstance = {},
        seen = setmetatable({}, { __mode = "k" }),
        work = {},
        head = 1,
        tail = 0,
        index = Octree.new(),
        spatialCount = 0,
        scan = 1,
        nextQuery = 0,
        skipped = 0,
        errors = 0,
        changes = 0,
        discovered = 0,
        inspected = 0,
        eligible = 0,
        excluded = 0,
        uncertain = 0,
        ownedCount = 0,
        active = false,
        profile = nil,
    }, Registry)
end

function Registry:enqueue(instance)
    if self.tail - self.head + 1 >= self.limit * 2 then
        self.skipped += 1

        return
    end

    self.tail += 1
    self.work[self.tail] = instance
end

function Registry:setActive(active)
    if self.active == active then
        return
    end

    self.active = active
    if active then
        self.initial = { { items = { workspace, game:GetService("Lighting") }, cursor = 1 } }
        self.added = workspace.DescendantAdded:Connect(function(instance)
            self:enqueue(instance)
        end)

        self.removed = workspace.DescendantRemoving:Connect(function(instance)
            local entry = self.byInstance[instance]

            if entry then
                self:remove(entry)
            end
        end)

        self.lightingAdded = game:GetService("Lighting").DescendantAdded:Connect(function(instance)
            self:enqueue(instance)
        end)

        self.lightingRemoved = game:GetService("Lighting").DescendantRemoving:Connect(function(instance)
            local entry = self.byInstance[instance]

            if entry then
                self:remove(entry)
            end
        end)
    else
        if self.added then
            self.added:Disconnect()
            self.added = nil
        end

        if self.removed then
            self.removed:Disconnect()
            self.removed = nil
        end

        if self.lightingAdded then
            self.lightingAdded:Disconnect()
            self.lightingAdded = nil
        end

        if self.lightingRemoved then
            self.lightingRemoved:Disconnect()
            self.lightingRemoved = nil
        end

        self.initial = nil
        table.clear(self.work)
        if self.query then
            table.clear(self.query.nodes)
        end

        self.head, self.tail, self.nextQuery = 1, 0, 0
    end
end

function Registry:add(instance)
    if self.byInstance[instance] or not instance:IsDescendantOf(game) then
        return
    end

    local classification = Classification.inspect(instance)

    if classification and not self.seen[instance] then
        self.seen[instance] = true
        self.discovered += 1
        if classification.category == "excluded" or classification.category == "protected" then
            self.excluded += 1
        elseif classification.category == "uncertain" then
            self.uncertain += 1
        else
            self.eligible += 1
        end
    end

    if not classification or (classification.category ~= "safe" and classification.category ~= "approved") then
        return
    end

    local entry = Effects.create(instance)

    if not entry then
        return
    end

    if #self.entries >= self.limit then
        self.skipped += 1

        return
    end

    entry.slot = #self.entries + 1
    entry.classification = classification
    entry.nextClassify = 0
    self.entries[entry.slot] = entry
    self.byInstance[instance] = entry
    if entry.property == "Rate" and instance:GetAttribute("UPE_Static") == true then
        local position = Effects.position(entry)

        if position then
            self.index:insert(entry, position)
            self.spatialCount += 1
        end
    end
end

function Registry:refreshSpatial(deadline)
    if self.spatialCount == 0 then
        return
    end

    for _ = 1, 12 do
        if os.clock() >= deadline then
            return
        end

        if self.scan > #self.entries then
            self.scan = 1
        end

        local entry = self.entries[self.scan]
        self.scan += 1
        if entry and entry.spatialNode then
            local position = Effects.position(entry)

            if position then
                self.index:update(entry, position)
            end
        end
    end
end

function Registry:remove(entry)
    local wasOwned = entry.owned
    local ok = pcall(Effects.restore, entry)

    if not ok then
        self.errors += 1
    end

    if wasOwned then
        self.ownedCount -= 1
    end

    if entry.spatialNode then
        self.index:remove(entry)
        self.spatialCount -= 1
    end

    local entries = self.entries
    local last = entries[#entries]

    last.slot = entry.slot
    entries[entry.slot] = last
    entries[#entries] = nil
    self.byInstance[entry.instance] = nil
    entry.slot = nil
end

function Registry:evaluate(entry, camera, view, profile, now)
    if not entry.slot or entry.conflicted or now < entry.nextCheck then
        return
    end

    local classification = entry.classification

    if now >= entry.nextClassify then
        classification = Classification.inspect(entry.instance)
        entry.classification = classification
        entry.nextClassify = now + 1
    end

    if not classification or (classification.category ~= "safe" and classification.category ~= "approved") then
        local wasOwned = entry.owned
        local ok = pcall(Effects.restore, entry)

        if not ok then
            self.errors += 1
        end

        if wasOwned then
            self.ownedCount -= 1
        end

        entry.nextCheck = now + 1

        return
    end

    if not Effects.shouldEvaluate(entry, profile) then
        entry.nextCheck = now + 0.5

        return
    end

    local before = entry.applied
    local wasOwned = entry.owned

    entry.nextCheck = now + (if entry.hidden then 0.24 else 0.12)
    local ok = pcall(Effects.update, entry, camera, view, profile, now)

    if before ~= entry.applied then
        self.changes += 1
    end

    if wasOwned ~= entry.owned then
        self.ownedCount += if entry.owned then 1 else -1
    end

    if not ok then
        self.errors += 1
        pcall(Effects.restore, entry)
        entry.conflicted = true
    end
end

function Registry:step(camera, view, profile, now, deadline, apply)
    if self.profile ~= profile then
        self.profile = profile
        self.scan = 1
    end

    debug.profilebegin("UPE.Effects")
    if not self.active then
        for _ = 1, 96 do
            local entry = self.entries[#self.entries]

            if not entry or os.clock() >= deadline then
                break
            end

            self:remove(entry)
        end

        debug.profileend()

        return
    end

    for _ = 1, 24 do
        if os.clock() >= deadline then
            break
        end

        if self.head <= self.tail then
            local instance = self.work[self.head]
            self.work[self.head] = nil
            self.head += 1
            self.inspected += 1
            self:add(instance)

            if self.head > self.tail then
                self.head, self.tail = 1, 0
            end
        elseif self.initial then
            local depth = #self.initial
            local frame = self.initial[depth]
            local instance = frame and frame.items[frame.cursor]

            if not instance then
                self.initial[depth] = nil
                if depth == 1 then
                    self.initial = nil
                end

                continue
            end

            frame.items[frame.cursor] = nil
            frame.cursor += 1
            self.inspected += 1
            self:add(instance)
            local children = instance:GetChildren()

            if #children > 0 then
                self.initial[depth + 1] = { items = children, cursor = 1 }
            end
        else
            break
        end
    end

    if apply and camera and view and #self.entries > 0 then
        self:refreshSpatial(deadline)
        if self.spatialCount > 0 then
            local focus = view.predicted
            local jump = self.query and (self.query.center - focus).Magnitude > 90

            if jump or (now >= self.nextQuery and (not self.query or #self.query.nodes == 0)) then
                self.query = self.index:begin(focus, math.min(profile.distance + 80, 720), self.query)
                self.nextQuery = now + 0.12
            end

            local queryDeadline = math.min(os.clock() + (profile.workMs * 0.00022), deadline)

            for _ = 1, profile.checks do
                if not self.query or #self.query.nodes == 0 or os.clock() >= queryDeadline then
                    break
                end

                local entry = Octree.step(self.query)

                if entry then
                    self:evaluate(entry, camera, view, profile, now)
                end
            end
        end

        for _ = 1, math.min(profile.checks, #self.entries) do
            if os.clock() >= deadline then
                break
            end

            if self.scan > #self.entries then
                self.scan = 1
            end

            local entry = self.entries[self.scan]
            self.scan += 1

            self:evaluate(entry, camera, view, profile, now)
        end
    end

    if not apply and self.ownedCount > 0 then
        for _ = 1, 96 do
            local entry = self.entries[self.scan]

            if not entry or os.clock() >= deadline then
                self.scan = 1
                break
            end

            self.scan += 1
            if entry.owned then
                local wasOwned = entry.owned
                local ok = pcall(Effects.restore, entry)

                if not ok then
                    self.errors += 1
                end

                if wasOwned then
                    self.ownedCount -= 1
                end
            end
        end
    end

    debug.profileend()
end

function Registry:destroy()
    self:setActive(false)
    for i = #self.entries, 1, -1 do
        self:remove(self.entries[i])
    end
end

return Registry
