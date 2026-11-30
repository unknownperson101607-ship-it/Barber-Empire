-- Bubble Auto v15 - Barber Empire | DRAG WORKS, old script was still running
-- Your v14 log (00:49:54, AUTO ON) proved drag works now:
--   Drag pass 1 col 2 pct: 22, col 3 pct: 42, pct after pass 1: 44
--   Drag pass 2 col 1 pct: 72, col 2 pct: 75, pct after pass 2: 83
--   Drag col took 1.83s / 1.75s / 2.09s / 1.72s - real slow drags, not 0.25s.
--   Tap fallback then cleared Drops down to 1 left. % went 0 -> 83 in 2 passes.
-- But the log also proved TWO bugs, both in the log itself:
-- 1. TWO scripts were running at once. Most lines say [BubbleAutoV13],
--    with DEBUG tap 77-93, while v14 lines say tap 2, tap 3. v13's GUI
--    was destroyed by v14, but v13's InputBegan connection was NOT -
--    it kept listening forever. Every synthetic touch v14 sent during
--    a drag was logged by v13 as a "manual DEBUG tap", flooding the
--    log to 200 lines and slowing everything down.
--    v15 fix: the InputBegan connection is stored in _G and
--    disconnected when a new version loads, and every InputBegan
--    handler first checks _G.BubbleAutoRunId == its own RUN_ID, so
--    an old handler exits even if it somehow survives. Same for the
--    print wrapper: the original print is stored in _G, so a reload
--    does not wrap print twice and log every line twice.
-- 2. DEBUG crash: "[DEBUG] ERROR: invalid argument #2 (Vector2
--    expected, got Vector3)" at handleDebugTap. input.Position is a
--    Vector3, but Drop positions are Vector2, and Vector2 - Vector3
--    errors in Luau. That is why MATCHED never printed - the tap
--    matched, then the subtraction crashed, pcall swallowed it.
--    v15 fix: input.Position is converted to Vector2 immediately
--    in InputBegan, and handleDebugTap / findBottomButtonAt also
--    convert any Vector3 to Vector2 defensively.
-- Also: turn DEBUG OFF while AUTO is ON, otherwise your own auto
-- touches are debug taps. v15 still ignores auto touches, but only
-- for the current script - the old-script bug above was the flood.
-- Your v13 log proved 3 things:
-- 1. COPY LOG works - I got your log as text, no screenshots needed.
-- 2. GOLD-DEBUG fired on the WRONG screen. At 00:43:48 it listed
--    "this visit / millionaire / shape-up / taper / scissor trim /
--    sponge twists" - those are hairstyle cards, NOT products.
--    Bug: DEBUG routed ANY tap in the bottom 30% of the screen to
--    GOLD DEBUG, even when the ADD A PRODUCT screen was not open.
--    v14: GOLD DEBUG only runs if the product screen is actually
--    open ("ADD A PRODUCT" / "THEY ASKED FOR" / "pick one for more
--    cash"). Any other bottom tap is a normal bubble debug tap.
-- 3. Your DEBUG tap at 369,59 DID match a Drop (Frame:Drop 20x20,
--    Zone 202x202, 12 Drops in GUI) but the MATCHED print never
--    appeared in the log. handleDebugTap calls findDropPoints(),
--    which scans all of workspace for the customer head every time
--    - that scan is slow on mobile and the copy happened before it
--    finished, and any error in there was swallowed by pcall.
--    v14: customer head position is cached for 3s (no re-scan every
--    tap/pass), DEBUG prints a timing line, and a DEBUG error is
--    now printed to the log instead of being swallowed.
-- 4. "Last %: 100" in your log was misleading - it was read from a
--    random % label while no minigame was open. v14 only reports %
--    when SMOOTH is actually open, otherwise "- (no minigame)".
-- v13 adds one button: 📋 COPY LOG
-- - Every Bubble Auto print is also saved to a log buffer (last 200 lines,
--   kept in _G so it survives a reload). Press COPY LOG and it:
--   1. tries setclipboard() - then just paste the text in this chat, and
--   2. opens a log window with all the text selectable, so if clipboard
--      does not work on your phone, long-press the text, Select All, Copy.
-- - The copied text starts with a header: version, viewport size, mode,
--   Gold saved or not, last % - so I can diagnose without screenshots.
-- - CLEAR in the log window empties the buffer. X closes the window.
-- v12 (kept): drag does no GUI scans while dragging, % label is cached,
-- GOLD DEBUG saves a manually tapped Gold Serum spot.
-- Your v11 logs proved the drag bug:
--   00:28:31 drag pass 1 Drops: 12 pct: 0, Drops at X 375/424/473, Y 59/102/145/188
--   00:28:31 drag col X 375 Y 41 -> 206 drops 4 step 6 dwell 0.12
--   ... then NOTHING for 8+ seconds, no "col 1 pct", no col 424/473.
--   00:28:39 DEBUG ON, 00:29:26 DEBUG OFF saved 0 taps.
-- Why: dragColumn called isMinigameOpen() on EVERY 6px step. That scans
-- ALL of PlayerGui + CoreGui for "smooth" text, every step, so each step
-- took ~0.3s instead of 0.018s. One column took 8-30s, the touch was
-- held down so long the game timed it out, and % stayed 0.
-- v12 fixes it:
-- - dragColumn does NO GUI scans at all while dragging. Down, Move in
--   6px steps with only task.wait(0.018), dwell 0.12s on each Drop,
--   Up. A column now really takes ~1.3s. Minigame / % are checked
--   only BETWEEN columns, never between steps.
-- - getSmoothPercent is now fast: it caches the % TextLabel once per
--   cycle and just reads its .Text, instead of scanning the whole GUI
--   after every column.
-- - The 1 error in your console (ProfilerDataParser:17 attempt to
--   iterate over a nil value) is a Roblox CoreScript, not Bubble Auto.
--   Ignore it - it was there at 00:17:05, before v11 even loaded.
-- GOLD DEBUG (new, for when you manually pick Gold Serum):
-- - Turn DEBUG ON, tap Gold Serum on the ADD A PRODUCT screen with
--   your finger. Script prints that button's name/text/size, says
--   if it is Gold (+187%) or not, shows a green marker, and SAVES
--   that exact spot. AUTO will tap that saved spot FIRST next time.
-- - If you tap Gold manually with DEBUG OFF, script still detects
--   it (bottom-area tap on a +187%/gold button) and saves it, and
--   when SMOOTH opens it says "Gold Serum picked manually".
-- - doGoldPick now tries your saved Gold spot first, then the +187% scan.

local Players = game:GetService("Players")
local VirtualInputManager = game:GetService("VirtualInputManager")
local UserInputService = game:GetService("UserInputService")
local player = Players.LocalPlayer

repeat task.wait(0.5) until workspace.CurrentCamera
local camera = workspace.CurrentCamera

-- ===== STOP + DESTROY OLD =====
if _G.BubbleAutoRunId then
	_G.BubbleAutoStop = true
	task.wait(0.6)
end
-- Kill the OLD script's global connections, or it keeps running.
-- Destroying its ScreenGui does NOT disconnect UserInputService
-- connections or restore print - that was the v13+v14 double-run bug.
if _G.BubbleAutoInputConn then
	pcall(function() _G.BubbleAutoInputConn:Disconnect() end)
	_G.BubbleAutoInputConn = nil
end
if type(_G.BubbleAutoConns) == "table" then
	for _, c in ipairs(_G.BubbleAutoConns) do
		pcall(function() c:Disconnect() end)
	end
end
_G.BubbleAutoConns = {}
_G.BubbleAutoStop = false
local RUN_ID = tick() + math.random()
_G.BubbleAutoRunId = RUN_ID

-- ===== COPY LOG - capture every print into a buffer =====
-- Kept in _G so the log survives a reload / re-run of the loadstring.
if type(_G.BubbleAutoLog) ~= "table" then _G.BubbleAutoLog = {} end
local logLines = _G.BubbleAutoLog
-- Use the TRUE original print, stored in _G. On a reload, print is
-- already our wrapper from the old version - wrapping it again would
-- log every line twice and flood the buffer to 200 lines.
if type(_G.BubbleAutoOrigPrint) ~= "function" then
	_G.BubbleAutoOrigPrint = print
end
local origPrint = _G.BubbleAutoOrigPrint
local lastPctSeen = 0
local function addLogLine(line)
	table.insert(logLines, line)
	if #logLines > 200 then table.remove(logLines, 1) end
end
-- Forward declaration: used by Gold / Debug helpers defined below,
-- assigned in the InputBegan section. input.Position is Vector3,
-- Drop / button centres are Vector2, Vector2 - Vector3 errors.
local toVector2

-- Wrap print: still prints to the Developer Console as before, but
-- also saves the line. Uses origPrint inside, so no recursion.
print = function(...)
	local parts = {}
	for i, v in ipairs({...}) do parts[i] = tostring(v) end
	local line = table.concat(parts, " ")
	addLogLine(os.date("%H:%M:%S") .. " " .. line)
	origPrint(...)
end

local function getGuiParent()
	if typeof(gethui) == "function" then
		local ok, hui = pcall(gethui)
		if ok and typeof(hui) == "Instance" then return hui end
	end
	if typeof(get_hidden_ui) == "function" then
		local ok, hui = pcall(get_hidden_ui)
		if ok and typeof(hui) == "Instance" then return hui end
	end
	local ok, core = pcall(function() return game:GetService("CoreGui") end)
	if ok and core then return core end
	return player:WaitForChild("PlayerGui")
end

local guiParent = getGuiParent()
for _, parent in ipairs({guiParent, player.PlayerGui}) do
	pcall(function()
		for _, child in ipairs(parent:GetChildren()) do
			if child.Name == "BubbleAutoV5" or child.Name == "BubbleAutoV6" or child.Name == "BubbleAutoV7" or child.Name == "BubbleAutoV8" or child.Name == "BubbleAutoV9" or child.Name == "BubbleAutoV10" or child.Name == "BubbleAutoV11" or child.Name == "BubbleAutoV12" or child.Name == "BubbleAutoV13" or child.Name == "BubbleAutoV14" or child.Name == "BubbleAutoV15" then
				child:Destroy()
			end
		end
	end)
end

local TOUCH_DOWN = Enum.UserInputState.Begin.Value -- 0
local TOUCH_MOVE = Enum.UserInputState.Change.Value -- 1
local TOUCH_UP = Enum.UserInputState.End.Value -- 2
local IS_TOUCH_DEVICE = UserInputService.TouchEnabled
local MIN_TAP_Y = 0.06

local autoEnabled = false
local isBusy = false
local touchId = 0
local lastGoldTap = 0
local lastGoldFailPrint = 0
local debugEnabled = false
local debugTaps = {}
local debugTapCount = 0
local isAutoTapping = false
local lastAutoTapTime = 0
local dragMode = true -- true = DRAG (default, mobile), false = TAP (v10 style)
local manualGoldPos = nil -- saved by GOLD DEBUG / manual Gold tap
local manualGoldInfo = ""
local lastManualGoldTap = 0
local goldDebugCount = 0

-- ===== GUI =====
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "BubbleAutoV15"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.DisplayOrder = 999
ScreenGui.IgnoreGuiInset = true
ScreenGui.Parent = guiParent

local MainFrame = Instance.new("Frame")
MainFrame.Size = UDim2.new(0, 250, 0, 310)
MainFrame.Position = UDim2.new(0.02, 0, 0.25, 0)
MainFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
MainFrame.BorderSizePixel = 0
MainFrame.Parent = ScreenGui
local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 14)
MainCorner.Parent = MainFrame

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -75, 0, 28)
Title.Position = UDim2.new(0, 12, 0, 6)
Title.BackgroundTransparency = 1
Title.Text = "🫧 Bubble Auto v15 - DRAG"
Title.TextColor3 = Color3.fromRGB(255, 210, 60)
Title.TextSize = 14
Title.Font = Enum.Font.GothamBold
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Active = true
Title.Parent = MainFrame

local MinBtn = Instance.new("TextButton")
MinBtn.Size = UDim2.new(0, 28, 0, 28)
MinBtn.Position = UDim2.new(1, -68, 0, 6)
MinBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
MinBtn.Text = "-"
MinBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
MinBtn.TextSize = 20
MinBtn.Font = Enum.Font.GothamBold
MinBtn.Parent = MainFrame
local MinCorner = Instance.new("UICorner")
MinCorner.CornerRadius = UDim.new(0, 8)
MinCorner.Parent = MinBtn

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 28, 0, 28)
CloseBtn.Position = UDim2.new(1, -34, 0, 6)
CloseBtn.BackgroundColor3 = Color3.fromRGB(200, 40, 40)
CloseBtn.Text = "X"
CloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
CloseBtn.TextSize = 16
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.Parent = MainFrame
local CloseCorner = Instance.new("UICorner")
CloseCorner.CornerRadius = UDim.new(0, 8)
CloseCorner.Parent = CloseBtn

local MiniBtn = Instance.new("TextButton")
MiniBtn.Size = UDim2.new(0, 58, 0, 58)
MiniBtn.Position = UDim2.new(0.02, 0, 0.35, 0)
MiniBtn.BackgroundColor3 = Color3.fromRGB(255, 210, 60)
MiniBtn.Text = "🫧"
MiniBtn.TextSize = 26
MiniBtn.Visible = false
MiniBtn.Active = true
MiniBtn.Parent = ScreenGui
local MiniCorner = Instance.new("UICorner")
MiniCorner.CornerRadius = UDim.new(1, 0)
MiniCorner.Parent = MiniBtn

local Status = Instance.new("TextLabel")
Status.Size = UDim2.new(1, -24, 0, 22)
Status.Position = UDim2.new(0, 12, 0, 36)
Status.BackgroundTransparency = 1
Status.Text = "Status: Ready - DROP only"
Status.TextColor3 = Color3.fromRGB(200, 200, 200)
Status.TextSize = 12
Status.Font = Enum.Font.Gotham
Status.TextXAlignment = Enum.TextXAlignment.Left
Status.TextWrapped = true
Status.Parent = MainFrame

local function makeButton(name, text, y, color)
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size = UDim2.new(1, -24, 0, 34)
	b.Position = UDim2.new(0, 12, 0, y)
	b.BackgroundColor3 = color
	b.Text = text
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.TextSize = 13
	b.Font = Enum.Font.GothamBold
	b.Parent = MainFrame
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = b
	return b
end

local AutoBtn = makeButton("AutoBtn", "AUTO: OFF", 62, Color3.fromRGB(180, 40, 40))
local TapBtn = makeButton("TapBtn", "DRAG ONCE", 102, Color3.fromRGB(40, 180, 90))
local GoldBtn = makeButton("GoldBtn", "⭐ GOLD SERUM", 142, Color3.fromRGB(220, 170, 0))
local DebugBtn = makeButton("DebugBtn", "🔍 DEBUG: OFF", 182, Color3.fromRGB(90, 90, 110))
local ModeBtn = makeButton("ModeBtn", "MODE: DRAG", 222, Color3.fromRGB(40, 120, 200))
local CopyBtn = makeButton("CopyBtn", "📋 COPY LOG", 262, Color3.fromRGB(120, 80, 200))

-- Log viewer window (hidden until COPY LOG is pressed).
-- TextBox is editable so you can long-press, Select All, Copy on mobile.
local LogFrame = Instance.new("Frame")
LogFrame.Size = UDim2.new(0, 340, 0, 300)
LogFrame.Position = UDim2.new(0.5, -170, 0.5, -150)
LogFrame.BackgroundColor3 = Color3.fromRGB(15, 15, 22)
LogFrame.BorderSizePixel = 0
LogFrame.Visible = false
LogFrame.ZIndex = 1000
LogFrame.Parent = ScreenGui
local LogCorner = Instance.new("UICorner")
LogCorner.CornerRadius = UDim.new(0, 12)
LogCorner.Parent = LogFrame

local LogTitle = Instance.new("TextLabel")
LogTitle.Size = UDim2.new(1, -40, 0, 28)
LogTitle.Position = UDim2.new(0, 10, 0, 6)
LogTitle.BackgroundTransparency = 1
LogTitle.Text = "📋 Bubble Auto Log - long-press to copy"
LogTitle.TextColor3 = Color3.fromRGB(255, 210, 60)
LogTitle.TextSize = 13
LogTitle.Font = Enum.Font.GothamBold
LogTitle.TextXAlignment = Enum.TextXAlignment.Left
LogTitle.ZIndex = 1001
LogTitle.Parent = LogFrame

local LogCloseBtn = Instance.new("TextButton")
LogCloseBtn.Size = UDim2.new(0, 28, 0, 28)
LogCloseBtn.Position = UDim2.new(1, -34, 0, 6)
LogCloseBtn.BackgroundColor3 = Color3.fromRGB(200, 40, 40)
LogCloseBtn.Text = "X"
LogCloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
LogCloseBtn.TextSize = 16
LogCloseBtn.Font = Enum.Font.GothamBold
LogCloseBtn.ZIndex = 1001
LogCloseBtn.Parent = LogFrame
local LogCloseCorner = Instance.new("UICorner")
LogCloseCorner.CornerRadius = UDim.new(0, 8)
LogCloseCorner.Parent = LogCloseBtn

local LogBox = Instance.new("TextBox")
LogBox.Size = UDim2.new(1, -20, 1, -84)
LogBox.Position = UDim2.new(0, 10, 0, 40)
LogBox.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
LogBox.TextColor3 = Color3.fromRGB(220, 220, 220)
LogBox.TextSize = 11
LogBox.Font = Enum.Font.Code
LogBox.TextXAlignment = Enum.TextXAlignment.Left
LogBox.TextYAlignment = Enum.TextYAlignment.Top
LogBox.TextWrapped = true
LogBox.MultiLine = true
LogBox.ClearTextOnFocus = false
LogBox.TextEditable = true
LogBox.ZIndex = 1001
LogBox.Parent = LogFrame
local LogBoxCorner = Instance.new("UICorner")
LogBoxCorner.CornerRadius = UDim.new(0, 8)
LogBoxCorner.Parent = LogBox

local LogClearBtn = Instance.new("TextButton")
LogClearBtn.Size = UDim2.new(0, 150, 0, 30)
LogClearBtn.Position = UDim2.new(0, 10, 1, -40)
LogClearBtn.BackgroundColor3 = Color3.fromRGB(90, 90, 110)
LogClearBtn.Text = "CLEAR LOG"
LogClearBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
LogClearBtn.TextSize = 13
LogClearBtn.Font = Enum.Font.GothamBold
LogClearBtn.ZIndex = 1001
LogClearBtn.Parent = LogFrame
local LogClearCorner = Instance.new("UICorner")
LogClearCorner.CornerRadius = UDim.new(0, 8)
LogClearCorner.Parent = LogClearBtn

LogCloseBtn.MouseButton1Click:Connect(function() LogFrame.Visible = false end)
LogClearBtn.MouseButton1Click:Connect(function()
	table.clear(logLines)
	LogBox.Text = ""
	Status.Text = "Status: Log cleared"
	origPrint("[BubbleAutoV15] Log cleared")
end)

local function makeDraggable(handle, target, onTap)
	local dragging = false
	local dragStart, startPos
	local moved = 0
	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			moved = 0
			dragStart = input.Position
			startPos = target.Position
		end
	end)
	table.insert(_G.BubbleAutoConns, UserInputService.InputChanged:Connect(function(input)
		if _G.BubbleAutoRunId ~= RUN_ID then return end
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			moved = math.max(math.abs(delta.X), math.abs(delta.Y))
			target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end))
	table.insert(_G.BubbleAutoConns, UserInputService.InputEnded:Connect(function(input)
		if _G.BubbleAutoRunId ~= RUN_ID then return end
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			if moved < 12 and onTap then onTap() end
		end
	end))
end

makeDraggable(Title, MainFrame, nil)
makeDraggable(MiniBtn, MiniBtn, function()
	MainFrame.Visible = true
	MiniBtn.Visible = false
end)

local function destroyScript()
	_G.BubbleAutoStop = true
	_G.BubbleAutoRunId = nil
	autoEnabled = false
	debugEnabled = false
	if _G.BubbleAutoInputConn then
		pcall(function() _G.BubbleAutoInputConn:Disconnect() end)
		_G.BubbleAutoInputConn = nil
	end
	if type(_G.BubbleAutoConns) == "table" then
		for _, c in ipairs(_G.BubbleAutoConns) do
			pcall(function() c:Disconnect() end)
		end
		_G.BubbleAutoConns = {}
	end
	pcall(function() print = origPrint end)
	pcall(function() ScreenGui:Destroy() end)
end
CloseBtn.MouseButton1Click:Connect(destroyScript)
MinBtn.MouseButton1Click:Connect(function()
	MainFrame.Visible = false
	MiniBtn.Visible = true
end)

-- ===== TOUCH ONLY - SendTouchEvent(id, state:int, x, y) =====
local function sendTouch(id, state, x, y)
	local ok = pcall(function()
		VirtualInputManager:SendTouchEvent(id, state, x, y)
	end)
	if not ok then
		pcall(function()
			VirtualInputManager:SendTouchEvent(id, x, y, state)
		end)
	end
end

local function nextTouchId()
	touchId = touchId + 1
	if touchId > 1000 then touchId = 1 end
	return touchId
end

local function tapAt(pos, hold)
	hold = hold or 0.14
	local vp = camera.ViewportSize
	if pos.Y < vp.Y * MIN_TAP_Y then return false end
	if pos.Y > vp.Y * 0.99 or pos.X < 0 or pos.X > vp.X then return false end
	local id = nextTouchId()
	isAutoTapping = true
	lastAutoTapTime = tick()
	sendTouch(id, TOUCH_DOWN, pos.X, pos.Y)
	task.wait(hold)
	sendTouch(id, TOUCH_UP, pos.X, pos.Y)
	task.wait(0.06)
	isAutoTapping = false
	return true
end

-- Tiny swipe down from a point (10% of screen height, ~35px on your view).
-- Kept only for TAP mode fallback. DRAG mode does not use this.
local function swipeDownFrom(pos, dist)
	local vp = camera.ViewportSize
	dist = dist or (vp.Y * 0.10)
	if pos.Y < vp.Y * MIN_TAP_Y then return false end
	local id = nextTouchId()
	isAutoTapping = true
	lastAutoTapTime = tick()
	sendTouch(id, TOUCH_DOWN, pos.X, pos.Y)
	task.wait(0.08)
	local steps = 5
	for i = 1, steps do
		local y = pos.Y + dist * (i / steps)
		sendTouch(id, TOUCH_MOVE, pos.X, y)
		task.wait(0.02)
	end
	task.wait(0.04)
	sendTouch(id, TOUCH_UP, pos.X, pos.Y + dist)
	task.wait(0.06)
	isAutoTapping = false
	return true
end

-- Slow mobile drag down ONE column, top to bottom.
-- points: Drops in this column, sorted top -> bottom.
-- stepPx: max px per Move event (6 = normal, 4 = slow 2nd pass).
-- dwell: seconds to pause ON each Drop centre.
-- Returns false if minigame closed / stopped mid-drag.
local function dragColumn(points, stepPx, dwell)
	if #points == 0 then return false end
	local vp = camera.ViewportSize
	stepPx = stepPx or 6
	dwell = dwell or 0.12
	-- Straight vertical line: average X of this column's Drops.
	local sumX = 0
	for _, p in ipairs(points) do sumX = sumX + p.pos.X end
	local colX = sumX / #points
	local firstY = points[1].pos.Y
	local lastY = points[#points].pos.Y
	-- Start above the first Drop, end below the last Drop, so the drag
	-- enters and exits each Drop instead of starting on it as a tap.
	local startY = math.max(firstY - 18, vp.Y * 0.08)
	local endY = math.min(lastY + 18, vp.Y * 0.98)
	if startY < vp.Y * MIN_TAP_Y then return false end
	print("[BubbleAutoV15] drag col X", math.floor(colX), "Y", math.floor(startY), "->", math.floor(endY), "drops", #points, "step", stepPx, "dwell", dwell)
	local dragStart = tick()
	local id = nextTouchId()
	isAutoTapping = true
	lastAutoTapTime = tick()
	-- Down, hold so ApplyCatch registers TouchBegan before any move.
	sendTouch(id, TOUCH_DOWN, colX, startY)
	task.wait(0.15)
	local curY = startY
	-- Walk down in small steps. NO GUI scans in here - v11 called
	-- isMinigameOpen() every step and each scan took ~0.3s, so a
	-- 1.3s drag took 8-30s. Only cheap stop checks here.
	for _, p in ipairs(points) do
		local targetY = p.pos.Y
		while curY < targetY do
			if _G.BubbleAutoStop or _G.BubbleAutoRunId ~= RUN_ID then break end
			curY = math.min(curY + stepPx, targetY)
			sendTouch(id, TOUCH_MOVE, colX, curY)
			lastAutoTapTime = tick()
			task.wait(0.018)
		end
		if _G.BubbleAutoStop or _G.BubbleAutoRunId ~= RUN_ID then break end
		-- Dwell on the Drop centre, re-send a Move to the same spot so
		-- the game keeps seeing the touch there.
		sendTouch(id, TOUCH_MOVE, colX, targetY)
		task.wait(dwell)
	end
	-- Continue to just below the last Drop.
	while curY < endY do
		if _G.BubbleAutoStop or _G.BubbleAutoRunId ~= RUN_ID then break end
		curY = math.min(curY + stepPx, endY)
		sendTouch(id, TOUCH_MOVE, colX, curY)
		lastAutoTapTime = tick()
		task.wait(0.018)
	end
	task.wait(0.05)
	sendTouch(id, TOUCH_UP, colX, endY)
	task.wait(0.08)
	isAutoTapping = false
	print("[BubbleAutoV15] drag col done X", math.floor(colX), "took", string.format("%.2f", tick() - dragStart), "s")
	return true
end

-- Backwards-compatible name: drag a column slowly (used by old callers).
local function dragThroughPoints(points)
	return dragColumn(points, 6, 0.12)
end

-- ===== GUI HELPERS =====
local function guiCenter(obj)
	if not obj or not obj:IsA("GuiObject") then return nil end
	local ok, pos, size = pcall(function()
		return obj.AbsolutePosition, obj.AbsoluteSize
	end)
	if not ok or not pos or not size or size.X <= 0 then return nil end
	return Vector2.new(pos.X + size.X / 2, pos.Y + size.Y / 2)
end

local function findTextObjects(needle)
	local found = {}
	local low = string.lower(needle)
	local function scan(parent)
		for _, obj in ipairs(parent:GetDescendants()) do
			if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and obj.Visible then
				local txt = string.lower(obj.Text or "")
				if txt ~= "" and string.find(txt, low, 1, true) then
					table.insert(found, obj)
				end
			end
		end
	end
	pcall(function() scan(player.PlayerGui) end)
	if #found == 0 then
		pcall(function() scan(game:GetService("CoreGui")) end)
	end
	return found
end

local function isMinigameOpen()
	return #findTextObjects("smooth") > 0
end

local function isProductChoiceOpen()
	-- Never during the minigame - the SMOOTH panel / old product text
	-- staying in the GUI was making AUTO spam Gold during SMOOTH.
	if isMinigameOpen() then return false end
	if #findTextObjects("they asked for") > 0 then return true end
	if #findTextObjects("add a product") > 0 then return true end
	if #findTextObjects("pick one for more cash") > 0 then return true end
	if #findTextObjects("perfect for this cut") > 0 then return true end
	return false
end

-- Fast % reader: cache the % TextLabel once, then just read .Text.
-- v11 re-scanned the whole GUI after every column, which was slow.
local smoothPctLabel = nil
local function getSmoothPercent()
	-- Fast path: cached label still exists and is a % label.
	if smoothPctLabel then
		local ok, txt = pcall(function() return smoothPctLabel.Text end)
		if ok and txt then
			local n = string.match(txt, "^(%d+)%%$")
			if n then return tonumber(n) end
			local m = string.match(txt, "(%d+)%%")
			if m then return tonumber(m) end
		end
		smoothPctLabel = nil
	end
	local best, exact = nil, nil
	pcall(function()
		-- PlayerGui only - the % bar is there, CoreGui scan was wasted time.
		for _, obj in ipairs(player.PlayerGui:GetDescendants()) do
			if obj:IsA("TextLabel") and obj.Visible then
				local txt = obj.Text or ""
				local n = string.match(txt, "^(%d+)%%$")
				if n and obj.AbsolutePosition.Y > camera.ViewportSize.Y * 0.65 then
					exact = tonumber(n)
					smoothPctLabel = obj
				end
				local m = string.match(txt, "(%d+)%%")
				if m and obj.AbsolutePosition.Y > camera.ViewportSize.Y * 0.65 then
					best = tonumber(m)
					if not smoothPctLabel then smoothPctLabel = obj end
				end
			end
		end
	end)
	return exact or best
end

local function containerText(obj)
	local parts = {}
	pcall(function()
		for _, d in ipairs(obj:GetDescendants()) do
			if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Visible and d.Text and d.Text ~= "" then
				table.insert(parts, string.lower(d.Text))
			end
		end
		if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and obj.Text and obj.Text ~= "" then
			table.insert(parts, string.lower(obj.Text))
		end
	end)
	local joined = table.concat(parts, " | ")
	return joined, string.gsub(joined, "%s+", "")
end

local function scanBottomButtons()
	local vp = camera.ViewportSize
	local out = {}
	pcall(function()
		for _, obj in ipairs(player.PlayerGui:GetDescendants()) do
			if obj:IsA("GuiObject") and obj.Visible then
				local size = obj.AbsoluteSize
				local pos = obj.AbsolutePosition
				if size.X >= 90 and size.X <= 400 and size.Y >= 70 and size.Y <= 260
					and pos.Y > vp.Y * 0.70 and pos.Y < vp.Y * 0.99 then
					local c = guiCenter(obj)
					if c then
						local dup = false
						for _, e in ipairs(out) do
							if (c - e.center).Magnitude < 20 then dup = true break end
						end
						if not dup then
							local txt, nospace = containerText(obj)
							table.insert(out, {obj = obj, center = c, text = txt, nospace = nospace, name = string.lower(obj.Name)})
						end
					end
				end
			end
		end
	end)
	table.sort(out, function(a, b) return a.center.X < b.center.X end)
	return out
end

-- Forward declaration: showMarker is defined in the DEBUG section
-- below, but GOLD DEBUG (here) calls it, so it must exist first.
local showMarker

-- Which bottom product button contains this tap point, if any?
local function findBottomButtonAt(pos)
	pos = toVector2(pos)
	local buttons = scanBottomButtons()
	local best, bestD = nil, 99999
	for _, b in ipairs(buttons) do
		local obj = b.obj
		local ok, ap, asz = pcall(function() return obj.AbsolutePosition, obj.AbsoluteSize end)
		if ok and ap and asz then
			if pos.X >= ap.X and pos.X <= ap.X + asz.X and pos.Y >= ap.Y and pos.Y <= ap.Y + asz.Y then
				return b
			end
		end
		local d = (b.center - pos).Magnitude
		if d < bestD then bestD, best = d, b end
	end
	if best and bestD < 100 then return best end
	return nil
end

-- GOLD DEBUG: user taps a product button with his finger.
-- Prints every bottom button seen, identifies the tapped one,
-- saves it ONLY if it is Gold Serum (+187% / gold in name/text).
local function handleGoldDebugTap(pos)
	pos = toVector2(pos)
	goldDebugCount = goldDebugCount + 1
	local n = goldDebugCount
	if not isProductChoiceOpen() then
		Status.Text = "Gold Debug #" .. n .. ": NOT product screen - open ADD A PRODUCT first"
		print("[BubbleAutoV15][GOLD-DEBUG] tap", n, "at", math.floor(pos.X), math.floor(pos.Y), "NOT product screen, ignoring - Gold debug only works on ADD A PRODUCT / THEY ASKED FOR")
		return false
	end
	local buttons = scanBottomButtons()
	for i, b in ipairs(buttons) do
		print("[BubbleAutoV15][GOLD-DEBUG] button[" .. i .. "]:", b.name, "|", b.text, "| centre", math.floor(b.center.X), math.floor(b.center.Y))
	end
	local b = findBottomButtonAt(pos)
	if not b then
		Status.Text = "Gold Debug #" .. n .. ": no product button at tap"
		print("[BubbleAutoV15][GOLD-DEBUG] tap", n, "at", math.floor(pos.X), math.floor(pos.Y), "no bottom button there, scanned", #buttons)
		showMarker(pos, false, tostring(n))
		return false
	end
	local isGold = string.find(b.nospace, "goldserum", 1, true) or string.find(b.text, "187", 1, true) or string.find(b.name, "gold", 1, true) or string.find(b.text, "gold serum", 1, true)
	local info = b.name .. " | " .. b.text
	print("[BubbleAutoV15][GOLD-DEBUG] tap", n, "at", math.floor(pos.X), math.floor(pos.Y), "->", info, "isGold:", isGold)
	if isGold then
		manualGoldPos = b.center
		manualGoldInfo = info
		lastManualGoldTap = tick()
		Status.Text = "Gold Debug #" .. n .. ": GOLD SAVED ⭐ " .. b.name
		print("[BubbleAutoV15][GOLD-DEBUG] GOLD SAVED at", math.floor(b.center.X), math.floor(b.center.Y), "- AUTO will tap this spot first")
		showMarker(pos, true, tostring(n))
		return true
	else
		Status.Text = "Gold Debug #" .. n .. ": NOT Gold - " .. b.name
		print("[BubbleAutoV15][GOLD-DEBUG] NOT Gold, that was", b.name, "- Gold was not saved, tap the +187% button instead")
		showMarker(pos, false, tostring(n))
		return false
	end
end

-- Manual Gold tap with DEBUG OFF: if you tap Gold yourself on the
-- product screen, save that spot so AUTO uses it next time, and
-- remember when it happened so SMOOTH opening confirms the pick.
local function checkManualGoldTap(pos)
	if isMinigameOpen() then return end
	if not isProductChoiceOpen() then return end
	local b = findBottomButtonAt(pos)
	if not b then return end
	local isGold = string.find(b.nospace, "goldserum", 1, true) or string.find(b.text, "187", 1, true) or string.find(b.name, "gold", 1, true)
	if isGold then
		manualGoldPos = b.center
		manualGoldInfo = b.name .. " | " .. b.text
		lastManualGoldTap = tick()
		Status.Text = "Gold picked manually ⭐ - saved for AUTO"
		print("[BubbleAutoV15] Manual Gold tap detected at", math.floor(b.center.X), math.floor(b.center.Y), "- saved, isGold:", isGold)
	end
end

local function findGoldSerumCenter()
	if isMinigameOpen() then return nil, "minigame open" end
	-- Saved Gold spot from GOLD DEBUG / manual tap comes first.
	if manualGoldPos then
		return manualGoldPos, "saved Gold spot"
	end
	local buttons = scanBottomButtons()
	for _, b in ipairs(buttons) do
		if string.find(b.nospace, "goldserum", 1, true) or string.find(b.text, "187", 1, true) then
			return b.center, "bottom +187%"
		end
	end
	for _, b in ipairs(buttons) do
		if string.find(b.name, "gold", 1, true) then
			return b.center, "bottom name gold"
		end
	end
	local objs = findTextObjects("gold serum")
	for _, obj in ipairs(objs) do
		local c = guiCenter(obj)
		if c and c.Y > camera.ViewportSize.Y * 0.70 then
			return c, "text label"
		end
	end
	return nil, "scanned " .. #buttons .. " bottom buttons, none +187%/gold"
end

local function doGoldPick()
	if isMinigameOpen() then
		-- If you just tapped Gold manually, SMOOTH opening confirms it.
		if tick() - lastManualGoldTap < 10 then
			Status.Text = "Status: Gold Serum picked manually ⭐"
			print("[BubbleAutoV15] Gold Serum picked manually, SMOOTH open")
		end
		return false
	end -- silent, no spam
	if tick() - lastGoldTap < 1 then return false end
	local center, how = findGoldSerumCenter()
	if not center then
		-- Only print once every 5s, so the console is not spammed.
		if tick() - lastGoldFailPrint > 5 then
			lastGoldFailPrint = tick()
			Status.Text = "Status: Gold not found (" .. tostring(how) .. ")"
			print("[BubbleAutoV15] Gold Serum not found:", how)
		end
		return false
	end
	Status.Text = "Status: Tapping Gold Serum (" .. how .. ")"
	print("[BubbleAutoV15] Gold Serum at", math.floor(center.X), math.floor(center.Y), "via", how)
	lastGoldTap = tick()
	tapAt(center, 0.16)
	task.wait(0.7)
	-- Success = product choice closed (or SMOOTH opened). Do NOT use
	-- findGoldSerumCenter here - it returns the saved spot even after
	-- a successful tap, so it would never say "gone".
	if not isProductChoiceOpen() then
		Status.Text = "Status: Gold Serum picked ⭐"
		return true
	end
	-- Saved spot did not work - clear it and fall back to the +187% scan.
	if how == "saved Gold spot" then
		manualGoldPos = nil
		print("[BubbleAutoV15] Saved Gold spot failed, cleared - falling back to +187% scan")
		center, how = findGoldSerumCenter()
		if not center then return false end
		tapAt(center, 0.22)
		task.wait(0.7)
		if not isProductChoiceOpen() then
			Status.Text = "Status: Gold Serum picked ⭐"
			return true
		end
		Status.Text = "Status: Gold tap failed at " .. math.floor(center.X) .. "," .. math.floor(center.Y)
		return false
	end
	tapAt(center, 0.22)
	task.wait(0.7)
	if not isProductChoiceOpen() then
		Status.Text = "Status: Gold Serum picked ⭐"
		return true
	end
	Status.Text = "Status: Gold tap failed at " .. math.floor(center.X) .. "," .. math.floor(center.Y)
	return false
end

-- ===== CUSTOMER HEAD / WHITE CIRCLE =====
local function isPlayerCharacter(model)
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character == model then return true end
	end
	return false
end

-- Cache the customer head for 3s: scanning all of workspace every
-- tap / every drag pass is slow on mobile and was stalling DEBUG.
local cachedHeadPos, cachedHeadName, cachedHeadTime = nil, nil, 0
local function getCustomerHeadPos()
	if cachedHeadPos and tick() - cachedHeadTime < 3 then
		return cachedHeadPos, cachedHeadName
	end
	local vp = camera.ViewportSize
	if vp.X < 10 or vp.Y < 10 then return nil, "no viewport" end
	local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
	local bestPos, bestScore, bestName = nil, math.huge, ""
	for _, model in ipairs(workspace:GetDescendants()) do
		if model:IsA("Model") and not isPlayerCharacter(model) then
			local head = model:FindFirstChild("Head")
			local hum = model:FindFirstChildOfClass("Humanoid")
			if head and hum and head:IsA("BasePart") then
				local vec, onScreen = camera:WorldToViewportPoint(head.Position)
				if onScreen and vec.Z > 0 then
					local sp = Vector2.new(vec.X, vec.Y)
					local d = (sp - center).Magnitude
					local score = d
					local lname = string.lower(model.Name)
					if string.find(lname, "customer") or string.find(lname, "client") or string.find(lname, "duchess") or string.find(lname, "vale") or string.find(lname, "goldberg") then
						score = score - 10000
					end
					if d < vp.X * 0.45 and score < bestScore then
						bestScore = score
						bestPos = sp
						bestName = model.Name
					end
				end
			end
		end
	end
	if bestPos then
		cachedHeadPos, cachedHeadName, cachedHeadTime = bestPos, bestName, tick()
		return bestPos, bestName
	end
	local fb = Vector2.new(vp.X * 0.52, vp.Y * 0.51)
	cachedHeadPos, cachedHeadName, cachedHeadTime = fb, "fallback", tick()
	return fb, "fallback"
end

-- ===== FIND DROPS - ONLY Frame named "Drop" =====
-- Returns ordered points {pos, name, class}, source, and column groups.
local function findDropPoints()
	local vp = camera.ViewportSize
	local headPos, headName = getCustomerHeadPos()
	local circleCenter = headPos or Vector2.new(vp.X * 0.52, vp.Y * 0.51)
	local radius = vp.Y * 0.45

	local function insideCircle(p)
		if p.Y < vp.Y * MIN_TAP_Y then return false end
		return (p - circleCenter).Magnitude <= radius
	end

	-- 1) EXACT Drops: Frame, Name == "Drop", ~1.5%-7% of screen width.
	--    On your 832px view that is 12-58px, and the real Drop is 26px.
	--    Zone is 207px (25%) and Hand is 70px (8.4%) - both excluded by size.
	local drops = {}
	local totalDropNamed = 0
	pcall(function()
		for _, parent in ipairs({player.PlayerGui, game:GetService("CoreGui")}) do
			for _, obj in ipairs(parent:GetDescendants()) do
				if obj:IsA("Frame") and string.lower(obj.Name) == "drop" then
					totalDropNamed = totalDropNamed + 1
					if obj.Visible then
						local size = obj.AbsoluteSize
						if size.X >= vp.X * 0.015 and size.X <= vp.X * 0.07
							and size.Y >= vp.Y * 0.03 and size.Y <= vp.Y * 0.15 then
							local c = guiCenter(obj)
							if c and insideCircle(c) then
								table.insert(drops, {pos = c, name = obj.Name, class = obj.ClassName})
							end
						end
					end
				end
			end
		end
	end)
	print("[BubbleAutoV15] Drop frames in GUI:", totalDropNamed, "inside circle:", #drops)

	local function orderPoints(points)
		table.sort(points, function(a, b) return a.pos.X < b.pos.X end)
		local cols = {}
		for _, p in ipairs(points) do
			local placed = false
			for _, col in ipairs(cols) do
				if math.abs(p.pos.X - col.x) < vp.X * 0.04 then
					table.insert(col.points, p)
					placed = true
					break
				end
			end
			if not placed then table.insert(cols, {x = p.pos.X, points = {p}}) end
		end
		table.sort(cols, function(a, b) return a.x < b.x end)
		local out = {}
		for _, col in ipairs(cols) do
			table.sort(col.points, function(a, b) return a.pos.Y < b.pos.Y end)
			for _, p in ipairs(col.points) do table.insert(out, p) end
		end
		return out, cols
	end

	if #drops >= 1 then
		-- De-dupe centres <15px apart (Drop is 26px, real Drops are >50px apart)
		local uniq = {}
		for _, d in ipairs(drops) do
			local dup = false
			for _, u in ipairs(uniq) do
				if (d.pos - u.pos).Magnitude < 15 then dup = true break end
			end
			if not dup then table.insert(uniq, d) end
		end
		local ordered, cols = orderPoints(uniq)
		return ordered, cols, "Drop " .. #ordered
	end

	-- 2) Fallback only if NO Drop exists: ImageLabel named "serum" (gold fill)
	local serums = {}
	pcall(function()
		for _, obj in ipairs(player.PlayerGui:GetDescendants()) do
			if obj:IsA("ImageLabel") and string.lower(obj.Name) == "serum" and obj.Visible then
				local size = obj.AbsoluteSize
				if size.X >= vp.X * 0.015 and size.X <= vp.X * 0.07 then
					local c = guiCenter(obj)
					if c and insideCircle(c) then
						table.insert(serums, {pos = c, name = obj.Name, class = obj.ClassName})
					end
				end
			end
		end
	end)
	if #serums >= 1 then
		local uniq = {}
		for _, d in ipairs(serums) do
			local dup = false
			for _, u in ipairs(uniq) do
				if (d.pos - u.pos).Magnitude < 15 then dup = true break end
			end
			if not dup then table.insert(uniq, d) end
		end
		local ordered, cols = orderPoints(uniq)
		return ordered, cols, "serum " .. #ordered
	end

	-- 3) Last resort: video-measured grid, 3 cols x 4 rows inside the circle
	local hx, hy = circleCenter.X, circleCenter.Y
	local out = {}
	for _, ox in ipairs({-0.06, 0.02, 0.10}) do
		for _, oy in ipairs({-0.40, -0.23, -0.06, 0.11}) do
			local p = Vector2.new(hx + vp.X * ox, hy + vp.Y * oy)
			if insideCircle(p) then
				table.insert(out, {pos = p, name = "fallback", class = "grid"})
			end
		end
	end
	local ordered, cols = orderPoints(out)
	return ordered, cols, "fallback grid (" .. tostring(headName) .. ")"
end

local function dropStillThere(pos)
	local vp = camera.ViewportSize
	local found = false
	pcall(function()
		for _, obj in ipairs(player.PlayerGui:GetDescendants()) do
			if obj:IsA("Frame") and string.lower(obj.Name) == "drop" and obj.Visible then
				local c = guiCenter(obj)
				if c and (c - pos).Magnitude < vp.X * 0.03 then
					found = true
					break
				end
			end
		end
	end)
	return found
end

local function tapOrSwipeDrop(point)
	local pos = point.pos
	tapAt(pos, 0.12)
	task.wait(0.05)
	if dropStillThere(pos) and isMinigameOpen() then
		-- Tap did not pop it - tiny swipe down through its Zone.
		print("[BubbleAutoV15] Drop still there at", math.floor(pos.X), math.floor(pos.Y), "- swiping down")
		swipeDownFrom(pos)
	end
end

local function sweepPoints()
	local vp = camera.ViewportSize
	local headPos = getCustomerHeadPos()
	local cx, cy = headPos.X, headPos.Y
	local out = {}
	for _, ox in ipairs({-0.10, -0.03, 0.04, 0.11}) do
		for _, oy in ipairs({-0.38, -0.24, -0.10, 0.04, 0.16}) do
			local p = Vector2.new(cx + vp.X * ox, cy + vp.Y * oy)
			if p.Y >= vp.Y * MIN_TAP_Y and (p - Vector2.new(cx, cy)).Magnitude <= vp.Y * 0.45 then
				table.insert(out, {pos = p, name = "sweep", class = "grid"})
			end
		end
	end
	return out
end

-- ===== DEBUG =====
showMarker = function(pos, matched, label)
	pcall(function()
		local m = Instance.new("Frame")
		m.Size = UDim2.new(0, 28, 0, 28)
		m.Position = UDim2.new(0, pos.X - 14, 0, pos.Y - 14)
		m.BackgroundColor3 = matched and Color3.fromRGB(40, 200, 80) or Color3.fromRGB(230, 50, 50)
		m.BackgroundTransparency = 0.15
		m.BorderSizePixel = 0
		m.ZIndex = 1000
		m.Parent = ScreenGui
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = m
		local t = Instance.new("TextLabel")
		t.Size = UDim2.new(1, 0, 1, 0)
		t.BackgroundTransparency = 1
		t.Text = label
		t.TextColor3 = Color3.fromRGB(255, 255, 255)
		t.TextSize = 14
		t.Font = Enum.Font.GothamBold
		t.ZIndex = 1001
		t.Parent = m
		task.delay(3, function() pcall(function() m:Destroy() end) end)
	end)
end

local function handleDebugTap(pos)
	pos = toVector2(pos)
	-- Gold ONLY if the product screen is actually open. v13 also
	-- routed any tap in the bottom 30% to Gold, so hairstyle cards
	-- ("shape-up", "taper", "scissor trim"...) were listed as
	-- "product buttons" and Gold was never saved.
	if isProductChoiceOpen() then
		handleGoldDebugTap(pos)
		return
	end
	debugTapCount = debugTapCount + 1
	local n = debugTapCount
	local guiList = {}
	pcall(function()
		guiList = player.PlayerGui:GetGuiObjectsAtPosition(pos.X, pos.Y)
	end)
	-- Prefer a Drop in the list for the first line, otherwise gui[1].
	local firstName, firstClass, firstSize = "none", "-", ""
	local dropHere = false
	for _, obj in ipairs(guiList) do
		if obj:IsDescendantOf(ScreenGui) then continue end
		if string.lower(obj.Name) == "drop" then
			dropHere = true
			firstName, firstClass, firstSize = obj.Name, obj.ClassName, math.floor(obj.AbsoluteSize.X) .. "x" .. math.floor(obj.AbsoluteSize.Y)
			break
		end
	end
	for i, obj in ipairs(guiList) do
		if obj:IsDescendantOf(ScreenGui) then continue end
		local txt = ""
		if obj:IsA("TextLabel") or obj:IsA("TextButton") then txt = obj.Text or "" end
		print("[BubbleAutoV15][DEBUG] tap", n, "at", math.floor(pos.X), math.floor(pos.Y), "gui[" .. i .. "]:", obj.ClassName .. ":" .. obj.Name .. " text='" .. txt .. "' size=" .. math.floor(obj.AbsoluteSize.X) .. "x" .. math.floor(obj.AbsoluteSize.Y))
		if firstName == "none" and i == 1 then
			firstName, firstClass, firstSize = obj.Name, obj.ClassName, math.floor(obj.AbsoluteSize.X) .. "x" .. math.floor(obj.AbsoluteSize.Y)
		end
	end
	if #guiList == 0 then
		print("[BubbleAutoV15][DEBUG] tap", n, "at", math.floor(pos.X), math.floor(pos.Y), "gui: NONE")
	end
	print("[BubbleAutoV15][DEBUG] tap", n, "Drop at this spot:", dropHere)
	local debugStart = tick()
	local points = findDropPoints()
	print("[BubbleAutoV15][DEBUG] tap", n, "findDropPoints took", string.format("%.2f", tick() - debugStart), "s, points:", #points)
	local nearest, nearestD = nil, 99999
	for _, p in ipairs(points) do
		local d = (p.pos - pos).Magnitude
		if d < nearestD then nearestD, nearest = d, p end
	end
	local matched = nearest and nearestD < 40
	local info = firstName .. " (" .. firstClass .. ") " .. firstSize
	if matched then
		Status.Text = "Debug #" .. n .. ": MATCHED " .. info
		print("[BubbleAutoV15][DEBUG] MATCHED Drop", nearest.name, "dist", math.floor(nearestD))
	else
		Status.Text = "Debug #" .. n .. ": MISSED " .. info .. " - added"
		print("[BubbleAutoV15][DEBUG] MISSED - nearest Drop was", nearest and math.floor(nearestD) or "none", "px away. Added to auto list.")
		table.insert(debugTaps, {pos = pos, info = info})
	end
	showMarker(pos, matched, tostring(n))
	DebugBtn.Text = "🔍 DEBUG: ON (" .. #debugTaps .. ")"
	print("[BubbleAutoV15][DEBUG] tap count:", n, "saved taps:", #debugTaps)
end

-- Helper: input.Position is a Vector3, Drop / button centres are
-- Vector2. Vector2 - Vector3 errors, so convert once, here.
toVector2 = function(p)
	if typeof(p) == "Vector2" then return p end
	if typeof(p) == "Vector3" then return Vector2.new(p.X, p.Y) end
	return Vector2.new(0, 0)
end

_G.BubbleAutoInputConn = UserInputService.InputBegan:Connect(function(input, gameProcessed)
	-- Old script safety net: if a newer version loaded, this handler
	-- must stop. Without this, an old handler kept running forever.
	if _G.BubbleAutoRunId ~= RUN_ID then return end
	if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
	local pos = toVector2(input.Position)
	-- Taps inside the log window are for selecting/copying text, ignore them.
	if LogFrame.Visible then
		local fp, fs = LogFrame.AbsolutePosition, LogFrame.AbsoluteSize
		if pos.X >= fp.X and pos.X <= fp.X + fs.X and pos.Y >= fp.Y and pos.Y <= fp.Y + fs.Y then return end
	end
	-- Manual Gold tap, DEBUG OFF: if the product screen is open and
	-- you tap a bottom product button yourself, save it if it is Gold.
	if not debugEnabled and not isAutoTapping and tick() - lastAutoTapTime >= 0.4 then
		if pos.Y > camera.ViewportSize.Y * 0.70 and pos.Y >= camera.ViewportSize.Y * MIN_TAP_Y then
			task.spawn(function() pcall(checkManualGoldTap, pos) end)
		end
	end
	if not debugEnabled then return end
	if isAutoTapping then return end
	if tick() - lastAutoTapTime < 0.4 then return end
	if MainFrame.Visible then
		local fp, fs = MainFrame.AbsolutePosition, MainFrame.AbsoluteSize
		if pos.X >= fp.X and pos.X <= fp.X + fs.X and pos.Y >= fp.Y and pos.Y <= fp.Y + fs.Y then return end
	end
	if MiniBtn.Visible then
		local fp, fs = MiniBtn.AbsolutePosition, MiniBtn.AbsoluteSize
		if pos.X >= fp.X and pos.X <= fp.X + fs.X and pos.Y >= fp.Y and pos.Y <= fp.Y + fs.Y then return end
	end
	if LogFrame.Visible then
		local fp, fs = LogFrame.AbsolutePosition, LogFrame.AbsoluteSize
		if pos.X >= fp.X and pos.X <= fp.X + fs.X and pos.Y >= fp.Y and pos.Y <= fp.Y + fs.Y then return end
	end
	if pos.Y < camera.ViewportSize.Y * MIN_TAP_Y then return end
	task.spawn(function()
		local ok, err = pcall(handleDebugTap, pos)
		if not ok then
			print("[BubbleAutoV15][DEBUG] ERROR:", tostring(err))
			Status.Text = "Debug error - see COPY LOG"
		end
	end)
end)

-- ===== CYCLE - DRAG first (mobile), TAP only as fallback =====
local function doDragPass(cols, stepPx, dwell, label)
	local pctBeforePass = getSmoothPercent() or 0
	local dragged = 0
	for ci, col in ipairs(cols) do
		if _G.BubbleAutoStop or _G.BubbleAutoRunId ~= RUN_ID then break end
		if not isMinigameOpen() then break end
		if #col.points >= 1 then
			Status.Text = "Status: " .. label .. " col " .. ci .. "/" .. #cols .. " (" .. (getSmoothPercent() or 0) .. "%)"
			dragColumn(col.points, stepPx, dwell)
			dragged = dragged + #col.points
			task.wait(0.25)
			local pctNow = getSmoothPercent() or pctBeforePass
			print("[BubbleAutoV15] " .. label .. " col", ci, "pct:", pctNow)
			if pctNow >= 95 then break end
		end
	end
	task.wait(0.4)
	return getSmoothPercent() or pctBeforePass, dragged
end

local function doCycle()
	if isBusy then return false end
	if _G.BubbleAutoStop or _G.BubbleAutoRunId ~= RUN_ID then return false end
	isBusy = true

	if not isMinigameOpen() then
		Status.Text = "Status: Waiting for mini-game..."
		isBusy = false
		return false
	end

	local pctBefore = getSmoothPercent() or 0
	local pctAfter = pctBefore
	local totalDone = 0

	if dragMode then
		-- DRAG MODE: re-scan, then drag each column slowly, left to right.
		-- No tapping first - a tap Down+Up can reset the drag state.
		for pass = 1, 2 do
			if _G.BubbleAutoStop or _G.BubbleAutoRunId ~= RUN_ID then break end
			if not isMinigameOpen() then break end
			if pctAfter >= 95 then break end
			local points, cols, source = findDropPoints()
			if #points == 0 then break end
			Status.Text = "Status: Drag pass " .. pass .. " - " .. #points .. " Drops (" .. source .. ") " .. pctAfter .. "%"
			print("[BubbleAutoV15] drag pass", pass, "Drops:", #points, "source:", source, "pct:", pctAfter)
			for _, p in ipairs(points) do
				print("[BubbleAutoV15] Drop", math.floor(p.pos.X), math.floor(p.pos.Y), p.name)
			end
			local stepPx, dwell = 6, 0.12
			if pass == 2 then stepPx, dwell = 4, 0.18 end
			local pctPass, n = doDragPass(cols, stepPx, dwell, "Drag pass " .. pass)
			totalDone = totalDone + n
			pctAfter = pctPass
			print("[BubbleAutoV15] pct after drag pass", pass, ":", pctAfter)
			-- If the first pass moved the %, a 2nd pass is only needed
			-- if we are still under 90%. If the 1st pass moved nothing
			-- at all, the 2nd slower pass is the retry.
			if pctAfter >= 90 then break end
			-- Re-scan before pass 2, so new / remaining Drops are used.
			task.wait(0.3)
		end
	else
		-- TAP MODE (v10 style): tap each Drop, swipe if still there.
		for round = 1, 3 do
			if _G.BubbleAutoStop or _G.BubbleAutoRunId ~= RUN_ID then break end
			if not isMinigameOpen() then break end
			local points, cols, source = findDropPoints()
			for _, dt in ipairs(debugTaps) do
				local near = false
				for _, p in ipairs(points) do
					if (p.pos - dt.pos).Magnitude < 30 then near = true break end
				end
				if not near then
					table.insert(points, {pos = dt.pos, name = "debug", class = "manual"})
				end
			end
			if #points == 0 then break end
			Status.Text = "Status: Round " .. round .. " tapping " .. #points .. " (" .. source .. ") " .. pctAfter .. "%"
			for _, p in ipairs(points) do
				if _G.BubbleAutoStop or _G.BubbleAutoRunId ~= RUN_ID then break end
				if not isMinigameOpen() then break end
				tapOrSwipeDrop(p)
				totalDone = totalDone + 1
			end
			task.wait(0.4)
			pctAfter = getSmoothPercent() or pctAfter
			if pctAfter >= 95 or not isMinigameOpen() then break end
		end
	end

	-- Tap fallback: if drags did not fill it, tap any Drop still there.
	if pctAfter < 90 and isMinigameOpen() then
		Status.Text = "Status: Tap fallback, " .. pctAfter .. "%..."
		print("[BubbleAutoV15] tap fallback - pct still", pctAfter)
		local points, cols, source = findDropPoints()
		for _, p in ipairs(points) do
			if _G.BubbleAutoStop or _G.BubbleAutoRunId ~= RUN_ID then break end
			if not isMinigameOpen() then break end
			if dropStillThere(p.pos) then
				tapOrSwipeDrop(p)
				totalDone = totalDone + 1
			end
		end
		task.wait(0.4)
		pctAfter = getSmoothPercent() or pctAfter
	end

	-- Sweep last resort
	if pctAfter < 90 and isMinigameOpen() then
		Status.Text = "Status: Sweeping circle, " .. pctAfter .. "%..."
		for _, p in ipairs(sweepPoints()) do
			if _G.BubbleAutoStop or _G.BubbleAutoRunId ~= RUN_ID then break end
			if not isMinigameOpen() then break end
			tapAt(p.pos, 0.16)
			totalDone = totalDone + 1
		end
		task.wait(0.4)
		pctAfter = getSmoothPercent() or pctAfter
	end

	Status.Text = "Status: Done " .. pctBefore .. "% -> " .. pctAfter .. "% (" .. totalDone .. ")"
	isBusy = false
	return true
end

AutoBtn.MouseButton1Click:Connect(function()
	autoEnabled = not autoEnabled
	if autoEnabled then
		AutoBtn.Text = "AUTO: ON"
		AutoBtn.BackgroundColor3 = Color3.fromRGB(40, 180, 90)
	else
		AutoBtn.Text = "AUTO: OFF"
		AutoBtn.BackgroundColor3 = Color3.fromRGB(180, 40, 40)
		Status.Text = "Status: Ready - DRAG mode"
	end
end)

-- ===== COPY LOG =====
local function buildLogText()
	local vp = camera.ViewportSize
	-- Only report % when SMOOTH is actually open, otherwise a random
	-- % label elsewhere in the UI (e.g. "100%") is misleading.
	local pctText = "- (no minigame)"
	pcall(function()
		if isMinigameOpen() then
			pctText = tostring(getSmoothPercent() or 0)
		end
	end)
	local header = table.concat({
		"Bubble Auto v15 log - " .. os.date("%Y-%m-%d %H:%M:%S"),
		"Viewport: " .. math.floor(vp.X) .. "x" .. math.floor(vp.Y),
		"Mode: " .. (dragMode and "DRAG" or "TAP") .. " | AUTO: " .. (autoEnabled and "ON" or "OFF"),
		"Gold saved: " .. (manualGoldPos and ("YES at " .. math.floor(manualGoldPos.X) .. "," .. math.floor(manualGoldPos.Y) .. " (" .. manualGoldInfo .. ")") or "no"),
		"Last %: " .. pctText .. " | log lines: " .. #logLines,
		"---",
	}, "\n")
	local body = table.concat(logLines, "\n")
	local text = header .. "\n" .. body
	-- Keep it pasteable - cap at ~12000 chars, keep the newest lines.
	if #text > 12000 then
		text = header .. "\n... (older lines cut, last 12000 chars) ...\n" .. string.sub(text, -12000)
	end
	return text
end

local function copyLog()
	local text = buildLogText()
	-- 1. Try the executor clipboard (Delta: setclipboard).
	local copied = false
	if typeof(setclipboard) == "function" then
		copied = pcall(setclipboard, text)
	elseif typeof(toclipboard) == "function" then
		copied = pcall(toclipboard, text)
	end
	-- 2. Always show the log window, so you can long-press / Select All /
	-- Copy even if setclipboard did not work on your phone.
	LogBox.Text = text
	LogFrame.Visible = true
	-- Use origPrint for this one, so the "copied" line does not add
	-- itself to the log after we just built it.
	if copied then
		Status.Text = "Status: Log copied 📋 " .. #logLines .. " lines - paste in chat"
		origPrint("[BubbleAutoV15] COPY LOG - copied", #logLines, "lines to clipboard")
	else
		Status.Text = "Status: Clipboard failed - log open, long-press to copy"
		origPrint("[BubbleAutoV15] COPY LOG - setclipboard not available, log window opened,", #logLines, "lines")
	end
end

CopyBtn.MouseButton1Click:Connect(function()
	task.spawn(function() pcall(copyLog) end)
end)

TapBtn.MouseButton1Click:Connect(function()
	task.spawn(function() pcall(doCycle) end)
end)

ModeBtn.MouseButton1Click:Connect(function()
	dragMode = not dragMode
	if dragMode then
		ModeBtn.Text = "MODE: DRAG"
		ModeBtn.BackgroundColor3 = Color3.fromRGB(40, 120, 200)
		TapBtn.Text = "DRAG ONCE"
		Status.Text = "Status: Mode DRAG - slow column drags"
	else
		ModeBtn.Text = "MODE: TAP"
		ModeBtn.BackgroundColor3 = Color3.fromRGB(120, 120, 120)
		TapBtn.Text = "TAP ONCE"
		Status.Text = "Status: Mode TAP - tap each Drop"
	end
	print("[BubbleAutoV15] Mode:", dragMode and "DRAG" or "TAP")
end)

GoldBtn.MouseButton1Click:Connect(function()
	task.spawn(function() pcall(doGoldPick) end)
end)

DebugBtn.MouseButton1Click:Connect(function()
	debugEnabled = not debugEnabled
	if debugEnabled then
		debugTaps = {}
		debugTapCount = 0
		DebugBtn.Text = "🔍 DEBUG: ON (0)"
		DebugBtn.BackgroundColor3 = Color3.fromRGB(40, 180, 90)
		Status.Text = "Debug ON - tap a missed bubble with your finger"
		print("[BubbleAutoV15] DEBUG ON - tap missed bubbles, they will be identified + saved")
	else
		DebugBtn.Text = "🔍 DEBUG: OFF"
		DebugBtn.BackgroundColor3 = Color3.fromRGB(90, 90, 110)
		Status.Text = "Debug OFF - checked " .. debugTapCount .. " taps, saved " .. #debugTaps .. " missed, Gold " .. (manualGoldPos and "SAVED" or "none")
		print("[BubbleAutoV15] DEBUG OFF - checked", debugTapCount, "taps, saved", #debugTaps, "missed bubbles, Gold saved:", manualGoldPos ~= nil)
	end
end)

task.spawn(function()
	while _G.BubbleAutoRunId == RUN_ID and not _G.BubbleAutoStop do
		if autoEnabled and not isBusy then
			-- SMOOTH FIRST - never try Gold during the minigame.
			if isMinigameOpen() then
				pcall(doCycle)
			elseif isProductChoiceOpen() then
				pcall(doGoldPick)
			else
				Status.Text = "Status: Waiting..."
			end
		end
		task.wait(0.5)
	end
end)

print("[BubbleAutoV15] Loaded - old script killed, Vector2 fix, DRAG works")
