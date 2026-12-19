local Stats = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")

local DeviceCapabilities = {}

local function read(getter)
    local ok, value = pcall(getter)

    return if ok then value else nil
end

function DeviceCapabilities.read(camera)
    local viewport = if camera then camera.ViewportSize else Vector2.zero
    local touch = UserInputService.TouchEnabled
    local keyboard = UserInputService.KeyboardEnabled
    local device = if touch and not keyboard then "Mobile" elseif touch then "Hybrid" else "Desktop"

    return {
        device = device,
        touch = touch,
        keyboard = keyboard,
        viewport = viewport,
        memoryMb = read(function()
            return Stats:GetTotalMemoryUsageMb()
        end),
        preferredInput = read(function()
            return tostring(UserInputService.PreferredInput)
        end),
    }
end

return DeviceCapabilities
