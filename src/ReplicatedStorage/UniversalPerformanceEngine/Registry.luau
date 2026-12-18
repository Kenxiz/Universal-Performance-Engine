local CollectionService = game:GetService("CollectionService")

local Config = require(script.Parent.Config)
local Effects = require(script.Parent.Effects)
local Octree = require(script.Parent.Octree)

local Registry = {}
Registry.__index = Registry

function Registry.new(limit)
    return setmetatable({
        limit = limit,
        entries = {},
        byInstance = {},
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
        active = false,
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
        self.initial = CollectionService:GetTagged(Config.Tag)
        self.initialIndex = 1
        self.added = CollectionService:GetInstanceAddedSignal(Config.Tag):Connect(function(instance)
            self:enqueue(instance)
        end)
        self.removed = CollectionService:GetInstanceRemovedSignal(Config.Tag):Connect(function(instance)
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
        self.initial = nil
        table.clear(self.work)
        if self.query then
            table.clear(self.query.nodes)
        end
        self.head, self.tail, self.nextQuery = 1, 0, 0
    end
end

function Registry:add(instance)
    if self.byInstance[instance] or not CollectionService:HasTag(instance, Config.Tag) or not instance:IsDescendantOf(game) then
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
    local ok = pcall(Effects.restore, entry)
    if not ok then
        self.errors += 1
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
    local before = entry.applied
    entry.nextCheck = now + (if entry.hidden then 0.24 else 0.12)
    local ok = pcall(Effects.update, entry, camera, view, profile, now)
    if before ~= entry.applied then
        self.changes += 1
    end
    if not ok then
        self.errors += 1
        pcall(Effects.restore, entry)
        entry.conflicted = true
    end
end

function Registry:step(camera, view, profile, now, deadline)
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
            self:add(instance)
            if self.head > self.tail then
                self.head, self.tail = 1, 0
            end
        elseif self.initial then
            local instance = self.initial[self.initialIndex]
            if not instance then
                self.initial = nil
                break
            end
            self.initial[self.initialIndex] = nil
            self.initialIndex += 1
            self:add(instance)
        else
            break
        end
    end
    if camera and view and #self.entries > 0 then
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
    debug.profileend()
end

function Registry:destroy()
    self:setActive(false)
    for i = #self.entries, 1, -1 do
        self:remove(self.entries[i])
    end
end

return Registry
