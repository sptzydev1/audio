-- ==== IKYY MUSIC SYSTEM BUILDER (ONE-CLICK -> STARTERGUI / SL, v22.0)

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players           = game:GetService("Players")
local StarterGui        = game:GetService("StarterGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CoreGui           = game:GetService("CoreGui")
local RunService        = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
	Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
	LocalPlayer = Players.LocalPlayer
end

local CoreDest = (pcall(function() return CoreGui.Name end) and CoreGui)
	or LocalPlayer:WaitForChild("PlayerGui")
local slFolder = ReplicatedStorage:FindFirstChild("StudioLiteFolder")

local UI = {
	bg0     = Color3.fromRGB(255, 255, 255),
	bg1     = Color3.fromRGB(250, 250, 252),
	bg2     = Color3.fromRGB(244, 244, 247),
	bg3     = Color3.fromRGB(238, 238, 242),
	border  = Color3.fromRGB(215, 215, 222),
	txt0    = Color3.fromRGB(15, 15, 15),
	txt2    = Color3.fromRGB(55, 55, 55),
	ok      = Color3.fromRGB(20, 120, 70),
	warn    = Color3.fromRGB(150, 80, 20),
}

local M = {
	backdrop = Color3.fromRGB(10, 11, 14),
	panel    = Color3.fromRGB(19, 21, 25),
	card     = Color3.fromRGB(27, 30, 36),
	cardAlt  = Color3.fromRGB(35, 39, 46),
	stroke   = Color3.fromRGB(62, 68, 79),
	text     = Color3.fromRGB(244, 246, 250),
	muted    = Color3.fromRGB(148, 156, 170),
	accent   = Color3.fromRGB(72, 196, 122),
	danger   = Color3.fromRGB(224, 82, 82),
}

local COLLECTIONS = {
	"NEW SONG", "MUSIK 1", "MUSIK 2", "BKB BARAT", "BKB INDONESIA",
	"BALE FUNK", "EDM", "AMBYAR", "DJ JAVA", "DJ INA",
	"INDOBOUNCE", "SABLING BOLER", "THAILAND BEAT",
}

local TRACKS = {
	{ title = "SISITIPSI - ALKOHOL", duration = 214, col = "NEW SONG", used = 84 },
	{ title = "GREAT EXPECTATION BB", duration = 198, col = "NEW SONG", used = 62 },
	{ title = "PARADISE BLB", duration = 237, col = "NEW SONG", used = 97 },
	{ title = "ARE YOU WITH ME BB", duration = 186, col = "NEW SONG", used = 41 },
	{ title = "SELAMAT MALAM DUNIA BB", duration = 208, col = "NEW SONG", used = 33 },
	{ title = "2HD - BY YOUR SIDE BB", duration = 175, col = "NEW SONG", used = 54 },
	{ title = "LIVIN' LA VIDA LOCA X THE MIDDLE BB", duration = 221, col = "NEW SONG", used = 79 },
	{ title = "DJ MAROON 5 - ANIMALS BBMC", duration = 192, col = "EDM", used = 68 },
	{ title = "IS IT YOU X FALLS X BE AS ONE BBSTADIUM", duration = 244, col = "BKB BARAT", used = 91 },
}

local function corner(p, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = p
end

local function stroke(p, col, th)
	local s = Instance.new("UIStroke")
	s.Color = col or M.stroke
	s.Thickness = th or 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
end

local function fmtTime(sec)
	sec = math.max(0, math.floor(sec))
	return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

local function buildMusicSystemGui(name)
	local gui = Instance.new("ScreenGui")
	gui.Name = name or "MusicSystem"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = true

	-- Toast stack (kanan layar seperti video)
	local toastHolder = Instance.new("Frame")
	toastHolder.Name = "ToastHolder"
	toastHolder.AnchorPoint = Vector2.new(1, 0.5)
	toastHolder.Position = UDim2.new(1, -18, 0.5, 0)
	toastHolder.Size = UDim2.fromOffset(240, 260)
	toastHolder.BackgroundTransparency = 1
	toastHolder.ZIndex = 40
	toastHolder.Parent = gui

	local toastLayout = Instance.new("UIListLayout")
	toastLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	toastLayout.Padding = UDim.new(0, 8)
	toastLayout.Parent = toastHolder

	local function pushToast(title, sub, isWarn)
		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, 0, 0, 52)
		card.BackgroundColor3 = M.card
		card.BorderSizePixel = 0
		card.ZIndex = 41
		card.Parent = toastHolder
		corner(card, 9)
		stroke(card, isWarn and M.danger or M.accent, 1.2)

		local strip = Instance.new("Frame")
		strip.Size = UDim2.new(0, 4, 1, -10)
		strip.Position = UDim2.fromOffset(6, 5)
		strip.BackgroundColor3 = isWarn and M.danger or M.accent
		strip.BorderSizePixel = 0
		strip.ZIndex = 42
		strip.Parent = card
		corner(strip, 2)

		local t1 = Instance.new("TextLabel")
		t1.Position = UDim2.fromOffset(16, 7)
		t1.Size = UDim2.new(1, -22, 0, 16)
		t1.BackgroundTransparency = 1
		t1.Text = title
		t1.TextColor3 = M.text
		t1.Font = Enum.Font.GothamBold
		t1.TextSize = 10
		t1.TextXAlignment = Enum.TextXAlignment.Left
		t1.TextTruncate = Enum.TextTruncate.AtEnd
		t1.ZIndex = 42
		t1.Parent = card

		local t2 = Instance.new("TextLabel")
		t2.Position = UDim2.fromOffset(16, 25)
		t2.Size = UDim2.new(1, -22, 0, 18)
		t2.BackgroundTransparency = 1
		t2.Text = sub
		t2.TextColor3 = M.muted
		t2.Font = Enum.Font.Gotham
		t2.TextSize = 9
		t2.TextXAlignment = Enum.TextXAlignment.Left
		t2.TextTruncate = Enum.TextTruncate.AtEnd
		t2.ZIndex = 42
		t2.Parent = card

		task.delay(2.4, function()
			if card and card.Parent then card:Destroy() end
		end)
	end

	-- Backdrop & main window
	local backdrop = Instance.new("Frame")
	backdrop.Name = "Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = M.backdrop
	backdrop.BackgroundTransparency = 0.45
	backdrop.BorderSizePixel = 0
	backdrop.Parent = gui

	local main = Instance.new("Frame")
	main.Name = "MainWindow"
	main.AnchorPoint = Vector2.new(0.5, 0.5)
	main.Position = UDim2.fromScale(0.5, 0.5)
	main.Size = UDim2.fromOffset(760, 410)
	main.BackgroundColor3 = M.panel
	main.BorderSizePixel = 0
	main.Parent = backdrop
	corner(main, 14)
	stroke(main, M.stroke, 1.4)

	-- Header
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 56)
	header.BackgroundColor3 = M.card
	header.BorderSizePixel = 0
	header.Parent = main
	corner(header, 14)

	local modeBtn = Instance.new("TextButton")
	modeBtn.Name = "ModeSwitch"
	modeBtn.Position = UDim2.fromOffset(16, 12)
	modeBtn.Size = UDim2.fromOffset(132, 32)
	modeBtn.BackgroundColor3 = M.cardAlt
	modeBtn.Text = "Global ▾"
	modeBtn.TextColor3 = M.text
	modeBtn.Font = Enum.Font.GothamBold
	modeBtn.TextSize = 11
	modeBtn.BorderSizePixel = 0
	modeBtn.Parent = header
	corner(modeBtn, 8)
	stroke(modeBtn, M.stroke, 1)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(158, 9)
	titleLbl.Size = UDim2.fromOffset(220, 20)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = "MUSIC SYSTEM"
	titleLbl.TextColor3 = M.text
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = 14
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.Parent = header

	local subLbl = Instance.new("TextLabel")
	subLbl.Position = UDim2.fromOffset(158, 29)
	subLbl.Size = UDim2.fromOffset(240, 16)
	subLbl.BackgroundTransparency = 1
	subLbl.Text = "GLOBAL • SERVER QUEUE"
	subLbl.TextColor3 = M.muted
	subLbl.Font = Enum.Font.Gotham
	subLbl.TextSize = 9
	subLbl.TextXAlignment = Enum.TextXAlignment.Left
	subLbl.Parent = header

	local tabs = Instance.new("Frame")
	tabs.AnchorPoint = Vector2.new(0.5, 0.5)
	tabs.Position = UDim2.new(0.54, 0, 0.5, 0)
	tabs.Size = UDim2.fromOffset(186, 32)
	tabs.BackgroundColor3 = M.panel
	tabs.BorderSizePixel = 0
	tabs.Parent = header
	corner(tabs, 8)
	stroke(tabs, M.stroke, 1)

	local homeTab = Instance.new("TextButton")
	homeTab.Size = UDim2.new(0.5, -2, 1, -4)
	homeTab.Position = UDim2.fromOffset(2, 2)
	homeTab.BackgroundColor3 = M.cardAlt
	homeTab.Text = "Home"
	homeTab.TextColor3 = M.text
	homeTab.Font = Enum.Font.GothamBold
	homeTab.TextSize = 11
	homeTab.BorderSizePixel = 0
	homeTab.Parent = tabs
	corner(homeTab, 6)

	local libTab = Instance.new("TextButton")
	libTab.Size = UDim2.new(0.5, -2, 1, -4)
	libTab.Position = UDim2.new(0.5, 0, 0, 2)
	libTab.BackgroundTransparency = 1
	libTab.Text = "Library"
	libTab.TextColor3 = M.muted
	libTab.Font = Enum.Font.GothamBold
	libTab.TextSize = 11
	libTab.BorderSizePixel = 0
	libTab.Parent = tabs
	corner(libTab, 6)

	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.new(1, -14, 0.5, 0)
	closeBtn.Size = UDim2.fromOffset(30, 30)
	closeBtn.BackgroundColor3 = M.cardAlt
	closeBtn.Text = "X"
	closeBtn.TextColor3 = M.text
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 12
	closeBtn.BorderSizePixel = 0
	closeBtn.Parent = header
	corner(closeBtn, 8)
	stroke(closeBtn, M.stroke, 1)

	-- Mode dropdown menu
	local modeMenu = Instance.new("Frame")
	modeMenu.Name = "ModeMenu"
	modeMenu.Position = UDim2.fromOffset(16, 62)
	modeMenu.Size = UDim2.fromOffset(146, 74)
	modeMenu.BackgroundColor3 = M.card
	modeMenu.Visible = false
	modeMenu.ZIndex = 30
	modeMenu.Parent = main
	corner(modeMenu, 9)
	stroke(modeMenu, M.stroke, 1.2)

	local globalOpt = Instance.new("TextButton")
	globalOpt.Position = UDim2.fromOffset(6, 6)
	globalOpt.Size = UDim2.new(1, -12, 0, 28)
	globalOpt.BackgroundColor3 = M.cardAlt
	globalOpt.Text = "Global"
	globalOpt.TextColor3 = M.text
	globalOpt.Font = Enum.Font.GothamBold
	globalOpt.TextSize = 11
	globalOpt.BorderSizePixel = 0
	globalOpt.ZIndex = 31
	globalOpt.Parent = modeMenu
	corner(globalOpt, 6)

	local personalOpt = Instance.new("TextButton")
	personalOpt.Position = UDim2.fromOffset(6, 40)
	personalOpt.Size = UDim2.new(1, -12, 0, 28)
	personalOpt.BackgroundColor3 = M.panel
	personalOpt.Text = "Personal"
	personalOpt.TextColor3 = M.text
	personalOpt.Font = Enum.Font.GothamBold
	personalOpt.TextSize = 11
	personalOpt.BorderSizePixel = 0
	personalOpt.ZIndex = 31
	personalOpt.Parent = modeMenu
	corner(personalOpt, 6)

	-- Body
	local body = Instance.new("Frame")
	body.Position = UDim2.fromOffset(14, 68)
	body.Size = UDim2.new(1, -28, 1, -82)
	body.BackgroundTransparency = 1
	body.Parent = main

	-- HOME VIEW
	local homeView = Instance.new("Frame")
	homeView.Size = UDim2.fromScale(1, 1)
	homeView.BackgroundTransparency = 1
	homeView.Parent = body

	local nowCard = Instance.new("Frame")
	nowCard.Size = UDim2.new(0.62, -6, 1, 0)
	nowCard.BackgroundColor3 = M.card
	nowCard.BorderSizePixel = 0
	nowCard.Parent = homeView
	corner(nowCard, 12)
	stroke(nowCard, M.stroke, 1)

	local cover = Instance.new("Frame")
	cover.Position = UDim2.fromOffset(16, 16)
	cover.Size = UDim2.fromOffset(82, 82)
	cover.BackgroundColor3 = M.cardAlt
	cover.BorderSizePixel = 0
	cover.Parent = nowCard
	corner(cover, 10)
	stroke(cover, M.stroke, 1)

	local coverTxt = Instance.new("TextLabel")
	coverTxt.Size = UDim2.fromScale(1, 1)
	coverTxt.BackgroundTransparency = 1
	coverTxt.Text = "TV\nMUSIC"
	coverTxt.TextColor3 = M.text
	coverTxt.Font = Enum.Font.GothamBlack
	coverTxt.TextSize = 14
	coverTxt.Parent = cover

	local nowTag = Instance.new("TextLabel")
	nowTag.Position = UDim2.fromOffset(110, 14)
	nowTag.Size = UDim2.fromOffset(120, 14)
	nowTag.BackgroundTransparency = 1
	nowTag.Text = "NOW PLAYING"
	nowTag.TextColor3 = M.muted
	nowTag.Font = Enum.Font.GothamBold
	nowTag.TextSize = 9
	nowTag.TextXAlignment = Enum.TextXAlignment.Left
	nowTag.Parent = nowCard

	local trackTitle = Instance.new("TextLabel")
	trackTitle.Position = UDim2.fromOffset(110, 30)
	trackTitle.Size = UDim2.new(1, -196, 0, 24)
	trackTitle.BackgroundTransparency = 1
	trackTitle.Text = TRACKS[1].title
	trackTitle.TextColor3 = M.text
	trackTitle.Font = Enum.Font.GothamBold
	trackTitle.TextSize = 14
	trackTitle.TextXAlignment = Enum.TextXAlignment.Left
	trackTitle.TextTruncate = Enum.TextTruncate.AtEnd
	trackTitle.Parent = nowCard

	local likeBtn = Instance.new("TextButton")
	likeBtn.AnchorPoint = Vector2.new(1, 0)
	likeBtn.Position = UDim2.new(1, -16, 0, 22)
	likeBtn.Size = UDim2.fromOffset(66, 28)
	likeBtn.BackgroundColor3 = M.cardAlt
	likeBtn.Text = "♥ Like"
	likeBtn.TextColor3 = M.text
	likeBtn.Font = Enum.Font.GothamBold
	likeBtn.TextSize = 11
	likeBtn.BorderSizePixel = 0
	likeBtn.Parent = nowCard
	corner(likeBtn, 7)
	stroke(likeBtn, M.stroke, 1)

	local metaLbl = Instance.new("TextLabel")
	metaLbl.Position = UDim2.fromOffset(110, 58)
	metaLbl.Size = UDim2.new(1, -126, 0, 38)
	metaLbl.BackgroundTransparency = 1
	metaLbl.Text = "PLAYED BY: StudioLite\nQUEUED BY: Server"
	metaLbl.TextColor3 = M.muted
	metaLbl.Font = Enum.Font.Gotham
	metaLbl.TextSize = 10
	metaLbl.TextXAlignment = Enum.TextXAlignment.Left
	metaLbl.Parent = nowCard

	local eqHolder = Instance.new("Frame")
	eqHolder.Position = UDim2.fromOffset(16, 114)
	eqHolder.Size = UDim2.new(1, -32, 0, 92)
	eqHolder.BackgroundColor3 = M.panel
	eqHolder.BorderSizePixel = 0
	eqHolder.Parent = nowCard
	corner(eqHolder, 10)
	stroke(eqHolder, M.stroke, 1)

	local eqLayout = Instance.new("UIListLayout")
	eqLayout.FillDirection = Enum.FillDirection.Horizontal
	eqLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	eqLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	eqLayout.Padding = UDim.new(0, 4)
	eqLayout.Parent = eqHolder

	local bars = {}
	for i = 1, 24 do
		local b = Instance.new("Frame")
		b.Size = UDim2.fromOffset(10, 20 + ((i * 17) % 52))
		b.BackgroundColor3 = M.accent
		b.BorderSizePixel = 0
		b.Parent = eqHolder
		corner(b, 3)
		table.insert(bars, b)
	end

	local timeLeft = Instance.new("TextLabel")
	timeLeft.Position = UDim2.fromOffset(16, 214)
	timeLeft.Size = UDim2.fromOffset(50, 14)
	timeLeft.BackgroundTransparency = 1
	timeLeft.Text = "0:00"
	timeLeft.TextColor3 = M.muted
	timeLeft.Font = Enum.Font.Gotham
	timeLeft.TextSize = 10
	timeLeft.TextXAlignment = Enum.TextXAlignment.Left
	timeLeft.Parent = nowCard

	local timeRight = Instance.new("TextLabel")
	timeRight.AnchorPoint = Vector2.new(1, 0)
	timeRight.Position = UDim2.new(1, -16, 0, 214)
	timeRight.Size = UDim2.fromOffset(50, 14)
	timeRight.BackgroundTransparency = 1
	timeRight.Text = fmtTime(TRACKS[1].duration)
	timeRight.TextColor3 = M.muted
	timeRight.Font = Enum.Font.Gotham
	timeRight.TextSize = 10
	timeRight.TextXAlignment = Enum.TextXAlignment.Right
	timeRight.Parent = nowCard

	local progBg = Instance.new("Frame")
	progBg.Position = UDim2.fromOffset(16, 232)
	progBg.Size = UDim2.new(1, -32, 0, 6)
	progBg.BackgroundColor3 = M.cardAlt
	progBg.BorderSizePixel = 0
	progBg.Parent = nowCard
	corner(progBg, 3)

	local progFill = Instance.new("Frame")
	progFill.Size = UDim2.new(0.25, 0, 1, 0)
	progFill.BackgroundColor3 = M.text
	progFill.BorderSizePixel = 0
	progFill.Parent = progBg
	corner(progFill, 3)

	local volBtn = Instance.new("TextButton")
	volBtn.Position = UDim2.fromOffset(16, 248)
	volBtn.Size = UDim2.new(1, -32, 0, 24)
	volBtn.BackgroundColor3 = M.panel
	volBtn.Text = "Volume: 100%  (Klik untuk ubah)"
	volBtn.TextColor3 = M.muted
	volBtn.Font = Enum.Font.GothamMedium
	volBtn.TextSize = 10
	volBtn.BorderSizePixel = 0
	volBtn.Parent = nowCard
	corner(volBtn, 6)

	local reloadBtn = Instance.new("TextButton")
	reloadBtn.Position = UDim2.new(0, 16, 1, -50)
	reloadBtn.Size = UDim2.new(0.5, -22, 0, 36)
	reloadBtn.BackgroundColor3 = M.cardAlt
	reloadBtn.Text = "Reload Song"
	reloadBtn.TextColor3 = M.text
	reloadBtn.Font = Enum.Font.GothamBold
	reloadBtn.TextSize = 11
	reloadBtn.BorderSizePixel = 0
	reloadBtn.Parent = nowCard
	corner(reloadBtn, 8)
	stroke(reloadBtn, M.stroke, 1)

	local skipBtn = Instance.new("TextButton")
	skipBtn.Position = UDim2.new(0.5, 6, 1, -50)
	skipBtn.Size = UDim2.new(0.5, -22, 0, 36)
	skipBtn.BackgroundColor3 = M.cardAlt
	skipBtn.Text = "Skip"
	skipBtn.TextColor3 = M.text
	skipBtn.Font = Enum.Font.GothamBold
	skipBtn.TextSize = 11
	skipBtn.BorderSizePixel = 0
	skipBtn.Parent = nowCard
	corner(skipBtn, 8)
	stroke(skipBtn, M.stroke, 1)

	-- QUEUE CARD
	local qCard = Instance.new("Frame")
	qCard.Position = UDim2.new(0.62, 6, 0, 0)
	qCard.Size = UDim2.new(0.38, -6, 1, 0)
	qCard.BackgroundColor3 = M.card
	qCard.BorderSizePixel = 0
	qCard.Parent = homeView
	corner(qCard, 12)
	stroke(qCard, M.stroke, 1)

	local qTitle = Instance.new("TextLabel")
	qTitle.Position = UDim2.fromOffset(14, 14)
	qTitle.Size = UDim2.new(0.6, 0, 0, 20)
	qTitle.BackgroundTransparency = 1
	qTitle.Text = "QUEUE"
	qTitle.TextColor3 = M.text
	qTitle.Font = Enum.Font.GothamBold
	qTitle.TextSize = 13
	qTitle.TextXAlignment = Enum.TextXAlignment.Left
	qTitle.Parent = qCard

	local qSub = Instance.new("TextLabel")
	qSub.AnchorPoint = Vector2.new(1, 0)
	qSub.Position = UDim2.new(1, -14, 0, 16)
	qSub.Size = UDim2.fromOffset(80, 16)
	qSub.BackgroundTransparency = 1
	qSub.Text = "UP NEXT"
	qSub.TextColor3 = M.muted
	qSub.Font = Enum.Font.GothamBold
	qSub.TextSize = 9
	qSub.TextXAlignment = Enum.TextXAlignment.Right
	qSub.Parent = qCard

	local qScroll = Instance.new("ScrollingFrame")
	qScroll.Position = UDim2.fromOffset(14, 42)
	qScroll.Size = UDim2.new(1, -28, 1, -56)
	qScroll.BackgroundColor3 = M.panel
	qScroll.BorderSizePixel = 0
	qScroll.ScrollBarThickness = 3
	qScroll.CanvasSize = UDim2.fromOffset(0, 0)
	qScroll.Parent = qCard
	corner(qScroll, 9)
	stroke(qScroll, M.stroke, 1)

	local qLayout = Instance.new("UIListLayout")
	qLayout.Padding = UDim.new(0, 6)
	qLayout.Parent = qScroll

	local qEmpty = Instance.new("TextLabel")
	qEmpty.Size = UDim2.new(1, -20, 1, 0)
	qEmpty.Position = UDim2.fromOffset(10, 0)
	qEmpty.BackgroundTransparency = 1
	qEmpty.Text = "Queue is empty\nAdd songs from Library to see them here"
	qEmpty.TextColor3 = M.muted
	qEmpty.Font = Enum.Font.Gotham
	qEmpty.TextSize = 10
	qEmpty.TextWrapped = true
	qEmpty.Parent = qScroll

	-- LIBRARY VIEW
	local libView = Instance.new("Frame")
	libView.Size = UDim2.fromScale(1, 1)
	libView.BackgroundTransparency = 1
	libView.Visible = false
	libView.Parent = body

	local searchBox = Instance.new("TextBox")
	searchBox.Size = UDim2.new(1, 0, 0, 32)
	searchBox.BackgroundColor3 = M.card
	searchBox.PlaceholderText = "Search songs, artists, or collections..."
	searchBox.Text = ""
	searchBox.TextColor3 = M.text
	searchBox.PlaceholderColor3 = M.muted
	searchBox.Font = Enum.Font.Gotham
	searchBox.TextSize = 11
	searchBox.BorderSizePixel = 0
	searchBox.Parent = libView
	corner(searchBox, 8)
	stroke(searchBox, M.stroke, 1)

	local libScroll = Instance.new("ScrollingFrame")
	libScroll.Position = UDim2.fromOffset(0, 40)
	libScroll.Size = UDim2.new(1, 0, 1, -40)
	libScroll.BackgroundTransparency = 1
	libScroll.ScrollBarThickness = 3
	libScroll.CanvasSize = UDim2.fromOffset(0, 560)
	libScroll.Parent = libView

	local libLayout = Instance.new("UIListLayout")
	libLayout.Padding = UDim.new(0, 10)
	libLayout.Parent = libScroll

	-- Shortcuts
	local shortRow = Instance.new("Frame")
	shortRow.Size = UDim2.new(1, 0, 0, 74)
	shortRow.BackgroundTransparency = 1
	shortRow.Parent = libScroll

	local shortGrid = Instance.new("UIGridLayout")
	shortGrid.CellSize = UDim2.new(0.333, -6, 1, 0)
	shortGrid.CellPadding = UDim2.fromOffset(8, 0)
	shortGrid.Parent = shortRow

	local likedSet = {}
	local currentMode = "Global"
	local queues = { Global = {}, Personal = {} }
	local currentTrack = { Global = TRACKS[1], Personal = nil }
	local elapsed = 0
	local volumePct = 100
	local reloadCooldown = 0
	local voteCooldown = 0

	local function refreshQueue()
		for _, ch in ipairs(qScroll:GetChildren()) do
			if ch:IsA("Frame") then ch:Destroy() end
		end
		local list = queues[currentMode]
		qEmpty.Visible = (#list == 0)
		qEmpty.Text = (currentMode == "Global")
			and "Queue is empty\nAdd songs from Library to see them here"
			or "Your personal queue is empty\nAdd songs from Library to see them here"
		qScroll.CanvasSize = UDim2.fromOffset(0, #list * 54 + 8)

		for idx, item in ipairs(list) do
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -10, 0, 48)
			row.BackgroundColor3 = M.cardAlt
			row.BorderSizePixel = 0
			row.Parent = qScroll
			corner(row, 7)

			local t = Instance.new("TextLabel")
			t.Position = UDim2.fromOffset(10, 5)
			t.Size = UDim2.new(1, -48, 0, 18)
			t.BackgroundTransparency = 1
			t.Text = item.title
			t.TextColor3 = M.text
			t.Font = Enum.Font.GothamBold
			t.TextSize = 10
			t.TextXAlignment = Enum.TextXAlignment.Left
			t.TextTruncate = Enum.TextTruncate.AtEnd
			t.Parent = row

			local m = Instance.new("TextLabel")
			m.Position = UDim2.fromOffset(10, 24)
			m.Size = UDim2.new(1, -48, 0, 16)
			m.BackgroundTransparency = 1
			m.Text = "Queued by: " .. (currentMode == "Global" and "p4nhe6d" or "You")
			m.TextColor3 = M.muted
			m.Font = Enum.Font.Gotham
			m.TextSize = 9
			m.TextXAlignment = Enum.TextXAlignment.Left
			m.Parent = row

			local rm = Instance.new("TextButton")
			rm.AnchorPoint = Vector2.new(1, 0.5)
			rm.Position = UDim2.new(1, -8, 0.5, 0)
			rm.Size = UDim2.fromOffset(28, 28)
			rm.BackgroundColor3 = M.panel
			rm.Text = "🗑"
			rm.TextColor3 = M.danger
			rm.Font = Enum.Font.GothamBold
			rm.TextSize = 11
			rm.BorderSizePixel = 0
			rm.Parent = row
			corner(rm, 6)

			rm.MouseButton1Click:Connect(function()
				local removed = table.remove(list, idx)
				refreshQueue()
				if removed then
					pushToast("REMOVED FROM QUEUE", removed.title, true)
				end
			end)
		end
	end

	local function refreshNowPlaying()
		local tr = currentTrack[currentMode]
		if tr then
			trackTitle.Text = tr.title
			timeRight.Text = fmtTime(tr.duration)
			metaLbl.Text = (currentMode == "Global")
				and "PLAYED BY: StudioLite\nQUEUED BY: Server"
				or "PLAYED BY: " .. LocalPlayer.Name .. "\nQUEUED BY: You"
			likeBtn.Text = likedSet[tr.title] and "♥ Liked" or "♥ Like"
		else
			trackTitle.Text = "No music playing"
			timeLeft.Text = "0:00"
			timeRight.Text = "0:00"
			progFill.Size = UDim2.new(0, 0, 1, 0)
			metaLbl.Text = "PLAYED BY: -\nQUEUED BY: -"
			likeBtn.Text = "♥ Like"
		end
	end

	local function enqueueTrack(tr)
		local list = queues[currentMode]
		if #list >= 8 then
			pushToast("QUEUE LIMIT", "Queue already has items", true)
			return
		end
		if not currentTrack[currentMode] then
			currentTrack[currentMode] = tr
			elapsed = 0
			refreshNowPlaying()
			pushToast("NOW PLAYING", tr.title, false)
			return
		end
		table.insert(list, tr)
		refreshQueue()
		pushToast("ADDED TO QUEUE", tr.title .. " (" .. #list .. " left)", false)
	end

	for _, labelText in ipairs({ "Liked Songs", "Most Played", "All Tracks" }) do
		local btn = Instance.new("TextButton")
		btn.BackgroundColor3 = M.card
		btn.Text = labelText
		btn.TextColor3 = M.text
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 12
		btn.BorderSizePixel = 0
		btn.Parent = shortRow
		corner(btn, 9)
		stroke(btn, M.stroke, 1)
		btn.MouseButton1Click:Connect(function()
			pushToast("SHORTCUT", labelText .. " opened", false)
		end)
	end

	local colBox = Instance.new("Frame")
	colBox.Size = UDim2.new(1, 0, 0, 174)
	colBox.BackgroundColor3 = M.card
	colBox.BorderSizePixel = 0
	colBox.Parent = libScroll
	corner(colBox, 10)
	stroke(colBox, M.stroke, 1)

	local colGrid = Instance.new("UIGridLayout")
	colGrid.CellSize = UDim2.fromOffset(136, 48)
	colGrid.CellPadding = UDim2.fromOffset(8, 8)
	colGrid.Parent = colBox

	for _, colName in ipairs(COLLECTIONS) do
		local cBtn = Instance.new("TextButton")
		cBtn.BackgroundColor3 = M.cardAlt
		cBtn.Text = colName
		cBtn.TextColor3 = M.text
		cBtn.Font = Enum.Font.GothamBold
		cBtn.TextSize = 10
		cBtn.BorderSizePixel = 0
		cBtn.Parent = colGrid
		corner(cBtn, 8)
		stroke(cBtn, M.stroke, 1)
		cBtn.MouseButton1Click:Connect(function()
			searchBox.Text = colName
			pushToast("COLLECTION", "Filter: " .. colName, false)
		end)
	end

	local trackRows = {}
	for i, tr in ipairs(TRACKS) do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 42)
		row.BackgroundColor3 = M.card
		row.BorderSizePixel = 0
		row.Parent = libScroll
		corner(row, 8)
		stroke(row, M.stroke, 1)

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(12, 0)
		lbl.Size = UDim2.new(1, -135, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = string.format("%d. %s  •  %s", i, tr.title, tr.col)
		lbl.TextColor3 = M.text
		lbl.Font = Enum.Font.GothamMedium
		lbl.TextSize = 10
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.Parent = row

		local addBtn = Instance.new("TextButton")
		addBtn.AnchorPoint = Vector2.new(1, 0.5)
		addBtn.Position = UDim2.new(1, -10, 0.5, 0)
		addBtn.Size = UDim2.fromOffset(74, 26)
		addBtn.BackgroundColor3 = M.cardAlt
		addBtn.Text = "+ Queue"
		addBtn.TextColor3 = M.accent
		addBtn.Font = Enum.Font.GothamBold
		addBtn.TextSize = 10
		addBtn.BorderSizePixel = 0
		addBtn.Parent = row
		corner(addBtn, 6)
		addBtn.MouseButton1Click:Connect(function() enqueueTrack(tr) end)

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

	-- Actions
	modeBtn.MouseButton1Click:Connect(function()
		modeMenu.Visible = not modeMenu.Visible
	end)

	local function setMode(m)
		currentMode = m
		modeBtn.Text = m .. " ▾"
		subLbl.Text = (m == "Global") and "GLOBAL • SERVER QUEUE" or "PERSONAL • LOCAL QUEUE"
		modeMenu.Visible = false
		refreshNowPlaying()
		refreshQueue()
		pushToast("MODE", "Switched to " .. m, false)
	end

	globalOpt.MouseButton1Click:Connect(function() setMode("Global") end)
	personalOpt.MouseButton1Click:Connect(function() setMode("Personal") end)

	homeTab.MouseButton1Click:Connect(function()
		homeView.Visible = true; libView.Visible = false
		homeTab.BackgroundTransparency = 0; homeTab.TextColor3 = M.text
		libTab.BackgroundTransparency = 1; libTab.TextColor3 = M.muted
	end)

	libTab.MouseButton1Click:Connect(function()
		homeView.Visible = false; libView.Visible = true
		libTab.BackgroundTransparency = 0; libTab.TextColor3 = M.text
		homeTab.BackgroundTransparency = 1; homeTab.TextColor3 = M.muted
	end)

	closeBtn.MouseButton1Click:Connect(function()
		gui.Enabled = false
	end)

	likeBtn.MouseButton1Click:Connect(function()
		local tr = currentTrack[currentMode]
		if not tr then return end
		likedSet[tr.title] = not likedSet[tr.title]
		refreshNowPlaying()
		pushToast(likedSet[tr.title] and "ADDED TO LIKED" or "REMOVED LIKE", tr.title, false)
	end)

	volBtn.MouseButton1Click:Connect(function()
		volumePct = (volumePct <= 0) and 100 or (volumePct - 25)
		volBtn.Text = string.format("Volume: %d%%  (Klik untuk ubah)", volumePct)
		pushToast("VOLUME", "Set to " .. volumePct .. "%", false)
	end)

	reloadBtn.MouseButton1Click:Connect(function()
		if reloadCooldown > 0 then
			pushToast("PLEASE WAIT", "Reload available soon", true)
			return
		end
		reloadCooldown = 6
		elapsed = 0
		pushToast("RELOADING", "Re-syncing the current song...", false)
	end)

	skipBtn.MouseButton1Click:Connect(function()
		if voteCooldown > 0 then
			pushToast("VOTE COOLDOWN", string.format("Wait %ds", math.ceil(voteCooldown)), true)
			return
		end
		voteCooldown = 10
		local list = queues[currentMode]
		if #list > 0 then
			currentTrack[currentMode] = table.remove(list, 1)
			elapsed = 0
			refreshQueue()
			refreshNowPlaying()
			pushToast("SKIPPED", "Playing next track", false)
		else
			pushToast("SKIP VOTE", "No songs in queue", true)
		end
	end)

	-- Equalizer & progress loop
	RunService.RenderStepped:Connect(function(dt)
		if not gui.Enabled then return end
		if reloadCooldown > 0 then reloadCooldown = math.max(0, reloadCooldown - dt) end
		if voteCooldown > 0 then voteCooldown = math.max(0, voteCooldown - dt) end

		local tr = currentTrack[currentMode]
		local playing = (tr ~= nil) and (volumePct > 0)
		if tr then
			elapsed += dt
			if elapsed >= tr.duration then elapsed = 0 end
			timeLeft.Text = fmtTime(elapsed)
			progFill.Size = UDim2.new(math.clamp(elapsed / tr.duration, 0, 1), 0, 1, 0)
		end

		local t = os.clock()
		for i, bar in ipairs(bars) do
			local h = playing and (14 + math.abs(math.sin(t * 7 + i * 0.65)) * 66) or 10
			bar.Size = UDim2.fromOffset(10, h)
		end
	end)

	refreshNowPlaying()
	refreshQueue()
	return gui
end

local function saveToStarterGui(gui)
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local savedStarter = pcall(function()
		local old = StarterGui:FindFirstChild(gui.Name)
		if old then old:Destroy() end
		gui.Parent = StarterGui
	end) and (gui.Parent == StarterGui)

	local slDest = (slFolder and slFolder:FindFirstChild("ImportedGuis")) or LocalPlayer:WaitForChild("PlayerGui")
	if not savedStarter then
		local okClone, cloned = pcall(function() return gui:Clone() end)
		if okClone and cloned then
			local old = slDest:FindFirstChild(cloned.Name)
			if old then old:Destroy() end
			cloned.Parent = slDest
		end
		return slDest:GetFullName() .. " (fallback)"
	end
	return StarterGui:GetFullName()
end

-- Launcher UI (IKYY)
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
panel.Size = UDim2.fromOffset(290, 156)
panel.Position = UDim2.new(0.5, -145, 0.5, -78)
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
status.Text = "Klik tombol di bawah untuk membuat GUI"
status.TextColor3 = UI.txt2
status.Font = Enum.Font.Gotham
status.TextSize = 10
status.TextWrapped = true
status.Parent = panel
corner(status, 7)

local createBtn = Instance.new("TextButton")
createBtn.Position = UDim2.fromOffset(14, 82)
createBtn.Size = UDim2.new(1, -28, 0, 44)
createBtn.BackgroundColor3 = UI.bg3
createBtn.Text = "CREATE MUSIC SYSTEM"
createBtn.TextColor3 = UI.txt0
createBtn.Font = Enum.Font.GothamBold
createBtn.TextSize = 12
createBtn.BorderSizePixel = 0
createBtn.Parent = panel
corner(createBtn, 9)
stroke(createBtn, UI.border, 1.2)

toolBtn.MouseButton1Click:Connect(function()
	panel.Visible = not panel.Visible
end)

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
