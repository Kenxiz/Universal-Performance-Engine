local function formatValue(value)
    return if type(value) == "string" then string.format("%q", value) else tostring(value)
end

local expect = {}

function expect.equal(actual, expected)
    assert(actual == expected, ("expected %s, got %s"):format(formatValue(expected), formatValue(actual)))
end

function expect.near(actual, expected, tolerance)
    assert(type(actual) == "number" and math.abs(actual - expected) <= (tolerance or 1e-6), ("expected %s near %s"):format(formatValue(expected), formatValue(actual)))
end

function expect.truthy(value)
    assert(value ~= nil and value ~= false, ("expected truthy, got %s"):format(formatValue(value)))
end

function expect.falsy(value)
    assert(not value, ("expected falsy, got %s"):format(formatValue(value)))
end

function expect.throws(callback)
    local ok, detail = pcall(callback)

    assert(not ok, "expected the callback to throw")

    return detail
end

local function deepEqual(actual, expected)
    if actual == expected then
        return true
    end

    if type(actual) ~= "table" or type(expected) ~= "table" then
        return false
    end

    for key, value in actual do
        if not deepEqual(value, expected[key]) then
            return false
        end
    end

    for key in expected do
        if actual[key] == nil then
            return false
        end
    end

    return true
end

function expect.deepEqual(actual, expected)
    assert(deepEqual(actual, expected), "tables are not deeply equal")
end

local function runOne(callback, timeout)
    local done, ok, detail = false, false, nil
    local thread = task.spawn(function()
        ok, detail = xpcall(callback, debug.traceback)
        done = true
    end)

    local started = os.clock()
    local deadline = started + timeout

    while not done and os.clock() < deadline do
        task.wait()
    end

    local elapsed = os.clock() - started

    if not done then
        task.cancel(thread)

        return false, "test timed out", elapsed
    end

    return ok, detail, elapsed
end

return function(filter, timeout)
    local totals = {
        run = 0,
        passed = 0,
        failed = 0,
    }
    local started = os.clock()

    for _, caseModule in script.Parent.Cases:GetChildren() do
        if caseModule:IsA("ModuleScript") and (not filter or caseModule.Name:find(filter, 1, true)) then
            local okRequire, caseFunction = pcall(require, caseModule)

            if not okRequire or type(caseFunction) ~= "function" then
                totals.run += 1
                totals.failed += 1
                warn(("[FAIL] %s could not load its cases | %s"):format(caseModule.Name, tostring(caseFunction)))
            else
                local function case(name, callback)
                    totals.run += 1
                    local ok, detail, elapsed = runOne(callback, timeout or 5)

                    if ok then
                        totals.passed += 1
                        print(("[PASS] %s > %s (%.3fs)"):format(caseModule.Name, name, elapsed))
                    else
                        totals.failed += 1
                        warn(("[FAIL] %s > %s (%.3fs) | %s"):format(caseModule.Name, name, elapsed, tostring(detail)))
                    end
                end

                local okRun, runDetail = pcall(caseFunction, { test = case, expect = expect })

                if not okRun then
                    totals.run += 1
                    totals.failed += 1
                    warn(("[FAIL] %s could not declare its cases | %s"):format(caseModule.Name, tostring(runDetail)))
                end
            end
        end
    end

    totals.seconds = os.clock() - started
    print(("[SUMMARY] %d run, %d passed, %d failed, %.3fs"):format(totals.run, totals.passed, totals.failed, totals.seconds))

    return totals
end
