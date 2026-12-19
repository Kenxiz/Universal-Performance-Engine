local Quality = {}
Quality.__index = Quality

function Quality.new(initialTier)
    return setmetatable({
        tier = initialTier,
        slow = 0,
        fast = 0,
        cooldown = 4,
    }, Quality)
end

function Quality:update(sample, targetFPS, elapsed)
    local target = 1000 / targetFPS

    self.cooldown = math.max(0, self.cooldown - elapsed)

    if elapsed > 2.5 or sample.count < 20 then
        self.fast = 0
        self.slow = 0

        return self.tier
    end

    if sample.p95 > target * 1.26 and sample.mean > target * 1.07 then
        self.slow += elapsed
        self.fast = 0
    elseif sample.p95 < target * 1.07 and sample.mean < target * 1.025 then
        self.fast += elapsed
        self.slow = 0
    else
        self.fast = 0
        self.slow = 0
    end

    if self.cooldown == 0 then
        if self.slow >= 2.5 and self.tier > 1 then
            self.tier -= 1
            self.slow = 0
            self.cooldown = 6
        elseif self.fast >= 12 and self.tier < 3 then
            self.tier += 1
            self.fast = 0
            self.cooldown = 10
        end
    end

    return self.tier
end

return Quality
