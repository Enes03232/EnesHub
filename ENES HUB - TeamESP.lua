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
	Theme = "Klasik", -- highlight teması (ayarlardan seçilir)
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

------------------------------------------------------------------------
-- TEMALAR: Highlight'a resim konamadığı için renkler her karede canlı
-- olarak değişir. Her tema (zaman, oyuncuya özel kayma) alır ve
-- dolgu rengi, kenar rengi, dolgu ve kenar şeffaflık eki döndürür.
------------------------------------------------------------------------
local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)

-- Renk listesinde yumuşak döngü (x: 0-1 arası, başa sarar)
local function flow(cols, x)
	local n = #cols
	x = (x % 1) * n
	local i = math.floor(x)
	local f = x - i
	f = f * f * (3 - 2 * f)
	return cols[i + 1]:Lerp(cols[(i + 1) % n + 1], f)
end
local function wave(t, speed, p)
	return math.sin(t * speed + p) * 0.5 + 0.5
end

local OCEAN = { rgb(0, 55, 150), rgb(0, 140, 200), rgb(60, 215, 255), rgb(0, 140, 200) }
local LAVA = { rgb(110, 8, 0), rgb(255, 60, 0), rgb(255, 160, 20), rgb(255, 60, 0) }
local GALAXY = { rgb(55, 20, 140), rgb(18, 22, 85), rgb(160, 45, 200), rgb(235, 90, 190) }
local AURORA = { rgb(30, 255, 150), rgb(0, 200, 210), rgb(120, 90, 255), rgb(220, 90, 255), rgb(0, 200, 210) }
local SAKURA = { rgb(255, 170, 200), rgb(255, 225, 235), rgb(255, 120, 170) }
local SUNSET = { rgb(255, 95, 60), rgb(255, 160, 70), rgb(230, 70, 140), rgb(120, 60, 180) }

local THEMES = {
	-- Okyanus: dalgalanan mavi tonlar, kenarda köpük
	Okyanus = function(t, p)
		local w = wave(t, 1.6, p)
		local foam = wave(t, 2.7, p * 1.7)
		return flow(OCEAN, t * 0.12 + p * 0.1 + w * 0.15), rgb(90, 210, 255):Lerp(rgb(225, 250, 255), foam), w * 0.12, (1 - foam) * 0.35
	end,
	-- Lav: kaynayan kırmızı-turuncu, titreyen sarı kenar
	Lav = function(t, p)
		local n = math.noise(t * 2.2, p) -- -0.5 .. 0.5 arası kaynama
		return flow(LAVA, t * 0.2 + p * 0.13 + n * 0.3), rgb(255, 90, 0):Lerp(rgb(255, 230, 90), n + 0.5), -n * 0.15, 0
	end,
	-- Galaksi: mor-lacivert akış, yıldız gibi parlayan kenar
	Galaksi = function(t, p)
		local star = math.noise(t * 6, p * 3) > 0.22
		return flow(GALAXY, t * 0.08 + p * 0.2), star and WHITE or rgb(150, 110, 255), 0, star and 0 or 0.3
	end,
	-- Gökkuşağı: tüm renkler döner, kenar karşı renkte
	["Gökkuşağı"] = function(t, p)
		local h = (t * 0.2 + p * 0.15) % 1
		return Color3.fromHSV(h, 0.8, 1), Color3.fromHSV((h + 0.5) % 1, 0.6, 1), 0, 0
	end,
	-- Neon: camgöbeği / pembe arası keskin geçiş, ışık titremesi
	Neon = function(t, p)
		local f = math.clamp(math.sin(t * 3 + p) * 3 + 0.5, 0, 1)
		local flicker = (1 - math.abs(math.sin(t * 7 + p * 2))) * 0.2
		local cyan, pink = rgb(0, 255, 240), rgb(255, 0, 200)
		return cyan:Lerp(pink, f), pink:Lerp(cyan, f), flicker, 0
	end,
	-- Altın: parlak altın, üstünden ışık geçer
	["Altın"] = function(t, p)
		local shine = math.max(0, math.sin(t * 2.2 + p)) ^ 8
		local gold = rgb(205, 145, 20):Lerp(rgb(255, 215, 90), wave(t, 1.2, p))
		return gold:Lerp(rgb(255, 250, 220), shine), rgb(255, 225, 130):Lerp(WHITE, shine), -shine * 0.2, 0
	end,
	-- Buz: buz mavisi, pırıl pırıl kenar
	Buz = function(t, p)
		local sparkle = math.noise(t * 5, p * 2) > 0.25
		return rgb(120, 200, 255):Lerp(rgb(230, 248, 255), wave(t, 1.3, p)), sparkle and WHITE or rgb(160, 230, 255), 0.05, sparkle and 0 or 0.35
	end,
	-- Zehir: fokurdayan zehirli yeşil
	Zehir = function(t, p)
		local bubble = math.clamp(math.noise(t * 3, p * 2) + 0.5, 0, 1)
		return rgb(20, 110, 20):Lerp(rgb(130, 255, 40), bubble), rgb(200, 255, 60), (1 - bubble) * 0.15, 0
	end,
	-- Kan Ayı: kalp atışı gibi iki kez çarpan kırmızı
	["Kan Ayı"] = function(t, p)
		local x = (t + p * 0.3) % 1.1
		local beat = math.clamp(math.exp(-((x - 0.1) / 0.06) ^ 2) + 0.7 * math.exp(-((x - 0.32) / 0.06) ^ 2), 0, 1)
		return rgb(85, 0, 0):Lerp(rgb(255, 25, 25), beat), rgb(60, 0, 0):Lerp(rgb(255, 90, 90), beat), -beat * 0.15, 0
	end,
	-- Hayalet: soluk beyaz, nefes alır gibi kaybolup belirir
	Hayalet = function(t, p)
		local breath = wave(t, 1.5, p)
		return rgb(235, 235, 255):Lerp(rgb(185, 195, 255), breath), WHITE, breath * 0.35, breath * 0.4
	end,
	-- Kuzey Işıkları: yeşil, turkuaz ve mor akış
	["Kuzey Işıkları"] = function(t, p)
		return flow(AURORA, t * 0.1 + p * 0.15), flow(AURORA, t * 0.1 + p * 0.15 + 0.3):Lerp(WHITE, 0.3), 0, 0.1
	end,
	-- Sakura: pembe kiraz çiçeği, yavaş süzülen
	Sakura = function(t, p)
		return flow(SAKURA, t * 0.09 + p * 0.12), rgb(255, 240, 245), 0, 0.15
	end,
	-- Gün Batımı: turuncudan mora akan gökyüzü
	["Gün Batımı"] = function(t, p)
		return flow(SUNSET, t * 0.1 + p * 0.12), rgb(255, 210, 150), 0, 0.1
	end,
}

local function playerPhase(targetPlayer)
	-- Herkes aynı anda aynı rengi almasın
	return (targetPlayer.UserId % 97) / 97 * math.pi * 2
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
				local theme = THEMES[S.Theme]

				if highlight then
					if theme then
						local fill, outline, fillAdd, outlineAdd = theme(os.clock(), playerPhase(targetPlayer))
						color = fill -- çizgi ve isim de tema rengini alsın
						highlight.FillColor = fill
						highlight.OutlineColor = outline
						highlight.FillTransparency = math.clamp(transparency + fillAdd, 0, 1)
						highlight.OutlineTransparency = math.clamp(transparency * 0.6 + outlineAdd, 0, 1)
					else
						-- Klasik: eski sistem (takım rengi, beyaz kenar)
						highlight.FillColor = color
						highlight.OutlineColor = Color3.new(1, 1, 1)
						highlight.FillTransparency = transparency
						highlight.OutlineTransparency = math.clamp((transparency - 0.5) * 2, 0, 1)
					end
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
