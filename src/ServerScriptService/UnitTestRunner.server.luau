local RunService = game:GetService("RunService")

if RunService:IsStudio() then
    require(game:GetService("ServerStorage").UnitTest.RunUnitTest)()
end
