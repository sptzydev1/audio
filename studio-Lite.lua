--[[
========================================================================
  _  __      _                  ______           
 | |/ /     (_)                |  ____|          
 | ' /  __ _ _ _______   ___   | |__   _ ____   __
 |  <  / _` | |_  / _ \ / _ \  |  __| | '_ \ \ / /
 | . \| (_| | |/ / (_) | (_) | | |____| | | \ V / 
 |_|\_\__,_|_/___\___/ \___/  |______|_| |_|\_/  
                                                 
 [*] Protocol    : Kaizoo Environment API
 [*] Operation   : Deobfuscation & Optimization + IKYY UI
========================================================================
]]--

local runService = game:GetService("RunService")
local tweenService = game:GetService("TweenService")
local userInputService = game:GetService("UserInputService")
local coreGui = game:GetService("CoreGui")
local insertService = game:GetService("InsertService")
local players = game:GetService("Players")
local localPlayer = players.LocalPlayer
local character = localPlayer.Character or localPlayer.CharacterAdded:Wait()
local humanoid = character:WaitForChild("Humanoid")
local animator = humanoid:WaitForChild("Animator")
local humanoidRootPart = character:WaitForChild("HumanoidRootPart")

local VERSION = "v20.1"

local CoreDest = (pcall(function() return coreGui.Name end) and coreGui)
    or localPlayer:WaitForChild("PlayerGui")

-- ════════════════════════════════
--   PALETTE (White & Soft Gray — IKYY Style)
-- ════════════════════════════════
local C = {
  bg0        = Color3.fromRGB(255, 255, 255),
  bg1        = Color3.fromRGB(250, 250, 252),
  bg2        = Color3.fromRGB(244, 244, 247),
  bg3        = Color3.fromRGB(238, 238, 242),
  bg4        = Color3.fromRGB(230, 230, 236),
  border     = Color3.fromRGB(215, 215, 222),
  borderHi   = Color3.fromRGB(190, 190, 200),
  borderGlow = Color3.fromRGB(220, 220, 228),
  btnWhite   = Color3.fromRGB(242, 242, 246),
  btnWhiteH  = Color3.fromRGB(228, 228, 235),
  txt0       = Color3.fromRGB(15,  15,  15),
  txt1       = Color3.fromRGB(25,  25,  25),
  txt2       = Color3.fromRGB(55,  55,  55),
  txt3       = Color3.fromRGB(90,  90,  90),
  hiWhite    = Color3.fromRGB(255, 255, 255),
  ok         = Color3.fromRGB(20,  120, 70),
  warn       = Color3.fromRGB(140, 95,  10),
  danger     = Color3.fromRGB(185, 45,  45),
}

local v2 = {
  Active = false,
  Mode = 1,
  Speed = 1,
  AnimTrack1 = nil,
  AnimTrack2 = nil,
  SpinConnection = nil,
  SwimConnection = nil,
  FlyEnabled = false,
  FlyBodyVel = nil,
  FlyBodyGyro = nil,
  RainbowConnection = nil,
  Minimized = false,
  NoclipEnabled = false,
  NoclipConnection = nil,
  FlashConnection = nil,
  SoundConnection = nil,
  ParticleConnection = nil,
}

local v4 = { { name = "LASERV3", id1 = "70883871260184", id2 = nil } }

local function f6()
  return gethui and gethui() or CoreDest
end

local function f7(text, text2, p1)
  local screenGui = Instance.new("ScreenGui")
  screenGui.Name = "LaserByKing_Notif_" .. math.random(1000, 9999)
  screenGui.DisplayOrder = 1000
  screenGui.Parent = f6()

  local frame = Instance.new("Frame")
  frame.Size = UDim2.new(0, 260, 0, 62)
  frame.Position = UDim2.new(1, 280, 0.85, 0)
  frame.BackgroundColor3 = C.bg0
  frame.BorderSizePixel = 0
  frame.Parent = screenGui

  Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)

  local strokeInst = Instance.new("UIStroke", frame)
  strokeInst.Color = C.border
  strokeInst.Thickness = 1.2

  local textLabel = Instance.new("TextLabel")
  textLabel.Size = UDim2.new(1, -20, 0, 18)
  textLabel.Position = UDim2.new(0, 10, 0, 8)
  textLabel.BackgroundTransparency = 1
  textLabel.Text = text
  textLabel.Font = Enum.Font.GothamBold
  textLabel.TextSize = 11
  textLabel.TextColor3 = C.txt0
  textLabel.TextXAlignment = Enum.TextXAlignment.Left
  textLabel.Parent = frame

  local textLabel2 = Instance.new("TextLabel")
  textLabel2.Size = UDim2.new(1, -20, 0, 26)
  textLabel2.Position = UDim2.new(0, 10, 0, 28)
  textLabel2.BackgroundTransparency = 1
  textLabel2.Text = text2
  textLabel2.Font = Enum.Font.Gotham
  textLabel2.TextSize = 10
  textLabel2.TextColor3 = C.txt2
  textLabel2.TextXAlignment = Enum.TextXAlignment.Left
  textLabel2.TextWrapped = true
  textLabel2.Parent = frame

  tweenService:Create(frame, TweenInfo.new(0.35, Enum.EasingStyle.Quad), {
    Position = UDim2.new(1, -276, 0.85, 0),
  }):Play()

  task.delay(p1 or 2, function()
    if frame and frame.Parent then
      tweenService:Create(frame, TweenInfo.new(0.35, Enum.EasingStyle.Quad), {
        Position = UDim2.new(1, 280, 0.85, 0),
      }):Play()
    end
    task.wait(0.45)
    if screenGui and screenGui.Parent then
      screenGui:Destroy()
    end
  end)
end

-- ════════════════════════════════
--   FITUR KARAKTER & BRUTAL ENGINE
-- ════════════════════════════════
local function f1()
  if v2.SwimConnection then
    v2.SwimConnection:Disconnect()
    v2.SwimConnection = nil
    if humanoid then
      pcall(function() humanoid:ChangeState(Enum.HumanoidStateType.GettingUp) end)
    end
    return false
  end

  if humanoid then
    pcall(function() humanoid:ChangeState(Enum.HumanoidStateType.Swimming) end)
  end

  v2.SwimConnection = runService.Heartbeat:Connect(function()
    if humanoid and humanoid:GetState() ~= Enum.HumanoidStateType.Swimming then
      pcall(function() humanoid:ChangeState(Enum.HumanoidStateType.Swimming) end)
    end
  end)

  return true
end

local function f2()
  if v2.RainbowConnection then
    v2.RainbowConnection:Disconnect()
    v2.RainbowConnection = nil

    if character then
      for _, value in pairs(character:GetDescendants()) do
        if value:IsA("BasePart") and value.Name ~= "HumanoidRootPart" then
          value.Color = Color3.fromRGB(163, 162, 165)
        end
      end
    end
    return false
  end

  local v3 = 0
  v2.RainbowConnection = runService.Heartbeat:Connect(function()
    v3 = (v3 + 0.02) % 1
    local color = Color3.fromHSV(v3, 0.9, 1)

    if character then
      for _, value2 in pairs(character:GetDescendants()) do
        if value2:IsA("BasePart") and value2.Name ~= "HumanoidRootPart" then
          value2.Color = color
        end
      end
    end
  end)

  return true
end

local function f3()
  if v2.FlyEnabled then
    v2.FlyEnabled = false
    if v2.FlyBodyVel then v2.FlyBodyVel:Destroy() v2.FlyBodyVel = nil end
    if v2.FlyBodyGyro then v2.FlyBodyGyro:Destroy() v2.FlyBodyGyro = nil end
    if humanoid then humanoid.PlatformStand = false end
    return false
  end

  if not humanoidRootPart then return false end

  v2.FlyEnabled = true
  v2.FlyBodyGyro = Instance.new("BodyGyro")
  v2.FlyBodyGyro.P = 90000
  v2.FlyBodyGyro.MaxTorque = Vector3.new(9000000000, 9000000000, 9000000000)
  v2.FlyBodyGyro.CFrame = humanoidRootPart.CFrame
  v2.FlyBodyGyro.Parent = humanoidRootPart

  v2.FlyBodyVel = Instance.new("BodyVelocity")
  v2.FlyBodyVel.Velocity = Vector3.new(0, 0, 0)
  v2.FlyBodyVel.MaxForce = Vector3.new(9000000000, 9000000000, 9000000000)
  v2.FlyBodyVel.Parent = humanoidRootPart

  if humanoid then humanoid.PlatformStand = true end

  task.spawn(function()
    while v2.FlyEnabled and v2.FlyBodyVel and v2.FlyBodyGyro do
      local currentCamera = workspace.CurrentCamera
      local vector = Vector3.new()

      if userInputService:IsKeyDown(Enum.KeyCode.W) then vector += currentCamera.CFrame.LookVector end
      if userInputService:IsKeyDown(Enum.KeyCode.S) then vector -= currentCamera.CFrame.LookVector end
      if userInputService:IsKeyDown(Enum.KeyCode.A) then vector -= currentCamera.CFrame.RightVector end
      if userInputService:IsKeyDown(Enum.KeyCode.D) then vector += currentCamera.CFrame.RightVector end
      if userInputService:IsKeyDown(Enum.KeyCode.Space) then vector += Vector3.new(0, 1, 0) end
      if userInputService:IsKeyDown(Enum.KeyCode.LeftShift) then vector -= Vector3.new(0, 1, 0) end

      v2.FlyBodyVel.Velocity = vector * 50
      v2.FlyBodyGyro.CFrame = currentCamera.CFrame
      task.wait()
    end
  end)

  return true
end

local function f4()
  if v2.NoclipEnabled then
    v2.NoclipEnabled = false
    if v2.NoclipConnection then
      v2.NoclipConnection:Disconnect()
      v2.NoclipConnection = nil
    end
    if character then
      for _, value3 in pairs(character:GetDescendants()) do
        if value3:IsA("BasePart") then value3.CanCollide = true end
      end
    end
    return false
  end

  v2.NoclipEnabled = true
  v2.NoclipConnection = runService.Stepped:Connect(function()
    if character then
      for _, value4 in pairs(character:GetDescendants()) do
        if value4:IsA("BasePart") then value4.CanCollide = false end
      end
    end
  end)

  return true
end

local function f5()
  if v2.SpinConnection then
    v2.SpinConnection:Disconnect()
    v2.SpinConnection = nil
    return false
  end
  if not humanoidRootPart then return false end

  v2.SpinConnection = runService.Heartbeat:Connect(function()
    if humanoidRootPart then
      humanoidRootPart.CFrame = humanoidRootPart.CFrame * CFrame.Angles(0, math.rad(90), 0)
    end
  end)

  return true
end

local function f8()
  if v2.AnimTrack1 then
    pcall(function() v2.AnimTrack1:Stop(0.1) end)
    v2.AnimTrack1 = nil
  end
  if v2.AnimTrack2 then
    pcall(function() v2.AnimTrack2:Stop(0.1) end)
    v2.AnimTrack2 = nil
  end
end

local function f9()
  if not v2.FlashConnection then
    local brutalFlash = Instance.new("ScreenGui")
    brutalFlash.Name = "BrutalFlash"
    brutalFlash.ResetOnSpawn = false
    brutalFlash.DisplayOrder = 2147483647
    brutalFlash.IgnoreGuiInset = true
    brutalFlash.Parent = f6()

    local flashFrame = Instance.new("Frame")
    flashFrame.Name = "FlashFrame"
    flashFrame.Size = UDim2.new(1, 0, 1, 0)
    flashFrame.BackgroundTransparency = 1
    flashFrame.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
    flashFrame.BorderSizePixel = 0
    flashFrame.ZIndex = 2147483647
    flashFrame.Parent = brutalFlash

    local v5 = 0
    v2.FlashConnection = runService.Heartbeat:Connect(function()
      if not flashFrame or not flashFrame.Parent then return end
      v5 = (v5 + 0.02) % 1
      flashFrame.BackgroundColor3 = Color3.fromHSV(v5, 1, 1)
      flashFrame.BackgroundTransparency = math.random() < 0.4 and 0.3 or 1
    end)
  end

  if not v2.SoundConnection then
    local sound = Instance.new("Sound")
    sound.SoundId = "rbxassetid://9120263686"
    sound.Volume = 0.7
    sound.Looped = true
    sound.PlayOnRemove = false
    sound.Parent = humanoidRootPart or character

    local clone = sound:Clone()
    clone.SoundId = "rbxassetid://148601743"
    clone.Volume = 0.3
    clone.Parent = humanoidRootPart or character

    task.spawn(function()
      pcall(function() sound:Play() end)
      task.wait(0.1)
      pcall(function() clone:Play() end)
    end)

    v2.SoundConnection = { sound, clone }
  end

  if not v2.ParticleConnection and humanoidRootPart then
    local brutalParticles = Instance.new("ParticleEmitter")
    brutalParticles.Name = "BrutalParticles"
    brutalParticles.Texture = "rbxassetid://2785106315"
    brutalParticles.Color = ColorSequence.new({
      ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 0)),
      ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
      ColorSequenceKeypoint.new(0.66, Color3.fromRGB(0, 0, 255)),
      ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 255)),
    })
    brutalParticles.Size = NumberSequence.new(3, 0.1)
    brutalParticles.Transparency = NumberSequence.new(0.5, 1)
    brutalParticles.Rate = 500
    brutalParticles.Lifetime = NumberRange.new(0.5, 1)
    brutalParticles.SpreadAngle = Vector2.new(360, 360)
    brutalParticles.VelocityInheritance = 0
    brutalParticles.Acceleration = Vector3.new(0, -10, 0)
    brutalParticles.Speed = NumberRange.new(15, 30)
    brutalParticles.Rotation = NumberRange.new(-180, 180)
    brutalParticles.Enabled = true
    brutalParticles.Parent = humanoidRootPart

    v2.ParticleConnection = brutalParticles
  end
end

local function f10(p2)
  local ok, asset = pcall(function() return game:GetObjects("rbxassetid://" .. p2)[1] end)
  if not ok or not asset then
    ok, asset = pcall(function() return insertService:LoadAsset(p2) end)
  end

  if ok and asset then
    local animChild = asset:FindFirstChildWhichIsA("Animation")
    if animChild then return animChild end
  end

  local anim = Instance.new("Animation")
  anim.AnimationId = "rbxassetid://" .. p2
  return anim
end

local function f11()
  if v2.FlashConnection then
    v2.FlashConnection:Disconnect()
    v2.FlashConnection = nil
    local brutalFlash2 = f6():FindFirstChild("BrutalFlash")
    if brutalFlash2 then brutalFlash2:Destroy() end
  end

  if v2.SoundConnection then
    for _, s in pairs(v2.SoundConnection) do
      pcall(function() s:Stop() s:Destroy() end)
    end
    v2.SoundConnection = nil
  end

  if v2.ParticleConnection then
    pcall(function() v2.ParticleConnection:Destroy() end)
    v2.ParticleConnection = nil
  end
end

local function f12(p3, p4, p5)
  if not animator and humanoid then
    animator = Instance.new("Animator")
    animator.Parent = humanoid
  end
  local animObj = f10(p3)
  if not animObj or not animator then return nil end

  local track = animator:LoadAnimation(animObj)
  track.Priority = p4 == "Action4" and Enum.AnimationPriority.Action4 or Enum.AnimationPriority.Action3
  track:Play(0.1, 1, p5 or v2.Speed)
  return track
end

local function f13()
  local hrp = character and character:FindFirstChild("HumanoidRootPart")
  local cf = hrp and hrp.CFrame

  if cf then
    localPlayer.CharacterAdded:Once(function(newChar)
      task.wait(0.5)
      local newHrp = newChar:WaitForChild("HumanoidRootPart", 3)
      if newHrp then newHrp.CFrame = cf end
    end)
    if humanoid then humanoid.Health = 0 end
    f7("/RE", "Respawning at current position...", 2)
  else
    if humanoid then humanoid.Health = 0 end
    f7("/RE", "Respawning...", 2)
  end
end

local updateBrutalButtonUI

local function f16()
  if v2.Active then return end
  local modeData = v4[v2.Mode]
  if not modeData then return end

  v2.Active = true
  if modeData.id1 then v2.AnimTrack1 = f12(modeData.id1, "Action4", v2.Speed) end
  if modeData.id2 then v2.AnimTrack2 = f12(modeData.id2, "Action3", v2.Speed) end

  f9()
  if updateBrutalButtonUI then updateBrutalButtonUI() end
  f7("LaserByKing", modeData.name .. " — BRUTAL AKTIF!", 2)
end

local function f17()
  if not v2.Active then return end
  v2.Active = false
  f8()
  if humanoid then pcall(function() humanoid:ChangeState(Enum.HumanoidStateType.Running) end) end
  f11()
  if updateBrutalButtonUI then updateBrutalButtonUI() end
  f7("LaserByKing", "GLITCH DIMATIKAN", 2)
end

-- ════════════════════════════════
--   DESTROY OLD GUI & BUILD IKYY UI
-- ════════════════════════════════
for _, name in ipairs({ "MA_Importer", "LANGZImporterUI", "VNY_Importer", "IKYY_Importer", "LaserByKing_GLITCHER" }) do
  local old = CoreDest:FindFirstChild(name)
  if old then old:Destroy() end
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "IKYY_Importer"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 999
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = CoreDest

local function corner(p, r)
  local c = Instance.new("UICorner")
  c.CornerRadius = UDim.new(0, r or 7)
  c.Parent = p
  return c
end

local function glow(p, col, th)
  local s = Instance.new("UIStroke")
  s.Color = col or C.borderGlow
  s.Thickness = (th or 1) + 1
  s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
  s.Transparency = 0.35
  s.Parent = p
  return s
end

local function stroke(p, col, th)
  local s = Instance.new("UIStroke")
  s.Color = col or C.border
  s.Thickness = th or 1.2
  s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
  s.Parent = p

  local gradient = Instance.new("UIGradient")
  gradient.Name = "IKYYShimmer"
  gradient.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0,   Color3.fromRGB(225, 225, 232)),
    ColorSequenceKeypoint.new(0.4, Color3.fromRGB(245, 245, 250)),
    ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)),
    ColorSequenceKeypoint.new(0.6, Color3.fromRGB(245, 245, 250)),
    ColorSequenceKeypoint.new(1,   Color3.fromRGB(225, 225, 232)),
  })
  gradient.Rotation = 120
  gradient.Parent = s

  task.spawn(function()
    gradient.Offset = Vector2.new(-1, 0)
    tweenService:Create(
      gradient,
      TweenInfo.new(2.5, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
      { Offset = Vector2.new(1, 0) }
    ):Play()
  end)

  return s
end

local function shimmerBtn(btn)
  local gradient = Instance.new("UIGradient")
  gradient.Name = "IKYYBtnShimmer"
  gradient.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0,    Color3.fromRGB(236, 236, 242)),
    ColorSequenceKeypoint.new(0.35, Color3.fromRGB(246, 246, 250)),
    ColorSequenceKeypoint.new(0.5,  Color3.fromRGB(255, 255, 255)),
    ColorSequenceKeypoint.new(0.65, Color3.fromRGB(246, 246, 250)),
    ColorSequenceKeypoint.new(1,    Color3.fromRGB(236, 236, 242)),
  })
  gradient.Rotation = 45
  gradient.Parent = btn

  task.spawn(function()
    gradient.Offset = Vector2.new(-1.2, 0)
    tweenService:Create(
      gradient,
      TweenInfo.new(2.8, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
      { Offset = Vector2.new(1.2, 0) }
    ):Play()
  end)

  return gradient
end

local function lbl(parent, txt, sz, pos, col, fs, font, xalign)
  local l = Instance.new("TextLabel")
  l.Size = sz
  l.Position = pos
  l.BackgroundTransparency = 1
  l.Text = txt
  l.TextColor3 = col or C.txt0
  l.TextSize = fs or 10
  l.Font = Enum.Font[font or "Gotham"]
  l.TextXAlignment = Enum.TextXAlignment[xalign or "Left"]
  l.TextTruncate = Enum.TextTruncate.AtEnd
  l.ZIndex = 18
  l.Parent = parent
  return l
end

local function mkBtn(parent, txt, sz, pos, bg, tc, fs)
  local b = Instance.new("TextButton")
  b.Size = sz
  b.Position = pos
  b.BackgroundColor3 = bg
  b.BorderSizePixel = 0
  b.Text = txt
  b.TextColor3 = tc or C.txt0
  b.TextSize = fs or 10
  b.Font = Enum.Font.GothamBold
  b.AutoButtonColor = false
  b.ZIndex = 18
  b.Parent = parent
  return b
end

local function addHover(btn, n, h)
  btn.MouseEnter:Connect(function()
    tweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = h }):Play()
  end)
  btn.MouseLeave:Connect(function()
    tweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = n }):Play()
  end)
end

-- Toolbar Icon (IKYY Style)
local ToolbarBtn = mkBtn(ScreenGui, "IKYY", UDim2.new(0, 52, 0, 30), UDim2.new(0, 710, 0, 38), C.bg0, C.txt0, 10)
corner(ToolbarBtn, 7)
glow(ToolbarBtn, C.borderGlow, 0.5)
stroke(ToolbarBtn, C.border, 1.2)
addHover(ToolbarBtn, C.bg0, C.bg2)

local ActiveDot = Instance.new("Frame")
ActiveDot.Size = UDim2.new(0, 6, 0, 6)
ActiveDot.Position = UDim2.new(1, -7, 0, 1)
ActiveDot.BackgroundColor3 = C.txt3
ActiveDot.BorderSizePixel = 0
ActiveDot.ZIndex = 21
ActiveDot.Parent = ToolbarBtn
corner(ActiveDot, 10)

-- Panel utama (360 x 360)
local Panel = Instance.new("Frame")
Panel.Name = "MainPanel"
Panel.Size = UDim2.new(0, 360, 0, 360)
Panel.Position = UDim2.new(0.5, -180, 0.5, -180)
Panel.BackgroundColor3 = C.bg0
Panel.BorderSizePixel = 0
Panel.Visible = false
Panel.ClipsDescendants = false
Panel.ZIndex = 15
Panel.Parent = ScreenGui
corner(Panel, 12)
glow(Panel, C.borderGlow, 1)
stroke(Panel, C.border, 1.5)

local mainCard = Instance.new("Frame")
mainCard.Size = UDim2.new(1, 0, 1, 0)
mainCard.BackgroundColor3 = C.bg1
mainCard.BorderSizePixel = 0
mainCard.ZIndex = 16
mainCard.Parent = Panel
corner(mainCard, 12)

lbl(mainCard, "LASERBYKING", UDim2.new(1, -52, 0, 18), UDim2.new(0, 12, 0, 10), C.txt0, 12, "GothamBold", "Left")
lbl(mainCard, "BRUTAL GLITCHER (" .. VERSION .. ")", UDim2.new(1, -52, 0, 11), UDim2.new(0, 12, 0, 27), C.txt2, 8, "Gotham", "Left")

local CloseBtn = mkBtn(Panel, "X", UDim2.new(0, 26, 0, 26), UDim2.new(1, -36, 0, 9), C.bg2, C.txt0, 11)
corner(CloseBtn, 6)
stroke(CloseBtn, C.border, 1)
addHover(CloseBtn, C.bg2, C.bg4)

-- Tab bar
local tabBar = Instance.new("Frame")
tabBar.Size = UDim2.new(1, -24, 0, 26)
tabBar.Position = UDim2.new(0, 12, 0, 42)
tabBar.BackgroundColor3 = C.bg2
tabBar.BorderSizePixel = 0
tabBar.ZIndex = 17
tabBar.Parent = mainCard
corner(tabBar, 7)
stroke(tabBar, C.border, 1)

local tabMainBtn = mkBtn(tabBar, "BRUTAL", UDim2.new(0.5, -3, 1, -4), UDim2.new(0, 2, 0, 2), C.bg0, C.txt0, 9)
corner(tabMainBtn, 5)
addHover(tabMainBtn, C.bg0, C.bg4)

local tabFeaturesBtn = mkBtn(tabBar, "FEATURES", UDim2.new(0.5, -3, 1, -4), UDim2.new(0.5, 1, 0, 2), C.bg2, C.txt2, 9)
corner(tabFeaturesBtn, 5)
addHover(tabFeaturesBtn, C.bg2, C.bg4)

-- ════════════════════════════════
--   TAB 1: BRUTAL (MODE, TOGGLE, SPEED)
-- ════════════════════════════════
local brutalTab = Instance.new("Frame")
brutalTab.Size = UDim2.new(1, 0, 1, -74)
brutalTab.Position = UDim2.new(0, 0, 0, 74)
brutalTab.BackgroundTransparency = 1
brutalTab.ZIndex = 17
brutalTab.Parent = mainCard

local modeCard = Instance.new("Frame")
modeCard.Size = UDim2.new(1, -24, 0, 88)
modeCard.Position = UDim2.new(0, 12, 0, 0)
modeCard.BackgroundColor3 = C.bg2
modeCard.BorderSizePixel = 0
modeCard.ZIndex = 17
modeCard.Parent = brutalTab
corner(modeCard, 7)
stroke(modeCard, C.border, 1.2)

lbl(modeCard, "ACTIVE MODE", UDim2.new(1, -16, 0, 14), UDim2.new(0, 8, 0, 8), C.txt2, 9, "GothamBold", "Left")

local modeBanner = Instance.new("Frame")
modeBanner.Size = UDim2.new(1, -16, 0, 32)
modeBanner.Position = UDim2.new(0, 8, 0, 24)
modeBanner.BackgroundColor3 = C.bg0
modeBanner.BorderSizePixel = 0
modeBanner.ZIndex = 18
modeBanner.Parent = modeCard
corner(modeBanner, 6)
stroke(modeBanner, C.border, 1)

lbl(modeBanner, "LASERV3 — BRUTAL", UDim2.new(1, 0, 1, 0), UDim2.new(0, 0, 0, 0), C.txt0, 12, "GothamBold", "Center")
lbl(modeCard, "ID: " .. v4[1].id1, UDim2.new(1, -16, 0, 14), UDim2.new(0, 8, 0, 62), C.txt3, 8, "Gotham", "Center")

local brutalToggleBtn = mkBtn(brutalTab, "▶ AKTIFKAN BRUTAL", UDim2.new(1, -24, 0, 36), UDim2.new(0, 12, 0, 96), C.btnWhite, C.txt0, 11)
corner(brutalToggleBtn, 7)
stroke(brutalToggleBtn, C.border, 1.2)
shimmerBtn(brutalToggleBtn)

updateBrutalButtonUI = function()
  if v2.Active then
    brutalToggleBtn.Text = "⏹ MATIKAN BRUTAL"
    brutalToggleBtn.BackgroundColor3 = Color3.fromRGB(252, 232, 232)
    brutalToggleBtn.TextColor3 = C.danger
  else
    brutalToggleBtn.Text = "▶ AKTIFKAN BRUTAL"
    brutalToggleBtn.BackgroundColor3 = C.btnWhite
    brutalToggleBtn.TextColor3 = C.txt0
  end
end

brutalToggleBtn.MouseButton1Click:Connect(function()
  if not v2.Active then f16() else f17() end
end)

-- Speed Card + Slider
local speedCard = Instance.new("Frame")
speedCard.Size = UDim2.new(1, -24, 0, 68)
speedCard.Position = UDim2.new(0, 12, 0, 140)
speedCard.BackgroundColor3 = C.bg2
speedCard.BorderSizePixel = 0
speedCard.ZIndex = 17
speedCard.Parent = brutalTab
corner(speedCard, 7)
stroke(speedCard, C.border, 1.2)

local speedLabel = lbl(speedCard, "SPEED: 1.0x", UDim2.new(1, -16, 0, 16), UDim2.new(0, 8, 0, 8), C.txt0, 9, "GothamBold", "Left")

local trackBg = Instance.new("Frame")
trackBg.Size = UDim2.new(1, -24, 0, 6)
trackBg.Position = UDim2.new(0, 12, 0, 40)
trackBg.BackgroundColor3 = C.bg4
trackBg.BorderSizePixel = 0
trackBg.ZIndex = 18
trackBg.Parent = speedCard
corner(trackBg, 3)

local trackFill = Instance.new("Frame")
trackFill.Size = UDim2.new(0.2, 0, 1, 0)
trackFill.BackgroundColor3 = C.txt0
trackFill.BorderSizePixel = 0
trackFill.ZIndex = 19
trackFill.Parent = trackBg
corner(trackFill, 3)

local knob = Instance.new("Frame")
knob.Size = UDim2.new(0, 14, 0, 14)
knob.AnchorPoint = Vector2.new(0.5, 0.5)
knob.Position = UDim2.new(0.2, 0, 0.5, 0)
knob.BackgroundColor3 = C.bg0
knob.BorderSizePixel = 0
knob.ZIndex = 20
knob.Parent = trackBg
corner(knob, 7)
stroke(knob, C.borderHi, 1.5)

local function setSpeedFromRatio(ratio)
  local clamped = math.clamp(ratio or 0, 0, 1)
  local spd = 0.1 + clamped * 4.9
  v2.Speed = spd
  speedLabel.Text = string.format("SPEED: %.1fx", spd)
  trackFill.Size = UDim2.new(clamped, 0, 1, 0)
  knob.Position = UDim2.new(clamped, 0, 0.5, 0)

  if v2.AnimTrack1 and v2.AnimTrack1.IsPlaying then
    pcall(function() v2.AnimTrack1:AdjustSpeed(spd) end)
  end
  if v2.AnimTrack2 and v2.AnimTrack2.IsPlaying then
    pcall(function() v2.AnimTrack2:AdjustSpeed(spd) end)
  end
end

local draggingSlider = false
local function updateSliderInput(input)
  local ratio = (input.Position.X - trackBg.AbsolutePosition.X) / math.max(trackBg.AbsoluteSize.X, 1)
  setSpeedFromRatio(ratio)
end

knob.InputBegan:Connect(function(input)
  if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
    draggingSlider = true
    updateSliderInput(input)
  end
end)

trackBg.InputBegan:Connect(function(input)
  if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
    draggingSlider = true
    updateSliderInput(input)
  end
end)

userInputService.InputChanged:Connect(function(input)
  if draggingSlider and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
    updateSliderInput(input)
  end
end)

userInputService.InputEnded:Connect(function(input)
  if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
    draggingSlider = false
  end
end)

setSpeedFromRatio(0.2)

local footerCard = Instance.new("Frame")
footerCard.Size = UDim2.new(1, -24, 0, 46)
footerCard.Position = UDim2.new(0, 12, 0, 218)
footerCard.BackgroundColor3 = C.bg2
footerCard.BorderSizePixel = 0
footerCard.ZIndex = 17
footerCard.Parent = brutalTab
corner(footerCard, 7)
stroke(footerCard, C.border, 1.2)

lbl(footerCard, "STATUS: READY", UDim2.new(1, -16, 0, 16), UDim2.new(0, 8, 0, 6), C.txt0, 9, "GothamBold", "Left")
lbl(footerCard, "LaserByKing — BRUTAL EDITION", UDim2.new(1, -16, 0, 14), UDim2.new(0, 8, 0, 24), C.txt3, 8, "Gotham", "Left")

-- ════════════════════════════════
--   TAB 2: FEATURES (SPIN/SWIM/FLY/RE/NOCLIP/RAINBOW)
-- ════════════════════════════════
local featuresTab = Instance.new("Frame")
featuresTab.Size = UDim2.new(1, 0, 1, -74)
featuresTab.Position = UDim2.new(0, 0, 0, 74)
featuresTab.BackgroundTransparency = 1
featuresTab.Visible = false
featuresTab.ZIndex = 17
featuresTab.Parent = mainCard

local featCard = Instance.new("Frame")
featCard.Size = UDim2.new(1, -24, 0, 198)
featCard.Position = UDim2.new(0, 12, 0, 0)
featCard.BackgroundColor3 = C.bg2
featCard.BorderSizePixel = 0
featCard.ZIndex = 17
featCard.Parent = featuresTab
corner(featCard, 7)
stroke(featCard, C.border, 1.2)

lbl(featCard, "CHARACTER FEATURES", UDim2.new(1, -16, 0, 16), UDim2.new(0, 8, 0, 8), C.txt1, 9, "GothamBold", "Left")

local function mkFeatBtn(labelTxt, iconTxt, pos, fn)
  local btn = mkBtn(featCard, iconTxt .. "  " .. labelTxt, UDim2.new(0.5, -14, 0, 44), pos, C.bg0, C.txt0, 10)
  corner(btn, 6)
  stroke(btn, C.border, 1)
  shimmerBtn(btn)

  btn.MouseButton1Click:Connect(function()
    local active = fn()
    if active then
      btn.BackgroundColor3 = Color3.fromRGB(225, 245, 235)
      btn.TextColor3 = C.ok
    else
      btn.BackgroundColor3 = C.bg0
      btn.TextColor3 = C.txt0
    end
  end)

  return btn
end

mkFeatBtn("SPIN", "🔄", UDim2.new(0, 8, 0, 32), f5)
mkFeatBtn("SWIM", "🏊", UDim2.new(0.5, 6, 0, 32), f1)
mkFeatBtn("FLY", "🚀", UDim2.new(0, 8, 0, 84), f3)
mkFeatBtn("/RE", "♻️", UDim2.new(0.5, 6, 0, 84), function()
  f13()
  return true
end)
mkFeatBtn("NOCLIP", "👻", UDim2.new(0, 8, 0, 136), f4)
mkFeatBtn("RAINBOW", "🌈", UDim2.new(0.5, 6, 0, 136), f2)

local featInfoCard = Instance.new("Frame")
featInfoCard.Size = UDim2.new(1, -24, 0, 62)
featInfoCard.Position = UDim2.new(0, 12, 0, 206)
featInfoCard.BackgroundColor3 = C.bg2
featInfoCard.BorderSizePixel = 0
featInfoCard.ZIndex = 17
featInfoCard.Parent = featuresTab
corner(featInfoCard, 7)
stroke(featInfoCard, C.border, 1.2)

local featHint = lbl(featInfoCard, "FLY Controls: W/A/S/D, Space (Up), LeftShift (Down).", UDim2.new(1, -16, 0, 18), UDim2.new(0, 8, 0, 8), C.txt1, 8, "GothamBold", "Left")
featHint.TextWrapped = true
lbl(featInfoCard, "Tutup panel (X) akan membersihkan semua koneksi & efek.", UDim2.new(1, -16, 0, 16), UDim2.new(0, 8, 0, 32), C.txt3, 8, "Gotham", "Left")

-- Tab switching
local function setTab(tabName)
  local isBrutal = (tabName == "brutal")
  brutalTab.Visible = isBrutal
  featuresTab.Visible = not isBrutal

  tabMainBtn.BackgroundColor3 = isBrutal and C.bg0 or C.bg2
  tabMainBtn.TextColor3 = isBrutal and C.txt0 or C.txt2

  tabFeaturesBtn.BackgroundColor3 = (not isBrutal) and C.bg0 or C.bg2
  tabFeaturesBtn.TextColor3 = (not isBrutal) and C.txt0 or C.txt2
end

tabMainBtn.MouseButton1Click:Connect(function() setTab("brutal") end)
tabFeaturesBtn.MouseButton1Click:Connect(function() setTab("features") end)

-- Toggle & Close (cleanup lengkap seperti scriptlaser.txt)
local panelOpen = false
local function togglePanel(f)
  if f ~= nil then
    panelOpen = f
  else
    panelOpen = not panelOpen
  end
  Panel.Visible = panelOpen
  v2.Minimized = not panelOpen
  ActiveDot.BackgroundColor3 = panelOpen and C.ok or C.txt3
end

ToolbarBtn.MouseButton1Click:Connect(function() togglePanel() end)

CloseBtn.MouseButton1Click:Connect(function()
  f17()
  if v2.SpinConnection then v2.SpinConnection:Disconnect() v2.SpinConnection = nil end
  if v2.SwimConnection then v2.SwimConnection:Disconnect() v2.SwimConnection = nil end
  if v2.FlyEnabled then f3() end
  if v2.RainbowConnection then f2() end
  if v2.NoclipEnabled then f4() end

  tweenService:Create(Panel, TweenInfo.new(0.25), {
    Size = UDim2.new(0, 0, 0, 0),
    Position = UDim2.new(
      Panel.Position.X.Scale, Panel.Position.X.Offset + 180,
      Panel.Position.Y.Scale, Panel.Position.Y.Offset + 180
    ),
  }):Play()

  task.wait(0.3)
  if ScreenGui and ScreenGui.Parent then ScreenGui:Destroy() end
end)

-- Dragging Panel
local drag, dragStart, startPos
Panel.InputBegan:Connect(function(i)
  if draggingSlider then return end
  if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
    drag = true
    dragStart = i.Position
    startPos = Panel.Position
  end
end)

Panel.InputChanged:Connect(function(i)
  if drag and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType.MouseMovement) then
    local d = i.Position - dragStart
    Panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
  end
end)

Panel.InputEnded:Connect(function(i)
  if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
    drag = false
  end
end)

-- Re-bind saat respawn
localPlayer.CharacterAdded:Connect(function(newChar)
  character = newChar
  humanoid = character:WaitForChild("Humanoid")
  animator = humanoid:WaitForChild("Animator")
  humanoidRootPart = character:WaitForChild("HumanoidRootPart")

  if v2.Active then
    task.wait(1)
    v2.Active = false
    f16()
  end
end)

togglePanel(true)
f7("LaserByKing", "BRUTAL Glitcher v1 (IKYY UI) Ready!", 3)
print("=== LaserByKing BRUTAL GLITCHER v1 (IKYY UI) ===")
