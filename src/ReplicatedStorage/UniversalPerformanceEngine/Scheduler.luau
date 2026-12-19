local Config = require(script.Parent.Config)

local Scheduler = {}
Scheduler.__index = Scheduler

local function swap(heap, a, b)
    heap[a], heap[b] = heap[b], heap[a]
    heap[a].index, heap[b].index = a, b
end

local function bubble(heap, index)
    while index > 1 do
        local parent = math.floor(index / 2)

        if heap[parent].due <= heap[index].due then
            break
        end

        swap(heap, parent, index)
        index = parent
    end

    while index * 2 <= #heap do
        local child = index * 2

        if heap[child + 1] and heap[child + 1].due < heap[child].due then
            child += 1
        end

        if heap[index].due <= heap[child].due then
            break
        end

        swap(heap, index, child)
        index = child
    end
end

local function push(heap, job)
    job.index = #heap + 1
    heap[job.index] = job
    bubble(heap, job.index)
end

local function remove(heap, index)
    local last = #heap
    swap(heap, index, last)
    local removed = heap[last]
    heap[last] = nil
    removed.index = nil

    if index < last then
        bubble(heap, index)
    end

    return removed
end

function Scheduler.new()
    return setmetatable({
        jobs = {},
        count = 0,
        time = 0,
        failures = 0,
        overBudget = 0,
    }, Scheduler)
end

function Scheduler:register(options, callback)
    assert(type(callback) == "function", "Expected a work callback")
    assert(typeof(options.position) == "Vector3" or typeof(options.position) == "Instance",
        "Expected Vector3, BasePart, Attachment, or Model position")
    assert(typeof(options.position) == "Vector3" or options.position:IsA("BasePart") or options.position:IsA("Attachment") or options.position:IsA("Model"), "Unsupported work position")
    assert(self.count < 4096, "Work scheduler capacity reached")

    local interval = Config.number(options.interval, 0.08, 0.015, 10)
    local job = {
        callback = callback,
        position = options.position,
        due = self.time,
        interval = interval,
        near = Config.number(options.near, 100, 4, 1024),
        active = true,
    }
    job.far = Config.number(options.far, math.max(300, job.near + 1), job.near + 1, 4096)

    self.count += 1
    push(self.jobs, job)

    return function()
        if job.active then
            job.active = false
            self.count -= 1

            if job.index then
                remove(self.jobs, job.index)
            end
        end
    end
end

local function positionOf(anchor)
    if typeof(anchor) == "Vector3" then
        return anchor
    elseif not anchor:IsDescendantOf(workspace) then
        return nil
    elseif anchor:IsA("Attachment") then
        return anchor.WorldPosition
    end

    return anchor:GetPivot().Position
end

function Scheduler:step(dt, reference, tier, deadline, clock)
    clock = clock or os.clock
    self.time += dt
    local now = self.time
    local jobs = self.jobs

    for _ = 1, 24 do
        if not jobs[1] or jobs[1].due > now or clock() >= deadline then
            break
        end

        local job = remove(jobs, 1)
        local position = positionOf(job.position)
        local multiplier, band = 8, "Dormant"

        if position then
            local distance = if reference then (position - reference).Magnitude else 0

            if distance <= job.near then
                multiplier, band = 1, "Near"
            elseif distance <= job.far then
                multiplier, band = 3, "Mid"
            else
                multiplier, band = 8, "Far"
            end

            if tier == 1 and band ~= "Near" then
                multiplier *= 1.5
            end

            local elapsed = if job.last then now - job.last else job.interval
            job.last = now
            local thread = coroutine.create(job.callback)
            local started = clock()
            local ok, detail = coroutine.resume(thread, elapsed, band)

            if clock() - started > 0.002 then
                self.overBudget += 1
            end

            if not ok or coroutine.status(thread) ~= "dead" then
                if ok then
                    coroutine.close(thread)
                    detail = "work callbacks must return without yielding"
                end

                self.failures += 1

                if job.active then
                    job.active = false
                    self.count -= 1
                end

                warn("[UPE] Work callback removed: " .. tostring(detail))
            end
        end

        if job.active then
            job.due = now + job.interval * multiplier
            push(jobs, job)
        end
    end
end

return Scheduler
