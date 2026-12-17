-- ENES HUB - Team ESP (eski sistem + Enes HUB ayarları)
-- Ayarlar: Enes HUB > Universal > Team ESP kartındaki çark butonu
-- (getgenv().EnesHubSettings.ESP). Değişiklikler anında uygulanır.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local env = (getgenv and getgenv()) or _G
local highlights = {}
local drawings = {} -- [oyuncu] = { line, name, dist }
local connections = {}

-- Ayarlar (hub olmadan çalıştırılırsa da bu değerlerle eskisi gibi çalışır)
local DEFAULTS = {
	Enabled = false,
	Key = "Z",
	Visibility = 50, -- 50 = eski görünüm
	MaxRange = 2000, -- 2000 = sınırsız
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
local UNLIMITED = 2000

local function teamColor(targetPlayer)
	if targetPlayer.Team then
		return targetPlayer.Team.TeamColor.Color
	end
	return Color3.fromRGB(255, 255, 255)
end

local function addESP(character, targetPlayer)
	if highlights[character] then return end

	local highlight = Instance.new("Highlight")
	highlight.Name = "TeamColorESP"
	highlight.OutlineColor = Color3.new(1, 1, 1)
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = character

	highlights[character] = highlight
end

local function removeESP(character)
	if highlights[character] then
		highlights[character]:Destroy()
		highlights[character] = nil
	end
end

-- Çizgi / isim / mesafe yazıları (Drawing)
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

local function getDrawings(targetPlayer)
	if not Drawing then
		return nil
	end
	if not drawings[targetPlayer] then
		local line = Drawing.new("Line")
		line.Visible = false
		line.Thickness = 2
		drawings[targetPlayer] = {
			line = line,
			name = newText(14, Color3.new(1, 1, 1)),
			dist = newText(13, Color3.fromRGB(220, 220, 220)),
		}
	end
	return drawings[targetPlayer]
end

local function hideDrawings(targetPlayer)
	local d = drawings[targetPlayer]
	if d then
		d.line.Visible = false
		d.name.Visible = false
		d.dist.Visible = false
	end
end

local function removeDrawings(targetPlayer)
	local d = drawings[targetPlayer]
	if d then
		d.line:Remove()
		d.name:Remove()
		d.dist:Remove()
		drawings[targetPlayer] = nil
	end
end

-- Ayarlara göre bu oyuncu gösterilsin mi
local function shouldShow(targetPlayer)
	if S.TeamFilter and not (targetPlayer.Team and S.Teams[targetPlayer.Team.Name]) then
		return false
	end
	if S.MaxRange < UNLIMITED then
		local cam = workspace.CurrentCamera
		local root = targetPlayer.Character:FindFirstChild("HumanoidRootPart")
		if cam and root and (cam.CFrame.Position - root.Position).Magnitude > S.MaxRange then
			return false
		end
	end
	return true
end

local function updateDrawings(targetPlayer, color, transparency)
	local d = getDrawings(targetPlayer)
	local cam = workspace.CurrentCamera
	local head = targetPlayer.Character:FindFirstChild("Head")
	if not d or not cam or not head then
		hideDrawings(targetPlayer)
		return
	end
	local sp, onScreen = cam:WorldToViewportPoint(head.Position)
	local vp = cam.ViewportSize
	local topY = sp.Y - 32

	d.line.Visible = S.Snapline and onScreen
	if d.line.Visible then
		d.line.From = Vector2.new(vp.X / 2, vp.Y)
		d.line.To = Vector2.new(sp.X, sp.Y + 12)
		d.line.Transparency = 1 - transparency -- Drawing'de 1 = tam görünür
		d.line.Color = S.TeamColorSnapline and color or Color3.new(1, 1, 1)
	end

	d.name.Visible = S.Name and onScreen
	if d.name.Visible then
		d.name.Text = targetPlayer.Name
		d.name.Position = Vector2.new(sp.X, topY)
		d.name.Color = color
	end

	local root = targetPlayer.Character:FindFirstChild("HumanoidRootPart")
	d.dist.Visible = S.Distance and onScreen and root ~= nil
	if d.dist.Visible then
		d.dist.Text = math.floor((cam.CFrame.Position - root.Position).Magnitude + 0.5) .. " stud"
		d.dist.Position = Vector2.new(sp.X, topY + 16)
	end
end

local function updateESP()
	local transparency = 1 - math.clamp(S.Visibility, 0, 100) / 100
	for _, targetPlayer in pairs(Players:GetPlayers()) do
		if targetPlayer ~= player and targetPlayer.Character then

			if S.Enabled and shouldShow(targetPlayer) then

				addESP(targetPlayer.Character, targetPlayer)

				local highlight = highlights[targetPlayer.Character]
				local color = teamColor(targetPlayer)

				if highlight then
					highlight.FillColor = color
					highlight.FillTransparency = transparency
					highlight.OutlineTransparency = math.clamp((transparency - 0.5) * 2, 0, 1)
				end

				updateDrawings(targetPlayer, color, transparency)

			else
				removeESP(targetPlayer.Character)
				hideDrawings(targetPlayer)
			end

		end
	end
end

-- Z (tuş ayarlardan değiştirilebilir)
table.insert(connections, UserInputService.InputBegan:Connect(function(input)
	-- Sohbete yazarken ya da hub'da tuş atanırken çalışmasın
	if UserInputService:GetFocusedTextBox() or env.EnesHubCapturing then return end

	if input.KeyCode.Name == S.Key then
		S.Enabled = not S.Enabled
		updateESP()
	end
end))

-- Ayarlardan kapatılınca da temizlensin
local wasEnabled = false
table.insert(connections, RunService.RenderStepped:Connect(function()
	if S.Enabled or wasEnabled then
		wasEnabled = S.Enabled
		updateESP()
	end
end))

table.insert(connections, Players.PlayerRemoving:Connect(function(targetPlayer)
	removeDrawings(targetPlayer)
end))

-- Enes HUB'daki "Yeniden çalıştır" butonu için: her şeyi kapatır
env.EnesHubStop = env.EnesHubStop or {}
env.EnesHubStop["Team ESP"] = function()
	for _, c in ipairs(connections) do
		c:Disconnect()
	end
	for character in pairs(highlights) do
		removeESP(character)
	end
	for targetPlayer in pairs(drawings) do
		removeDrawings(targetPlayer)
	end
end
