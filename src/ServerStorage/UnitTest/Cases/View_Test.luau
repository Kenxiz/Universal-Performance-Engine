local View = require(game.ReplicatedStorage.UniversalPerformanceEngine.View)

return function(t)
    local view = View.capture({
        CFrame = CFrame.identity,
        FieldOfView = 60,
        ViewportSize = Vector2.new(1200, 800),
    }, Vector3.zero)

    -- Conservative bounds include a sphere intersecting the near plane.
    t.test("retains sphere intersecting the near plane", function()
        t.expect.equal(View.sphereInFrustum(view, Vector3.new(0, 0, 0.5), 1), true)
    end)

    -- A sphere entirely behind a camera is ineligible for frustum work.
    t.test("rejects a sphere wholly behind the camera", function()
        t.expect.equal(View.sphereInFrustum(view, Vector3.new(0, 0, 20), 2), false)
    end)

    -- Teleports never extrapolate the old motion vector.
    t.test("drops prediction on a camera jump", function()
        local current = Vector3.new(150, 0, 0)

        t.expect.equal(View.predictedPosition(current, Vector3.zero, 0.016), current)
    end)

    -- Continuous motion receives bounded look-ahead.
    t.test("caps look-ahead during fast continuous motion", function()
        local current = Vector3.new(60, 0, 0)

        t.expect.equal(View.predictedPosition(current, Vector3.zero, 0.016), Vector3.new(96, 0, 0))
    end)
end
