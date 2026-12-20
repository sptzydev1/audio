-- IKYY PANEL (version 1.3) | by ikyyXD / @sptzyy
-- Layout & features like video_1.mp4 + working physics + no world visuals

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    LocalPlayer = Players.LocalPlayer
end

local GuiParent = (pcall(function() return CoreGui.Name end) and CoreGui) or LocalPlayer:WaitForChild("PlayerGui")

for _, oldName in ipairs({ "IKYY_PANEL_V1", "IKYY_GLITCHER_V1" }) do
    local old = GuiParent:FindFirstChild(oldName)
    if old then old:Destroy() end
end

local ENV = _G
pcall(function()
    if type(getgenv) == "function" then
        local e = getgenv()
        if type(e) == "table" then ENV = e end
    end
end)

if type(ENV.IKYY_PANEL_STOP) == "function" then
    pcall(ENV.IKYY_PANEL_STOP)
end

local C = {
    bg0 = Color3.fromRGB(255, 255, 255),
    bg1 = Color3.fromRGB(249, 249, 251),
    bg2 = Color3.fromRGB(241, 241, 245),
    bg3 = Color3.fromRGB(232, 232, 238),
    border = Color3.fromRGB(212, 212, 220),
    txt0 = Color3.fromRGB(15, 15, 18),
    txt1 = Color3.fromRGB(65, 65, 75),
    ok = Color3.fromRGB(22, 130, 78),
    accent = Color3.fromRGB(185, 45, 55),
}

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "IKYY_PANEL_V1"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 999
ScreenGui.Parent = GuiParent

local function corner(inst, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r)
    c.Parent = inst
    return c
end

local function stroke(inst, col, th)
    local s = Instance.new("UIStroke")
    s.Color = col or C.border
    s.Thickness = th or 1
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = inst
    return s
end

local ToggleBtn = Instance.new("TextButton")
ToggleBtn.Size = UDim2.new(0, 56, 0, 28)
ToggleBtn.Position = UDim2.new(0, 12, 0, 110)
ToggleBtn.BackgroundColor3 = C.bg0
ToggleBtn.Text = "IKYY"
ToggleBtn.TextColor3 = C.txt0
ToggleBtn.Font = Enum.Font.GothamBold
ToggleBtn.TextSize = 10
ToggleBtn.AutoButtonColor = false
ToggleBtn.Parent = ScreenGui
corner(ToggleBtn, 7)
stroke(ToggleBtn, C.border, 1.2)

local Panel = Instance.new("Frame")
Panel.Size = UDim2.new(0, 272, 0, 292)
Panel.Position = UDim2.new(0.5, -136, 0.5, -146)
Panel.BackgroundColor3 = C.bg1
Panel.BorderSizePixel = 0
Panel.Visible = true
Panel.Parent = ScreenGui
corner(Panel, 10)
stroke(Panel, C.border, 1.3)

local TitleLbl = Instance.new("TextLabel")
TitleLbl.Size = UDim2.new(1, -60, 0, 18)
TitleLbl.Position = UDim2.new(0, 10, 0, 7)
TitleLbl.BackgroundTransparency = 1
TitleLbl.Text = "IKYY PANEL"
TitleLbl.TextColor3 = C.txt0
TitleLbl.Font = Enum.Font.GothamBold
TitleLbl.TextSize = 12
TitleLbl.TextXAlignment = Enum.TextXAlignment.Left
TitleLbl.Parent = Panel

local SubLbl = Instance.new("TextLabel")
SubLbl.Size = UDim2.new(1, -60, 0, 12)
SubLbl.Position = UDim2.new(0, 10, 0, 23)
SubLbl.BackgroundTransparency = 1
SubLbl.Text = "GLITCHER V1 • NO VISUAL"
SubLbl.TextColor3 = C.txt1
SubLbl.Font = Enum.Font.Gotham
SubLbl.TextSize = 8
SubLbl.TextXAlignment = Enum.TextXAlignment.Left
SubLbl.Parent = Panel

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 22, 0, 22)
CloseBtn.Position = UDim2.new(1, -30, 0, 9)
CloseBtn.BackgroundColor3 = C.bg2
CloseBtn.Text = "X"
CloseBtn.TextColor3 = C.txt0
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 10
CloseBtn.Parent = Panel
corner(CloseBtn, 5)
stroke(CloseBtn, C.border, 1)

local ModeLbl = Instance.new("TextLabel")
ModeLbl.Size = UDim2.new(1, -20, 0, 14)
ModeLbl.Position = UDim2.new(0, 10, 0, 42)
ModeLbl.BackgroundTransparency = 1
ModeLbl.Text = "SELECT MODE"
ModeLbl.TextColor3 = C.txt1
ModeLbl.Font = Enum.Font.GothamBold
ModeLbl.TextSize = 8
ModeLbl.TextXAlignment = Enum.TextXAlignment.Left
ModeLbl.Parent = Panel

local mode = 3
local glitchOn = true
local speed = 1.0
local flags = { SPIN = false, SWIM = false, FLY = false, NOCLIP = false, RAINBOW = false }

local ModeRow = Instance.new("Frame")
ModeRow.Size = UDim2.new(1, -20, 0, 28)
ModeRow.Position = UDim2.new(0, 10, 0, 58)
ModeRow.BackgroundTransparency = 1
ModeRow.Parent = Panel

local modeBtns = {}
for i = 1, 5 do
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0.2, -4, 1, 0)
    b.Position = UDim2.new((i - 1) * 0.2, 2, 0, 0)
    b.BackgroundColor3 = (i == mode) and C.ok or C.bg0
    b.Text = tostring(i)
    b.TextColor3 = (i == mode) and C.bg0 or C.txt0
    b.Font = Enum.Font.GothamBold
    b.TextSize = 10
    b.Parent = ModeRow
    corner(b, 6)
    stroke(b, C.border, 1)
    modeBtns[i] = b
    b.MouseButton1Click:Connect(function()
        mode = i
        for idx, btn in ipairs(modeBtns) do
            local on = (idx == mode)
            btn.BackgroundColor3 = on and C.ok or C.bg0
            btn.TextColor3 = on and C.bg0 or C.txt0
        end
    end)
end

local ToggleGlitch = Instance.new("TextButton")
ToggleGlitch.Size = UDim2.new(1, -20, 0, 32)
ToggleGlitch.Position = UDim2.new(0, 10, 0, 94)
ToggleGlitch.BackgroundColor3 = C.ok
ToggleGlitch.Text = "MATIKAN GLITCH"
ToggleGlitch.TextColor3 = C.bg0
ToggleGlitch.Font = Enum.Font.GothamBold
ToggleGlitch.TextSize = 10
ToggleGlitch.Parent = Panel
corner(ToggleGlitch, 7)

local SpeedLbl = Instance.new("TextLabel")
SpeedLbl.Size = UDim2.new(1, -20, 0, 16)
SpeedLbl.Position = UDim2.new(0, 10, 0, 132)
SpeedLbl.BackgroundTransparency = 1
SpeedLbl.Text = "SPEED: 1.0x"
SpeedLbl.TextColor3 = C.txt0
SpeedLbl.Font = Enum.Font.GothamBold
SpeedLbl.TextSize = 9
SpeedLbl.TextXAlignment = Enum.TextXAlignment.Left
SpeedLbl.Parent = Panel

local Track = Instance.new("Frame")
Track.Size = UDim2.new(1, -20, 0, 12)
Track.Position = UDim2.new(0, 10, 0, 150)
Track.BackgroundColor3 = C.bg3
Track.BorderSizePixel = 0
Track.Parent = Panel
corner(Track, 6)

local Fill = Instance.new("Frame")
Fill.Size = UDim2.new(0, 0, 1, 0)
Fill.BackgroundColor3 = C.txt0
Fill.BorderSizePixel = 0
Fill.Parent = Track
corner(Fill, 6)

local draggingSpeed = false
local function applySpeed(x)
    local alpha = math.clamp((x - Track.AbsolutePosition.X) / math.max(1, Track.AbsoluteSize.X), 0, 1)
    speed = math.floor((1.0 + alpha * 4.0) * 10 + 0.5) / 10
    Fill.Size = UDim2.new(alpha, 0, 1, 0)
    SpeedLbl.Text = string.format("SPEED: %.1fx", speed)
end

Track.InputBegan:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
        draggingSpeed = true
        applySpeed(inp.Position.X)
    end
end)
UserInputService.InputChanged:Connect(function(inp)
    if draggingSpeed and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
        applySpeed(inp.Position.X)
    end
end)
UserInputService.InputEnded:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
        draggingSpeed = false
    end
end)

local FeatLbl = Instance.new("TextLabel")
FeatLbl.Size = UDim2.new(1, -20, 0, 14)
FeatLbl.Position = UDim2.new(0, 10, 0, 168)
FeatLbl.BackgroundTransparency = 1
FeatLbl.Text = "FEATURES"
FeatLbl.TextColor3 = C.txt1
FeatLbl.Font = Enum.Font.GothamBold
FeatLbl.TextSize = 8
FeatLbl.TextXAlignment = Enum.TextXAlignment.Left
FeatLbl.Parent = Panel

local Grid = Instance.new("Frame")
Grid.Size = UDim2.new(1, -20, 0, 96)
Grid.Position = UDim2.new(0, 10, 0, 184)
Grid.BackgroundTransparency = 1
Grid.Parent = Panel

local Layout = Instance.new("UIGridLayout")
Layout.CellSize = UDim2.new(0.5, -4, 0, 28)
Layout.CellPadding = UDim2.new(0, 8, 0, 6)
Layout.Parent = Grid

local savedCollide = {}
local function restoreNoclip()
    for p, prev in pairs(savedCollide) do
        if p and p.Parent then
            pcall(function() p.CanCollide = prev end)
        end
        savedCollide[p] = nil
    end
end

for _, name in ipairs({ "SPIN", "SWIM", "FLY", "DIE", "NOCLIP", "RAINBOW" }) do
    local btn = Instance.new("TextButton")
    btn.BackgroundColor3 = C.bg0
    btn.Text = name
    btn.TextColor3 = C.txt0
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 9
    btn.Parent = Grid
    corner(btn, 6)
    stroke(btn, C.border, 1)

    btn.MouseButton1Click:Connect(function()
        if name == "DIE" then
            local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            if hum then hum.Health = 0 end
            return
        end
        flags[name] = not flags[name]
        btn.BackgroundColor3 = flags[name] and C.ok or C.bg0
        btn.TextColor3 = flags[name] and C.bg0 or C.txt0
        if name == "NOCLIP" and not flags.NOCLIP then
            restoreNoclip()
        end
    end)
end

ToggleGlitch.MouseButton1Click:Connect(function()
    glitchOn = not glitchOn
    ToggleGlitch.Text = glitchOn and "MATIKAN GLITCH" or "AKTIFKAN GLITCH"
    ToggleGlitch.BackgroundColor3 = glitchOn and C.ok or C.accent
end)

local dragging = false
local dragStart, startPos
Panel.InputBegan:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = inp.Position
        startPos = Panel.Position
        inp.Changed:Connect(function()
            if inp.UserInputState == Enum.UserInputState.End then dragging = false end
        end)
    end
end)
Panel.InputChanged:Connect(function(inp)
    if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
        local d = inp.Position - dragStart
        Panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
end)

ToggleBtn.MouseButton1Click:Connect(function()
    Panel.Visible = not Panel.Visible
end)
CloseBtn.MouseButton1Click:Connect(function()
    Panel.Visible = false
end)

local charConn = LocalPlayer.CharacterAdded:Connect(function()
    table.clear(savedCollide)
end)

local clock = 0
local active = true
local hbConn = RunService.Heartbeat:Connect(function(dt)
    if not active then return end
    clock += dt * speed

    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not root or not hum then return end

    if flags.NOCLIP then
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
                if savedCollide[p] == nil then savedCollide[p] = p.CanCollide end
                p.CanCollide = false
            end
        end
    elseif next(savedCollide) ~= nil then
        restoreNoclip()
    end

    if flags.SWIM then
        hum:ChangeState(Enum.HumanoidStateType.Swimming)
    end

    if flags.FLY then
        root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, 12 * speed, root.AssemblyLinearVelocity.Z)
    end

    if flags.SPIN or glitchOn then
        local ang = (flags.SPIN and 18 or 8) * speed
        root.AssemblyAngularVelocity = Vector3.new(0, ang, 0)
    end

    if glitchOn then
        local amp = mode * 6 * speed
        if mode == 1 then
            root.AssemblyLinearVelocity = Vector3.new(math.sin(clock * 14) * amp, 0, math.cos(clock * 14) * amp)
        elseif mode == 2 then
            root.AssemblyLinearVelocity = Vector3.new(0, math.sin(clock * 18) * amp, 0)
        elseif mode == 3 then
            root.AssemblyLinearVelocity = Vector3.new(math.cos(clock * 20) * amp, math.sin(clock * 12) * (amp * 0.5), math.sin(clock * 20) * amp)
        elseif mode == 4 then
            root.AssemblyLinearVelocity = root.CFrame.LookVector * (amp * 2)
        else
            root.AssemblyLinearVelocity = Vector3.new(math.random(-1, 1), math.random(-1, 1), math.random(-1, 1)) * (amp * 1.5)
        end
    end
end)

ENV.IKYY_PANEL_STOP = function()
    active = false
    if hbConn then hbConn:Disconnect() end
    if charConn then charConn:Disconnect() end
    restoreNoclip()
    if ScreenGui then ScreenGui:Destroy() end
end
