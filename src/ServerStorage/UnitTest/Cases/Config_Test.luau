local Config = require(game.ReplicatedStorage.UniversalPerformanceEngine.Config)

return function(t)
    -- Invalid modes fall back to monitoring so a bad attribute cannot enable mutations.
    t.test("falls back to monitor for an invalid mode", function()
        t.expect.equal(Config.mode("unexpected"), "Monitor")
    end)

    -- Numeric configuration is clamped to the safe runtime range.
    t.test("clamps numeric configuration", function()
        t.expect.equal(Config.number(999, 1, 0, 10), 10)
        t.expect.equal(Config.number(-1, 1, 0, 10), 0)
    end)

    -- Explicit profile names remain stable for attributes and public callers.
    t.test("accepts supported profile names", function()
        t.expect.equal(Config.preference("Performance"), "Performance")
        t.expect.equal(Config.preference("unknown"), "Auto")
    end)
end
