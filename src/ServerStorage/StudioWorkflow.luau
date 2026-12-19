local RunService = game:GetService("RunService")

local StudioWorkflow = {}
local backups = {}

local function editable()
    assert(RunService:IsStudio() and not RunService:IsRunning(), "StudioWorkflow only changes an Edit-mode place")
end

local function candidate(model)
    if model:GetAttribute("UPE_Exclude") == true or model:FindFirstChildWhichIsA("Humanoid", true) or model:FindFirstChildWhichIsA("BaseScript", true) or model:FindFirstChildWhichIsA("Constraint", true) or model:FindFirstChildWhichIsA("ProximityPrompt", true) or model:FindFirstChildWhichIsA("ClickDetector", true) then
        return false
    end

    local parts = 0

    for _, descendant in model:GetDescendants() do
        if descendant:IsA("BasePart") then
            if not descendant.Anchored then
                return false
            end

            parts += 1
        end
    end

    return parts >= 4
end

function StudioWorkflow.analyze(limit)
    editable()

    local report = {
        inspected = 0,
        staticModelCandidates = {},
        streamingEnabled = workspace.StreamingEnabled,
        recommendations = {},
        capped = false,
    }
    local maxInstances = math.clamp(limit or 250000, 1, 1000000)
    local stack = { workspace }

    while #stack > 0 do
        local instance = stack[#stack]

        stack[#stack] = nil
        report.inspected += 1

        if report.inspected >= maxInstances then
            report.capped = #stack > 0
            break
        end

        if instance:IsA("Model") and candidate(instance) then
            table.insert(report.staticModelCandidates, { path = instance:GetFullName(), instance = instance, current = instance.LevelOfDetail, risk = "visual transition requires inspection", benefit = "potential distant rendering and streaming savings" })
        end

        for _, child in instance:GetChildren() do
            table.insert(stack, child)
        end
    end

    if not report.streamingEnabled then
        table.insert(report.recommendations, "Evaluate StreamingEnabled in a duplicate place with spawn and teleport tests before applying model LOD.")
    end

    if #report.staticModelCandidates > 0 then
        table.insert(report.recommendations, "Preview selected static models using native SLIM where the beta is available. Inspect visual transitions before publishing.")
    end

    return report
end

function StudioWorkflow.apply(report, approved)
    editable()
    assert(type(report) == "table" and type(approved) == "table", "Expected an analysis report and approved model paths")

    local result = { applied = {}, skipped = {}, errors = {} }

    if not workspace.StreamingEnabled then
        table.insert(result.errors, "StreamingEnabled is required for SLIM; no model changes were made.")

        return result
    end

    for _, item in report.staticModelCandidates do
        if approved[item.path] then
            local model = item.instance

            if not model:IsDescendantOf(workspace) or not candidate(model) or model.LevelOfDetail ~= item.current then
                table.insert(result.skipped, item.path)
            else
                local ok, detail = pcall(function()
                    model.LevelOfDetail = Enum.ModelLevelOfDetail.SLIM
                end)

                if ok then
                    backups[model] = item.current
                    table.insert(result.applied, item.path)
                else
                    table.insert(result.errors, item.path .. ": " .. tostring(detail))
                end
            end
        end
    end

    return result
end

function StudioWorkflow.rollback()
    editable()
    local result = { restored = {}, skipped = {} }

    for model, original in backups do
        if model.Parent and model.LevelOfDetail == Enum.ModelLevelOfDetail.SLIM then
            local ok = pcall(function()
                model.LevelOfDetail = original
            end)

            table.insert(if ok then result.restored else result.skipped, model:GetFullName())
        else
            table.insert(result.skipped, model:GetFullName())
        end

        backups[model] = nil
    end

    return result
end

return StudioWorkflow
