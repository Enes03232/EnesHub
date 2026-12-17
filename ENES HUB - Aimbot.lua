-- ENES HUB - Aimbot
-- Ayarlar Enes HUB > Universal > Aimbot kartındaki ayarlar butonundan değişir
-- (getgenv().EnesHubSettings.Aimbot). Değişiklikler anında uygulanır.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer
local env = (getgenv and getgenv()) or _G

local FOV = 90 -- ekran ortasından en fazla bu kadar piksel uzaktaki hedef
local SMOOTH = 0.25 -- 1 = anında kilit, küçüldükçe daha yumuşak
local PREDICT = 0.08 -- hareket eden hedefin önüne nişan

-- Hub olmadan çalıştırılırsa da bu değerlerle çalışır
local DEFAULTS = {
	Enabled = false,
	Key = "X",
	LockKey = "MouseButton2",
	LockDistance = 300,
	TargetPart = "Head",
	TeamFilter = false,
	Teams = {},
}
env.EnesHubSettings = env.EnesHubSettings or {}
env.EnesHubSettings.Aimbot = env.EnesHubSettings.Aimbot or {}
local S = env.EnesHubSettings.Aimbot
for k, v in pairs(DEFAULTS) do
	if S[k] == nil then
		S[k] = type(v) == "table" and {} or v
	end
end

-- R15 ve R6 karşılıkları
local PARTS = {
	Head = { "Head", "Head" },
	Torso = { "UpperTorso", "Torso" },
	LeftArm = { "LeftUpperArm", "Left Arm" },
	RightArm = { "RightUpperArm", "Right Arm" },
	LeftLeg = { "LeftUpperLeg", "Left Leg" },
	RightLeg = { "RightUpperLeg", "Right Leg" },
}

local connections = {}
local currentTarget = nil
local lockKeyHeld = false

local function notify(text)
	pcall(function()
		StarterGui:SetCore("SendNotification", { Title = "Enes HUB", Text = text, Duration = 2 })
	end)
end

local ring = nil
if Drawing then
	ring = Drawing.new("Circle")
	ring.Visible = false
	ring.Thickness = 1
	ring.Radius = FOV
	ring.Transparency = 0.6
	ring.Color = Color3.fromRGB(255, 255, 255)
end

local function getPart(char)
	local names = PARTS[S.TargetPart] or PARTS.Head
	return char:FindFirstChild(names[1]) or char:FindFirstChild(names[2])
end

local function teamAllowed(plr)
	if not S.TeamFilter then
		return true
	end
	return plr.Team ~= nil and S.Teams[plr.Team.Name] == true
end

local function alive(plr)
	local char = plr and plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0
end

local function findTarget(cam)
	local center = cam.ViewportSize / 2
	local best, bestScore = nil, math.huge
	for _, other in ipairs(Players:GetPlayers()) do
		local char = other.Character
		if other ~= player and char and alive(other) and teamAllowed(other) then
			local part = getPart(char)
			if part and char:FindFirstChild("HumanoidRootPart") then
				local sp, onScreen = cam:WorldToViewportPoint(part.Position)
				if onScreen then
					local fromCenter = (Vector2.new(sp.X, sp.Y) - center).Magnitude
					local dist = (cam.CFrame.Position - part.Position).Magnitude
					if fromCenter <= FOV and dist <= S.LockDistance and fromCenter < bestScore then
						best, bestScore = other, fromCenter
					end
				end
			end
		end
	end
	return best
end

local function predict(plr)
	local char = plr.Character
	local part = char and getPart(char)
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if part and hrp then
		return part.Position + hrp.AssemblyLinearVelocity * PREDICT
	end
end

-- Kilit tuşu fare tuşu da klavye tuşu da olabilir
local function lockHeld()
	local key = S.LockKey
	if key == "MouseButton1" or key == "MouseButton2" then
		return UserInputService:IsMouseButtonPressed(Enum.UserInputType[key])
	end
	return lockKeyHeld
end

table.insert(connections, UserInputService.InputBegan:Connect(function(input, processed)
	if env.EnesHubCapturing then
		return
	end
	local name = input.KeyCode.Name
	if name == S.LockKey then
		lockKeyHeld = true
	end
	if processed then
		return
	end
	if name == S.Key then
		S.Enabled = not S.Enabled
		currentTarget = nil
		notify(S.Enabled and "Aimbot açıldı" or "Aimbot kapandı")
	end
end))

table.insert(connections, UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode.Name == S.LockKey then
		lockKeyHeld = false
	end
end))

table.insert(connections, RunService.RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	if ring then
		ring.Visible = S.Enabled and cam ~= nil
	end
	if not S.Enabled or not cam then
		currentTarget = nil
		return
	end
	if ring then
		ring.Position = cam.ViewportSize / 2
	end

	if lockHeld() then
		if ring then
			ring.Color = Color3.fromRGB(52, 199, 89)
		end
		-- Hedef ölünce, takım filtresine takılınca ya da çok uzaklaşınca yenisini bul
		if not currentTarget or not alive(currentTarget) or not teamAllowed(currentTarget) then
			currentTarget = findTarget(cam)
		end
		if currentTarget then
			local pos = predict(currentTarget)
			if pos and (cam.CFrame.Position - pos).Magnitude <= S.LockDistance + 20 then
				cam.CFrame = cam.CFrame:Lerp(CFrame.new(cam.CFrame.Position, pos), SMOOTH)
			else
				currentTarget = nil
			end
		end
	else
		currentTarget = nil
		if ring then
			ring.Color = Color3.fromRGB(255, 255, 255)
		end
	end
end))

notify(S.Key .. " tuşu ile Aimbot aç / kapat")

-- Enes HUB'daki "Yeniden çalıştır" butonu için: her şeyi kapatır
env.EnesHubStop = env.EnesHubStop or {}
env.EnesHubStop["Aimbot"] = function()
	for _, c in ipairs(connections) do
		c:Disconnect()
	end
	currentTarget = nil
	if ring then
		ring:Remove()
	end
end
