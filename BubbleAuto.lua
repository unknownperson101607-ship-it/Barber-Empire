-- Bubble Auto v10 - Barber Empire | DROP only, TAP + short swipe, DEBUG fixed
-- Your debug screenshots proved the real object:
--   Tap at 368,68 -> gui[2]: Frame:Drop size=26x26
--   Tap at 288,306 -> gui[1]: ImageLabel:serum size=22x22 (gold fill inside a Drop)
--   Tap at 475,127 -> gui[1]: Frame:Zone size=204x204 (the big zone, NOT a bubble)
--   Plus: TextButton:ApplyCatch size=832x353 (full-screen drag catcher)
--   Plus: ImageLabel:Hand size=70x70 (tutorial hand, on top of a Drop)
-- So a bubble is EXACTLY a Frame named "Drop", about 3% of screen width
-- (26px on your 832px-wide view). v9 counted 18 "bubbles" in your last
-- screenshot when only 10 gold circles are visible - it was also counting
-- Zone (207px), Hand (70px) and other round frames. v10 counts ONLY Drop.
--
-- Why tap alone only got 6%:
-- The game says "Drag down each line of drops" and it listens for drags
-- on the full-screen ApplyCatch button. A pure Down+Up tap barely registers.
-- v10 still starts with a tap on each Drop, but if that Drop is still there
-- after the tap, it does a tiny 10%-of-screen-height swipe DOWN from that
-- Drop (Down, move down, Up). That is still per-bubble, touch only, no
-- long drag, no top tap. If % is still low after that, it does one full
-- drag down each column, top Drop to bottom Drop - the game's intended move.
--
-- Other v9 bugs fixed from your logs:
-- 1. DEBUG tap numbering: every tap said "tap 1", and DEBUG OFF saved 0 taps.
--    n was #debugTaps+1, and matched taps were never saved, so n never grew.
--    v10 has a separate debugTapCount that grows on every manual tap.
-- 2. "Gold Serum not found: minigame open" spammed every 0.5s during the
--    minigame. AUTO was trying Gold while SMOOTH was open. v10 checks
--    SMOOTH FIRST in AUTO, and never tries Gold during the minigame.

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
_G.BubbleAutoStop = false
local RUN_ID = tick() + math.random()
_G.BubbleAutoRunId = RUN_ID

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
			if child.Name == "BubbleAutoV5" or child.Name == "BubbleAutoV6" or child.Name == "BubbleAutoV7" or child.Name == "BubbleAutoV8" or child.Name == "BubbleAutoV9" or child.Name == "BubbleAutoV10" then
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

-- ===== GUI =====
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "BubbleAutoV10"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.DisplayOrder = 999
ScreenGui.IgnoreGuiInset = true
ScreenGui.Parent = guiParent

local MainFrame = Instance.new("Frame")
MainFrame.Size = UDim2.new(0, 250, 0, 230)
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
Title.Text = "🫧 Bubble Auto v10 - DROP"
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
local TapBtn = makeButton("TapBtn", "TAP ONCE", 102, Color3.fromRGB(40, 180, 90))
local GoldBtn = makeButton("GoldBtn", "⭐ GOLD SERUM", 142, Color3.fromRGB(220, 170, 0))
local DebugBtn = makeButton("DebugBtn", "🔍 DEBUG: OFF", 182, Color3.fromRGB(90, 90, 110))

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
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			moved = math.max(math.abs(delta.X), math.abs(delta.Y))
			target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			if moved < 12 and onTap then onTap() end
		end
	end)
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

-- Full drag through a list of points in order (one column, top to bottom).
local function dragThroughPoints(points)
	if #points == 0 then return false end
	local first = points[1].pos
	local last = points[#points].pos
	local vp = camera.ViewportSize
	if first.Y < vp.Y * MIN_TAP_Y then return false end
	local id = nextTouchId()
	isAutoTapping = true
	lastAutoTapTime = tick()
	sendTouch(id, TOUCH_DOWN, first.X, first.Y)
	task.wait(0.10)
	for _, p in ipairs(points) do
		sendTouch(id, TOUCH_MOVE, p.pos.X, p.pos.Y)
		task.wait(0.03)
	end
	-- A little past the last Drop, so the drag passes right through it.
	sendTouch(id, TOUCH_MOVE, last.X, last.Y + vp.Y * 0.05)
	task.wait(0.04)
	sendTouch(id, TOUCH_UP, last.X, last.Y + vp.Y * 0.05)
	task.wait(0.08)
	isAutoTapping = false
	return true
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

local function getSmoothPercent()
	local best, exact = nil, nil
	pcall(function()
		for _, parent in ipairs({player.PlayerGui, game:GetService("CoreGui")}) do
			for _, obj in ipairs(parent:GetDescendants()) do
				if obj:IsA("TextLabel") and obj.Visible then
					local txt = obj.Text or ""
					local n = string.match(txt, "^(%d+)%%$")
					if n and obj.AbsolutePosition.Y > camera.ViewportSize.Y * 0.65 then
						exact = tonumber(n)
					end
					local m = string.match(txt, "(%d+)%%")
					if m and obj.AbsolutePosition.Y > camera.ViewportSize.Y * 0.65 then
						best = tonumber(m)
					end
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

local function findGoldSerumCenter()
	if isMinigameOpen() then return nil, "minigame open" end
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
	if isMinigameOpen() then return false end -- silent, no spam
	if tick() - lastGoldTap < 1 then return false end
	local center, how = findGoldSerumCenter()
	if not center then
		-- Only print once every 5s, so the console is not spammed.
		if tick() - lastGoldFailPrint > 5 then
			lastGoldFailPrint = tick()
			Status.Text = "Status: Gold not found (" .. tostring(how) .. ")"
			print("[BubbleAutoV10] Gold Serum not found:", how)
		end
		return false
	end
	Status.Text = "Status: Tapping Gold Serum (" .. how .. ")"
	print("[BubbleAutoV10] Gold Serum at", math.floor(center.X), math.floor(center.Y), "via", how)
	lastGoldTap = tick()
	tapAt(center, 0.16)
	task.wait(0.7)
	if not findGoldSerumCenter() then
		Status.Text = "Status: Gold Serum picked ⭐"
		return true
	end
	tapAt(center, 0.22)
	task.wait(0.7)
	if not findGoldSerumCenter() and not isProductChoiceOpen() then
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

local function getCustomerHeadPos()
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
	if bestPos then return bestPos, bestName end
	return Vector2.new(vp.X * 0.52, vp.Y * 0.51), "fallback"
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
	print("[BubbleAutoV10] Drop frames in GUI:", totalDropNamed, "inside circle:", #drops)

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
		print("[BubbleAutoV10] Drop still there at", math.floor(pos.X), math.floor(pos.Y), "- swiping down")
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
local function showMarker(pos, matched, label)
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
		print("[BubbleAutoV10][DEBUG] tap", n, "at", math.floor(pos.X), math.floor(pos.Y), "gui[" .. i .. "]:", obj.ClassName .. ":" .. obj.Name .. " text='" .. txt .. "' size=" .. math.floor(obj.AbsoluteSize.X) .. "x" .. math.floor(obj.AbsoluteSize.Y))
		if firstName == "none" and i == 1 then
			firstName, firstClass, firstSize = obj.Name, obj.ClassName, math.floor(obj.AbsoluteSize.X) .. "x" .. math.floor(obj.AbsoluteSize.Y)
		end
	end
	if #guiList == 0 then
		print("[BubbleAutoV10][DEBUG] tap", n, "at", math.floor(pos.X), math.floor(pos.Y), "gui: NONE")
	end
	print("[BubbleAutoV10][DEBUG] tap", n, "Drop at this spot:", dropHere)
	local points = findDropPoints()
	local nearest, nearestD = nil, 99999
	for _, p in ipairs(points) do
		local d = (p.pos - pos).Magnitude
		if d < nearestD then nearestD, nearest = d, p end
	end
	local matched = nearest and nearestD < 40
	local info = firstName .. " (" .. firstClass .. ") " .. firstSize
	if matched then
		Status.Text = "Debug #" .. n .. ": MATCHED " .. info
		print("[BubbleAutoV10][DEBUG] MATCHED Drop", nearest.name, "dist", math.floor(nearestD))
	else
		Status.Text = "Debug #" .. n .. ": MISSED " .. info .. " - added"
		print("[BubbleAutoV10][DEBUG] MISSED - nearest Drop was", nearest and math.floor(nearestD) or "none", "px away. Added to auto list.")
		table.insert(debugTaps, {pos = pos, info = info})
	end
	showMarker(pos, matched, tostring(n))
	DebugBtn.Text = "🔍 DEBUG: ON (" .. #debugTaps .. ")"
	print("[BubbleAutoV10][DEBUG] tap count:", n, "saved taps:", #debugTaps)
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if not debugEnabled then return end
	if isAutoTapping then return end
	if tick() - lastAutoTapTime < 0.4 then return end
	if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
	local pos = input.Position
	if MainFrame.Visible then
		local fp, fs = MainFrame.AbsolutePosition, MainFrame.AbsoluteSize
		if pos.X >= fp.X and pos.X <= fp.X + fs.X and pos.Y >= fp.Y and pos.Y <= fp.Y + fs.Y then return end
	end
	if MiniBtn.Visible then
		local fp, fs = MiniBtn.AbsolutePosition, MiniBtn.AbsoluteSize
		if pos.X >= fp.X and pos.X <= fp.X + fs.X and pos.Y >= fp.Y and pos.Y <= fp.Y + fs.Y then return end
	end
	if pos.Y < camera.ViewportSize.Y * MIN_TAP_Y then return end
	task.spawn(function() pcall(handleDebugTap, pos) end)
end)

-- ===== CYCLE - tap, swipe if still there, column drag if % low =====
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
	local totalTapped = 0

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
		print("[BubbleAutoV10] round", round, "Drops:", #points, "source:", source, "pct:", pctAfter, "debug taps:", #debugTaps)
		for _, p in ipairs(points) do
			print("[BubbleAutoV10] Drop", math.floor(p.pos.X), math.floor(p.pos.Y), p.name)
		end
		for _, p in ipairs(points) do
			if _G.BubbleAutoStop or _G.BubbleAutoRunId ~= RUN_ID then break end
			if not isMinigameOpen() then break end
			tapOrSwipeDrop(p)
			totalTapped = totalTapped + 1
		end
		task.wait(0.4)
		pctAfter = getSmoothPercent() or pctAfter
		print("[BubbleAutoV10] pct after round", round, ":", pctAfter)
		if pctAfter >= 95 or not isMinigameOpen() then break end
	end

	-- Column drags: drag down each line, top Drop to bottom Drop.
	if pctAfter < 90 and isMinigameOpen() then
		Status.Text = "Status: Column drags, " .. pctAfter .. "%..."
		print("[BubbleAutoV10] column drags - pct still", pctAfter)
		local points, cols, source = findDropPoints()
		for _, col in ipairs(cols) do
			if _G.BubbleAutoStop or _G.BubbleAutoRunId ~= RUN_ID then break end
			if not isMinigameOpen() then break end
			if #col.points >= 1 then
				dragThroughPoints(col.points)
				totalTapped = totalTapped + #col.points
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
			totalTapped = totalTapped + 1
		end
		task.wait(0.4)
		pctAfter = getSmoothPercent() or pctAfter
	end

	Status.Text = "Status: Done " .. pctBefore .. "% -> " .. pctAfter .. "% (" .. totalTapped .. " taps)"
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
		Status.Text = "Status: Ready - DROP only"
	end
end)

TapBtn.MouseButton1Click:Connect(function()
	task.spawn(function() pcall(doCycle) end)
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
		print("[BubbleAutoV10] DEBUG ON - tap missed bubbles, they will be identified + saved")
	else
		DebugBtn.Text = "🔍 DEBUG: OFF"
		DebugBtn.BackgroundColor3 = Color3.fromRGB(90, 90, 110)
		Status.Text = "Debug OFF - saved " .. #debugTaps .. " taps for AUTO"
		print("[BubbleAutoV10] DEBUG OFF - saved", #debugTaps, "taps, AUTO will tap them too")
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

print("[BubbleAutoV10] Loaded - DROP only, tap + swipe, DEBUG fixed")
