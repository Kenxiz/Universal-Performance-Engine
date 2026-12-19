local Octree = require(game.ReplicatedStorage.UniversalPerformanceEngine.Octree)

local function collect(tree, center, radius)
    local found = {}
    local cursor = tree:begin(center, radius)

    for _ = 1, 512 do
        if #cursor.nodes == 0 then
            return found
        end

        local value = Octree.step(cursor)

        if value then
            found[value] = true
        end
    end

    error("spatial query did not terminate")
end

return function(t)
    -- Querying at a root boundary reaches both adjacent octants.
    t.test("includes nearby entries on both sides of zero", function()
        local tree = Octree.new()
        local a, b, c = {}, {}, {}

        tree:insert(a, Vector3.new(-2, 0, 0))
        tree:insert(b, Vector3.new(2, 0, 0))
        tree:insert(c, Vector3.new(6000, 0, 0))

        local found = collect(tree, Vector3.zero, 20)

        t.expect.equal(found[a], true)
        t.expect.equal(found[b], true)
        t.expect.equal(found[c], nil)
    end)

    -- Removing a non-final member leaves the replacement addressable.
    t.test("removes relocated leaf members without stale results", function()
        local tree = Octree.new()
        local a, b = {}, {}

        tree:insert(a, Vector3.zero)
        tree:insert(b, Vector3.one)
        tree:remove(a)

        t.expect.equal(collect(tree, Vector3.zero, 3)[b], true)

        tree:remove(b)

        t.expect.equal(next(collect(tree, Vector3.zero, 3)), nil)
    end)
end
