local function equal(actual, expected)
	assert(actual == expected, ("expected %s, got %s"):format(tostring(expected), tostring(actual)))
end

local function near(actual, expected, tolerance)
	assert(type(actual) == "number" and math.abs(actual - expected) <= (tolerance or 1e-6),
		("expected %s near %s"):format(tostring(actual), tostring(expected)))
end

local function runOne(callback, timeout)
	local done, ok, detail = false, false, nil
	local thread = task.spawn(function()
		ok, detail = xpcall(callback, debug.traceback)
		done = true
	end)
	local deadline = os.clock() + timeout
	while not done and os.clock() < deadline do
		task.wait()
	end
	if not done then
		task.cancel(thread)
		return false, "test timed out"
	end
	return ok, detail
end

return function(filter, timeout)
	local totals = { run = 0, passed = 0, failed = 0 }
	for _, caseModule in script.Parent.Cases:GetChildren() do
		if caseModule:IsA("ModuleScript") and (not filter or caseModule.Name:find(filter, 1, true)) then
			local function case(name, callback)
				totals.run += 1
				local ok, detail = runOne(callback, timeout or 5)
				if ok then
					totals.passed += 1
					print(("[PASS] %s > %s"):format(caseModule.Name, name))
				else
					totals.failed += 1
					warn(("[FAIL] %s > %s | %s"):format(caseModule.Name, name, tostring(detail)))
				end
			end
			local ok, detail = pcall(function()
				require(caseModule)({ test = case, expect = { equal = equal, near = near, truthy = assert } })
			end)
			if not ok then
				totals.run += 1
				totals.failed += 1
				warn(("[FAIL] %s could not declare its cases | %s"):format(caseModule.Name, tostring(detail)))
			end
		end
	end
	print(("[SUMMARY] %d run, %d passed, %d failed"):format(totals.run, totals.passed, totals.failed))
	return totals
end
