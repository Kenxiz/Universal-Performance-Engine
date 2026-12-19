local Audit = require(game.ReplicatedStorage.UniversalPerformanceEngine.Audit)

return function(t)
    -- Audits tell callers when a hard scan limit truncated the report.
    t.test("reports the scan cap explicitly", function()
        local audit = Audit.new(1)

        t.expect.equal(audit:step(os.clock() + 1), true)

        local result = audit:report()

        t.expect.equal(result.visited, 1)
        t.expect.equal(result.capped, true)
        t.expect.equal(result.complete, false)
    end)

    -- An exhausted slice preserves the scan for later frames.
    t.test("defers work when the time slice is exhausted", function()
        local audit = Audit.new(1)

        t.expect.equal(audit:step(0), false)
        t.expect.equal(audit:report().visited, 0)
        t.expect.equal(audit:step(os.clock() + 1), true)
    end)
end
