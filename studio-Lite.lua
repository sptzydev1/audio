--[[
========================================================================
  _  __      _                  ______           
 | |/ /     (_)                |  ____|          
 | ' /  __ _ _ _______   ___   | |__   _ ____   __
 |  <  / _` | |_  / _ \ / _ \  |  __| | '_ \ \ / /
 | . \| (_| | |/ / (_) | (_) | | |____| | | \ V / 
 |_|\_\__,_|_/___\___/ \___/  |______|_| |_|\_/  
                                                 
 [*] Protocol    : Kaizoo Environment API
 [*] Operation   : Deobfuscation & Optimization
========================================================================
]]--

local runService = game:GetService("RunService")
local tweenService = game:GetService("TweenService")
local userInputService = game:GetService("UserInputService")
local coreGui = game:GetService("CoreGui")
local soundService = game:GetService("SoundService")
local insertService = game:GetService("InsertService")
local players = game:GetService("Players")
local replicatedStorage = game:GetService("ReplicatedStorage")
local localPlayer = players.LocalPlayer
local character = localPlayer.Character or localPlayer.CharacterAdded:Wait()
local humanoid = character:WaitForChild("Humanoid")
local animator = humanoid:WaitForChild("Animator")
local humanoidRootPart = character:WaitForChild("HumanoidRootPart")

local v1 = {
  Background = Color3.fromRGB(22, 22, 28),
  Surface = Color3.fromRGB(32, 32, 40),
  Elevated = Color3.fromRGB(42, 42, 52),
  Primary = Color3.fromRGB(86, 125, 143),
  Secondary = Color3.fromRGB(72, 187, 204),
  Accent = Color3.fromRGB(120, 160, 180),
  TextPrimary = Color3.fromRGB(240, 240, 245),
  TextSecondary = Color3.fromRGB(180, 180, 190),
  TextMuted = Color3.fromRGB(120, 120, 130),
  Success = Color3.fromRGB(72, 160, 120),
  Danger = Color3.fromRGB(200, 80, 80),
  Warning = Color3.fromRGB(200, 160, 80),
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

local function f1()
  if v2.SwimConnection then
    v2.SwimConnection:Disconnect()
    v2.SwimConnection = nil

    humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
    return false
  end

  humanoid:ChangeState(Enum.HumanoidStateType.Swimming)

  v2.SwimConnection = runService.Heartbeat:Connect(function()
    if humanoid:GetState() ~= Enum.HumanoidStateType.Swimming then
      humanoid:ChangeState(Enum.HumanoidStateType.Swimming)
    end
  end)

  return true
end

local function f2()
  if v2.RainbowConnection then
    v2.RainbowConnection:Disconnect()
    v2.RainbowConnection = nil

    for key, value in pairs(character:GetDescendants()) do
      if value:IsA("BasePart") and value.Name ~= "HumanoidRootPart" then
        value.Color = Color3.fromRGB(163, 162, 165)
      end
    end

    return false
  end

  local v3 = 0

  v2.RainbowConnection = runService.Heartbeat:Connect(function()
    v3 = (v3 + 0.02) % 1
    local color = Color3.fromHSV(v3, 0.9, 1)

    for key2, value2 in pairs(character:GetDescendants()) do
      if value2:IsA("BasePart") and value2.Name ~= "HumanoidRootPart" then
        value2.Color = color
      end
    end
  end)

  return true
end

local function f3()
  if v2.FlyEnabled then
    v2.FlyEnabled = false

    if v2.FlyBodyVel then
      v2.FlyBodyVel:Destroy()
    end

    if v2.FlyBodyGyro then
      v2.FlyBodyGyro:Destroy()
    end

    humanoid.PlatformStand = false
    return false
  end

  if not humanoidRootPart then
    return false
  end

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

  humanoid.PlatformStand = true

  task.spawn(function()
    while v2.FlyEnabled and v2.FlyBodyVel and v2.FlyBodyGyro do
      local currentCamera = workspace.CurrentCamera
      local vector = Vector3.new()

      if userInputService:IsKeyDown(Enum.KeyCode.W) then
        vector = vector + currentCamera.CFrame.LookVector
      end

      if userInputService:IsKeyDown(Enum.KeyCode.S) then
        vector = vector - currentCamera.CFrame.LookVector
      end

      if userInputService:IsKeyDown(Enum.KeyCode.A) then
        vector = vector - currentCamera.CFrame.RightVector
      end

      if userInputService:IsKeyDown(Enum.KeyCode.D) then
        vector = vector + currentCamera.CFrame.RightVector
      end

      if userInputService:IsKeyDown(Enum.KeyCode.Space) then
        vector = vector + Vector3.new(0, 1, 0)
      end

      if userInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
        vector = vector - Vector3.new(0, 1, 0)
      end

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
    end

    for key3, value3 in pairs(character:GetDescendants()) do
      if value3:IsA("BasePart") then
        value3.CanCollide = true
      end
    end

    return false
  end

  v2.NoclipEnabled = true

  v2.NoclipConnection = runService.Stepped:Connect(function()
    for key4, value4 in pairs(character:GetDescendants()) do
      if value4:IsA("BasePart") then
        value4.CanCollide = false
      end
    end
  end)

  return true
end

local v4 = { { name = "LASERV3", id1 = "70883871260184", id2 = nil } }

local function f5()
  if v2.SpinConnection then
    v2.SpinConnection:Disconnect()
    v2.SpinConnection = nil
    return false
  end

  if not humanoidRootPart then
    return false
  end

  v2.SpinConnection = runService.Heartbeat:Connect(function()
    humanoidRootPart.CFrame = humanoidRootPart.CFrame * CFrame.Angles(0, math.rad(90), 0)
  end)

  return true
end

local f6

local function f7(text, text2, p1)
  local screenGui = Instance.new("ScreenGui")
  screenGui.Name = "LaserByKing_Notif_" .. math.random(1000, 9999)
  screenGui.Parent = f6()

  local frame = Instance.new("Frame")
  frame.Size = UDim2.new(0, 260, 0, 65)
  frame.Position = UDim2.new(1, 280, 0.85, 0)
  frame.BackgroundColor3 = v1.Surface
  frame.BorderSizePixel = 0
  frame.Parent = screenGui

  Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 10)

  local instance = Instance.new("UIStroke", frame)
  instance.Color = v1.Primary
  instance.Thickness = 1.5

  local textLabel = Instance.new("TextLabel")
  textLabel.Size = UDim2.new(1, -20, 0, 20)
  textLabel.Position = UDim2.new(0, 10, 0, 8)
  textLabel.BackgroundTransparency = 1
  textLabel.Text = text
  textLabel.Font = Enum.Font.GothamBold
  textLabel.TextSize = 12
  textLabel.TextColor3 = v1.Secondary
  textLabel.TextXAlignment = Enum.TextXAlignment.Left
  textLabel.Parent = frame

  local textLabel2 = Instance.new("TextLabel")
  textLabel2.Size = UDim2.new(1, -20, 0, 28)
  textLabel2.Position = UDim2.new(0, 10, 0, 30)
  textLabel2.BackgroundTransparency = 1
  textLabel2.Text = text2
  textLabel2.Font = Enum.Font.GothamMedium
  textLabel2.TextSize = 11
  textLabel2.TextColor3 = v1.TextSecondary
  textLabel2.TextXAlignment = Enum.TextXAlignment.Left
  textLabel2.TextWrapped = true
  textLabel2.Parent = frame

  tweenService:Create(frame, TweenInfo.new(0.4, Enum.EasingStyle.Quad), {
    Position = UDim2.new(1, -280, 0.85, 0),
  }):Play()

  task.delay(p1 or 2, function()
    tweenService:Create(frame, TweenInfo.new(0.4, Enum.EasingStyle.Quad), {
      Position = UDim2.new(1, 280, 0.85, 0),
    }):Play()

    task.wait(0.5)
    screenGui:Destroy()
  end)
end

function f6()
  return gethui and gethui() or coreGui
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
  local flashFrame, v5

  if not v2.FlashConnection then
    local brutalFlash = Instance.new("ScreenGui")
    brutalFlash.Name = "BrutalFlash"
    brutalFlash.ResetOnSpawn = false
    brutalFlash.DisplayOrder = 2147483647
    brutalFlash.IgnoreGuiInset = true
    brutalFlash.Parent = f6()

    flashFrame = Instance.new("Frame")
    flashFrame.Name = "FlashFrame"
    flashFrame.Size = UDim2.new(1, 0, 1, 0)
    flashFrame.BackgroundTransparency = 1
    flashFrame.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
    flashFrame.BorderSizePixel = 0
    flashFrame.ZIndex = 2147483647
    flashFrame.Parent = brutalFlash

    v5 = 0

    v2.FlashConnection = runService.Heartbeat:Connect(function()
      if not flashFrame then
        return
      end

      v5 = (v5 + 0.02) % 1

      flashFrame.BackgroundColor3 = Color3.fromHSV(v5, 1, 1)
      flashFrame.BackgroundTransparency = math.random() < 0.4 and 0.3 or 1
    end)
  end

  local sound, clone

  if not v2.SoundConnection then
    sound = Instance.new("Sound")
    sound.SoundId = "rbxassetid://9120263686"
    sound.Volume = 0.7
    sound.Looped = true
    sound.PlayOnRemove = false
    sound.Parent = humanoidRootPart or character

    clone = sound:Clone()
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
  local v6, v7 = pcall(function() return game:GetObjects("rbxassetid://" .. p2)[1] end)

  if not v6 or not v7 then
    v6, v7 = pcall(function() return insertService:LoadAsset(p2) end)
  end

  local animation

  if v6 and v7 then
    local animation2 = v7:FindFirstChildWhichIsA("Animation")

    if animation2 then
      return animation2
    end

    animation = Instance.new("Animation")
    animation.AnimationId = "rbxassetid://" .. p2

    return animation
  end

  animation = Instance.new("Animation")
  animation.AnimationId = "rbxassetid://" .. p2

  return animation
end

local function f11()
  if v2.FlashConnection then
    v2.FlashConnection:Disconnect()
    v2.FlashConnection = nil

    local brutalFlash2 = f6():FindFirstChild("BrutalFlash")

    if brutalFlash2 then
      brutalFlash2:Destroy()
    end
  end

  if v2.SoundConnection then
    for key5, value5 in pairs(v2.SoundConnection) do
      local v8 = value5

      pcall(function()
        v8:Stop()
        v8:Destroy()
      end)
    end

    v2.SoundConnection = nil
  end

  if v2.ParticleConnection then
    pcall(function() v2.ParticleConnection:Destroy() end)
    v2.ParticleConnection = nil
  end
end

local function f12(p3, p4, p5)
  if not animator then
    animator = Instance.new("Animator")
    animator.Parent = humanoid
  end

  local v9 = f10(p3)

  if not v9 then
    return nil
  else
    local loadAnimation = animator:LoadAnimation(v9)

    loadAnimation.Priority = p4 == "Action4" and Enum.AnimationPriority.Action4
      or Enum.AnimationPriority.Action3

    loadAnimation:Play(0.1, 1, p5 or v2.Speed)

    return loadAnimation
  end
end

local function f13()
  local humanoidRootPart2 = character and character:FindFirstChild("HumanoidRootPart")
  local cframe = humanoidRootPart2 and humanoidRootPart2.CFrame

  if cframe then
    localPlayer.CharacterAdded:Once(function(p6)
      task.wait(0.5)
      local waitForChild = p6:WaitForChild("HumanoidRootPart", 3)

      if waitForChild then
        waitForChild.CFrame = cframe
      end
    end)

    humanoid.Health = 0
    f7("/RE", "Respawning at current position...", 2)
  else
    humanoid.Health = 0
    f7("/RE", "Respawning...", 2)
  end
end

local function f14()
  local laserByKingLoading = Instance.new("ScreenGui")
  laserByKingLoading.Name = "LaserByKing_Loading"
  laserByKingLoading.ResetOnSpawn = false
  laserByKingLoading.DisplayOrder = 2147483647
  laserByKingLoading.IgnoreGuiInset = true
  laserByKingLoading.Parent = f6()

  local fullCover = Instance.new("Frame")
  fullCover.Name = "FullCover"
  fullCover.Size = UDim2.new(1, 0, 1, 0)
  fullCover.BackgroundColor3 = Color3.fromRGB(8, 8, 12)
  fullCover.BorderSizePixel = 0
  fullCover.ZIndex = 2147483647
  fullCover.Parent = laserByKingLoading

  local container = Instance.new("Frame")
  container.Name = "Container"
  container.Size = UDim2.new(0, 360, 0, 280)
  container.Position = UDim2.new(0.5, 0, 0.5, 0)
  container.AnchorPoint = Vector2.new(0.5, 0.5)
  container.BackgroundColor3 = v1.Background
  container.BorderSizePixel = 0
  container.ZIndex = 2147483647
  container.Parent = fullCover

  Instance.new("UICorner", container).CornerRadius = UDim.new(0, 16)

  local instance2 = Instance.new("UIStroke", container)
  instance2.Color = v1.Primary
  instance2.Thickness = 1.5

  local avatar = Instance.new("Frame")
  avatar.Name = "Avatar"
  avatar.Size = UDim2.new(0, 85, 0, 85)
  avatar.Position = UDim2.new(0.5, -42, 0, 22)
  avatar.BackgroundColor3 = v1.Surface
  avatar.BorderSizePixel = 0
  avatar.ZIndex = 2147483647
  avatar.Parent = container

  Instance.new("UICorner", avatar).CornerRadius = UDim.new(1, 0)

  local instance3 = Instance.new("UIStroke", avatar)
  instance3.Color = v1.Primary
  instance3.Thickness = 2

  local imageLabel = Instance.new("ImageLabel")
  imageLabel.Size = UDim2.new(1, -8, 1, -8)
  imageLabel.Position = UDim2.new(0, 4, 0, 4)
  imageLabel.BackgroundTransparency = 1

  imageLabel.Image = "https://www.roblox.com/headshot-thumbnail/image?userId="
    .. localPlayer.UserId .. "&width=150&height=150&format=png"

  imageLabel.ZIndex = 2147483647
  imageLabel.Parent = avatar

  Instance.new("UICorner", imageLabel).CornerRadius = UDim.new(1, 0)

  local title = Instance.new("TextLabel")
  title.Name = "Title"
  title.Size = UDim2.new(1, 0, 0, 30)
  title.Position = UDim2.new(0.5, 0, 0, 118)
  title.AnchorPoint = Vector2.new(0.5, 0)
  title.Text = "LaserByKing â BRUTAL"
  title.Font = Enum.Font.GothamBold
  title.TextSize = 22
  title.TextColor3 = v1.TextPrimary
  title.BackgroundTransparency = 1
  title.ZIndex = 2147483647
  title.Parent = container

  local welcome = Instance.new("TextLabel")
  welcome.Name = "Welcome"
  welcome.Size = UDim2.new(1, -40, 0, 20)
  welcome.Position = UDim2.new(0.5, 0, 0, 152)
  welcome.AnchorPoint = Vector2.new(0.5, 0)
  welcome.Text = ""
  welcome.Font = Enum.Font.GothamMedium
  welcome.TextSize = 13
  welcome.TextColor3 = v1.Secondary
  welcome.BackgroundTransparency = 1
  welcome.ZIndex = 2147483647
  welcome.Parent = container

  local username = Instance.new("TextLabel")
  username.Name = "Username"
  username.Size = UDim2.new(1, -40, 0, 18)
  username.Position = UDim2.new(0.5, 0, 0, 174)
  username.AnchorPoint = Vector2.new(0.5, 0)
  username.Text = ""
  username.Font = Enum.Font.Gotham
  username.TextSize = 11
  username.TextColor3 = v1.TextMuted
  username.BackgroundTransparency = 1
  username.ZIndex = 2147483647
  username.Parent = container

  local status = Instance.new("TextLabel")
  status.Name = "Status"
  status.Size = UDim2.new(1, -40, 0, 16)
  status.Position = UDim2.new(0.5, 0, 0, 200)
  status.AnchorPoint = Vector2.new(0.5, 0)
  status.Text = "Loading BRUTAL engine..."
  status.Font = Enum.Font.Gotham
  status.TextSize = 10
  status.TextColor3 = v1.TextMuted
  status.BackgroundTransparency = 1
  status.ZIndex = 2147483647
  status.Parent = container

  local barBg = Instance.new("Frame")
  barBg.Name = "BarBg"
  barBg.Size = UDim2.new(0, 240, 0, 5)
  barBg.Position = UDim2.new(0.5, -120, 0, 228)
  barBg.BackgroundColor3 = v1.Elevated
  barBg.BorderSizePixel = 0
  barBg.ZIndex = 2147483647
  barBg.Parent = container

  Instance.new("UICorner", barBg).CornerRadius = UDim.new(1, 0)

  local barFill = Instance.new("Frame")
  barFill.Name = "BarFill"
  barFill.Size = UDim2.new(0, 0, 1, 0)
  barFill.BackgroundColor3 = v1.Secondary
  barFill.BorderSizePixel = 0
  barFill.ZIndex = 2147483647
  barFill.Parent = barBg

  Instance.new("UICorner", barFill).CornerRadius = UDim.new(1, 0)

  local function f15(p7, p8, p9)
    for i = 1, #p8 do
      if not p7 or not p7.Parent then
        return
      end

      p7.Text = string.sub(p8, 1, i)
      task.wait(p9)
    end
  end

  task.spawn(function()
    f15(welcome, "Welcome back, " .. localPlayer.Name .. "!", 0.04)
    task.wait(0.3)
    f15(username, "Made by LaserByKing", 0.04)
  end)

  tweenService:Create(barFill, TweenInfo.new(3.5, Enum.EasingStyle.Quad), {
    Size = UDim2.new(1, 0, 1, 0),
  }):Play()

  for key6, value6 in pairs({
    [0] = "Initializing BRUTAL engine...",
    [20] = "Loading bypass engine...",
    [40] = "Injecting animations...",
    [60] = "Building interface...",
    [80] = "Connecting...",
    [100] = "BRUTAL Ready!",
  }) do
    status.Text = value6
    task.wait(0.18)
  end

  task.wait(0.6)

  tweenService:Create(
    container, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.In),
    { Position = UDim2.new(0.5, -180, -0.3, -140) }
  ):Play()

  tweenService:Create(fullCover, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()

  task.wait(0.5)
  laserByKingLoading:Destroy()
end

local function f16()
  if v2.Active then
    return
  else
    local v10 = v4[v2.Mode]

    if not v10 then
      return
    end

    v2.Active = true

    if v10.id1 then
      v2.AnimTrack1 = f12(v10.id1, "Action4", v2.Speed)
    end

    if v10.id2 then
      v2.AnimTrack2 = f12(v10.id2, "Action3", v2.Speed)
    end

    f9()
    f7("LaserByKing", v10.name .. " â BRUTAL AKTIF!", 2)
    return
  end
end

local function f17()
  if not v2.Active then
    return
  end

  v2.Active = false
  f8()
  humanoid:ChangeState(Enum.HumanoidStateType.Running)
  f11()
  f7("LaserByKing", "GLITCH DIMATIKAN", 2)
end

local function f18()
  local laserByKingGLITCHER = Instance.new("ScreenGui")
  laserByKingGLITCHER.Name = "LaserByKing_GLITCHER"
  laserByKingGLITCHER.ResetOnSpawn = false
  laserByKingGLITCHER.DisplayOrder = 999
  laserByKingGLITCHER.Parent = f6()

  local miniButton = Instance.new("ImageButton")
  miniButton.Name = "MiniButton"
  miniButton.Size = UDim2.new(0, 42, 0, 42)
  miniButton.Position = UDim2.new(0, 15, 0, 15)
  miniButton.BackgroundColor3 = v1.Surface
  miniButton.BorderSizePixel = 0

  miniButton.Image = "https://www.roblox.com/headshot-thumbnail/image?userId="
    .. localPlayer.UserId .. "&width=150&height=150&format=png"

  miniButton.ScaleType = Enum.ScaleType.Crop
  miniButton.Active = true
  miniButton.Draggable = true
  miniButton.Visible = false
  miniButton.ZIndex = 10
  miniButton.Parent = laserByKingGLITCHER

  Instance.new("UICorner", miniButton).CornerRadius = UDim.new(1, 0)

  local instance4 = Instance.new("UIStroke", miniButton)
  instance4.Color = v1.Primary
  instance4.Thickness = 2

  local mainFrame = Instance.new("Frame")
  mainFrame.Name = "MainFrame"
  mainFrame.Size = UDim2.new(0, 280, 0, 360)
  mainFrame.Position = UDim2.new(0.5, -140, 0.5, -180)
  mainFrame.BackgroundColor3 = v1.Background
  mainFrame.BorderSizePixel = 0
  mainFrame.Active = true
  mainFrame.Draggable = true
  mainFrame.Visible = true
  mainFrame.Parent = laserByKingGLITCHER

  Instance.new("UICorner", mainFrame).CornerRadius = UDim.new(0, 12)

  local instance5 = Instance.new("UIStroke", mainFrame)
  instance5.Color = v1.Primary
  instance5.Thickness = 1.5

  local frame2 = Instance.new("Frame")
  frame2.Size = UDim2.new(1, 0, 0, 46)
  frame2.BackgroundColor3 = v1.Surface
  frame2.BorderSizePixel = 0
  frame2.Parent = mainFrame

  Instance.new("UICorner", frame2).CornerRadius = UDim.new(0, 12)

  local frame3 = Instance.new("Frame")
  frame3.Size = UDim2.new(1, 0, 0.5, 0)
  frame3.Position = UDim2.new(0, 0, 0.5, 0)
  frame3.BackgroundColor3 = v1.Surface
  frame3.BorderSizePixel = 0
  frame3.Parent = frame2

  local frame4 = Instance.new("Frame")
  frame4.Size = UDim2.new(0, 30, 0, 30)
  frame4.Position = UDim2.new(0, 10, 0, 8)
  frame4.BackgroundColor3 = v1.Elevated
  frame4.BorderSizePixel = 0
  frame4.Parent = frame2

  Instance.new("UICorner", frame4).CornerRadius = UDim.new(0, 8)

  local imageLabel2 = Instance.new("ImageLabel")
  imageLabel2.Size = UDim2.new(1, -4, 1, -4)
  imageLabel2.Position = UDim2.new(0, 2, 0, 2)
  imageLabel2.BackgroundTransparency = 1

  imageLabel2.Image = "https://www.roblox.com/headshot-thumbnail/image?userId="
    .. localPlayer.UserId .. "&width=150&height=150&format=png"

  imageLabel2.ScaleType = Enum.ScaleType.Crop
  imageLabel2.Parent = frame4

  Instance.new("UICorner", imageLabel2).CornerRadius = UDim.new(0, 6)

  local textLabel3 = Instance.new("TextLabel")
  textLabel3.Size = UDim2.new(1, -130, 0, 18)
  textLabel3.Position = UDim2.new(0, 46, 0, 6)
  textLabel3.BackgroundTransparency = 1
  textLabel3.Text = "LaserByKing"
  textLabel3.Font = Enum.Font.GothamBold
  textLabel3.TextSize = 14
  textLabel3.TextColor3 = v1.TextPrimary
  textLabel3.TextXAlignment = Enum.TextXAlignment.Left
  textLabel3.Parent = frame2

  local textLabel4 = Instance.new("TextLabel")
  textLabel4.Size = UDim2.new(1, -130, 0, 14)
  textLabel4.Position = UDim2.new(0, 46, 0, 24)
  textLabel4.BackgroundTransparency = 1
  textLabel4.Text = "BRUTAL GLITCHER v1"
  textLabel4.Font = Enum.Font.GothamMedium
  textLabel4.TextSize = 9
  textLabel4.TextColor3 = v1.TextMuted
  textLabel4.TextXAlignment = Enum.TextXAlignment.Left
  textLabel4.Parent = frame2

  local textButton = Instance.new("TextButton")
  textButton.Size = UDim2.new(0, 26, 0, 26)
  textButton.Position = UDim2.new(1, -60, 0, 10)
  textButton.BackgroundTransparency = 1
  textButton.BorderSizePixel = 0
  textButton.Text = "â"
  textButton.Font = Enum.Font.GothamBold
  textButton.TextColor3 = v1.Warning
  textButton.TextSize = 18
  textButton.Parent = frame2

  textButton.MouseEnter:Connect(function()
    textButton.TextColor3 = Color3.fromRGB(255, 255, 255)
  end)

  textButton.MouseLeave:Connect(function() textButton.TextColor3 = v1.Warning end)

  textButton.MouseButton1Click:Connect(function()
    mainFrame.Visible = false
    miniButton.Visible = true
    v2.Minimized = true
  end)

  local textButton2 = Instance.new("TextButton")
  textButton2.Size = UDim2.new(0, 26, 0, 26)
  textButton2.Position = UDim2.new(1, -30, 0, 10)
  textButton2.BackgroundTransparency = 1
  textButton2.BorderSizePixel = 0
  textButton2.Text = "X"
  textButton2.Font = Enum.Font.GothamBold
  textButton2.TextColor3 = v1.Danger
  textButton2.TextSize = 14
  textButton2.Parent = frame2

  textButton2.MouseEnter:Connect(function()
    textButton2.TextColor3 = Color3.fromRGB(255, 255, 255)
  end)

  textButton2.MouseLeave:Connect(function() textButton2.TextColor3 = v1.Danger end)

  textButton2.MouseButton1Click:Connect(function()
    f17()

    if v2.SpinConnection then
      v2.SpinConnection:Disconnect()
    end

    if v2.SwimConnection then
      v2.SwimConnection:Disconnect()
    end

    if v2.FlyEnabled then
      f3()
    end

    if v2.RainbowConnection then
      f2()
    end

    if v2.NoclipEnabled then
      f4()
    end

    tweenService:Create(mainFrame, TweenInfo.new(0.3), {
      Size = UDim2.new(0, 0, 0, 0),
      Position = UDim2.new(
        mainFrame.Position.X.Scale, mainFrame.Position.X.Offset + 140,
        mainFrame.Position.Y.Scale, mainFrame.Position.Y.Offset + 180
      ),
    }):Play()

    task.wait(0.3)
    laserByKingGLITCHER:Destroy()
  end)

  local textLabel5 = Instance.new("TextLabel")
  textLabel5.Size = UDim2.new(1, -20, 0, 16)
  textLabel5.Position = UDim2.new(0, 10, 0, 52)
  textLabel5.BackgroundTransparency = 1
  textLabel5.Text = "ACTIVE MODE"
  textLabel5.Font = Enum.Font.GothamBold
  textLabel5.TextSize = 10
  textLabel5.TextColor3 = v1.Secondary
  textLabel5.TextXAlignment = Enum.TextXAlignment.Left
  textLabel5.Parent = mainFrame

  local frame5 = Instance.new("Frame")
  frame5.Size = UDim2.new(1, -20, 0, 30)
  frame5.Position = UDim2.new(0, 10, 0, 70)
  frame5.BackgroundColor3 = v1.Primary
  frame5.BorderSizePixel = 0
  frame5.Parent = mainFrame

  Instance.new("UICorner", frame5).CornerRadius = UDim.new(0, 8)

  local instance6 = Instance.new("UIStroke", frame5)
  instance6.Color = v1.Secondary
  instance6.Thickness = 1
  instance6.Transparency = 0.5

  local textLabel6 = Instance.new("TextLabel")
  textLabel6.Size = UDim2.new(1, 0, 1, 0)
  textLabel6.BackgroundTransparency = 1
  textLabel6.Text = "LASERV3 â BRUTAL"
  textLabel6.Font = Enum.Font.GothamBold
  textLabel6.TextSize = 14
  textLabel6.TextColor3 = Color3.fromRGB(255, 255, 255)
  textLabel6.Parent = frame5

  local textLabel7 = Instance.new("TextLabel")
  textLabel7.Size = UDim2.new(1, -20, 0, 14)
  textLabel7.Position = UDim2.new(0, 10, 0, 104)
  textLabel7.BackgroundTransparency = 1
  textLabel7.Text = "ID: 70883871260184"
  textLabel7.Font = Enum.Font.GothamMedium
  textLabel7.TextSize = 8
  textLabel7.TextColor3 = v1.TextMuted
  textLabel7.TextXAlignment = Enum.TextXAlignment.Center
  textLabel7.Parent = mainFrame

  local textButton3 = Instance.new("TextButton")
  textButton3.Size = UDim2.new(1, -20, 0, 36)
  textButton3.Position = UDim2.new(0, 10, 0, 124)
  textButton3.BackgroundColor3 = v1.Primary
  textButton3.BorderSizePixel = 0
  textButton3.Text = "â¶ AKTIFKAN BRUTAL"
  textButton3.TextColor3 = Color3.fromRGB(255, 255, 255)
  textButton3.Font = Enum.Font.GothamBold
  textButton3.TextSize = 12
  textButton3.Parent = mainFrame

  Instance.new("UICorner", textButton3).CornerRadius = UDim.new(0, 8)

  textButton3.MouseButton1Click:Connect(function()
    if not v2.Active then
      f16()
      textButton3.Text = "â¹ MATIKAN BRUTAL"
      tweenService:Create(textButton3, TweenInfo.new(0.3), { BackgroundColor3 = v1.Danger }):Play()
    else
      f17()
      textButton3.Text = "â¶ AKTIFKAN BRUTAL"
      tweenService:Create(textButton3, TweenInfo.new(0.3), { BackgroundColor3 = v1.Primary }):Play()
    end
  end)

  local textLabel8 = Instance.new("TextLabel")
  textLabel8.Size = UDim2.new(1, -20, 0, 16)
  textLabel8.Position = UDim2.new(0, 10, 0, 166)
  textLabel8.BackgroundTransparency = 1
  textLabel8.Text = "SPEED: 1.0x"
  textLabel8.Font = Enum.Font.GothamBold
  textLabel8.TextSize = 10
  textLabel8.TextColor3 = v1.Secondary
  textLabel8.TextXAlignment = Enum.TextXAlignment.Left
  textLabel8.Parent = mainFrame

  local frame6 = Instance.new("Frame")
  frame6.Size = UDim2.new(1, -20, 0, 32)
  frame6.Position = UDim2.new(0, 10, 0, 184)
  frame6.BackgroundColor3 = v1.Surface
  frame6.BorderSizePixel = 0
  frame6.Parent = mainFrame

  Instance.new("UICorner", frame6).CornerRadius = UDim.new(0, 8)

  local frame7 = Instance.new("Frame")
  frame7.Size = UDim2.new(1, -24, 0, 5)
  frame7.Position = UDim2.new(0, 12, 0, 13)
  frame7.BackgroundColor3 = Color3.fromRGB(50, 50, 60)
  frame7.BorderSizePixel = 0
  frame7.Parent = frame6

  Instance.new("UICorner", frame7).CornerRadius = UDim.new(1, 0)

  local frame8 = Instance.new("Frame")
  frame8.Size = UDim2.new(0.2, 0, 1, 0)
  frame8.BackgroundColor3 = v1.Secondary
  frame8.BorderSizePixel = 0
  frame8.Parent = frame7

  Instance.new("UICorner", frame8).CornerRadius = UDim.new(1, 0)

  local frame9 = Instance.new("Frame")
  frame9.Size = UDim2.new(0, 14, 0, 14)
  frame9.AnchorPoint = Vector2.new(0.5, 0.5)
  frame9.Position = UDim2.new(0.2, 0, 0.5, 0)
  frame9.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
  frame9.BorderSizePixel = 0
  frame9.Parent = frame7

  Instance.new("UICorner", frame9).CornerRadius = UDim.new(1, 0)

  local instance7 = Instance.new("UIStroke", frame9)
  instance7.Color = v1.Secondary
  instance7.Thickness = 2

  local function f19(p10)
    local v11 = math.clamp(p10 or 0, 0, 1)
    local v12 = 0.1 + v11 * 4.9
    v2.Speed = v12
    textLabel8.Text = string.format("SPEED: %.1fx", v12)
    frame8.Size = UDim2.new(v11, 0, 1, 0)
    frame9.Position = UDim2.new(v11, 0, 0.5, 0)

    if v2.AnimTrack1 and v2.AnimTrack1.IsPlaying then
      pcall(function() v2.AnimTrack1:AdjustSpeed(v12) end)
    end

    if v2.AnimTrack2 and v2.AnimTrack2.IsPlaying then
      pcall(function() v2.AnimTrack2:AdjustSpeed(v12) end)
    end
  end

  local v13 = false

  frame9.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
      or input.UserInputType == Enum.UserInputType.Touch then
      v13 = true
      mainFrame.Draggable = false
      f19((input.Position.X - frame7.AbsolutePosition.X) / frame7.AbsoluteSize.X)
    end
  end)

  userInputService.InputChanged:Connect(function(input2)
    if v13
      and (input2.UserInputType == Enum.UserInputType.MouseMovement
        or input2.UserInputType == Enum.UserInputType.Touch) then
      f19((input2.Position.X - frame7.AbsolutePosition.X) / frame7.AbsoluteSize.X)
    end
  end)

  userInputService.InputEnded:Connect(function(input3)
    if input3.UserInputType == Enum.UserInputType.MouseButton1
      or input3.UserInputType == Enum.UserInputType.Touch then
      v13 = false
      mainFrame.Draggable = true
    end
  end)

  frame7.InputBegan:Connect(function(input4)
    if input4.UserInputType == Enum.UserInputType.MouseButton1
      or input4.UserInputType == Enum.UserInputType.Touch then
      f19((input4.Position.X - frame7.AbsolutePosition.X) / frame7.AbsoluteSize.X)
      v13 = true
      mainFrame.Draggable = false
    end
  end)

  f19(0.2)

  local textLabel9 = Instance.new("TextLabel")
  textLabel9.Size = UDim2.new(1, -20, 0, 16)
  textLabel9.Position = UDim2.new(0, 10, 0, 222)
  textLabel9.BackgroundTransparency = 1
  textLabel9.Text = "FEATURES"
  textLabel9.Font = Enum.Font.GothamBold
  textLabel9.TextSize = 10
  textLabel9.TextColor3 = v1.TextSecondary
  textLabel9.TextXAlignment = Enum.TextXAlignment.Left
  textLabel9.Parent = mainFrame

  local function f20(p11, p12, position, fn)
    local textButton4 = Instance.new("TextButton")
    textButton4.Size = UDim2.new(0.48, -6, 0, 30)
    textButton4.Position = position
    textButton4.BackgroundColor3 = v1.Elevated
    textButton4.BorderSizePixel = 0
    textButton4.Text = p12 .. " " .. p11
    textButton4.TextColor3 = v1.TextPrimary
    textButton4.Font = Enum.Font.GothamBold
    textButton4.TextSize = 9
    textButton4.Parent = mainFrame

    Instance.new("UICorner", textButton4).CornerRadius = UDim.new(0, 6)

    local instance8 = Instance.new("UIStroke", textButton4)
    instance8.Color = v1.Primary
    instance8.Thickness = 1
    instance8.Transparency = 0.7

    textButton4.MouseEnter:Connect(function()
      tweenService:Create(textButton4, TweenInfo.new(0.2), { BackgroundColor3 = v1.Surface }):Play()
      instance8.Transparency = 0.3
    end)

    textButton4.MouseLeave:Connect(function()
      tweenService:Create(textButton4, TweenInfo.new(0.2), { BackgroundColor3 = v1.Elevated }):Play()
      instance8.Transparency = 0.7
    end)

    textButton4.MouseButton1Click:Connect(function()
      if fn() then
        textButton4.BackgroundColor3 = v1.Success
        textButton4.TextColor3 = Color3.fromRGB(255, 255, 255)

        instance8.Color = v1.Success
        instance8.Transparency = 0
      else
        textButton4.BackgroundColor3 = v1.Elevated
        textButton4.TextColor3 = v1.TextPrimary

        instance8.Color = v1.Primary
        instance8.Transparency = 0.7
      end
    end)

    return textButton4
  end

  f20("SPIN", "ð", UDim2.new(0, 10, 0, 240), f5)
  f20("SWIM", "ð", UDim2.new(0.52, 0, 0, 240), f1)
  f20("FLY", "ð", UDim2.new(0, 10, 0, 274), f3)

  f20("/RE", "â»ï¸", UDim2.new(0.52, 0, 0, 274), function()
    f13()
    return true
  end)

  f20("NOCLIP", "ð»", UDim2.new(0, 10, 0, 308), f4)
  f20("RAINBOW", "ð", UDim2.new(0.52, 0, 0, 308), f2)

  local frame10 = Instance.new("Frame")
  frame10.Size = UDim2.new(1, -20, 0, 22)
  frame10.Position = UDim2.new(0, 10, 0, 332)
  frame10.BackgroundColor3 = v1.Surface
  frame10.BorderSizePixel = 0
  frame10.Parent = mainFrame

  Instance.new("UICorner", frame10).CornerRadius = UDim.new(0, 6)

  local textLabel10 = Instance.new("TextLabel")
  textLabel10.Size = UDim2.new(1, 0, 1, 0)
  textLabel10.BackgroundTransparency = 1
  textLabel10.Text = "LaserByKing â BRUTAL EDITION"
  textLabel10.Font = Enum.Font.GothamMedium
  textLabel10.TextSize = 8
  textLabel10.TextColor3 = v1.TextMuted
  textLabel10.Parent = frame10

  miniButton.MouseButton1Click:Connect(function()
    mainFrame.Visible = true
    miniButton.Visible = false
    v2.Minimized = false

    tweenService:Create(mainFrame, TweenInfo.new(0.3, Enum.EasingStyle.Back), {
      Size = UDim2.new(0, 280, 0, 360),
    }):Play()
  end)

  localPlayer.CharacterAdded:Connect(function(character2)
    character = character2
    humanoid = character:WaitForChild("Humanoid")
    animator = humanoid:WaitForChild("Animator")
    humanoidRootPart = character:WaitForChild("HumanoidRootPart")

    if v2.Active then
      task.wait(1)
      f16()
    end
  end)

  return laserByKingGLITCHER
end

local function f21()
  print("=== LaserByKing BRUTAL GLITCHER v1 ===")
  f14()

  task.delay(4.5, function()
    f18()
    f7("LaserByKing", "BRUTAL Glitcher v1 Ready!", 3)
  end)
end

f21()
