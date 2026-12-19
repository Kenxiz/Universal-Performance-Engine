local Scheduler = require(game.ReplicatedStorage.UniversalPerformanceEngine.Scheduler)

local function noTimeCost()
    return 0
end

return function(t)
    -- Near work runs more frequently using the same input interval.
    t.test("runs near work more often than distant work", function()
        local scheduler = Scheduler.new()
        local near, far = 0, 0
        scheduler:register({
            position = Vector3.one,
            interval = 0.1,
        }, function(_, band)
            t.expect.equal(band, "Near")
            near += 1
        end)

        scheduler:register({
            position = Vector3.new(2000, 0, 0),
            interval = 0.1,
        }, function(_, band)
            t.expect.equal(band, "Far")
            far += 1
        end)

        for _ = 1, 50 do
            scheduler:step(0.05, Vector3.zero, 2, 1, noTimeCost)
        end

        t.expect.truthy(near >= 18 and far >= 3 and near > far * 3)
    end)

    -- Exhausted frame budgets defer tasks instead of dropping them.
    t.test("defers work when the budget is already spent", function()
        local scheduler = Scheduler.new()
        local ran = false
        scheduler:register({
            position = Vector3.zero,
        }, function()
            ran = true
        end)

        scheduler:step(0.02, Vector3.zero, 2, 0, noTimeCost)
        t.expect.equal(ran, false)
        scheduler:step(0.02, Vector3.zero, 2, 1, noTimeCost)
        t.expect.equal(ran, true)
    end)

    -- Cancellation is safe during the callback and idempotent thereafter.
    t.test("accepts self-cancellation during execution", function()
        local scheduler = Scheduler.new()
        local count = 0
        local cancel
        cancel = scheduler:register({
            position = Vector3.zero,
        }, function()
            count += 1
            cancel()
        end)

        scheduler:step(0.1, Vector3.zero, 2, 1, noTimeCost)
        cancel()
        scheduler:step(5, Vector3.zero, 2, 1, noTimeCost)
        t.expect.equal(count, 1)
    end)
end
