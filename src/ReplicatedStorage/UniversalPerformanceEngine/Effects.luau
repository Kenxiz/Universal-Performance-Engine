local Lighting = game:GetService("Lighting")

local Config = require(script.Parent.Config)
local View = require(script.Parent.View)

local Effects = {}

function Effects.create(instance)
	local property
	if instance:IsA("ParticleEmitter") then
		property = "Rate"
	elseif instance:IsA("Light") then
		property = "Shadows"
	elseif instance:IsA("PostEffect") then
		property = "Enabled"
	else
		return nil
	end
	return { instance = instance, property = property, nextCheck = 0 }
end

function Effects.position(entry)
	local host = entry.instance.Parent
	if host and host:IsA("Attachment") then
		return host.WorldPosition, 0
	elseif host and host:IsA("BasePart") then
		return host.Position, host.Size.Magnitude * 0.5
	end
	return nil, 0
end

local function release(entry)
	if entry.owned then
		local instance, property = entry.instance, entry.property
		if instance[property] == entry.applied then
			instance[property] = entry.original
		end
	end
	entry.owned, entry.original, entry.applied, entry.requested = false, nil, nil, nil
end

function Effects.restore(entry)
	release(entry)
	entry.hidden, entry.missSince = false, nil
end

function Effects.update(entry, camera, view, profile, now)
	local instance, property = entry.instance, entry.property
	local live = instance:IsDescendantOf(workspace)
	if property == "Enabled" then
		live = instance.Parent == Lighting or instance.Parent == camera
	end
	if not live then
		Effects.restore(entry)
		return
	end
	if entry.conflicted then
		return
	end
	local current = instance[property]
	if entry.owned and current ~= entry.applied then
		entry.owned, entry.conflicted = false, true
		return
	end
	local original = if entry.owned then entry.original else current
	local desired
	if property == "Rate" then
		local floor = Config.number(instance:GetAttribute("UPE_RateFloor"), 0, 0, 1)
		local ratio = profile.rate
		local slot = Config.number(instance:GetAttribute("UPE_DensitySlot"), -1, -1, 1048576)
		if slot >= 0 and slot % 1 == 0 then
			-- Deterministic cohorts keep an authored spatial pattern stable across frames.
			ratio = if (slot * 3) % 4 < profile.cohort then profile.rate * 4 / profile.cohort else 0
		end
		desired = original * math.max(ratio, floor)
		local maxDistance = Config.number(instance:GetAttribute("UPE_Distance"), 0, 0, 1024)
		local useFrustum = instance:GetAttribute("UPE_Frustum") == true
		if maxDistance > 0 or useFrustum then
			local position, hostRadius = Effects.position(entry)
			if position then
				local radius = hostRadius + Config.number(instance:GetAttribute("UPE_Bounds"), 32, 0, 256)
				local distance = math.min((position - view.cframe.Position).Magnitude, (position - view.predicted).Magnitude)
				local threshold = math.min(maxDistance, profile.distance)
				local pad = if entry.hidden then 0 else 24
				local tooFar = maxDistance > 0 and distance > math.max(profile.near, threshold + pad) + radius
				local offscreen = useFrustum and distance > profile.near + radius
					and not View.sphereInFrustum(view, position, radius)
				if tooFar or offscreen then
					entry.missSince = entry.missSince or now
					entry.hidden = now - entry.missSince >= 0.35
				else
					entry.missSince, entry.hidden = nil, false
				end
			else
				entry.missSince, entry.hidden = nil, false
			end
		else
			entry.missSince, entry.hidden = nil, false
		end
		if entry.hidden then
			desired = original * floor
		end
	else
		local minimum = Config.number(instance:GetAttribute("UPE_MinTier"), 2, 1, 3)
		desired = original and profile.tier >= minimum
	end
	if desired == original then
		release(entry)
	elseif desired ~= current and (not entry.owned or desired ~= entry.requested) then
		instance[property] = desired
		-- Roblox stores Rate as a float. Keep the engine read-back as the ownership marker.
		entry.owned, entry.original, entry.applied, entry.requested = true, original, instance[property], desired
	end
end

return Effects
