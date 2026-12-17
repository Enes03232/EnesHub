-- Amınoglu Aimbot (eski sistem + Enes HUB ayarları)
-- Ayarlar: Enes HUB > Universal > Aimbot kartındaki çark butonu
-- (getgenv().EnesHubSettings.Aimbot). Değişiklikler anında uygulanır.

local fov = 90
local smoothing = 1
local predictionFactor = 0.08

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer
local env = (getgenv and getgenv()) or _G

-- Ayarlar (hub olmadan çalıştırılırsa da bu değerlerle eskisi gibi çalışır)
local DEFAULTS = {
	Enabled = false,
	Key = "X",
	LockKey = "MouseButton2",
	LockDistance = 1000, -- 1000 = sınırsız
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
local UNLIMITED = 1000

-- Hedef bölgesi: R15 ve R6 karşılıkları
local PARTS = {
	Head = { "Head", "Head" },
	Torso = { "UpperTorso", "Torso" },
	LeftArm = { "LeftUpperArm", "Left Arm" },
	RightArm = { "RightUpperArm", "Right Arm" },
	LeftLeg = { "LeftUpperLeg", "Left Leg" },
	RightLeg = { "RightUpperLeg", "Right Leg" },
}

local connections = {}
local lockKeyHeld = false

StarterGui:SetCore("SendNotification", {
    Title = "En3s_xs";
    Text = S.Key .. " ile Aimbot Aç/Kapa";
    Duration = 4;
})


local FOVring = Drawing.new("Circle")
FOVring.Visible = false
FOVring.Thickness = 1
FOVring.Radius = fov
FOVring.Transparency = 0.8
FOVring.Color = Color3.fromRGB(100, 200, 255)
FOVring.Position = workspace.CurrentCamera.ViewportSize / 2

local currentTarget = nil

local function getLockPart(character)
    local names = PARTS[S.TargetPart] or PARTS.Head
    return character:FindFirstChild(names[1]) or character:FindFirstChild(names[2])
end


table.insert(connections, UserInputService.InputBegan:Connect(function(input)
    -- Sohbete yazarken ya da hub'da tuş atanırken çalışmasın
    if UserInputService:GetFocusedTextBox() or env.EnesHubCapturing then return end

    if input.KeyCode.Name == S.LockKey then
        lockKeyHeld = true
    end

    if input.KeyCode.Name == S.Key then
        S.Enabled = not S.Enabled
        currentTarget = nil

        StarterGui:SetCore("SendNotification", {
            Title = "En3s_xs",
            Text = S.Enabled and "Aimbot Açıldı (" .. S.Key .. ")" or "Aimbot Kapatıldı (" .. S.Key .. ")",
            Duration = 2;
        })
    end
end))

table.insert(connections, UserInputService.InputEnded:Connect(function(input)
    if input.KeyCode.Name == S.LockKey then
        lockKeyHeld = false
    end
end))

-- Kilit tuşu fare tuşu da klavye tuşu da olabilir
local function lockHeld()
    if S.LockKey == "MouseButton1" or S.LockKey == "MouseButton2" then
        return UserInputService:IsMouseButtonPressed(Enum.UserInputType[S.LockKey])
    end
    return lockKeyHeld
end

local function teamAllowed(v)
    if not S.TeamFilter then
        return true
    end
    return v.Team ~= nil and S.Teams[v.Team.Name] == true
end

local function inRange(part)
    if S.LockDistance >= UNLIMITED then
        return true
    end
    return (workspace.CurrentCamera.CFrame.Position - part.Position).Magnitude <= S.LockDistance
end


local function getClosest(cframe)
    local ray = Ray.new(cframe.Position, cframe.LookVector).Unit
    local target = nil
    local mag = math.huge
    local screenCenter = workspace.CurrentCamera.ViewportSize / 2

    for _, v in pairs(Players:GetPlayers()) do
        local part = v ~= LocalPlayer and v.Character and getLockPart(v.Character)
        if part
        and v.Character:FindFirstChild("HumanoidRootPart")
        and teamAllowed(v)
        and inRange(part) then

            local screenPoint, onScreen = workspace.CurrentCamera:WorldToViewportPoint(part.Position)
            local distanceFromCenter = (Vector2.new(screenPoint.X, screenPoint.Y) - screenCenter).Magnitude

            if onScreen and distanceFromCenter <= fov then
                local magBuf = (part.Position - ray:ClosestPoint(part.Position)).Magnitude

                if magBuf < mag then
                    mag = magBuf
                    target = v
                end
            end
        end
    end

    return target
end



local function predictPosition(target)
    local part = target and target.Character and getLockPart(target.Character)
    local root = part and target.Character:FindFirstChild("HumanoidRootPart")
    if root then
        local velocity = root.Velocity
        return part.Position + (velocity * predictionFactor)
    end
    return nil
end



table.insert(connections, RunService.RenderStepped:Connect(function()
    FOVring.Visible = S.Enabled
    if not S.Enabled then
        currentTarget = nil
        return
    end

    local cam = workspace.CurrentCamera
    if not cam then return end

    FOVring.Position = cam.ViewportSize / 2

    if lockHeld() then

        if not currentTarget or not teamAllowed(currentTarget) then
            currentTarget = getClosest(cam.CFrame)
        end

        local part = currentTarget and currentTarget.Character and getLockPart(currentTarget.Character)
        if part and inRange(part) then
            local predictedPosition = predictPosition(currentTarget)

            if predictedPosition then
                cam.CFrame = cam.CFrame:Lerp(
                    CFrame.new(cam.CFrame.Position, predictedPosition),
                    smoothing
                )
            end

            FOVring.Color = Color3.fromRGB(0, 255, 100)
        else
            currentTarget = nil
        end

    else
        currentTarget = nil
        FOVring.Color = Color3.fromRGB(100, 200, 255)
    end
end))

-- Enes HUB'daki "Yeniden çalıştır" butonu için: her şeyi kapatır
env.EnesHubStop = env.EnesHubStop or {}
env.EnesHubStop["Aimbot"] = function()
	for _, c in ipairs(connections) do
		c:Disconnect()
	end
	S.Enabled = false
	FOVring:Remove()
end
