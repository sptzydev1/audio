-- ==== IKYY MUSIC SYSTEM BUILDER (EXACT DARK GLASS UI -> STARTERGUI / SL, v22.1)

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players           = game:GetService("Players")
local StarterGui        = game:GetService("StarterGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CoreGui           = game:GetService("CoreGui")
local RunService        = game:GetService("RunService")
local UserInputService  = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
	Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
	LocalPlayer = Players.LocalPlayer
end

local CoreDest = (pcall(function() return CoreGui.Name end) and CoreGui)
	or LocalPlayer:WaitForChild("PlayerGui")
local slFolder = ReplicatedStorage:FindFirstChild("StudioLiteFolder")

local UI = {
	bg0    = Color3.fromRGB(255, 255, 255),
	bg1    = Color3.fromRGB(248, 249, 252),
	bg2    = Color3.fromRGB(240, 242, 246),
	border = Color3.fromRGB(210, 214, 222),
	txt0   = Color3.fromRGB(16, 18, 22),
	txt2   = Color3.fromRGB(80, 86, 96),
	ok     = Color3.fromRGB(24, 150, 92),
}

local P = {
	window     = Color3.fromRGB(12, 15, 18),
	surface    = Color3.fromRGB(18, 22, 26),
	card       = Color3.fromRGB(22, 27, 32),
	cardHover  = Color3.fromRGB(28, 34, 40),
	pillOff    = Color3.fromRGB(16, 20, 24),
	stroke     = Color3.fromRGB(44, 52, 60),
	strokeSoft = Color3.fromRGB(32, 38, 44),
	text       = Color3.fromRGB(238, 242, 246),
	muted      = Color3.fromRGB(132, 140, 150),
	emerald    = Color3.fromRGB(22, 92, 58),
	barGreen   = Color3.fromRGB(64, 178, 108),
	danger     = Color3.fromRGB(215, 86, 86),
}

local COLLECTIONS = {
	"NEW SONG", "MUSIK 1", "MUSIK 2", "BKB BARAT", "BKB INDONESIA",
	"BALE FUNK", "EDM", "AMBYAR", "DJ JAVA", "DJ INA",
	"INDOBOUNCE", "SABLING BOLER", "THAILAND BEAT",
}

local TRACKS = {
	{ title = "SISITIPSI - ALKOHOL", duration = 214, col = "AMAPIANO", by = "Server" },
	{ title = "SELAMAT MALAM DUNIA BB", duration = 265, col = "NEW SONG", by = "You" },
	{ title = "2HD - BY YOUR SIDE BB", duration = 188, col = "NEW SONG", by = "You" },
	{ title = "DJ MAROON 5 - ANIMALS BBMC", duration = 203, col = "NEW SONG", by = "You" },
	{ title = "IS IT YOU X FALLS X BE AS ONE BBSTADIUM", duration = 244, col = "NEW SONG", by = "You" },
}

local function corner(p, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = p
	return c
end

local function stroke(p, col, th)
	local s = Instance.new("UIStroke")
	s.Color = col or P.stroke
	s.Thickness = th or 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
	return s
end

local function fmtTime(sec)
	sec = math.max(0, math.floor(sec))
	return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

local function makeCover(parent, sizePx, radiusPx)
	local box = Instance.new("Frame")
	box.Size = UDim2.fromOffset(sizePx, sizePx)
	box.BackgroundColor3 = Color3.fromRGB(16, 19, 23)
	box.BorderSizePixel = 0
	box.Parent = parent
	corner(box, radiusPx or 8)
	stroke(box, P.strokeSoft, 1)

	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(28, 32, 37)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(12, 14, 17)),
	})
	grad.Rotation = 135
	grad.Parent = box

	local tv = Instance.new("TextLabel")
	tv.Size = UDim2.fromScale(1, 1)
	tv.BackgroundTransparency = 1
	tv.Text = "TV"
	tv.TextColor3 = Color3.fromRGB(235, 238, 242)
	tv.Font = Enum.Font.GothamBlack
	tv.TextSize = math.max(12, math.floor(sizePx * 0.32))
	tv.Parent = box
	return box
end

local function buildMusicSystemGui(name)
	local gui = Instance.new("ScreenGui")
	gui.Name = name or "MusicSystem"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = true

	-- Toast stack
	local toastHolder = Instance.new("Frame")
	toastHolder.Name = "ToastHolder"
	toastHolder.AnchorPoint = Vector2.new(1, 0.5)
	toastHolder.Position = UDim2.new(1, -18, 0.5, 0)
	toastHolder.Size = UDim2.fromOffset(235, 220)
	toastHolder.BackgroundTransparency = 1
	toastHolder.ZIndex = 50
	toastHolder.Parent = gui

	local toastLayout = Instance.new("UIListLayout")
	toastLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	toastLayout.Padding = UDim.new(0, 7)
	toastLayout.Parent = toastHolder

	local function pushToast(title, sub, isWarn)
		local t = Instance.new("Frame")
		t.Size = UDim2.new(1, 0, 0, 48)
		t.BackgroundColor3 = P.surface
		t.BorderSizePixel = 0
		t.ZIndex = 51
		t.Parent = toastHolder
		corner(t, 8)
		stroke(t, isWarn and P.danger or P.barGreen, 1)

		local l1 = Instance.new("TextLabel")
		l1.Position = UDim2.fromOffset(12, 6)
		l1.Size = UDim2.new(1, -20, 0, 16)
		l1.BackgroundTransparency = 1
		l1.Text = title
		l1.TextColor3 = P.text
		l1.Font = Enum.Font.GothamBold
		l1.TextSize = 10
		l1.TextXAlignment = Enum.TextXAlignment.Left
		l1.ZIndex = 52
		l1.Parent = t

		local l2 = Instance.new("TextLabel")
		l2.Position = UDim2.fromOffset(12, 24)
		l2.Size = UDim2.new(1, -20, 0, 16)
		l2.BackgroundTransparency = 1
		l2.Text = sub
		l2.TextColor3 = P.muted
		l2.Font = Enum.Font.Gotham
		l2.TextSize = 9
		l2.TextXAlignment = Enum.TextXAlignment.Left
		l2.TextTruncate = Enum.TextTruncate.AtEnd
		l2.ZIndex = 52
		l2.Parent = t

		task.delay(2.2, function()
			if t and t.Parent then t:Destroy() end
		end)
	end

	-- Main Window
	local win = Instance.new("Frame")
	win.Name = "MainWindow"
	win.AnchorPoint = Vector2.new(0.5, 0.5)
	win.Position = UDim2.fromScale(0.5, 0.52)
	win.Size = UDim2.fromOffset(780, 415)
	win.BackgroundColor3 = P.window
	win.BorderSizePixel = 0
	win.Parent = gui
	corner(win, 12)
	stroke(win, P.stroke, 1.2)

	local winGrad = Instance.new("UIGradient")
	winGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(22, 28, 30)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(12, 15, 18)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 22, 20)),
	})
	winGrad.Rotation = 28
	winGrad.Parent = win

	-- Top Header
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 56)
	header.BackgroundColor3 = P.surface
	header.BackgroundTransparency = 0.25
	header.BorderSizePixel = 0
	header.Parent = win
	corner(header, 12)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(18, 8)
	titleLbl.Size = UDim2.fromOffset(220, 20)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = "MUSIC SYSTEM"
	titleLbl.TextColor3 = P.text
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = 14
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.Parent = header

	local modeBtn = Instance.new("TextButton")
	modeBtn.Name = "ModeButton"
	modeBtn.Position = UDim2.fromOffset(18, 30)
	modeBtn.Size = UDim2.fromOffset(112, 18)
	modeBtn.BackgroundTransparency = 1
	modeBtn.Text = "●  SERVER  ▾"
	modeBtn.TextColor3 = P.muted
	modeBtn.Font = Enum.Font.GothamBold
	modeBtn.TextSize = 9
	modeBtn.TextXAlignment = Enum.TextXAlignment.Left
	modeBtn.Parent = header

	-- Center Pill Tabs (Home / Library)
	local pillWrap = Instance.new("Frame")
	pillWrap.AnchorPoint = Vector2.new(0.5, 0.5)
	pillWrap.Position = UDim2.new(0.5, 0, 0.5, 0)
	pillWrap.Size = UDim2.fromOffset(172, 32)
	pillWrap.BackgroundColor3 = P.pillOff
	pillWrap.BorderSizePixel = 0
	pillWrap.Parent = header
	corner(pillWrap, 16)
	stroke(pillWrap, P.strokeSoft, 1)

	local homeTab = Instance.new("TextButton")
	homeTab.Size = UDim2.new(0.5, -2, 1, -4)
	homeTab.Position = UDim2.fromOffset(2, 2)
	homeTab.BackgroundColor3 = P.emerald
	homeTab.Text = "Home"
	homeTab.TextColor3 = P.text
	homeTab.Font = Enum.Font.GothamBold
	homeTab.TextSize = 10
	homeTab.BorderSizePixel = 0
	homeTab.Parent = pillWrap
	corner(homeTab, 14)

	local libTab = Instance.new("TextButton")
	libTab.Size = UDim2.new(0.5, -2, 1, -4)
	libTab.Position = UDim2.new(0.5, 0, 0, 2)
	libTab.BackgroundColor3 = P.pillOff
	libTab.BackgroundTransparency = 1
	libTab.Text = "Library"
	libTab.TextColor3 = P.muted
	libTab.Font = Enum.Font.GothamBold
	libTab.TextSize = 10
	libTab.BorderSizePixel = 0
	libTab.Parent = pillWrap
	corner(libTab, 14)

	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.new(1, -16, 0.5, 0)
	closeBtn.Size = UDim2.fromOffset(26, 26)
	closeBtn.BackgroundColor3 = P.card
	closeBtn.Text = "✕"
	closeBtn.TextColor3 = P.muted
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 11
	closeBtn.BorderSizePixel = 0
	closeBtn.Parent = header
	corner(closeBtn, 7)
	stroke(closeBtn, P.strokeSoft, 1)

	local divider = Instance.new("Frame")
	divider.Position = UDim2.new(0, 0, 0, 56)
	divider.Size = UDim2.new(1, 0, 0, 1)
	divider.BackgroundColor3 = P.strokeSoft
	divider.BorderSizePixel = 0
	divider.Parent = win

	-- Mode Dropdown
	local modeMenu = Instance.new("Frame")
	modeMenu.Position = UDim2.fromOffset(18, 54)
	modeMenu.Size = UDim2.fromOffset(128, 66)
	modeMenu.BackgroundColor3 = P.card
	modeMenu.Visible = false
	modeMenu.ZIndex = 30
	modeMenu.Parent = win
	corner(modeMenu, 8)
	stroke(modeMenu, P.stroke, 1)

	local srvOpt = Instance.new("TextButton")
	srvOpt.Position = UDim2.fromOffset(5, 5)
	srvOpt.Size = UDim2.new(1, -10, 0, 26)
	srvOpt.BackgroundColor3 = P.emerald
	srvOpt.Text = "● Server"
	srvOpt.TextColor3 = P.text
	srvOpt.Font = Enum.Font.GothamBold
	srvOpt.TextSize = 10
	srvOpt.BorderSizePixel = 0
	srvOpt.ZIndex = 31
	srvOpt.Parent = modeMenu
	corner(srvOpt, 6)

	local prsOpt = Instance.new("TextButton")
	prsOpt.Position = UDim2.fromOffset(5, 35)
	prsOpt.Size = UDim2.new(1, -10, 0, 26)
	prsOpt.BackgroundColor3 = P.surface
	prsOpt.Text = "● Personal"
	prsOpt.TextColor3 = P.text
	prsOpt.Font = Enum.Font.GothamBold
	prsOpt.TextSize = 10
	prsOpt.BorderSizePixel = 0
	prsOpt.ZIndex = 31
	prsOpt.Parent = modeMenu
	corner(prsOpt, 6)

	-- Content Body
	local body = Instance.new("Frame")
	body.Position = UDim2.fromOffset(14, 68)
	body.Size = UDim2.new(1, -28, 1, -82)
	body.BackgroundTransparency = 1
	body.Parent = win

	-- HOME VIEW (Split 2 kolom seperti screenshot)
	local homeView = Instance.new("Frame")
	homeView.Size = UDim2.fromScale(1, 1)
	homeView.BackgroundTransparency = 1
	homeView.Parent = body

	local leftCard = Instance.new("Frame")
	leftCard.Size = UDim2.new(0.56, -7, 1, 0)
	leftCard.BackgroundColor3 = P.card
	leftCard.BackgroundTransparency = 0.25
	leftCard.BorderSizePixel = 0
	leftCard.Parent = homeView
	corner(leftCard, 11)
	stroke(leftCard, P.strokeSoft, 1)

	local cover = makeCover(leftCard, 84, 9)
	cover.Position = UDim2.fromOffset(16, 16)

	local nowLabel = Instance.new("TextLabel")
	nowLabel.Position = UDim2.fromOffset(112, 14)
	nowLabel.Size = UDim2.fromOffset(140, 14)
	nowLabel.BackgroundTransparency = 1
	nowLabel.Text = "NOW PLAYING"
	nowLabel.TextColor3 = P.barGreen
	nowLabel.Font = Enum.Font.GothamBold
	nowLabel.TextSize = 9
	nowLabel.TextXAlignment = Enum.TextXAlignment.Left
	nowLabel.Parent = leftCard

	local trackTitle = Instance.new("TextLabel")
	trackTitle.Position = UDim2.fromOffset(112, 30)
	trackTitle.Size = UDim2.new(1, -126, 0, 22)
	trackTitle.BackgroundTransparency = 1
	trackTitle.Text = TRACKS[1].title
	trackTitle.TextColor3 = P.text
	trackTitle.Font = Enum.Font.GothamBold
	trackTitle.TextSize = 14
	trackTitle.TextXAlignment = Enum.TextXAlignment.Left
	trackTitle.TextTruncate = Enum.TextTruncate.AtEnd
	trackTitle.Parent = leftCard

	local likeBtn = Instance.new("TextButton")
	likeBtn.Position = UDim2.fromOffset(112, 58)
	likeBtn.Size = UDim2.fromOffset(66, 26)
	likeBtn.BackgroundColor3 = P.surface
	likeBtn.Text = "♡  Like"
	likeBtn.TextColor3 = P.text
	likeBtn.Font = Enum.Font.GothamMedium
	likeBtn.TextSize = 10
	likeBtn.BorderSizePixel = 0
	likeBtn.Parent = leftCard
	corner(likeBtn, 7)
	stroke(likeBtn, P.stroke, 1)

	-- Equalizer bars
	local eqBox = Instance.new("Frame")
	eqBox.Position = UDim2.fromOffset(16, 114)
	eqBox.Size = UDim2.new(1, -32, 0, 74)
	eqBox.BackgroundTransparency = 1
	eqBox.Parent = leftCard

	local eqLayout = Instance.new("UIListLayout")
	eqLayout.FillDirection = Enum.FillDirection.Horizontal
	eqLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	eqLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	eqLayout.Padding = UDim.new(0, 4)
	eqLayout.Parent = eqBox

	local bars = {}
	for i = 1, 34 do
		local b = Instance.new("Frame")
		b.Size = UDim2.fromOffset(7, 10 + ((i * 19) % 52))
		b.BackgroundColor3 = P.barGreen
		b.BorderSizePixel = 0
		b.Parent = eqBox
		corner(b, 2)
		table.insert(bars, b)
	end

	-- 2 Meta boxes (PLAYLIST / QUEUED BY)
	local metaRow = Instance.new("Frame")
	metaRow.Position = UDim2.fromOffset(16, 196)
	metaRow.Size = UDim2.new(1, -32, 0, 44)
	metaRow.BackgroundTransparency = 1
	metaRow.Parent = leftCard

	local metaGrid = Instance.new("UIGridLayout")
	metaGrid.CellSize = UDim2.new(0.5, -5, 1, 0)
	metaGrid.CellPadding = UDim2.fromOffset(10, 0)
	metaGrid.Parent = metaRow

	local function makeMetaBox(k, v)
		local f = Instance.new("Frame")
		f.BackgroundColor3 = P.surface
		f.BorderSizePixel = 0
		f.Parent = metaRow
		corner(f, 7)
		stroke(f, P.strokeSoft, 1)

		local kl = Instance.new("TextLabel")
		kl.Position = UDim2.fromOffset(10, 5)
		kl.Size = UDim2.new(1, -20, 0, 12)
		kl.BackgroundTransparency = 1
		kl.Text = k
		kl.TextColor3 = P.muted
		kl.Font = Enum.Font.GothamBold
		kl.TextSize = 8
		kl.TextXAlignment = Enum.TextXAlignment.Left
		kl.Parent = f

		local vl = Instance.new("TextLabel")
		vl.Position = UDim2.fromOffset(10, 20)
		vl.Size = UDim2.new(1, -20, 0, 18)
		vl.BackgroundTransparency = 1
		vl.Text = v
		vl.TextColor3 = P.text
		vl.Font = Enum.Font.GothamBold
		vl.TextSize = 10
		vl.TextXAlignment = Enum.TextXAlignment.Left
		vl.Parent = f
		return vl
	end

	local playlistVal = makeMetaBox("PLAYLIST", "AMAPIANO")
	local queuedByVal = makeMetaBox("QUEUED BY", "Server")

	-- Timeline & Volume
	local tLeft = Instance.new("TextLabel")
	tLeft.Position = UDim2.fromOffset(16, 246)
	tLeft.Size = UDim2.fromOffset(40, 14)
	tLeft.BackgroundTransparency = 1
	tLeft.Text = "0:00"
	tLeft.TextColor3 = P.muted
	tLeft.Font = Enum.Font.Gotham
	tLeft.TextSize = 9
	tLeft.TextXAlignment = Enum.TextXAlignment.Left
	tLeft.Parent = leftCard

	local tRight = Instance.new("TextLabel")
	tRight.AnchorPoint = Vector2.new(1, 0)
	tRight.Position = UDim2.new(1, -16, 0, 246)
	tRight.Size = UDim2.fromOffset(40, 14)
	tRight.BackgroundTransparency = 1
	tRight.Text = "4:25"
	tRight.TextColor3 = P.muted
	tRight.Font = Enum.Font.Gotham
	tRight.TextSize = 9
	tRight.TextXAlignment = Enum.TextXAlignment.Right
	tRight.Parent = leftCard

	local progTrack = Instance.new("Frame")
	progTrack.Position = UDim2.fromOffset(16, 263)
	progTrack.Size = UDim2.new(1, -32, 0, 4)
	progTrack.BackgroundColor3 = P.surface
	progTrack.BorderSizePixel = 0
	progTrack.Parent = leftCard
	corner(progTrack, 2)

	local progFill = Instance.new("Frame")
	progFill.Size = UDim2.new(0.28, 0, 1, 0)
	progFill.BackgroundColor3 = P.text
	progFill.BorderSizePixel = 0
	progFill.Parent = progTrack
	corner(progFill, 2)

	local volLabel = Instance.new("TextLabel")
	volLabel.Position = UDim2.fromOffset(16, 276)
	volLabel.Size = UDim2.fromOffset(90, 16)
	volLabel.BackgroundTransparency = 1
	volLabel.Text = "🔊  Volume"
	volLabel.TextColor3 = P.muted
	volLabel.Font = Enum.Font.GothamMedium
	volLabel.TextSize = 9
	volLabel.TextXAlignment = Enum.TextXAlignment.Left
	volLabel.Parent = leftCard

	local volPctLbl = Instance.new("TextLabel")
	volPctLbl.AnchorPoint = Vector2.new(1, 0)
	volPctLbl.Position = UDim2.new(1, -16, 0, 276)
	volPctLbl.Size = UDim2.fromOffset(44, 16)
	volPctLbl.BackgroundTransparency = 1
	volPctLbl.Text = "100%"
	volPctLbl.TextColor3 = P.text
	volPctLbl.Font = Enum.Font.GothamBold
	volPctLbl.TextSize = 9
	volPctLbl.TextXAlignment = Enum.TextXAlignment.Right
	volPctLbl.Parent = leftCard

	local volSliderBg = Instance.new("TextButton")
	volSliderBg.Position = UDim2.fromOffset(110, 282)
	volSliderBg.Size = UDim2.new(1, -168, 0, 4)
	volSliderBg.BackgroundColor3 = P.surface
	volSliderBg.Text = ""
	volSliderBg.BorderSizePixel = 0
	volSliderBg.Parent = leftCard
	corner(volSliderBg, 2)

	local volFill = Instance.new("Frame")
	volFill.Size = UDim2.new(1, 0, 1, 0)
	volFill.BackgroundColor3 = P.text
	volFill.BorderSizePixel = 0
	volFill.Parent = volSliderBg
	corner(volFill, 2)

	-- Bottom buttons
	local reloadBtn = Instance.new("TextButton")
	reloadBtn.Position = UDim2.new(0, 16, 1, -46)
	reloadBtn.Size = UDim2.new(0.5, -22, 0, 32)
	reloadBtn.BackgroundColor3 = P.surface
	reloadBtn.Text = "↻  Reload Song"
	reloadBtn.TextColor3 = P.text
	reloadBtn.Font = Enum.Font.GothamMedium
	reloadBtn.TextSize = 10
	reloadBtn.BorderSizePixel = 0
	reloadBtn.Parent = leftCard
	corner(reloadBtn, 8)
	stroke(reloadBtn, P.stroke, 1)

	local skipBtn = Instance.new("TextButton")
	skipBtn.Position = UDim2.new(0.5, 6, 1, -46)
	skipBtn.Size = UDim2.new(0.5, -22, 0, 32)
	skipBtn.BackgroundColor3 = P.surface
	skipBtn.Text = "▷|  Skip"
	skipBtn.TextColor3 = P.text
	skipBtn.Font = Enum.Font.GothamMedium
	skipBtn.TextSize = 10
	skipBtn.BorderSizePixel = 0
	skipBtn.Parent = leftCard
	corner(skipBtn, 8)
	stroke(skipBtn, P.stroke, 1)

	-- Right Card (QUEUE)
	local rightCard = Instance.new("Frame")
	rightCard.Position = UDim2.new(0.56, 7, 0, 0)
	rightCard.Size = UDim2.new(0.44, -7, 1, 0)
	rightCard.BackgroundColor3 = P.card
	rightCard.BackgroundTransparency = 0.25
	rightCard.BorderSizePixel = 0
	rightCard.Parent = homeView
	corner(rightCard, 11)
	stroke(rightCard, P.strokeSoft, 1)

	local qHead = Instance.new("TextLabel")
	qHead.Position = UDim2.fromOffset(16, 14)
	qHead.Size = UDim2.new(0.6, 0, 0, 18)
	qHead.BackgroundTransparency = 1
	qHead.Text = "QUEUE   3"
	qHead.TextColor3 = P.text
	qHead.Font = Enum.Font.GothamBold
	qHead.TextSize = 11
	qHead.TextXAlignment = Enum.TextXAlignment.Left
	qHead.Parent = rightCard

	local upNext = Instance.new("TextLabel")
	upNext.AnchorPoint = Vector2.new(1, 0)
	upNext.Position = UDim2.new(1, -16, 0, 15)
	upNext.Size = UDim2.fromOffset(70, 16)
	upNext.BackgroundTransparency = 1
	upNext.Text = "UP NEXT"
	upNext.TextColor3 = P.muted
	upNext.Font = Enum.Font.GothamBold
	upNext.TextSize = 8
	upNext.TextXAlignment = Enum.TextXAlignment.Right
	upNext.Parent = rightCard

	local qScroll = Instance.new("ScrollingFrame")
	qScroll.Position = UDim2.fromOffset(14, 42)
	qScroll.Size = UDim2.new(1, -28, 1, -56)
	qScroll.BackgroundTransparency = 1
	qScroll.ScrollBarThickness = 2
	qScroll.CanvasSize = UDim2.fromOffset(0, 0)
	qScroll.Parent = rightCard

	local qLayout = Instance.new("UIListLayout")
	qLayout.Padding = UDim.new(0, 8)
	qLayout.Parent = qScroll

	local qEmpty = Instance.new("Frame")
	qEmpty.Size = UDim2.fromScale(1, 1)
	qEmpty.BackgroundTransparency = 1
	qEmpty.Visible = false
	qEmpty.Parent = rightCard

	local noteLbl = Instance.new("TextLabel")
	noteLbl.Position = UDim2.new(0.5, -16, 0.42, -16)
	noteLbl.Size = UDim2.fromOffset(32, 32)
	noteLbl.BackgroundTransparency = 1
	noteLbl.Text = "♪"
	noteLbl.TextColor3 = P.muted
	noteLbl.Font = Enum.Font.GothamBold
	noteLbl.TextSize = 22
	noteLbl.Parent = qEmpty

	local emptyTitle = Instance.new("TextLabel")
	emptyTitle.Position = UDim2.new(0, 0, 0.42, 18)
	emptyTitle.Size = UDim2.new(1, 0, 0, 18)
	emptyTitle.BackgroundTransparency = 1
	emptyTitle.Text = "Queue is empty"
	emptyTitle.TextColor3 = P.text
	emptyTitle.Font = Enum.Font.GothamBold
	emptyTitle.TextSize = 11
	emptyTitle.Parent = qEmpty

	local emptySub = Instance.new("TextLabel")
	emptySub.Position = UDim2.new(0, 0, 0.42, 36)
	emptySub.Size = UDim2.new(1, 0, 0, 16)
	emptySub.BackgroundTransparency = 1
	emptySub.Text = "Add songs from the Library to see them here"
	emptySub.TextColor3 = P.muted
	emptySub.Font = Enum.Font.Gotham
	emptySub.TextSize = 9
	emptySub.Parent = qEmpty

	-- LIBRARY VIEW
	local libView = Instance.new("Frame")
	libView.Size = UDim2.fromScale(1, 1)
	libView.BackgroundTransparency = 1
	libView.Visible = false
	libView.Parent = body

	local searchBox = Instance.new("TextBox")
	searchBox.Size = UDim2.new(1, 0, 0, 32)
	searchBox.BackgroundColor3 = P.card
	searchBox.PlaceholderText = "Search songs, artists, or collections..."
	searchBox.Text = ""
	searchBox.TextColor3 = P.text
	searchBox.PlaceholderColor3 = P.muted
	searchBox.Font = Enum.Font.Gotham
	searchBox.TextSize = 10
	searchBox.BorderSizePixel = 0
	searchBox.Parent = libView
	corner(searchBox, 8)
	stroke(searchBox, P.stroke, 1)

	local libScroll = Instance.new("ScrollingFrame")
	libScroll.Position = UDim2.fromOffset(0, 40)
	libScroll.Size = UDim2.new(1, 0, 1, -40)
	libScroll.BackgroundTransparency = 1
	libScroll.ScrollBarThickness = 2
	libScroll.CanvasSize = UDim2.fromOffset(0, 560)
	libScroll.Parent = libView

	local libLayout = Instance.new("UIListLayout")
	libLayout.Padding = UDim.new(0, 9)
	libLayout.Parent = libScroll

	local colBox = Instance.new("Frame")
	colBox.Size = UDim2.new(1, 0, 0, 154)
	colBox.BackgroundColor3 = P.card
	colBox.BorderSizePixel = 0
	colBox.Parent = libScroll
	corner(colBox, 10)
	stroke(colBox, P.strokeSoft, 1)

	local colGrid = Instance.new("UIGridLayout")
	colGrid.CellSize = UDim2.fromOffset(136, 42)
	colGrid.CellPadding = UDim2.fromOffset(8, 8)
	colGrid.Parent = colBox

	-- State
	local mode = "SERVER"
	local liked = {}
	local queues = {
		SERVER = {},
		PERSONAL = { TRACKS[3], TRACKS[4], TRACKS[5] },
	}
	local nowTrack = {
		SERVER = TRACKS[1],
		PERSONAL = TRACKS[2],
	}
	local elapsed = 0
	local volume = 1.0

	local function refreshQueue()
		for _, c in ipairs(qScroll:GetChildren()) do
			if c:IsA("Frame") then c:Destroy() end
		end
		local list = queues[mode]
		qHead.Text = string.format("QUEUE   %d", #list)
		qEmpty.Visible = (#list == 0)
		qScroll.Visible = (#list > 0)
		qScroll.CanvasSize = UDim2.fromOffset(0, #list * 64)

		for idx, tr in ipairs(list) do
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -6, 0, 56)
			row.BackgroundColor3 = P.surface
			row.BorderSizePixel = 0
			row.Parent = qScroll
			corner(row, 8)
			stroke(row, P.strokeSoft, 1)

			local nLbl = Instance.new("TextLabel")
			nLbl.Position = UDim2.fromOffset(8, 0)
			nLbl.Size = UDim2.fromOffset(14, 56)
			nLbl.BackgroundTransparency = 1
			nLbl.Text = tostring(idx)
			nLbl.TextColor3 = P.muted
			nLbl.Font = Enum.Font.GothamBold
			nLbl.TextSize = 10
			nLbl.Parent = row

			local cv = makeCover(row, 38, 6)
			cv.Position = UDim2.fromOffset(24, 9)

			local tLbl = Instance.new("TextLabel")
			tLbl.Position = UDim2.fromOffset(70, 8)
			tLbl.Size = UDim2.new(1, -162, 0, 16)
			tLbl.BackgroundTransparency = 1
			tLbl.Text = tr.title
			tLbl.TextColor3 = P.text
			tLbl.Font = Enum.Font.GothamBold
			tLbl.TextSize = 10
			tLbl.TextXAlignment = Enum.TextXAlignment.Left
			tLbl.TextTruncate = Enum.TextTruncate.AtEnd
			tLbl.Parent = row

			local cLbl = Instance.new("TextLabel")
			cLbl.Position = UDim2.fromOffset(70, 24)
			cLbl.Size = UDim2.new(1, -162, 0, 12)
			cLbl.BackgroundTransparency = 1
			cLbl.Text = "Playlist: " .. tr.col
			cLbl.TextColor3 = P.muted
			cLbl.Font = Enum.Font.Gotham
			cLbl.TextSize = 8
			cLbl.TextXAlignment = Enum.TextXAlignment.Left
			cLbl.Parent = row

			local qLbl = Instance.new("TextLabel")
			qLbl.Position = UDim2.fromOffset(70, 36)
			qLbl.Size = UDim2.new(1, -162, 0, 12)
			qLbl.BackgroundTransparency = 1
			qLbl.Text = "Queued by: " .. (mode == "SERVER" and "Server" or "You")
			qLbl.TextColor3 = P.muted
			qLbl.Font = Enum.Font.Gotham
			qLbl.TextSize = 8
			qLbl.TextXAlignment = Enum.TextXAlignment.Left
			qLbl.Parent = row

			local function miniBtn(txt, xOff, col)
				local b = Instance.new("TextButton")
				b.AnchorPoint = Vector2.new(1, 0.5)
				b.Position = UDim2.new(1, xOff, 0.5, 0)
				b.Size = UDim2.fromOffset(24, 24)
				b.BackgroundColor3 = P.card
				b.Text = txt
				b.TextColor3 = col or P.text
				b.Font = Enum.Font.GothamBold
				b.TextSize = 10
				b.BorderSizePixel = 0
				b.Parent = row
				corner(b, 6)
				return b
			end

			local topBtn = miniBtn("+", -68, P.barGreen)
			local hBtn = miniBtn(liked[tr.title] and "♥" or "♡", -38, liked[tr.title] and P.barGreen or P.muted)
			local delBtn = miniBtn("🗑", -8, P.danger)

			topBtn.MouseButton1Click:Connect(function()
				table.insert(list, 1, table.remove(list, idx))
				refreshQueue()
				pushToast("MOVED TO TOP", tr.title, false)
			end)
			hBtn.MouseButton1Click:Connect(function()
				liked[tr.title] = not liked[tr.title]
				refreshQueue()
			end)
			delBtn.MouseButton1Click:Connect(function()
				table.remove(list, idx)
				refreshQueue()
				pushToast("REMOVED", tr.title, true)
			end)
		end
	end

	local function refreshNow()
		local tr = nowTrack[mode]
		modeBtn.Text = (mode == "SERVER") and "●  SERVER  ▾" or "●  PERSONAL  ▾"
		nowLabel.Text = (mode == "SERVER") and "NOW PLAYING" or "PERSONAL"
		if tr then
			trackTitle.Text = tr.title
			playlistVal.Text = tr.col
			queuedByVal.Text = (mode == "SERVER") and "Server" or "You"
			tRight.Text = fmtTime(tr.duration)
			likeBtn.Text = liked[tr.title] and "♥  Liked" or "♡  Like"
		else
			trackTitle.Text = "No music playing"
			playlistVal.Text = "-"
			queuedByVal.Text = "-"
			tRight.Text = "0:00"
			likeBtn.Text = "♡  Like"
		end
	end

	for _, colName in ipairs(COLLECTIONS) do
		local b = Instance.new("TextButton")
		b.BackgroundColor3 = P.surface
		b.Text = colName
		b.TextColor3 = P.text
		b.Font = Enum.Font.GothamBold
		b.TextSize = 9
		b.BorderSizePixel = 0
		b.Parent = colBox
		corner(b, 7)
		stroke(b, P.strokeSoft, 1)
		b.MouseButton1Click:Connect(function()
			searchBox.Text = colName
			pushToast("COLLECTION", colName, false)
		end)
	end

	local trackRows = {}
	for i, tr in ipairs(TRACKS) do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 42)
		row.BackgroundColor3 = P.card
		row.BorderSizePixel = 0
		row.Parent = libScroll
		corner(row, 8)
		stroke(row, P.strokeSoft, 1)

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(12, 0)
		lbl.Size = UDim2.new(1, -104, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = string.format("%d. %s  •  %s", i, tr.title, tr.col)
		lbl.TextColor3 = P.text
		lbl.Font = Enum.Font.GothamMedium
		lbl.TextSize = 10
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.Parent = row

		local addBtn = Instance.new("TextButton")
		addBtn.AnchorPoint = Vector2.new(1, 0.5)
		addBtn.Position = UDim2.new(1, -10, 0.5, 0)
		addBtn.Size = UDim2.fromOffset(78, 26)
		addBtn.BackgroundColor3 = P.emerald
		addBtn.Text = "+ Queue"
		addBtn.TextColor3 = P.text
		addBtn.Font = Enum.Font.GothamBold
		addBtn.TextSize = 10
		addBtn.BorderSizePixel = 0
		addBtn.Parent = row
		corner(addBtn, 6)
		addBtn.MouseButton1Click:Connect(function()
			table.insert(queues[mode], tr)
			refreshQueue()
			pushToast("ADDED TO QUEUE", tr.title, false)
		end)
		table.insert(trackRows, { row = row, tr = tr })
	end

	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		local q = searchBox.Text:lower()
		for _, item in ipairs(trackRows) do
			item.row.Visible = (q == "")
				or item.tr.title:lower():find(q, 1, true) ~= nil
				or item.tr.col:lower():find(q, 1, true) ~= nil
		end
	end)

	-- Mode & Tab interactions
	modeBtn.MouseButton1Click:Connect(function() modeMenu.Visible = not modeMenu.Visible end)
	srvOpt.MouseButton1Click:Connect(function()
		mode = "SERVER"; modeMenu.Visible = false; elapsed = 0; refreshNow(); refreshQueue()
	end)
	prsOpt.MouseButton1Click:Connect(function()
		mode = "PERSONAL"; modeMenu.Visible = false; elapsed = 0; refreshNow(); refreshQueue()
	end)

	homeTab.MouseButton1Click:Connect(function()
		homeView.Visible = true; libView.Visible = false
		homeTab.BackgroundColor3 = P.emerald; homeTab.BackgroundTransparency = 0; homeTab.TextColor3 = P.text
		libTab.BackgroundTransparency = 1; libTab.TextColor3 = P.muted
	end)
	libTab.MouseButton1Click:Connect(function()
		homeView.Visible = false; libView.Visible = true
		libTab.BackgroundColor3 = P.emerald; libTab.BackgroundTransparency = 0; libTab.TextColor3 = P.text
		homeTab.BackgroundTransparency = 1; homeTab.TextColor3 = P.muted
	end)

	closeBtn.MouseButton1Click:Connect(function() gui.Enabled = false end)

	likeBtn.MouseButton1Click:Connect(function()
		local tr = nowTrack[mode]
		if not tr then return end
		liked[tr.title] = not liked[tr.title]
		refreshNow(); refreshQueue()
	end)

	reloadBtn.MouseButton1Click:Connect(function()
		elapsed = 0
		pushToast("RELOADING", "Re-syncing current track...", false)
	end)

	skipBtn.MouseButton1Click:Connect(function()
		local list = queues[mode]
		if #list > 0 then
			nowTrack[mode] = table.remove(list, 1)
			elapsed = 0
			refreshNow(); refreshQueue()
			pushToast("SKIPPED", nowTrack[mode].title, false)
		else
			pushToast("QUEUE EMPTY", "No songs to skip", true)
		end
	end)

	local draggingVol = false
	local function setVolumeFromX(x)
		local alpha = math.clamp((x - volSliderBg.AbsolutePosition.X) / math.max(1, volSliderBg.AbsoluteSize.X), 0, 1)
		volume = alpha
		volFill.Size = UDim2.new(alpha, 0, 1, 0)
		volPctLbl.Text = string.format("%d%%", math.floor(alpha * 100 + 0.5))
	end

	volSliderBg.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			draggingVol = true
			setVolumeFromX(inp.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(inp)
		if draggingVol and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
			setVolumeFromX(inp.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			draggingVol = false
		end
	end)

	-- Equalizer & timeline loop
	RunService.RenderStepped:Connect(function(dt)
		if not gui.Enabled then return end
		local tr = nowTrack[mode]
		local active = (tr ~= nil) and (volume > 0.01)
		if tr then
			elapsed += dt
			if elapsed >= tr.duration then elapsed = 0 end
			tLeft.Text = fmtTime(elapsed)
			progFill.Size = UDim2.new(math.clamp(elapsed / tr.duration, 0, 1), 0, 1, 0)
		end
		local t = os.clock()
		for i, b in ipairs(bars) do
			local edge = 1 - math.abs((i - 17.5) / 17.5) * 0.65
			local h = active and (8 + math.abs(math.sin(t * 7.5 + i * 0.55)) * 58 * edge) or 6
			b.Size = UDim2.fromOffset(7, h)
		end
	end)

	refreshNow()
	refreshQueue()
	return gui
end

local function saveToStarterGui(gui)
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local saved = pcall(function()
		local old = StarterGui:FindFirstChild(gui.Name)
		if old then old:Destroy() end
		gui.Parent = StarterGui
	end) and (gui.Parent == StarterGui)

	if not saved then
		local fb = (slFolder and slFolder:FindFirstChild("ImportedGuis")) or LocalPlayer:WaitForChild("PlayerGui")
		local okC, clone = pcall(function() return gui:Clone() end)
		if okC and clone then
			local old = fb:FindFirstChild(clone.Name)
			if old then old:Destroy() end
			clone.Parent = fb
		end
		return fb:GetFullName() .. " (fallback)"
	end
	return StarterGui:GetFullName()
end

-- Launcher (IKYY)
for _, n in ipairs({ "IKYY_Importer", "IKYY_TxtImporter", "IKYY_MusicLauncher" }) do
	local old = CoreDest:FindFirstChild(n)
	if old then old:Destroy() end
end

local launcher = Instance.new("ScreenGui")
launcher.Name = "IKYY_MusicLauncher"
launcher.ResetOnSpawn = false
launcher.IgnoreGuiInset = true
launcher.DisplayOrder = 999
launcher.Parent = CoreDest

local toolBtn = Instance.new("TextButton")
toolBtn.Size = UDim2.fromOffset(64, 30)
toolBtn.Position = UDim2.fromOffset(710, 38)
toolBtn.BackgroundColor3 = UI.bg0
toolBtn.Text = "IKYY"
toolBtn.TextColor3 = UI.txt0
toolBtn.Font = Enum.Font.GothamBold
toolBtn.TextSize = 11
toolBtn.BorderSizePixel = 0
toolBtn.Parent = launcher
corner(toolBtn, 7)
stroke(toolBtn, UI.border, 1.2)

local panel = Instance.new("Frame")
panel.Size = UDim2.fromOffset(296, 152)
panel.Position = UDim2.new(0.5, -148, 0.5, -76)
panel.BackgroundColor3 = UI.bg1
panel.BorderSizePixel = 0
panel.Parent = launcher
corner(panel, 12)
stroke(panel, UI.border, 1.4)

local title = Instance.new("TextLabel")
title.Position = UDim2.fromOffset(14, 12)
title.Size = UDim2.new(1, -28, 0, 20)
title.BackgroundTransparency = 1
title.Text = "IKYY MUSIC SYSTEM -> STARTERGUI"
title.TextColor3 = UI.txt0
title.Font = Enum.Font.GothamBold
title.TextSize = 11
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = panel

local status = Instance.new("TextLabel")
status.Position = UDim2.fromOffset(14, 36)
status.Size = UDim2.new(1, -28, 0, 34)
status.BackgroundColor3 = UI.bg2
status.Text = "Sekali klik untuk membuat GUI gelap persis referensi"
status.TextColor3 = UI.txt2
status.Font = Enum.Font.Gotham
status.TextSize = 10
status.TextWrapped = true
status.Parent = panel
corner(status, 7)

local createBtn = Instance.new("TextButton")
createBtn.Position = UDim2.fromOffset(14, 80)
createBtn.Size = UDim2.new(1, -28, 0, 44)
createBtn.BackgroundColor3 = P.emerald
createBtn.Text = "CREATE MUSIC SYSTEM"
createBtn.TextColor3 = P.text
createBtn.Font = Enum.Font.GothamBold
createBtn.TextSize = 12
createBtn.BorderSizePixel = 0
createBtn.Parent = panel
corner(createBtn, 9)

toolBtn.MouseButton1Click:Connect(function() panel.Visible = not panel.Visible end)

createBtn.MouseButton1Click:Connect(function()
	createBtn.Text = "BUILDING..."
	local gui = buildMusicSystemGui("MusicSystem")
	local dest = saveToStarterGui(gui)
	status.Text = "Tersimpan di: " .. dest
	status.TextColor3 = UI.ok
	createBtn.Text = "CREATED"
	task.wait(1.0)
	createBtn.Text = "CREATE MUSIC SYSTEM"
end)
