-- ==== IKYY MUSIC SYSTEM GUI ONLY (v29.0-GUI-ONLY-MODERN)

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
	Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
	LocalPlayer = Players.LocalPlayer
end

local P = {
	window     = Color3.fromRGB(12, 15, 18),
	surface    = Color3.fromRGB(18, 22, 26),
	card       = Color3.fromRGB(22, 27, 32),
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
	"ALL", "NEW SONG", "MUSIK 1", "MUSIK 2", "BKB BARAT", "BKB INDONESIA",
	"BALE FUNK", "EDM", "AMBYAR", "DJ JAVA", "DJ INA",
	"INDOBOUNCE", "SABLING BOLER", "THAILAND BEAT",
}

local TRACKS = {
	{ title = "SISITIPSI - ALKOHOL", duration = 214, col = "AMBYAR", coverId = "", soundId = "" },
	{ title = "SELAMAT MALAM DUNIA BB", duration = 265, col = "NEW SONG", coverId = "", soundId = "" },
	{ title = "2HD - BY YOUR SIDE BB", duration = 188, col = "NEW SONG", coverId = "", soundId = "" },
	{ title = "DJ MAROON 5 - ANIMALS BBMC", duration = 203, col = "EDM", coverId = "", soundId = "" },
	{ title = "IS IT YOU X FALLS X BE AS ONE BBSTADIUM", duration = 244, col = "BKB BARAT", coverId = "", soundId = "" },
}

local function addCorner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
	return c
end

local function addStroke(parent, color, thickness, transparency)
	local s = Instance.new("UIStroke")
	s.Color = color or P.strokeSoft
	s.Thickness = thickness or 1
	s.Transparency = transparency or 0.35
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function fmtTime(sec)
	sec = math.max(0, math.floor(sec))
	return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

local function normalizeAssetId(id)
	if not id then return "" end
	local s = tostring(id):gsub("^%s+", ""):gsub("%s+$", "")
	if s == "" then return "" end
	if s:find("rbxassetid://", 1, true) then return s end
	return "rbxassetid://" .. s
end

local function makeCover(parent, name, sizePx, radiusPx, accentColor)
	local box = Instance.new("Frame")
	box.Name = name
	box.Size = UDim2.fromOffset(sizePx, sizePx)
	box.BackgroundColor3 = Color3.fromRGB(18, 24, 29)
	box.BorderSizePixel = 0
	box.ClipsDescendants = true
	box.Parent = parent
	addCorner(box, radiusPx or math.floor(sizePx * 0.24))

	local grad = Instance.new("UIGradient")
	grad.Rotation = 135
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, accentColor or Color3.fromRGB(28, 76, 56)),
		ColorSequenceKeypoint.new(0.58, Color3.fromRGB(17, 22, 27)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(11, 14, 18)),
	})
	grad.Parent = box

	local img = Instance.new("ImageLabel")
	img.Name = "CoverImage"
	img.Size = UDim2.fromScale(1, 1)
	img.BackgroundTransparency = 1
	img.ScaleType = Enum.ScaleType.Crop
	img.Visible = false
	img.Parent = box
	addCorner(img, radiusPx or math.floor(sizePx * 0.24))

	local emblem = Instance.new("Frame")
	emblem.Name = "Emblem"
	emblem.AnchorPoint = Vector2.new(0.5, 0.5)
	emblem.Position = UDim2.fromScale(0.5, 0.5)
	emblem.Size = UDim2.fromScale(0.64, 0.64)
	emblem.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	emblem.BackgroundTransparency = 0.92
	emblem.BorderSizePixel = 0
	emblem.Parent = box
	addCorner(emblem, math.floor(sizePx * 0.18))

	local note = Instance.new("TextLabel")
	note.Name = "LogoText"
	note.Size = UDim2.fromScale(1, 1)
	note.BackgroundTransparency = 1
	note.Text = "♪"
	note.TextColor3 = Color3.fromRGB(235, 245, 240)
	note.Font = Enum.Font.GothamBlack
	note.TextSize = math.max(13, math.floor(sizePx * 0.34))
	note.Parent = emblem

	return box, img, emblem
end

local function applyCover(img, emblem, coverId)
	local asset = normalizeAssetId(coverId)
	if asset ~= "" then
		img.Image = asset
		img.Visible = true
		emblem.Visible = false
	else
		img.Image = ""
		img.Visible = false
		emblem.Visible = true
	end
end

local function createMusicSystemGui(parentDest)
	local playerGui = parentDest or LocalPlayer:WaitForChild("PlayerGui")
	local old = playerGui:FindFirstChild("MusicSystem")
	if old then old:Destroy() end

	local gui = Instance.new("ScreenGui")
	gui.Name = "MusicSystem"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 50
	gui.Enabled = true
	gui.Parent = playerGui

	local audio = Instance.new("Sound")
	audio.Name = "MusicAudio"
	audio.Volume = 1
	audio.Looped = false
	audio.Parent = gui

	local toastLayer = Instance.new("Frame")
	toastLayer.Name = "ToastLayer"
	toastLayer.AnchorPoint = Vector2.new(1, 0.5)
	toastLayer.Position = UDim2.new(1, -18, 0.5, 0)
	toastLayer.Size = UDim2.fromOffset(235, 220)
	toastLayer.BackgroundTransparency = 1
	toastLayer.ZIndex = 60
	toastLayer.Parent = gui

	local toastLayout = Instance.new("UIListLayout")
	toastLayout.Name = "Layout"
	toastLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	toastLayout.Padding = UDim.new(0, 7)
	toastLayout.Parent = toastLayer

	local function pushToast(title, sub, isWarn)
		local card = Instance.new("Frame")
		card.Name = "Toast_" .. title:gsub("%W+", "")
		card.Size = UDim2.new(1, 0, 0, 48)
		card.BackgroundColor3 = P.surface
		card.BorderSizePixel = 0
		card.ZIndex = 61
		card.Parent = toastLayer
		addCorner(card, 10)
		addStroke(card, isWarn and P.danger or P.barGreen, 1, 0.15)

		local l1 = Instance.new("TextLabel")
		l1.Name = "Title"
		l1.Position = UDim2.fromOffset(12, 6)
		l1.Size = UDim2.new(1, -20, 0, 16)
		l1.BackgroundTransparency = 1
		l1.Text = title
		l1.TextColor3 = P.text
		l1.Font = Enum.Font.GothamBold
		l1.TextSize = 10
		l1.TextXAlignment = Enum.TextXAlignment.Left
		l1.ZIndex = 62
		l1.Parent = card

		local l2 = Instance.new("TextLabel")
		l2.Name = "Message"
		l2.Position = UDim2.fromOffset(12, 24)
		l2.Size = UDim2.new(1, -20, 0, 16)
		l2.BackgroundTransparency = 1
		l2.Text = sub
		l2.TextColor3 = P.muted
		l2.Font = Enum.Font.Gotham
		l2.TextSize = 9
		l2.TextXAlignment = Enum.TextXAlignment.Left
		l2.TextTruncate = Enum.TextTruncate.AtEnd
		l2.ZIndex = 62
		l2.Parent = card

		task.delay(2.2, function()
			if card and card.Parent then card:Destroy() end
		end)
	end

	local win = Instance.new("Frame")
	win.Name = "MainWindow"
	win.AnchorPoint = Vector2.new(0.5, 0.5)
	win.Position = UDim2.fromScale(0.5, 0.52)
	win.Size = UDim2.fromOffset(780, 415)
	win.BackgroundColor3 = P.window
	win.BorderSizePixel = 0
	win.Visible = true
	win.Parent = gui
	addCorner(win, 14)
	addStroke(win, P.stroke, 1, 0.35)

	local uiScale = Instance.new("UIScale")
	uiScale.Parent = win
	local function updateScale()
		local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		local sx = (vp.X - 32) / 780
		local sy = (vp.Y - 64) / 415
		uiScale.Scale = math.clamp(math.min(sx, sy, 1), 0.58, 1)
	end
	updateScale()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	end

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 56)
	header.BackgroundColor3 = P.surface
	header.BackgroundTransparency = 0.2
	header.BorderSizePixel = 0
	header.Parent = win
	addCorner(header, 14)

	local titleGroup = Instance.new("Frame")
	titleGroup.Name = "TitleGroup"
	titleGroup.Position = UDim2.fromOffset(18, 8)
	titleGroup.Size = UDim2.fromOffset(220, 40)
	titleGroup.BackgroundTransparency = 1
	titleGroup.Parent = header

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.new(1, 0, 0, 20)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = "MUSIC SYSTEM"
	titleLbl.TextColor3 = P.text
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = 14
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.Parent = titleGroup

	local modeBtn = Instance.new("TextButton")
	modeBtn.Name = "ModeButton"
	modeBtn.Position = UDim2.fromOffset(0, 22)
	modeBtn.Size = UDim2.fromOffset(118, 18)
	modeBtn.BackgroundTransparency = 1
	modeBtn.Text = "●  SERVER  ▾"
	modeBtn.TextColor3 = P.muted
	modeBtn.Font = Enum.Font.GothamBold
	modeBtn.TextSize = 9
	modeBtn.TextXAlignment = Enum.TextXAlignment.Left
	modeBtn.Parent = titleGroup

	local tabBar = Instance.new("Frame")
	tabBar.Name = "TabBar"
	tabBar.AnchorPoint = Vector2.new(0.5, 0.5)
	tabBar.Position = UDim2.new(0.5, 0, 0.5, 0)
	tabBar.Size = UDim2.fromOffset(172, 32)
	tabBar.BackgroundColor3 = P.pillOff
	tabBar.BorderSizePixel = 0
	tabBar.Parent = header
	addCorner(tabBar, 16)
	addStroke(tabBar, P.strokeSoft, 1, 0.5)

	local homeTab = Instance.new("TextButton")
	homeTab.Name = "HomeTab"
	homeTab.Size = UDim2.new(0.5, -2, 1, -4)
	homeTab.Position = UDim2.fromOffset(2, 2)
	homeTab.BackgroundColor3 = P.emerald
	homeTab.Text = "Home"
	homeTab.TextColor3 = P.text
	homeTab.Font = Enum.Font.GothamBold
	homeTab.TextSize = 10
	homeTab.BorderSizePixel = 0
	homeTab.Parent = tabBar
	addCorner(homeTab, 14)

	local libTab = Instance.new("TextButton")
	libTab.Name = "LibraryTab"
	libTab.Size = UDim2.new(0.5, -2, 1, -4)
	libTab.Position = UDim2.new(0.5, 0, 0, 2)
	libTab.BackgroundColor3 = P.pillOff
	libTab.BackgroundTransparency = 1
	libTab.Text = "Library"
	libTab.TextColor3 = P.muted
	libTab.Font = Enum.Font.GothamBold
	libTab.TextSize = 10
	libTab.BorderSizePixel = 0
	libTab.Parent = tabBar
	addCorner(libTab, 14)

	local minBtn = Instance.new("TextButton")
	minBtn.Name = "MinimizeButton"
	minBtn.AnchorPoint = Vector2.new(1, 0.5)
	minBtn.Position = UDim2.new(1, -48, 0.5, 0)
	minBtn.Size = UDim2.fromOffset(26, 26)
	minBtn.BackgroundColor3 = P.card
	minBtn.BackgroundTransparency = 0.25
	minBtn.Text = "—"
	minBtn.TextColor3 = P.muted
	minBtn.Font = Enum.Font.GothamBold
	minBtn.TextSize = 11
	minBtn.BorderSizePixel = 0
	minBtn.Parent = header
	addCorner(minBtn, 999)

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseButton"
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.new(1, -16, 0.5, 0)
	closeBtn.Size = UDim2.fromOffset(26, 26)
	closeBtn.BackgroundColor3 = P.card
	closeBtn.BackgroundTransparency = 0.25
	closeBtn.Text = "✕"
	closeBtn.TextColor3 = P.muted
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 11
	closeBtn.BorderSizePixel = 0
	closeBtn.Parent = header
	addCorner(closeBtn, 999)

	local modeMenu = Instance.new("Frame")
	modeMenu.Name = "ModeDropdown"
	modeMenu.Position = UDim2.fromOffset(18, 54)
	modeMenu.Size = UDim2.fromOffset(128, 66)
	modeMenu.BackgroundColor3 = P.card
	modeMenu.Visible = false
	modeMenu.ZIndex = 30
	modeMenu.Parent = win
	addCorner(modeMenu, 10)
	addStroke(modeMenu, P.stroke, 1, 0.35)

	local srvOpt = Instance.new("TextButton")
	srvOpt.Name = "ServerOption"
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
	addCorner(srvOpt, 7)

	local prsOpt = Instance.new("TextButton")
	prsOpt.Name = "PersonalOption"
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
	addCorner(prsOpt, 7)

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Position = UDim2.fromOffset(14, 68)
	body.Size = UDim2.new(1, -28, 1, -82)
	body.BackgroundTransparency = 1
	body.Parent = win

	local homeView = Instance.new("Frame")
	homeView.Name = "HomeView"
	homeView.Size = UDim2.fromScale(1, 1)
	homeView.BackgroundTransparency = 1
	homeView.Parent = body

	local leftCol = Instance.new("Frame")
	leftCol.Name = "LeftColumn"
	leftCol.Size = UDim2.new(0.56, -7, 1, 0)
	leftCol.BackgroundColor3 = P.card
	leftCol.BackgroundTransparency = 0.25
	leftCol.BorderSizePixel = 0
	leftCol.Parent = homeView
	addCorner(leftCol, 12)
	addStroke(leftCol, P.strokeSoft, 1, 0.5)

	local trackHeader = Instance.new("Frame")
	trackHeader.Name = "TrackHeader"
	trackHeader.Position = UDim2.fromOffset(16, 16)
	trackHeader.Size = UDim2.new(1, -32, 0, 84)
	trackHeader.BackgroundTransparency = 1
	trackHeader.Parent = leftCol

	local _, mainCoverImg, mainCoverEmblem = makeCover(trackHeader, "Cover", 84, 20, P.emerald)

	local nowBadge = Instance.new("TextLabel")
	nowBadge.Name = "Badge"
	nowBadge.Position = UDim2.fromOffset(98, 0)
	nowBadge.Size = UDim2.fromOffset(140, 14)
	nowBadge.BackgroundTransparency = 1
	nowBadge.Text = "NOW PLAYING"
	nowBadge.TextColor3 = P.barGreen
	nowBadge.Font = Enum.Font.GothamBold
	nowBadge.TextSize = 9
	nowBadge.TextXAlignment = Enum.TextXAlignment.Left
	nowBadge.Parent = trackHeader

	local trackTitle = Instance.new("TextLabel")
	trackTitle.Name = "TrackTitle"
	trackTitle.Position = UDim2.fromOffset(98, 16)
	trackTitle.Size = UDim2.new(1, -100, 0, 22)
	trackTitle.BackgroundTransparency = 1
	trackTitle.Text = TRACKS[1].title
	trackTitle.TextColor3 = P.text
	trackTitle.Font = Enum.Font.GothamBold
	trackTitle.TextSize = 14
	trackTitle.TextXAlignment = Enum.TextXAlignment.Left
	trackTitle.TextTruncate = Enum.TextTruncate.AtEnd
	trackTitle.Parent = trackHeader

	local likeBtn = Instance.new("TextButton")
	likeBtn.Name = "LikeButton"
	likeBtn.Position = UDim2.fromOffset(98, 44)
	likeBtn.Size = UDim2.fromOffset(72, 26)
	likeBtn.BackgroundColor3 = P.surface
	likeBtn.BackgroundTransparency = 0.15
	likeBtn.Text = "♡  Like"
	likeBtn.TextColor3 = P.text
	likeBtn.Font = Enum.Font.GothamMedium
	likeBtn.TextSize = 10
	likeBtn.BorderSizePixel = 0
	likeBtn.Parent = trackHeader
	addCorner(likeBtn, 999)

	local eqBox = Instance.new("Frame")
	eqBox.Name = "Equalizer"
	eqBox.Position = UDim2.fromOffset(16, 114)
	eqBox.Size = UDim2.new(1, -32, 0, 74)
	eqBox.BackgroundTransparency = 1
	eqBox.Parent = leftCol

	local eqLayout = Instance.new("UIListLayout")
	eqLayout.Name = "Layout"
	eqLayout.FillDirection = Enum.FillDirection.Horizontal
	eqLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	eqLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	eqLayout.Padding = UDim.new(0, 4)
	eqLayout.Parent = eqBox

	local bars = {}
	for i = 1, 34 do
		local b = Instance.new("Frame")
		b.Name = string.format("Bar%02d", i)
		b.Size = UDim2.fromOffset(7, 10 + ((i * 19) % 52))
		b.BackgroundColor3 = P.barGreen
		b.BorderSizePixel = 0
		b.Parent = eqBox
		addCorner(b, 999)
		table.insert(bars, b)
	end

	local metaRow = Instance.new("Frame")
	metaRow.Name = "MetaRow"
	metaRow.Position = UDim2.fromOffset(16, 196)
	metaRow.Size = UDim2.new(1, -32, 0, 44)
	metaRow.BackgroundTransparency = 1
	metaRow.Parent = leftCol

	local metaGrid = Instance.new("UIGridLayout")
	metaGrid.Name = "Layout"
	metaGrid.CellSize = UDim2.new(0.5, -5, 1, 0)
	metaGrid.CellPadding = UDim2.fromOffset(10, 0)
	metaGrid.Parent = metaRow

	local function makeMetaBox(name, k, v)
		local f = Instance.new("Frame")
		f.Name = name
		f.BackgroundColor3 = P.surface
		f.BackgroundTransparency = 0.2
		f.BorderSizePixel = 0
		f.Parent = metaRow
		addCorner(f, 9)

		local kl = Instance.new("TextLabel")
		kl.Name = "Label"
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
		vl.Name = "Value"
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

	local playlistVal = makeMetaBox("PlaylistBox", "PLAYLIST", "AMBYAR")
	local queuedByVal = makeMetaBox("QueuedByBox", "QUEUED BY", "Server")

	local progSec = Instance.new("Frame")
	progSec.Name = "ProgressSection"
	progSec.Position = UDim2.fromOffset(16, 246)
	progSec.Size = UDim2.new(1, -32, 0, 24)
	progSec.BackgroundTransparency = 1
	progSec.Parent = leftCol

	local tLeft = Instance.new("TextLabel")
	tLeft.Name = "TimeElapsed"
	tLeft.Size = UDim2.fromOffset(40, 14)
	tLeft.BackgroundTransparency = 1
	tLeft.Text = "0:00"
	tLeft.TextColor3 = P.muted
	tLeft.Font = Enum.Font.Gotham
	tLeft.TextSize = 9
	tLeft.TextXAlignment = Enum.TextXAlignment.Left
	tLeft.Parent = progSec

	local tRight = Instance.new("TextLabel")
	tRight.Name = "TimeTotal"
	tRight.AnchorPoint = Vector2.new(1, 0)
	tRight.Position = UDim2.new(1, 0, 0, 0)
	tRight.Size = UDim2.fromOffset(40, 14)
	tRight.BackgroundTransparency = 1
	tRight.Text = "3:34"
	tRight.TextColor3 = P.muted
	tRight.Font = Enum.Font.Gotham
	tRight.TextSize = 9
	tRight.TextXAlignment = Enum.TextXAlignment.Right
	tRight.Parent = progSec

	local progTrack = Instance.new("Frame")
	progTrack.Name = "ProgressTrack"
	progTrack.Position = UDim2.fromOffset(0, 17)
	progTrack.Size = UDim2.new(1, 0, 0, 4)
	progTrack.BackgroundColor3 = P.surface
	progTrack.BorderSizePixel = 0
	progTrack.Parent = progSec
	addCorner(progTrack, 999)

	local progFill = Instance.new("Frame")
	progFill.Name = "ProgressFill"
	progFill.Size = UDim2.new(0, 0, 1, 0)
	progFill.BackgroundColor3 = P.text
	progFill.BorderSizePixel = 0
	progFill.Parent = progTrack
	addCorner(progFill, 999)

	local volSec = Instance.new("Frame")
	volSec.Name = "VolumeSection"
	volSec.Position = UDim2.fromOffset(16, 274)
	volSec.Size = UDim2.new(1, -32, 0, 20)
	volSec.BackgroundTransparency = 1
	volSec.Parent = leftCol

	local volLabel = Instance.new("TextLabel")
	volLabel.Name = "VolumeLabel"
	volLabel.Size = UDim2.fromOffset(80, 18)
	volLabel.BackgroundTransparency = 1
	volLabel.Text = "🔊  Volume"
	volLabel.TextColor3 = P.muted
	volLabel.Font = Enum.Font.GothamMedium
	volLabel.TextSize = 9
	volLabel.TextXAlignment = Enum.TextXAlignment.Left
	volLabel.Parent = volSec

	local volSliderBg = Instance.new("TextButton")
	volSliderBg.Name = "VolumeSlider"
	volSliderBg.Position = UDim2.new(0, 86, 0.5, -2)
	volSliderBg.Size = UDim2.new(1, -138, 0, 4)
	volSliderBg.BackgroundColor3 = P.surface
	volSliderBg.Text = ""
	volSliderBg.BorderSizePixel = 0
	volSliderBg.Parent = volSec
	addCorner(volSliderBg, 999)

	local volFill = Instance.new("Frame")
	volFill.Name = "VolumeFill"
	volFill.Size = UDim2.new(1, 0, 1, 0)
	volFill.BackgroundColor3 = P.text
	volFill.BorderSizePixel = 0
	volFill.Parent = volSliderBg
	addCorner(volFill, 999)

	local volPctLbl = Instance.new("TextLabel")
	volPctLbl.Name = "VolumeValue"
	volPctLbl.AnchorPoint = Vector2.new(1, 0)
	volPctLbl.Position = UDim2.new(1, 0, 0, 0)
	volPctLbl.Size = UDim2.fromOffset(44, 18)
	volPctLbl.BackgroundTransparency = 1
	volPctLbl.Text = "100%"
	volPctLbl.TextColor3 = P.text
	volPctLbl.Font = Enum.Font.GothamBold
	volPctLbl.TextSize = 9
	volPctLbl.TextXAlignment = Enum.TextXAlignment.Right
	volPctLbl.Parent = volSec

	local ctrlRow = Instance.new("Frame")
	ctrlRow.Name = "ControlsRow"
	ctrlRow.Position = UDim2.new(0, 16, 1, -46)
	ctrlRow.Size = UDim2.new(1, -32, 0, 32)
	ctrlRow.BackgroundTransparency = 1
	ctrlRow.Parent = leftCol

	local reloadBtn = Instance.new("TextButton")
	reloadBtn.Name = "ReloadButton"
	reloadBtn.Size = UDim2.new(0.5, -6, 1, 0)
	reloadBtn.BackgroundColor3 = P.surface
	reloadBtn.BackgroundTransparency = 0.15
	reloadBtn.Text = "↻  Reload Song"
	reloadBtn.TextColor3 = P.text
	reloadBtn.Font = Enum.Font.GothamMedium
	reloadBtn.TextSize = 10
	reloadBtn.BorderSizePixel = 0
	reloadBtn.Parent = ctrlRow
	addCorner(reloadBtn, 10)

	local skipBtn = Instance.new("TextButton")
	skipBtn.Name = "SkipButton"
	skipBtn.Position = UDim2.new(0.5, 6, 0, 0)
	skipBtn.Size = UDim2.new(0.5, -6, 1, 0)
	skipBtn.BackgroundColor3 = P.surface
	skipBtn.BackgroundTransparency = 0.15
	skipBtn.Text = "▷|  Skip"
	skipBtn.TextColor3 = P.text
	skipBtn.Font = Enum.Font.GothamMedium
	skipBtn.TextSize = 10
	skipBtn.BorderSizePixel = 0
	skipBtn.Parent = ctrlRow
	addCorner(skipBtn, 10)

	local rightCol = Instance.new("Frame")
	rightCol.Name = "RightColumn"
	rightCol.Position = UDim2.new(0.56, 7, 0, 0)
	rightCol.Size = UDim2.new(0.44, -7, 1, 0)
	rightCol.BackgroundColor3 = P.card
	rightCol.BackgroundTransparency = 0.25
	rightCol.BorderSizePixel = 0
	rightCol.Parent = homeView
	addCorner(rightCol, 12)
	addStroke(rightCol, P.strokeSoft, 1, 0.5)

	local qHeader = Instance.new("Frame")
	qHeader.Name = "QueueHeader"
	qHeader.Position = UDim2.fromOffset(16, 14)
	qHeader.Size = UDim2.new(1, -32, 0, 20)
	qHeader.BackgroundTransparency = 1
	qHeader.Parent = rightCol

	local qTitle = Instance.new("TextLabel")
	qTitle.Name = "QueueTitle"
	qTitle.Size = UDim2.new(0.6, 0, 1, 0)
	qTitle.BackgroundTransparency = 1
	qTitle.Text = "QUEUE   0"
	qTitle.TextColor3 = P.text
	qTitle.Font = Enum.Font.GothamBold
	qTitle.TextSize = 11
	qTitle.TextXAlignment = Enum.TextXAlignment.Left
	qTitle.Parent = qHeader

	local upNext = Instance.new("TextLabel")
	upNext.Name = "UpNextLabel"
	upNext.AnchorPoint = Vector2.new(1, 0)
	upNext.Position = UDim2.new(1, 0, 0, 1)
	upNext.Size = UDim2.fromOffset(70, 16)
	upNext.BackgroundTransparency = 1
	upNext.Text = "UP NEXT"
	upNext.TextColor3 = P.muted
	upNext.Font = Enum.Font.GothamBold
	upNext.TextSize = 8
	upNext.TextXAlignment = Enum.TextXAlignment.Right
	upNext.Parent = qHeader

	local qList = Instance.new("ScrollingFrame")
	qList.Name = "QueueList"
	qList.Position = UDim2.fromOffset(14, 42)
	qList.Size = UDim2.new(1, -28, 1, -56)
	qList.BackgroundTransparency = 1
	qList.ScrollBarThickness = 2
	qList.CanvasSize = UDim2.fromOffset(0, 0)
	qList.Parent = rightCol

	local qLayout = Instance.new("UIListLayout")
	qLayout.Name = "Layout"
	qLayout.Padding = UDim.new(0, 8)
	qLayout.Parent = qList

	local qEmpty = Instance.new("Frame")
	qEmpty.Name = "QueueEmpty"
	qEmpty.Size = UDim2.fromScale(1, 1)
	qEmpty.BackgroundTransparency = 1
	qEmpty.Visible = false
	qEmpty.Parent = rightCol

	local emptyTitle = Instance.new("TextLabel")
	emptyTitle.Name = "EmptyTitle"
	emptyTitle.Position = UDim2.new(0, 0, 0.45, 0)
	emptyTitle.Size = UDim2.new(1, 0, 0, 18)
	emptyTitle.BackgroundTransparency = 1
	emptyTitle.Text = "Queue is empty"
	emptyTitle.TextColor3 = P.text
	emptyTitle.Font = Enum.Font.GothamBold
	emptyTitle.TextSize = 11
	emptyTitle.Parent = qEmpty

	local libView = Instance.new("Frame")
	libView.Name = "LibraryView"
	libView.Size = UDim2.fromScale(1, 1)
	libView.BackgroundTransparency = 1
	libView.Visible = false
	libView.Parent = body

	local searchBox = Instance.new("TextBox")
	searchBox.Name = "SearchBar"
	searchBox.Size = UDim2.new(1, 0, 0, 32)
	searchBox.BackgroundColor3 = P.card
	searchBox.PlaceholderText = "Search songs, artists, or collections..."
	searchBox.Text = ""
	searchBox.TextColor3 = P.text
	searchBox.PlaceholderColor3 = P.muted
	searchBox.Font = Enum.Font.Gotham
	searchBox.TextSize = 10
	searchBox.BorderSizePixel = 0
	searchBox.ClearTextOnFocus = false
	searchBox.Parent = libView
	addCorner(searchBox, 10)
	addStroke(searchBox, P.strokeSoft, 1, 0.4)

	local libScroll = Instance.new("ScrollingFrame")
	libScroll.Name = "LibraryScroll"
	libScroll.Position = UDim2.fromOffset(0, 40)
	libScroll.Size = UDim2.new(1, 0, 1, -40)
	libScroll.BackgroundTransparency = 1
	libScroll.ScrollBarThickness = 3
	libScroll.CanvasSize = UDim2.fromOffset(0, 560)
	libScroll.Parent = libView

	local libLayout = Instance.new("UIListLayout")
	libLayout.Name = "Layout"
	libLayout.Padding = UDim.new(0, 9)
	libLayout.Parent = libScroll

	local colBox = Instance.new("Frame")
	colBox.Name = "CollectionsGrid"
	colBox.Size = UDim2.new(1, 0, 0, 134)
	colBox.BackgroundColor3 = P.card
	colBox.BackgroundTransparency = 0.2
	colBox.BorderSizePixel = 0
	colBox.Parent = libScroll
	addCorner(colBox, 12)

	local colGrid = Instance.new("UIGridLayout")
	colGrid.Name = "Layout"
	colGrid.CellSize = UDim2.fromOffset(132, 34)
	colGrid.CellPadding = UDim2.fromOffset(8, 8)
	colGrid.Parent = colBox

	local trackSec = Instance.new("Frame")
	trackSec.Name = "TrackListSection"
	trackSec.Size = UDim2.new(1, 0, 0, #TRACKS * 48)
	trackSec.BackgroundTransparency = 1
	trackSec.Parent = libScroll

	local trackLayout = Instance.new("UIListLayout")
	trackLayout.Name = "Layout"
	trackLayout.Padding = UDim.new(0, 6)
	trackLayout.Parent = trackSec

	local mode = "SERVER"
	local activeCol = "ALL"
	local collapsed = false
	local liked = {}
	local queues = { SERVER = {}, PERSONAL = { TRACKS[3], TRACKS[4], TRACKS[5] } }
	local nowTrack = { SERVER = TRACKS[1], PERSONAL = TRACKS[2] }
	local elapsed, volume = 0, 1.0

	local function applyAudioTrack(tr)
		if not tr then return end
		local asset = normalizeAssetId(tr.soundId)
		if asset ~= "" then
			audio.SoundId = asset
			audio.TimePosition = 0
			audio:Play()
		else
			audio:Stop()
		end
	end

	local function refreshQueue()
		for _, c in ipairs(qList:GetChildren()) do
			if c:IsA("Frame") then c:Destroy() end
		end
		local list = queues[mode]
		qTitle.Text = string.format("QUEUE   %d", #list)
		qEmpty.Visible = (#list == 0)
		qList.Visible = (#list > 0)
		qList.CanvasSize = UDim2.fromOffset(0, #list * 64)
		for idx, tr in ipairs(list) do
			local row = Instance.new("Frame")
			row.Name = string.format("QueueItem_%02d", idx)
			row.Size = UDim2.new(1, -6, 0, 56)
			row.BackgroundColor3 = P.surface
			row.BackgroundTransparency = 0.2
			row.BorderSizePixel = 0
			row.Parent = qList
			addCorner(row, 10)

			local qBox, qImg, qEmblem = makeCover(row, "Cover", 38, 10, P.emerald)
			qBox.Position = UDim2.fromOffset(12, 9)
			applyCover(qImg, qEmblem, tr.coverId)

			local tLbl = Instance.new("TextLabel")
			tLbl.Name = "Title"
			tLbl.Position = UDim2.fromOffset(58, 9)
			tLbl.Size = UDim2.new(1, -104, 0, 18)
			tLbl.BackgroundTransparency = 1
			tLbl.Text = tr.title
			tLbl.TextColor3 = P.text
			tLbl.Font = Enum.Font.GothamBold
			tLbl.TextSize = 10
			tLbl.TextXAlignment = Enum.TextXAlignment.Left
			tLbl.TextTruncate = Enum.TextTruncate.AtEnd
			tLbl.Parent = row

			local rm = Instance.new("TextButton")
			rm.Name = "RemoveButton"
			rm.AnchorPoint = Vector2.new(1, 0.5)
			rm.Position = UDim2.new(1, -10, 0.5, 0)
			rm.Size = UDim2.fromOffset(26, 26)
			rm.BackgroundColor3 = P.card
			rm.BackgroundTransparency = 0.25
			rm.Text = "✕"
			rm.TextColor3 = P.danger
			rm.Font = Enum.Font.GothamBold
			rm.TextSize = 10
			rm.BorderSizePixel = 0
			rm.Parent = row
			addCorner(rm, 999)
			rm.MouseButton1Click:Connect(function()
				table.remove(list, idx)
				refreshQueue()
			end)
		end
	end

	local function refreshNow()
		local tr = nowTrack[mode]
		modeBtn.Text = (mode == "SERVER") and "●  SERVER  ▾" or "●  PERSONAL  ▾"
		nowBadge.Text = (mode == "SERVER") and "NOW PLAYING" or "PERSONAL"
		if tr then
			trackTitle.Text = tr.title
			playlistVal.Text = tr.col
			queuedByVal.Text = (mode == "SERVER") and "Server" or "You"
			tRight.Text = fmtTime(tr.duration)
			likeBtn.Text = liked[tr.title] and "♥  Liked" or "♡  Like"
			applyCover(mainCoverImg, mainCoverEmblem, tr.coverId)
		end
	end

	local trackRows = {}
	local function applyLibraryFilter()
		local q = searchBox.Text:lower()
		local visibleCount = 0
		for _, item in ipairs(trackRows) do
			local matchCol = (activeCol == "ALL") or (item.tr.col:lower() == activeCol:lower())
			local matchText = (q == "")
				or item.tr.title:lower():find(q, 1, true) ~= nil
				or item.tr.col:lower():find(q, 1, true) ~= nil
			local show = matchCol and matchText
			item.row.Visible = show
			if show then visibleCount += 1 end
		end
		trackSec.Size = UDim2.new(1, 0, 0, math.max(1, visibleCount) * 48)
		libScroll.CanvasSize = UDim2.fromOffset(0, colBox.Size.Y.Offset + trackSec.Size.Y.Offset + 24)
	end

	for _, colName in ipairs(COLLECTIONS) do
		local b = Instance.new("TextButton")
		b.Name = "Col_" .. colName:gsub("%s+", "_")
		b.BackgroundColor3 = (colName == "ALL") and P.emerald or P.surface
		b.Text = colName
		b.TextColor3 = P.text
		b.Font = Enum.Font.GothamBold
		b.TextSize = 9
		b.BorderSizePixel = 0
		b.Parent = colBox
		addCorner(b, 8)
		b.MouseButton1Click:Connect(function()
			activeCol = colName
			for _, child in ipairs(colBox:GetChildren()) do
				if child:IsA("TextButton") then
					child.BackgroundColor3 = (child.Text == colName) and P.emerald or P.surface
				end
			end
			applyLibraryFilter()
			pushToast("COLLECTION", colName, false)
		end)
	end

	for i, tr in ipairs(TRACKS) do
		local row = Instance.new("Frame")
		row.Name = string.format("Track_%02d", i)
		row.Size = UDim2.new(1, 0, 0, 42)
		row.BackgroundColor3 = P.card
		row.BackgroundTransparency = 0.2
		row.BorderSizePixel = 0
		row.Parent = trackSec
		addCorner(row, 10)

		local lbl = Instance.new("TextLabel")
		lbl.Name = "TrackInfo"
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
		addBtn.Name = "AddQueueButton"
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
		addCorner(addBtn, 999)
		addBtn.MouseButton1Click:Connect(function()
			local q = queues[mode]
			if #q >= 12 then
				pushToast("QUEUE FULL", "Maksimal 12 lagu", true)
				return
			end
			table.insert(q, tr)
			refreshQueue()
			pushToast("ADDED TO QUEUE", tr.title, false)
		end)
		table.insert(trackRows, { row = row, tr = tr })
	end

	searchBox:GetPropertyChangedSignal("Text"):Connect(applyLibraryFilter)

	local draggingWin = false
	local dragStart, startPos
	header.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingWin = true
			dragStart = input.Position
			startPos = win.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if draggingWin and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			win.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingWin = false
		end
	end)

	modeBtn.MouseButton1Click:Connect(function() modeMenu.Visible = not modeMenu.Visible end)
	srvOpt.MouseButton1Click:Connect(function() mode = "SERVER"; modeMenu.Visible = false; refreshNow(); refreshQueue(); applyAudioTrack(nowTrack[mode]) end)
	prsOpt.MouseButton1Click:Connect(function() mode = "PERSONAL"; modeMenu.Visible = false; refreshNow(); refreshQueue(); applyAudioTrack(nowTrack[mode]) end)
	homeTab.MouseButton1Click:Connect(function()
		homeView.Visible = true; libView.Visible = false
		homeTab.BackgroundColor3 = P.emerald; homeTab.BackgroundTransparency = 0; homeTab.TextColor3 = P.text
		libTab.BackgroundTransparency = 1; libTab.TextColor3 = P.muted
	end)
	libTab.MouseButton1Click:Connect(function()
		homeView.Visible = false; libView.Visible = true
		libTab.BackgroundColor3 = P.emerald; libTab.BackgroundTransparency = 0; libTab.TextColor3 = P.text
		homeTab.BackgroundTransparency = 1; homeTab.TextColor3 = P.muted
		applyLibraryFilter()
	end)
	minBtn.MouseButton1Click:Connect(function()
		collapsed = not collapsed
		body.Visible = not collapsed
		modeMenu.Visible = false
		win.Size = collapsed and UDim2.fromOffset(780, 56) or UDim2.fromOffset(780, 415)
		minBtn.Text = collapsed and "+" or "—"
	end)
	closeBtn.MouseButton1Click:Connect(function()
		win.Visible = false
		modeMenu.Visible = false
		_G.CenzMusicPlayerToggle = false
	end)
	likeBtn.MouseButton1Click:Connect(function()
		local tr = nowTrack[mode]; if not tr then return end
		liked[tr.title] = not liked[tr.title]; refreshNow()
	end)
	reloadBtn.MouseButton1Click:Connect(function()
		elapsed = 0
		applyAudioTrack(nowTrack[mode])
		pushToast("RELOADING", "Re-syncing...", false)
	end)
	skipBtn.MouseButton1Click:Connect(function()
		local list = queues[mode]
		if #list > 0 then
			nowTrack[mode] = table.remove(list, 1)
			elapsed = 0
			refreshNow(); refreshQueue()
			applyAudioTrack(nowTrack[mode])
		else
			pushToast("QUEUE EMPTY", "Tambahkan lagu di Library", true)
		end
	end)

	local draggingVol = false
	local function setVol(x)
		local a = math.clamp((x - volSliderBg.AbsolutePosition.X) / math.max(1, volSliderBg.AbsoluteSize.X), 0, 1)
		volume = a
		audio.Volume = a
		volFill.Size = UDim2.new(a, 0, 1, 0)
		volPctLbl.Text = string.format("%d%%", math.floor(a * 100 + 0.5))
	end
	volSliderBg.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then draggingVol = true; setVol(i.Position.X) end
	end)
	UserInputService.InputChanged:Connect(function(i)
		if draggingVol and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then setVol(i.Position.X) end
	end)
	UserInputService.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then draggingVol = false end
	end)

	RunService.RenderStepped:Connect(function(dt)
		if not gui.Enabled or not win.Visible then return end
		local tr = nowTrack[mode]
		if tr then
			elapsed += dt; if elapsed >= tr.duration then elapsed = 0 end
			tLeft.Text = fmtTime(elapsed); progFill.Size = UDim2.new(math.clamp(elapsed / tr.duration, 0, 1), 0, 1, 0)
		end
		local t = os.clock()
		for i, b in ipairs(bars) do
			local h = (volume > 0.01) and (8 + math.abs(math.sin(t * 7.5 + i * 0.55)) * 56) or 6
			b.Size = UDim2.fromOffset(7, h)
		end
	end)

	refreshNow(); refreshQueue(); applyLibraryFilter()
	return gui
end

createMusicSystemGui()
