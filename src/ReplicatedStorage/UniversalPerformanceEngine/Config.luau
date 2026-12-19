local Config = {}

Config.Tag = "UPE_AdaptiveEffect"
Config.Profiles = table.freeze({
    Fidelity = table.freeze({
        tier = 3,
        rate = 1,
        cohort = 4,
        distance = 640,
        near = 44,
        workMs = 0.55,
        checks = 112,
        modelLod = "Automatic",
        fade = 0,
    }),
    Balanced = table.freeze({
        tier = 2,
        rate = 0.65,
        cohort = 3,
        distance = 440,
        near = 36,
        workMs = 0.4,
        checks = 80,
        modelLod = "Automatic",
        fade = 0.15,
    }),
    Performance = table.freeze({
        tier = 1,
        rate = 0.35,
        cohort = 2,
        distance = 280,
        near = 28,
        workMs = 0.28,
        checks = 48,
        modelLod = "StreamingMesh",
        fade = 0.35,
    }),
})
Config.Tiers = table.freeze({ "Performance", "Balanced", "Fidelity" })

function Config.mode(value)
    if value == "Adaptive" then
        return "Automatic"
    end

    if value == "Automatic" or value == "Advanced" or value == "Off" then
        return value
    end

    return "Monitor"
end

function Config.preference(value)
    if value == "Auto" or Config.Profiles[value] then
        return value
    end

    return "Auto"
end

function Config.number(value, default, minimum, maximum)
    if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then
        return default
    end

    return math.clamp(value, minimum, maximum)
end

function Config.boolean(value, default)
    return if type(value) == "boolean" then value else default
end

return table.freeze(Config)
