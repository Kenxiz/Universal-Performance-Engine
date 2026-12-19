local Octree = {}
Octree.__index = Octree

local ROOT = 2048
local LEAF = 64

local function key(x, y, z)
    return x .. "/" .. y .. "/" .. z
end

local function node(origin, size, parent, slot)
    return {
        origin = origin,
        size = size,
        parent = parent,
        slot = slot,
        count = 0,
        children = if size > LEAF then table.create(8) else nil,
        items = if size == LEAF then {} else nil,
    }
end

function Octree.new()
    return setmetatable({ roots = {} }, Octree)
end

function Octree:insert(item, position)
    local x, y, z = math.floor(position.X / ROOT), math.floor(position.Y / ROOT), math.floor(position.Z / ROOT)
    local rootKey = key(x, y, z)
    local current = self.roots[rootKey]

    if not current then
        current = node(Vector3.new(x * ROOT, y * ROOT, z * ROOT), ROOT, nil, rootKey)
        self.roots[rootKey] = current
    end

    while current.children do
        current.count += 1
        local half = current.size * 0.5
        local localPoint = position - current.origin
        local dx = if localPoint.X >= half then 1 else 0
        local dy = if localPoint.Y >= half then 1 else 0
        local dz = if localPoint.Z >= half then 1 else 0
        local slot = 1 + dx + dy * 2 + dz * 4
        local child = current.children[slot]

        if not child then
            child = node(current.origin + Vector3.new(dx, dy, dz) * half, half, current, slot)
            current.children[slot] = child
        end

        current = child
    end

    current.count += 1
    current.items[current.count] = item
    item.spatialNode, item.spatialSlot, item.spatialPosition = current, current.count, position
end

function Octree:update(item, position)
    if item.spatialPosition and (item.spatialPosition - position).Magnitude < 1 then
        return
    end

    if item.spatialNode then
        self:remove(item)
    end

    self:insert(item, position)
end

function Octree:remove(item)
    local current = item.spatialNode

    if not current then
        return
    end

    local last = current.items[current.count]

    current.items[item.spatialSlot] = last
    last.spatialSlot = item.spatialSlot
    current.items[current.count] = nil
    item.spatialNode, item.spatialSlot, item.spatialPosition = nil, nil, nil

    while current do
        current.count -= 1

        if current.count == 0 then
            local siblings = if current.parent then current.parent.children else self.roots
            siblings[current.slot] = nil
        end

        current = current.parent
    end
end

local function intersects(nodeToTest, center, radiusSquared)
    local v = center - nodeToTest.origin
    local size = nodeToTest.size
    local x = v.X - math.clamp(v.X, 0, size)
    local y = v.Y - math.clamp(v.Y, 0, size)
    local z = v.Z - math.clamp(v.Z, 0, size)

    return x * x + y * y + z * z <= radiusSquared
end

function Octree:begin(center, radius, cursor)
    cursor = cursor or { nodes = {}, offsets = {} }
    table.clear(cursor.nodes)
    table.clear(cursor.offsets)
    cursor.center, cursor.radiusSquared = center, radius * radius

    for x = math.floor((center.X - radius) / ROOT), math.floor((center.X + radius) / ROOT) do
        for y = math.floor((center.Y - radius) / ROOT), math.floor((center.Y + radius) / ROOT) do
            for z = math.floor((center.Z - radius) / ROOT), math.floor((center.Z + radius) / ROOT) do
                local branch = self.roots[key(x, y, z)]

                if branch and intersects(branch, center, cursor.radiusSquared) then
                    table.insert(cursor.nodes, branch)
                    table.insert(cursor.offsets, 1)
                end
            end
        end
    end

    return cursor
end

-- Each call visits one node slot or item. A new pass covers concurrent insertions.
function Octree.step(cursor)
    local depth = #cursor.nodes
    local branch = cursor.nodes[depth]

    if not branch then
        return nil
    end

    local slot = cursor.offsets[depth]
    local maximum = if branch.children then 8 else branch.count

    if slot > maximum then
        cursor.nodes[depth], cursor.offsets[depth] = nil, nil

        return nil
    end

    cursor.offsets[depth] = slot + 1

    if branch.items then
        return branch.items[slot]
    end

    local child = branch.children[slot]

    if child and intersects(child, cursor.center, cursor.radiusSquared) then
        cursor.nodes[depth + 1] = child
        cursor.offsets[depth + 1] = 1
    end

    return nil
end

return Octree
