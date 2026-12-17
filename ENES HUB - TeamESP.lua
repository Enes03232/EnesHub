-- ENES HUB - ESP
-- Ayarlar Enes HUB > Universal > Team ESP kartındaki ayarlar butonundan değişir
-- (getgenv().EnesHubSettings.ESP). Değişiklikler anında uygulanır.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer
local env = (getgenv and getgenv()) or _G

-- Hub olmadan çalıştırılırsa da bu değerlerle çalışır
local DEFAULTS = {
	Enabled = false,
	Key = "Z",
	Visibility = 55,
	MaxRange = 500,
	Snapline = false,
	TeamColorSnapline = true,
	Name = false,
	Distance = false,
	TeamFilter = false,
	Teams = {},
}
env.EnesHubSettings = env.EnesHubSettings or {}
env.EnesHubSettings.ESP = env.EnesHubSettings.ESP or {}
local S = env.EnesHubSettings.ESP
for k, v in pairs(DEFAULTS) do
	if S[k] == nil then
		S[k] = type(v) == "table" and {} or v
	end
end

local hasDrawing = Drawing ~= nil
local connections = {}
local highlights = {} -- [karakter] = Highlight
local drawings = {} -- [oyuncu] = { line, name, dist }

local function notify(text)
	pcall(function()
		StarterGui:SetCore("SendNotification", { Title = "Enes HUB", Text = text, Duration = 2 })
	end)
end

local function teamColor(plr)
	if plr.Team then
		return plr.Team.TeamColor.Color
	end
	return Color3.new(1, 1, 1)
end

local function teamAllowed(plr)
	if not S.TeamFilter then
		return true
	end
	return plr.Team ~= nil and S.Teams[plr.Team.Name] == true
end

local function ensureHighlight(char)
	local h = highlights[char]
	if h and h.Parent then
		return h
	end
	h = Instance.new("Highlight")
	h.Name = "EnesESP"
	h.OutlineColor = Color3.new(1, 1, 1)
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	h.Parent = char
	highlights[char] = h
	return h
end

local function removeHighlight(char)
	if highlights[char] then
		highlights[char]:Destroy()
		highlights[char] = nil
	end
end

local function newText(size, color)
	local t = Drawing.new("Text")
	t.Visible = false
	t.Size = size
	t.Center = true
	t.Outline = true
	t.OutlineColor = Color3.new(0, 0, 0)
	t.Color = color
	t.Font = 2
	return t
end

local function ensureDrawings(plr)
	if not hasDrawing then
		return nil
	end
	if drawings[plr] then
		return drawings[plr]
	end
	local line = Drawing.new("Line")
	line.Visible = false
	line.Thickness = 2
	line.Color = Color3.new(1, 1, 1)
	drawings[plr] = {
		line = line,
		name = newText(14, Color3.new(1, 1, 1)),
		dist = newText(13, Color3.fromRGB(220, 220, 220)),
	}
	return drawings[plr]
end

local function hideDrawings(d)
	if d then
		d.line.Visible = false
		d.name.Visible = false
		d.dist.Visible = false
	end
end

local function removeDrawings(plr)
	local d = drawings[plr]
	if d then
		d.line:Remove()
		d.name:Remove()
		d.dist:Remove()
		drawings[plr] = nil
	end
end

local function clearAll()
	for char in pairs(highlights) do
		removeHighlight(char)
	end
	for _, d in pairs(drawings) do
		hideDrawings(d)
	end
end

local function update()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local vp = cam.ViewportSize
	local transp = 1 - math.clamp(S.Visibility, 0, 100) / 100
	local seen = {}

	for _, other in ipairs(Players:GetPlayers()) do
		local char = other.Character
		if other ~= player and char then
			seen[other] = true
			local head = char:FindFirstChild("Head")
			local hrp = char:FindFirstChild("HumanoidRootPart")
			local hum = char:FindFirstChildOfClass("Humanoid")
			local show = head ~= nil and hum ~= nil and hum.Health > 0
			local dist = 0
			if show and hrp then
				dist = (cam.CFrame.Position - hrp.Position).Magnitude
				show = dist <= S.MaxRange
			end
			show = show and teamAllowed(other)

			if show then
				local color = teamColor(other)
				local h = ensureHighlight(char)
				h.FillColor = color
				h.FillTransparency = transp
				h.OutlineTransparency = math.min(1, transp + 0.2)
				h.Enabled = true

				local d = ensureDrawings(other)
				if d then
					local sp, onScreen = cam:WorldToViewportPoint(head.Position)
					local topY = sp.Y - 32

					d.line.Visible = S.Snapline and onScreen
					if d.line.Visible then
						d.line.From = Vector2.new(vp.X / 2, vp.Y)
						d.line.To = Vector2.new(sp.X, sp.Y + 12)
						d.line.Transparency = 1 - transp -- Drawing'de 1 = tam görünür
						d.line.Color = S.TeamColorSnapline and color or Color3.new(1, 1, 1)
					end

					d.name.Visible = S.Name and onScreen
					if d.name.Visible then
						d.name.Text = other.Name
						d.name.Position = Vector2.new(sp.X, topY)
						d.name.Color = color
					end

					d.dist.Visible = S.Distance and onScreen and hrp ~= nil
					if d.dist.Visible then
						d.dist.Text = math.floor(dist + 0.5) .. " stud"
						d.dist.Position = Vector2.new(sp.X, topY + 16)
					end
				end
			else
				removeHighlight(char)
				hideDrawings(drawings[other])
			end
		end
	end

	for plr in pairs(drawings) do
		if not seen[plr] then
			removeDrawings(plr)
		end
	end
	for char in pairs(highlights) do
		if not char.Parent then
			removeHighlight(char)
		end
	end
end

table.insert(connections, UserInputService.InputBegan:Connect(function(input, processed)
	if processed or env.EnesHubCapturing then
		return
	end
	if input.KeyCode.Name == S.Key then
		S.Enabled = not S.Enabled
		notify(S.Enabled and "ESP açıldı" or "ESP kapandı")
	end
end))

local wasEnabled = false
table.insert(connections, RunService.RenderStepped:Connect(function()
	if S.Enabled then
		wasEnabled = true
		update()
	elseif wasEnabled then
		wasEnabled = false
		clearAll()
	end
end))

table.insert(connections, Players.PlayerRemoving:Connect(function(plr)
	removeDrawings(plr)
end))

notify(S.Key .. " tuşu ile ESP aç / kapat")

-- Enes HUB'daki "Yeniden çalıştır" butonu için: her şeyi kapatır
env.EnesHubStop = env.EnesHubStop or {}
env.EnesHubStop["Team ESP"] = function()
	for _, c in ipairs(connections) do
		c:Disconnect()
	end
	clearAll()
	for plr in pairs(drawings) do
		removeDrawings(plr)
	end
end
