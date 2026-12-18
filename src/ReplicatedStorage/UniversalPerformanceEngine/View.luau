local View = {}

function View.capture(camera, predictedPosition)
    local height = camera.ViewportSize.Y
    local width = camera.ViewportSize.X
    local y = math.tan(math.rad(camera.FieldOfView * 0.5))
    local x = y * math.max(width / math.max(height, 1), 0.2)
    x *= 1.18
    y *= 1.18
    return {
        cframe = camera.CFrame,
        predicted = predictedPosition,
        x = x, y = y,
        xRadius = math.sqrt(1 + x * x),
        yRadius = math.sqrt(1 + y * y),
        usable = width > 1 and height > 1,
    }
end

function View.sphereInFrustum(view, center, radius)
    if not view.usable then
        return true
    end
    local point = view.cframe:PointToObjectSpace(center)
    local depth = -point.Z
    return depth >= -radius
        and math.abs(point.X) <= depth * view.x + radius * view.xRadius
        and math.abs(point.Y) <= depth * view.y + radius * view.yRadius
end

function View.predictedPosition(current, previous, elapsed)
    if elapsed <= 0.002 or elapsed > 0.25 then
        return current
    end
    local change = current - previous
    local distance = change.Magnitude
    if distance < 0.01 or distance > 72 then
        return current
    end
    return current + change / distance * math.min(distance * 0.16 / elapsed, 36)
end

return View
