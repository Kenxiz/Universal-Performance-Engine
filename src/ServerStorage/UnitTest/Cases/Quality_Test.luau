local Quality = require(game.ReplicatedStorage.UniversalPerformanceEngine.Quality)

return function(t)
    local slow = { count = 35, mean = 28, p95 = 43 }
    local fast = { count = 60, mean = 16.2, p95 = 16.7 }

    -- Short spikes leave the tier unchanged.
    t.test("ignores isolated slow windows", function()
        local quality = Quality.new(3)

        for _ = 1, 8 do
            quality:update(slow, 60, 1)
            t.expect.equal(quality:update(fast, 60, 1), 3)
        end
    end)

    -- Sustained overload reduces detail one tier at a time.
    t.test("steps down under sustained pressure", function()
        local quality = Quality.new(3)

        for _ = 1, 4 do
            quality:update(slow, 60, 1)
        end

        t.expect.equal(quality.tier, 2)
        t.expect.equal(quality:update(slow, 60, 1), 2)
    end)

    -- Recovery requires a continuous headroom window.
    t.test("waits for stable headroom before recovering", function()
        local quality = Quality.new(1)

        for _ = 1, 11 do
            t.expect.equal(quality:update(fast, 60, 1), 1)
        end

        t.expect.equal(quality:update(fast, 60, 1), 2)
    end)

    -- Sparse or suspended sampling cannot lower the tier.
    t.test("ignores suspended windows", function()
        local quality = Quality.new(3)

        for _ = 1, 8 do
            t.expect.equal(quality:update(slow, 60, 4), 3)
        end
    end)
end
