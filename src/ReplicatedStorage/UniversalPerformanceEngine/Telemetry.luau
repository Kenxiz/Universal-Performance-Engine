local Telemetry = {}
Telemetry.__index = Telemetry

function Telemetry.new(capacity)
    return setmetatable({
        capacity = capacity,
        count = 0,
        cursor = 0,
        sum = 0,
        frames = table.create(capacity),
        scratch = table.create(capacity),
    }, Telemetry)
end

function Telemetry:push(seconds)
    if seconds <= 0 or seconds ~= seconds or seconds == math.huge then
        return
    end

    local milliseconds = seconds * 1000
    local cursor = self.cursor % self.capacity + 1

    self.sum += milliseconds - (self.frames[cursor] or 0)
    self.frames[cursor] = milliseconds
    self.count = math.min(self.count + 1, self.capacity)
    self.cursor = cursor
end

function Telemetry:reset()
    table.clear(self.frames)
    self.count, self.cursor, self.sum = 0, 0, 0
end

function Telemetry:snapshot()
    local count = self.count
    local scratch = self.scratch
    table.clear(scratch)
    table.move(self.frames, 1, count, 1, scratch)
    table.sort(scratch)
    local mean = if count > 0 then self.sum / count else 0

    return {
        count = count,
        mean = mean,
        fps = if mean > 0 then 1000 / mean else 0,
        p50 = scratch[math.ceil(count * 0.5)] or 0,
        p95 = scratch[math.ceil(count * 0.95)] or 0,
        p99 = scratch[math.ceil(count * 0.99)] or 0,
        max = scratch[count] or 0,
    }
end

return Telemetry
