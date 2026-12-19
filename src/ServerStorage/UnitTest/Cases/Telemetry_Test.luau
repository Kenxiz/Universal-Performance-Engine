local Telemetry = require(game.ReplicatedStorage.UniversalPerformanceEngine.Telemetry)

return function(t)
    -- Report window eviction and invalid samples correctly.
    t.test("retains the newest values in the fixed window", function()
        local window = Telemetry.new(3)

        for _, sample in { 0.01, 0.02, 0.03, 0.04, 0, math.huge, 0 / 0 } do
            window:push(sample)
        end

        local report = window:snapshot()

        t.expect.equal(report.count, 3)
        t.expect.near(report.p50, 30)
        t.expect.near(report.p95, 40)
        t.expect.near(report.fps, 1000 / 30)
    end)

    -- Reset removes all prior timing data.
    t.test("resets to an empty report", function()
        local window = Telemetry.new(4)

        window:push(0.016)
        window:reset()

        t.expect.equal(window:snapshot().count, 0)
    end)
end
