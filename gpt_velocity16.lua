--// GPT WIN MOVEMENT · recode
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local Stats = game:GetService("Stats")
local lp = Players.LocalPlayer

if shared.MovementUnload then shared.MovementUnload() end

--============================ настройки ============================
local CFG = {
	TexHold = 0.15, Regrab = 0.25, JumpOff = 6, WallHeights = { 1.6, 2.6, 3.6 },
	HopGain = 6, TurnGain = 20, AirGain = 10, Control = 12, BhopMax = 150,
	LongBoost = 1.8, LongUp = 1.1, TpDist = 3, WallClimb = 6,
}

local S = {
	surf = true, auto = false, tex = true, edge = false, corner = true, marker = true, sound = true,
	bhop = false, strafe = true, snap = true, edgejump = false, jumpbug = false, edgebug = false, slowwalk = false,
	longjump = false,
	btnSurf = true, btnTp = true, btnWall = true, btnLong = true, btnStuck = true, btnMini = true, btnSlide = true,
	indicators = true, speed = true, watermark = true, color = "Зелёный",
	esp = false, espName = true, espBox = true, espBone = false, espDist = true, espTeam = false,
	espColor = "Красный", espRange = 300, espThick = 1,
	ghost = true, trail = false,
}

local COLORS = {
	["Красный"] = Color3.fromRGB(255, 70, 70),
	["Жёлтый"] = Color3.fromRGB(255, 220, 60),
	["Зелёный"] = Color3.fromRGB(90, 255, 120),
	["Белый"] = Color3.fromRGB(255, 255, 255),
}
local function colorOf(name)
	return COLORS[name] or Color3.fromHSV(os.clock() * 0.25 % 1, 0.85, 1)
end

local ACCENT = Color3.fromRGB(125, 105, 255)
local BG = Color3.fromRGB(13, 14, 20)
local PANEL = Color3.fromRGB(23, 25, 35)
local LINE = Color3.fromRGB(42, 45, 64)
local TEXT = Color3.fromRGB(230, 232, 242)
local MUTED = Color3.fromRGB(150, 155, 178)
local WHITE = Color3.new(1, 1, 1)

--============================ утилиты ==============================
local connections, cleanups = {}, {}
local function connect(signal, fn)
	local c = signal:Connect(fn)
	table.insert(connections, c)
	return c
end
local function onUnload(fn) table.insert(cleanups, fn) end

local function make(class, props, parent)
	local obj = Instance.new(class)
	for k, v in pairs(props) do obj[k] = v end
	obj.Parent = parent
	return obj
end
local function corner(obj, r) make("UICorner", { CornerRadius = UDim.new(0, r) }, obj) end
local function stroke(obj, color, thickness)
	return make("UIStroke", { Color = color, Thickness = thickness or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, obj)
end
local function tween(obj, props, t)
	TweenService:Create(obj, TweenInfo.new(t or 0.18, Enum.EasingStyle.Quint), props):Play()
end

local function getChar()
	local char = lp.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or hum.Health <= 0 then return nil end
	return char, hum, root
end
local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function unit(v) return v.Magnitude > 0.001 and v.Unit or Vector3.zero end
local function feetOffset(hum, root)
	if hum.RigType == Enum.HumanoidRigType.R6 then return 3 end
	return hum.HipHeight + root.Size.Y / 2
end
local function jumpPower(hum)
	return hum.UseJumpPower and hum.JumpPower or math.sqrt(2 * workspace.Gravity * hum.JumpHeight)
end
local function onGround(hum) return hum.FloorMaterial ~= Enum.Material.Air end

--============================ ввод =================================
local function isPress(input)
	return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
end
local function sameInput(held, input)
	if input == held then return true end
	if held.UserInputType == Enum.UserInputType.MouseButton1 then
		return input.UserInputType == Enum.UserInputType.MouseButton1
	end
	return held.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == held.KeyCode
end

local function draggable(handle, target, onTap)
	local active, from, origin, moved
	connect(handle.InputBegan, function(input)
		if active or not isPress(input) then return end
		active, from, origin, moved = input, input.Position, target.Position, false
	end)
	connect(UIS.InputChanged, function(input)
		if not active then return end
		local mouse = active.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement
		if input ~= active and not mouse then return end
		local d = input.Position - from
		moved = moved or d.Magnitude > 8
		if moved then
			target.Position = origin + UDim2.fromOffset(d.X, d.Y)
		end
	end)
	connect(UIS.InputEnded, function(input)
		if active and sameInput(active, input) then
			active = nil
			if not moved and onTap then onTap() end
		end
	end)
end

--============================ интерфейс ============================
local gui = make("ScreenGui", {
	Name = "MovementHUD", ResetOnSpawn = false, DisplayOrder = 50,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, lp:WaitForChild("PlayerGui"))

local function label(parent, text, size, props)
	local l = make("TextLabel", {
		BackgroundTransparency = 1, Text = text, TextSize = size, Font = Enum.Font.GothamMedium,
		TextColor3 = TEXT, Size = UDim2.fromScale(1, 1),
	}, parent)
	for k, v in pairs(props or {}) do l[k] = v end
	return l
end
local function button(props, radius, parent)
	props.BorderSizePixel = 0
	props.AutoButtonColor = false
	props.Font = props.Font or Enum.Font.GothamBold
	props.TextColor3 = props.TextColor3 or TEXT
	local b = make("TextButton", props, parent)
	corner(b, radius)
	return b
end

local menu = make("CanvasGroup", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(600, 360),
	BackgroundColor3 = BG, BackgroundTransparency = 0.18, GroupTransparency = 1,
	BorderSizePixel = 0, Active = true, Visible = false, ZIndex = 5,
}, gui)
corner(menu, 14)
stroke(menu, ACCENT, 1.5).Transparency = 0.45
local scale = make("UIScale", {}, menu)
local function fitScale()
	local size = gui.AbsoluteSize
	if size.X > 0 and size.Y > 0 then
		return math.min(1, (size.X - 20) / 600, (size.Y - 20) / 360)
	end
	return 1
end
local function fit() scale.Scale = fitScale() end

local menuOpen = false
-- всё меню записывается сюда и потом рисуется в velocity UI
local UI = { pages = {}, cards = {}, byColumn = {}, byFrame = {} }
local function addField(card, field)
	local def = UI.byFrame[card]
	if def then table.insert(def.fields, field) end
end
local function setMenu(open)
	menuOpen = open
	if UI.velocity then
		if open then UI.velocity.open() else UI.velocity.close() end
	end
end

-- декор: плавающие точки и градиентная полоска
for i = 1, 10 do
	local size = 6 + i % 4 * 5
	local dot = make("Frame", {
		Position = UDim2.fromScale(0.27 + (i * 0.173) % 0.7, (i * 0.311) % 0.9), Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = ACCENT, BackgroundTransparency = 0.82, BorderSizePixel = 0, ZIndex = 0,
	}, menu)
	corner(dot, size)
	TweenService:Create(dot, TweenInfo.new(3 + i % 3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Position = dot.Position + UDim2.fromOffset((i % 2 == 0 and 18 or -18), -26), BackgroundTransparency = 0.6 }):Play()
end
local topLine = make("Frame", { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 0, 2), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 3 }, menu)
make("UIGradient", { Color = ColorSequence.new(ACCENT, Color3.fromRGB(235, 90, 200)) }, topLine)
connect(gui:GetPropertyChangedSignal("AbsoluteSize"), fit)

local side = make("Frame", { Size = UDim2.new(0, 140, 1, 0), BackgroundColor3 = PANEL, BackgroundTransparency = 0.35, BorderSizePixel = 0 }, menu)
corner(side, 14)
draggable(label(side, "GPT WIN", 21, { Size = UDim2.new(1, 0, 0, 52), Font = Enum.Font.GothamBlack, Active = true }), menu)
local avatar = make("ImageLabel", {
	Position = UDim2.new(0, 8, 1, -36), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = BG, BorderSizePixel = 0,
	Image = "rbxthumb://type=AvatarHeadShot&id=" .. lp.UserId .. "&w=48&h=48",
}, side)
corner(avatar, 14)
stroke(avatar, ACCENT, 1.5)
label(side, lp.DisplayName, 12, {
	TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.new(0, 44, 1, -36), Size = UDim2.new(1, -48, 0, 28),
	TextColor3 = MUTED, TextTruncate = Enum.TextTruncate.AtEnd,
})

local top = make("Frame", { Position = UDim2.fromOffset(140, 0), Size = UDim2.new(1, -140, 0, 46), BackgroundTransparency = 1, Active = true }, menu)
draggable(top, menu)
local title = label(top, "", 16, { Position = UDim2.fromOffset(12, 0), Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Left })
local closeBtn = button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = PANEL, Text = "✕", TextSize = 14 }, 8, top)
connect(closeBtn.Activated, function() setMenu(false) end)
local unloadBtn = button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -46, 0.5, 0), Size = UDim2.fromOffset(92, 28), BackgroundColor3 = PANEL, Text = "Выгрузить", TextSize = 12 }, 8, top)

local pages, tabs = {}, {}
local function showPage(name)
	title.Text = name
	for n, page in pairs(pages) do
		local on = n == name
		page.Visible = on
		tween(tabs[n], { BackgroundTransparency = on and 0.7 or 1, TextColor3 = on and WHITE or MUTED })
	end
end

local tabCount = 0
local function addTab(name)
	local tab = button({ Position = UDim2.fromOffset(8, 58 + tabCount * 40), Size = UDim2.new(1, -16, 0, 34), BackgroundColor3 = ACCENT, Text = name, TextSize = 13 }, 9, side)
	tabCount += 1
	local page = make("ScrollingFrame", {
		Position = UDim2.fromOffset(148, 52), Size = UDim2.new(1, -156, 1, -60), BackgroundTransparency = 1,
		BorderSizePixel = 0, ScrollBarThickness = 3, CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
	}, menu)
	local columns = {}
	for i = 1, 2 do
		columns[i] = make("Frame", {
			Position = UDim2.new((i - 1) * 0.5, (i - 1) * 2, 0, 0), Size = UDim2.new(0.5, -6, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
		}, page)
		make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }, columns[i])
	end
	tabs[name], pages[name] = tab, page
	table.insert(UI.pages, { name = name, tabs = { "general" } })
	for i = 1, 2 do UI.byColumn[columns[i]] = { page = name, column = i - 1 } end
	connect(tab.Activated, function() showPage(name) end)
	return columns
end

local order = 0
local function nextOrder()
	order += 1
	return order
end

local function addCard(column, name)
	local card = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = PANEL, BackgroundTransparency = 0.25, BorderSizePixel = 0, LayoutOrder = nextOrder() }, column)
	corner(card, 10)
	stroke(card, LINE)
	local place = UI.byColumn[column]
	local def = { name = "c" .. tostring(#UI.cards + 1), title = name, pageName = place.page, column = place.column, mask = 1, fields = {} }
	table.insert(UI.cards, def)
	UI.byFrame[card] = def
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, card)
	local head = button({ Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, Text = "   ▾  " .. name, TextSize = 12, TextColor3 = ACCENT, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 0 }, 10, card)
	local open = true
	connect(head.Activated, function()
		open = not open
		head.Text = (open and "   ▾  " or "   ▸  ") .. name
		for _, child in ipairs(card:GetChildren()) do
			if child:IsA("GuiObject") and child ~= head then child.Visible = open end
		end
	end)
	return card
end

local function addRow(card, text)
	local row = button({ Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, Text = "", LayoutOrder = nextOrder() }, 0, card)
	local l = label(row, text, 12, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -54, 1, 0), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left })
	return row, l
end

local function addAction(card, text, fn)
	local row, l = addRow(card, text)
	if fn then connect(row.Activated, fn) end
	addField(card, { kind = "action", label = text, run = fn, text = function() return l.Text end })
	return l
end

local redraws = {}

local function addToggle(card, text, key, onChange)
	local row, l = addRow(card, text)
	local track = make("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(36, 20), BorderSizePixel = 0 }, row)
	corner(track, 10)
	local knob = make("Frame", { Size = UDim2.fromOffset(16, 16), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, track)
	corner(knob, 8)
	local function draw()
		local on = S[key]
		tween(track, { BackgroundColor3 = on and ACCENT or LINE })
		tween(knob, { Position = UDim2.fromOffset(on and 18 or 2, 2) })
		tween(l, { TextColor3 = on and WHITE or MUTED })
	end
	connect(row.Activated, function()
		S[key] = not S[key]
		draw()
		if onChange then onChange() end
	end)
	draw()
	addField(card, {
		kind = "check", label = text, popup = {},
		get = function() return S[key] and 1 or 0 end,
		set = function(x)
			local on = x ~= 0
			if S[key] == on then return end
			S[key] = on
			draw()
			if onChange then onChange() end
		end,
	})
	table.insert(redraws, function()
		draw()
		if onChange then onChange() end
	end)
	return draw
end

local function addCycle(card, text, options, get, set)
	local index = table.find(options, get()) or 1
	local l
	l = addAction(card, text .. ": " .. tostring(options[index]), function()
		index = index % #options + 1
		set(options[index])
		l.Text = text .. ": " .. tostring(options[index])
	end)
	local names = {}
	for i, option in ipairs(options) do names[i] = tostring(option) end
	local def = UI.byFrame[card]
	def.fields[#def.fields] = {
		kind = "choice", label = text, options = names,
		get = function() return (table.find(options, get()) or 1) - 1 end,
		set = function(i)
			index = i + 1
			set(options[index])
			l.Text = text .. ": " .. tostring(options[index])
		end,
	}
	table.insert(redraws, function()
		index = table.find(options, get()) or 1
		l.Text = text .. ": " .. tostring(get())
	end)
end

--========================= кнопки на экране ========================
local screen = {}
local function screenButton(name, text, x, y)
	local b = button({
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, x, 1, y), Size = UDim2.fromOffset(59, 59),
		BackgroundColor3 = BG, BackgroundTransparency = 0.25, Text = text, TextSize = 12,
	}, 33, gui)
	stroke(b, ACCENT, 1.5)
	screen[name] = b
	return b
end

local function holdButton(name, text, x, y, key, onDown, onUp)
	local b = screenButton(name, text, x, y)
	local ctl = { held = nil }
	S["key_" .. name] = key and key.Name or ""
	local function down(input)
		if ctl.held then return end
		ctl.held = input
		b.BackgroundTransparency = 0
		if onDown then onDown() end
	end
	function ctl.release()
		if not ctl.held then return end
		ctl.held = nil
		b.BackgroundTransparency = 0.25
		if onUp then onUp() end
	end
	connect(b.InputBegan, function(input)
		if isPress(input) then down(input) end
	end)
	connect(UIS.InputBegan, function(input, processed)
		if not UIS:GetFocusedTextBox() and input.KeyCode.Name == S["key_" .. name] then down(input) end
	end)
	connect(UIS.InputEnded, function(input)
		if ctl.held and sameInput(ctl.held, input) then ctl.release() end
	end)
	return ctl
end

local function tapButton(name, text, x, y, key, fn)
	draggable(screenButton(name, text, x, y), screen[name], fn)
	S["key_" .. name] = key and key.Name or ""
	connect(UIS.InputBegan, function(input, processed)
		if not UIS:GetFocusedTextBox() and input.KeyCode.Name == S["key_" .. name] then fn() end
	end)
end

--============================ движение =============================
local M = {
	airVel = nil, surf = nil, ride = nil, long = nil, slide = nil,
	blockUntil = 0, jumpReq = 0, lastHop = 0, lastGround = 0, lastYaw = nil,
	usedY = nil, lastTexY = nil, jumpLock = nil, wasGround = false, lastEdgeBug = 0,
	replaying = false, tag = "", tagUntil = 0,
}
local function flash(tag) M.tag, M.tagUntil = tag, os.clock() + 0.8 end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

local function wallRay(origin, dir)
	local hit = workspace:Raycast(origin, dir * 2.5, params)
	if not hit or math.abs(hit.Normal.Y) > 0.2 then return nil end
	local model = hit.Instance:FindFirstAncestorOfClass("Model")
	if model and model:FindFirstChildOfClass("Humanoid") then return nil end
	return hit
end

local function findWall(pos, feetY, toward)
	local dirs = { toward }
	if not toward then
		for i = 0, 15 do
			local a = i * math.pi / 8
			dirs[i + 1] = Vector3.new(math.cos(a), 0, math.sin(a))
		end
	end
	local best
	for _, dir in ipairs(dirs) do
		for _, h in ipairs(CFG.WallHeights) do
			local hit = wallRay(Vector3.new(pos.X, feetY + h, pos.Z), dir)
			if hit and (not best or hit.Distance < best.Distance) then best = hit end
		end
	end
	if not best then return nil end
	local n = unit(flat(best.Normal))
	return { y = feetY, point = best.Position, normal = n, along = Vector3.new(-n.Z, 0, n.X) }
end

local function newMover(root)
	local attachment = make("Attachment", {}, root)
	local mover = make("LinearVelocity", {
		Attachment0 = attachment, RelativeTo = Enum.ActuatorRelativeTo.World,
		MaxForce = math.huge, VectorVelocity = Vector3.zero,
	}, root)
	return mover, function()
		mover:Destroy()
		attachment:Destroy()
	end
end

local function setY(root, y)
	local v = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(v.X, y, v.Z)
end
local function doJump(hum, root, velocity)
	hum:ChangeState(Enum.HumanoidStateType.Jumping)
	root.AssemblyLinearVelocity = velocity
end

-- звук попадания
local hitSound = make("Sound", { Name = "PixelHit", Volume = 1 }, gui)
pcall(function()
	if getcustomasset and isfile and isfile("ownage.mp3") then
		hitSound.SoundId = getcustomasset("ownage.mp3")
	end
end)
local function playHit()
	if S.sound and hitSound.SoundId ~= "" then
		hitSound.TimePosition = 0
		hitSound:Play()
	end
end

-- pixel surf / texture bug
local function releaseSurf()
	local s = M.surf
	if not s then return end
	if s.mode == "surf" then M.jumpLock = os.clock() end
	s.destroy()
	M.surf = nil
end

local function grab(root, edge, mode)
	local v = M.airVel or flat(root.AssemblyLinearVelocity)
	local mover, destroy = newMover(root)
	mover.VectorVelocity = edge.along * v:Dot(edge.along)
	M.surf = {
		root = root, mode = mode, y = edge.y, normal = edge.normal, along = edge.along,
		speed = v:Dot(edge.along), entry = v, expire = os.clock() + CFG.TexHold,
		mover = mover, destroy = destroy,
	}
	if mode == "surf" then playHit() end
end

local function exitSurf(root, velocity, wait)
	M.airVel = velocity
	root.AssemblyLinearVelocity = velocity
	releaseSurf()
	M.blockUntil = os.clock() + wait
end

-- отцепляемся сами, без прыжка; это место не хватаем, пока не отойдёшь
local function dropSurf(root, s)
	M.deadSpot = { pos = root.Position, y = s.y }
	exitSurf(root, s.normal * CFG.JumpOff, 0.3)
end

local surfHold
local function surfJump()
	local _, hum, root = getChar()
	local s = M.surf
	if not root or not s then return end
	M.usedY = s.y
	if s.mode == "surf" then
		local away = s.along * s.speed + s.normal * CFG.JumpOff
		local vy = math.min(root.AssemblyLinearVelocity.Y, 0)
		M.airVel = away
		releaseSurf()
		M.blockUntil = os.clock() + 0.5
		root.AssemblyLinearVelocity = away + Vector3.new(0, vy, 0)
	else
		local entry = s.entry
		M.airVel = entry
		releaseSurf()
		M.blockUntil = os.clock() + CFG.Regrab
		doJump(hum, root, entry + Vector3.new(0, jumpPower(hum), 0))
	end
end

local function updateSurf(dt, hum, root)
	local s = M.surf
	if s.root ~= root then return releaseSurf() end
	if (s.mode == "surf" and not S.surf) or (s.mode == "tex" and (not S.tex or os.clock() > s.expire)) then
		return exitSurf(root, s.mode == "tex" and s.entry or s.along * s.speed, 0.1)
	end
	if s.mode == "tex" and S.bhop and hum.Jump then return surfJump() end
	if s.mode == "surf" then hum.Jump = false end

	local edge = findWall(root.Position, s.y, -s.normal)
	local turned = false
	if not edge and S.corner and not S.edge and math.abs(s.speed) > 1 then
		edge = findWall(root.Position - s.normal * 1.8, s.y, -s.along * math.sign(s.speed))
		turned = edge ~= nil
	end
	if not edge then return exitSurf(root, s.along * s.speed, 0.15) end

	local along = edge.along
	if turned then
		if along:Dot(s.normal) > 0 then along = -along end
		s.speed = math.abs(s.speed)
	elseif along:Dot(s.along) < 0 then
		along = -along
	end
	s.along, s.normal, s.y = along, edge.normal, edge.y

	local input = hum.MoveDirection:Dot(along)
	if S.surfAccel and s.mode == "surf" then
		-- постепенный разгон без потолка, джойстик назад тормозит
		local dir = math.abs(s.speed) > 0.5 and math.sign(s.speed) or (math.abs(input) > 0.1 and math.sign(input) or 0)
		if input * dir < -0.1 then
			s.speed += input * 45 * dt
		else
			s.speed += dir * 8 * dt
		end
	elseif math.abs(input) > 0.1 then
		local limit = math.max(math.abs(s.speed), hum.WalkSpeed * 1.5)
		s.speed = math.clamp(s.speed + input * 45 * dt, -limit, limit)
	end
	if S.edge and math.abs(s.speed) > 0.1 then
		local ahead = root.Position + along * (math.sign(s.speed) * 0.5 + s.speed * dt * 2)
		if not findWall(ahead, edge.y, -edge.normal) then
			if S.surfDrop and s.mode == "surf" then return dropSurf(root, s) end
			s.speed = 0
		end
	end
	-- встал (конец места, угол, преграда): выключаем серф
	if S.surfDrop and s.mode == "surf" then
		if math.abs(root.AssemblyLinearVelocity:Dot(along)) < 2 then
			s.still = (s.still or 0) + dt
		else
			s.still = 0
		end
		if s.still > 0.2 then return dropSurf(root, s) end
	end

	local pull = flat(edge.point + edge.normal * 1.15 - root.Position) * 15
	pull -= along * pull:Dot(along)
	local vy = math.clamp((edge.y + feetOffset(hum, root) + 0.05 - root.Position.Y) * 20, -30, 30)
	s.mover.VectorVelocity = along * s.speed + pull + Vector3.new(0, vy, 0)
end

local function tryGrab(hum, root)
	if os.clock() < M.blockUntil then return end
	local key = S.key_btnSurf ~= "" and UIS:IsKeyDown(Enum.KeyCode[S.key_btnSurf]) and not UIS:GetFocusedTextBox()
	local holding = S.surf and (S.auto or surfHold.held ~= nil or key)
	if not holding and not (S.tex and root.AssemblyLinearVelocity.Y < -5) then return end
	local offset = feetOffset(hum, root)
	if not holding and workspace:Raycast(root.Position, Vector3.new(0, -offset - 1.5, 0), params) then return end
	local edge = findWall(root.Position, root.Position.Y - offset)
	if not edge then return end
	if M.usedY and math.abs(M.usedY - edge.y) < 0.3 and os.clock() < M.blockUntil + 0.5 then return end
	if holding then
		local dead = M.deadSpot
		if dead then
			if math.abs(dead.y - edge.y) < 0.5 and flat(root.Position - dead.pos).Magnitude < 3 then return end
			M.deadSpot = nil
		end
		grab(root, edge, "surf")
	elseif not M.lastTexY or math.abs(M.lastTexY - edge.y) >= 1 then
		M.lastTexY = edge.y
		flash("TB")
		grab(root, edge, "tex")
	end
end

-- wall surf: подъём по стене
local function releaseRide()
	if M.ride then
		M.ride.destroy()
		M.ride = nil
	end
end

local function updateRide(hum, root)
	if M.ride and M.ride.root ~= root then releaseRide() end
	local edge = findWall(root.Position, root.Position.Y - feetOffset(hum, root))
	if not edge then
		if M.ride then -- стена кончилась: перекидываем через верх
			local over = -M.ride.normal * 10
			releaseRide()
			M.blockUntil = os.clock() + 0.3
			M.airVel = over
			root.AssemblyLinearVelocity = over + Vector3.new(0, 30, 0)
		end
		return false
	end
	if not M.ride then
		releaseSurf()
		local mover, destroy = newMover(root)
		M.ride = { root = root, mover = mover, destroy = destroy }
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end
	local r = M.ride
	r.normal = edge.normal
	r.travel = edge.along * hum.MoveDirection:Dot(edge.along) * hum.WalkSpeed
	r.mover.VectorVelocity = r.travel - edge.normal * 4 + Vector3.new(0, CFG.WallClimb, 0)
	M.airVel = r.travel
	return true
end

local function rideJump()
	local _, hum, root = getChar()
	local r = M.ride
	if not root or not r then return end
	local away = r.travel + r.normal * CFG.JumpOff * 3
	releaseRide()
	M.blockUntil = os.clock() + 0.35
	M.airVel = away
	root.AssemblyLinearVelocity = away + Vector3.new(0, jumpPower(hum), 0)
end

-- обычное перемещение: слайд, bhop, стрейф, прыжковые трюки
local function airControl(dt, hum, root, turn)
	local v = root.AssemblyLinearVelocity
	M.airVel = M.airVel or flat(v)
	local speed = M.airVel.Magnitude
	local moving = hum.MoveDirection.Magnitude > 0.1
	if moving then speed = math.max(speed, hum.WalkSpeed) end
	if S.strafe and speed > 1 then speed += math.min(math.abs(turn), 0.1) * CFG.TurnGain end
	if S.bhop and moving then speed += CFG.AirGain * dt end
	speed = math.min(speed, CFG.BhopMax)
	local dir = unit(M.airVel)
	if moving then
		local want = hum.MoveDirection.Unit
		if S.snap then
			dir = want -- без инерции: сразу по джойстику
		else
			local mixed = dir:Lerp(want, math.min(1, dt * CFG.Control))
			dir = mixed.Magnitude > 0.05 and mixed.Unit or want
		end
	end
	M.airVel = dir * speed
	if speed > 0.1 then
		local hit = workspace:Raycast(root.Position, dir * (1.2 + speed * dt * 2), params)
		if hit and math.abs(hit.Normal.Y) < 0.3 then
			local n = unit(flat(hit.Normal))
			M.airVel -= n * math.min(0, M.airVel:Dot(n))
		end
	end
	root.AssemblyLinearVelocity = M.airVel + Vector3.new(0, v.Y, 0)
end

local function fallTricks(dt, hum, root, jumpHeld)
	local vy = root.AssemblyLinearVelocity.Y
	if vy > -20 then return false end
	local offset = feetOffset(hum, root)
	if S.jumpbug and jumpHeld then
		if workspace:Raycast(root.Position, Vector3.new(0, -(offset - vy * dt * 2 + 0.5), 0), params) then
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
			setY(root, jumpPower(hum))
			flash("JB")
			return true
		end
	end
	if S.edgebug and os.clock() - M.lastEdgeBug > 0.4 then
		local down = Vector3.new(0, -(offset - vy * dt * 2), 0)
		if workspace:Raycast(root.Position, down, params) then return false end
		for _, dir in ipairs({ Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis }) do
			local hit = workspace:Raycast(root.Position + dir * 1.2, down, params)
			if hit and hit.Normal.Y > 0.7 then
				M.lastEdgeBug = os.clock()
				setY(root, 0)
				flash("EB")
				return true
			end
		end
	end
	return false
end

local function locomotion(dt, hum, root)
	local now = os.clock()
	local ground = onGround(hum)
	local v = root.AssemblyLinearVelocity
	local look = workspace.CurrentCamera.CFrame.LookVector
	local yaw = math.atan2(look.X, look.Z)
	local turn = M.lastYaw and ((yaw - M.lastYaw + math.pi) % (2 * math.pi) - math.pi) or 0
	M.lastYaw = yaw
	local moving = hum.MoveDirection.Magnitude > 0.1
	local jumpHeld = hum.Jump or now - M.jumpReq < 0.15
	local wasGround = M.wasGround
	M.wasGround = ground

	if M.slide then
		local t = (now - M.slide.start) / 0.6
		if t >= 1 or not ground then
			M.slide = nil
		else
			local speed = M.slide.speed + (hum.WalkSpeed - M.slide.speed) * t
			root.AssemblyLinearVelocity = M.slide.dir * speed + Vector3.new(0, v.Y, 0)
			return
		end
	end

	if M.long then
		local t = now - M.long.start
		local blocked = t > 0.1 and flat(v).Magnitude < M.long.vel.Magnitude * 0.4
		if not S.longjump or (ground and t > 0.2) or blocked or t > 1.5 then
			M.long = nil
		else
			if S.snap and moving then
				M.long.vel = hum.MoveDirection.Unit * M.long.vel.Magnitude
			end
			M.airVel = M.long.vel
			root.AssemblyLinearVelocity = M.long.vel + Vector3.new(0, v.Y, 0)
			fallTricks(dt, hum, root, jumpHeld)
			return
		end
	elseif S.longjump and moving and not ground and v.Y > 5 and now - M.lastGround < 0.15
		and hum:GetState() == Enum.HumanoidStateType.Jumping then
		local vel = hum.MoveDirection.Unit * math.max(flat(v).Magnitude, hum.WalkSpeed * CFG.LongBoost)
		M.long = { vel = vel, start = now }
		M.airVel, M.lastGround = vel, 0
		root.AssemblyLinearVelocity = vel + Vector3.new(0, v.Y * CFG.LongUp, 0)
		return
	end

	if ground then
		M.lastGround, M.usedY, M.lastTexY = now, nil, nil
		if not (S.bhop and jumpHeld) then
			M.airVel = nil
			if S.snap then -- мгновенный старт, поворот и остановка на земле
				local want = moving and hum.MoveDirection.Unit * hum.WalkSpeed or Vector3.zero
				root.AssemblyLinearVelocity = want + Vector3.new(0, v.Y, 0)
			end
		elseif now - M.lastHop > 0.15 then
			M.lastHop = now
			local last = M.airVel or flat(v)
			local speed = math.min(math.max(last.Magnitude, hum.WalkSpeed) + CFG.HopGain, CFG.BhopMax)
			local dir = moving and hum.MoveDirection.Unit or (last.Magnitude > 1 and last.Unit or Vector3.zero)
			M.airVel = dir * speed
			doJump(hum, root, M.airVel + Vector3.new(0, jumpPower(hum), 0))
		end
	elseif S.edgejump and wasGround and v.Y <= 1 and not hum.Jump then
		doJump(hum, root, Vector3.new(v.X, jumpPower(hum), v.Z))
		flash("EJ")
	elseif fallTricks(dt, hum, root, jumpHeld) then
		return
	elseif S.bhop or S.strafe or S.snap then
		airControl(dt, hum, root, turn)
	else
		M.airVel = nil
	end
end

local function miniJump()
	local _, hum, root = getChar()
	if not root or M.surf or not onGround(hum) then return end
	hum:ChangeState(Enum.HumanoidStateType.Jumping)
	setY(root, jumpPower(hum) * 0.6)
	flash("MJ")
end

local function slide()
	local _, hum, root = getChar()
	if not root or M.surf or M.slide or not onGround(hum) or hum.MoveDirection.Magnitude < 0.1 then return end
	M.slide = {
		dir = hum.MoveDirection.Unit, start = os.clock(),
		speed = math.max(flat(root.AssemblyLinearVelocity).Magnitude, hum.WalkSpeed) * 2,
	}
	flash("SL")
end

local function teleport()
	local char, hum, root = getChar()
	if not root then return end
	local dir = unit(flat(hum.MoveDirection))
	if dir == Vector3.zero then dir = unit(flat(workspace.CurrentCamera.CFrame.LookVector)) end
	releaseSurf()
	releaseRide()
	M.blockUntil = os.clock() + 0.2
	char:PivotTo(char:GetPivot() + dir * CFG.TpDist)
end

-- кнопки
surfHold = holdButton("btnSurf", "SURF", -110, -110, Enum.KeyCode.C)
local wallHold = holdButton("btnWall", "WALL\nSURF", -110, -270, Enum.KeyCode.F, nil, releaseRide)

local stuckRoot
local function unstick()
	if stuckRoot then
		stuckRoot.Anchored = false
		stuckRoot.AssemblyLinearVelocity = Vector3.zero
		stuckRoot = nil
	end
end
local stuckHold = holdButton("btnStuck", "AIR\nSTUCK", -190, -190, Enum.KeyCode.V, function()
	local _, _, root = getChar()
	if not root or root.Anchored then return end
	releaseSurf()
	releaseRide()
	stuckRoot = root
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = true
end, unstick)

tapButton("btnTp", "TP", -110, -190, Enum.KeyCode.T, teleport)
tapButton("btnMini", "MINI\nJUMP", -270, -110, Enum.KeyCode.X, miniJump)
tapButton("btnSlide", "SLIDE", -270, -190, Enum.KeyCode.Z, slide)

local drawLongToggle
local function drawLong()
	screen.btnLong.Text = S.longjump and "LONG\nON" or "LONG\nOFF"
	screen.btnLong.BackgroundTransparency = S.longjump and 0 or 0.25
end
tapButton("btnLong", "", -190, -110, nil, function()
	S.longjump = not S.longjump
	drawLong()
	drawLongToggle()
end)

local function refreshButtons()
	for name, b in pairs(screen) do
		b.Visible = S[name]
	end
	screen.btnSurf.Visible = S.btnSurf and S.surf and not S.auto
	if not screen.btnSurf.Visible then surfHold.release() end
	if not S.btnWall then wallHold.release() end
	if not S.btnStuck then stuckHold.release() end
end

local slowHum, normalSpeed
local function restoreSpeed()
	if slowHum then
		slowHum.WalkSpeed = normalSpeed
		slowHum = nil
	end
end

local function physics(dt)
	local char, hum, root = getChar()
	if not root then
		releaseSurf()
		releaseRide()
		M.slide, M.long, M.airVel = nil, nil, nil
		return
	end
	params.FilterDescendantsInstances = { char }

	if S.slowwalk and slowHum ~= hum then
		restoreSpeed()
		slowHum, normalSpeed = hum, hum.WalkSpeed
		hum.WalkSpeed = normalSpeed * 0.5
	elseif not S.slowwalk then
		restoreSpeed()
	end

	-- приоритет: повтор/airstuck > wall surf > pixel surf > обычное движение
	if M.replaying or root.Anchored then return end
	if M.headStep and M.headStep(dt, hum, root) then return end
	if wallHold.held and os.clock() >= M.blockUntil then
		if updateRide(hum, root) then return end
	end
	if M.extra and M.extra(dt, hum, root) then return end
	if M.surf then return updateSurf(dt, hum, root) end

	if M.jumpLock then
		if onGround(hum) and os.clock() - M.jumpLock > 0.2 then
			M.jumpLock = nil
		else
			hum.Jump = false
		end
	end
	locomotion(dt, hum, root)
	if not onGround(hum) then tryGrab(hum, root) end
end

connect(UIS.JumpRequest, function()
	local now = os.clock()
	local fresh = now - M.jumpReq > 0.15
	M.jumpReq = now
	if not fresh then return end
	if M.ride then
		rideJump()
	elseif M.surf then
		surfJump()
	end
end)

--============================ вкладки ==============================
local move = addTab("Movement")
local card = addCard(move[1], "PIXEL SURF")
addToggle(card, "Включить", "surf", refreshButtons)
addToggle(card, "Авто захват", "auto", refreshButtons)
addToggle(card, "Стоп на конце края", "edge")
S.surfDrop = true
addToggle(card, "Авто-отцеп при остановке", "surfDrop")
S.surfAccel = true
addToggle(card, "Разгон без лимита", "surfAccel")
addToggle(card, "Поворот за угол", "corner")
addToggle(card, "Подсветка пикселя", "marker")
addToggle(card, "Хит звук", "sound")
;(function()
	local row = addRow(card, "")
	local box = make("TextBox", {
		Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 1, -12), BackgroundColor3 = BG,
		BorderSizePixel = 0, ClearTextOnFocus = false, PlaceholderText = "ID звука", Text = "",
		Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = TEXT,
	}, row)
	corner(box, 6)
	local function commit()
		local id = string.match(box.Text, "%d+")
		if id then
			hitSound.SoundId = "rbxassetid://" .. id
			playHit()
		end
	end
	connect(box.FocusLost, commit)
	addField(card, {
		kind = "edit", label = "ID хит звука", placeholder = "ID звука", commit = commit,
		get = function() return box.Text end,
		set = function(x) box.Text = x end,
	})
end)()

card = addCard(move[1], "BHOP / STRAFE")
addToggle(card, "Bhop (держи прыжок)", "bhop")
addToggle(card, "Auto strafe", "strafe")
addToggle(card, "Резкий стрейф (0 задержки)", "snap")
addCycle(card, "Макс. скорость", { 150, 100, 64, 48 }, function() return CFG.BhopMax end, function(x) CFG.BhopMax = x end)

card = addCard(move[1], "ТРЮКИ")
addToggle(card, "Jump bug (держи прыжок)", "jumpbug")
addToggle(card, "Edge bug", "edgebug")
addToggle(card, "Edge jump", "edgejump")
addToggle(card, "Тихий шаг", "slowwalk")
addToggle(card, "Texture bug", "tex")

card = addCard(move[2], "ПАРАМЕТРЫ")
drawLongToggle = addToggle(card, "Long jump", "longjump", drawLong)
addCycle(card, "Long jump x", { 1.8, 2.2, 1.4 }, function() return CFG.LongBoost end, function(x) CFG.LongBoost = x end)
addCycle(card, "TP стады", { 3, 2, 5 }, function() return CFG.TpDist end, function(x) CFG.TpDist = x end)
addCycle(card, "Wall surf скорость", { 3, 4, 5, 6, 12, 18, 25 }, function() return CFG.WallClimb end, function(x) CFG.WallClimb = x end)

card = addCard(move[2], "КНОПКИ")
for _, item in ipairs({
	{ "btnSurf", "SURF" }, { "btnWall", "Wall Surf" }, { "btnTp", "TP" }, { "btnLong", "Long Jump" },
	{ "btnStuck", "Airstuck" }, { "btnMini", "Mini jump" }, { "btnSlide", "Slide" },
}) do
	addToggle(card, item[2], item[1], refreshButtons)
end

local visual = addTab("Visuals")
card = addCard(visual[1], "ИНДИКАТОРЫ")
addToggle(card, "Показывать", "indicators")
addToggle(card, "Скорость", "speed")
card = addCard(visual[2], "ЦВЕТ")
addCycle(card, "Цвет", { "Зелёный", "Жёлтый", "Белый", "Радуга" }, function() return S.color end, function(x) S.color = x end)

--======================= паркур-механики ===========================
;(function()
	for _, key in ipairs({ "wallJump", "wallBounce", "wallRun", "cornerBounce", "slopeBoost",
		"slideJump", "ledgeGrab", "mantle", "zipline", "trampoline", "graph" }) do
		S[key] = false
	end
	S.btnDash, S.btnDive = true, true

	local hold, hang, run, dashed, fallSpeed, lastBounce = 0, nil, nil, false, 0, 0

	-- импульс, который обычный стрейф не перебивает первые мгновения
	local function impulse(root, vel, time, tag)
		root.AssemblyLinearVelocity = vel
		M.airVel = flat(vel)
		M.long, M.slide = nil, nil
		hold = os.clock() + time
		flash(tag)
	end

	local function moveDir(hum, root)
		local dir = unit(flat(hum.MoveDirection))
		if dir == Vector3.zero then dir = unit(flat(root.CFrame.LookVector)) end
		return dir
	end

	local function dropLedge()
		if hang then
			hang.destroy()
			hang = nil
		end
	end
	onUnload(dropLedge)

	local function ray(from, offset)
		return workspace:Raycast(from, offset, params)
	end

	-- верхняя грань препятствия перед персонажем
	local function findTop(hum, root, dir, low, high)
		local feet = root.Position.Y - feetOffset(hum, root)
		local ahead = root.Position + dir * 2
		local hit = ray(Vector3.new(ahead.X, feet + high, ahead.Z), Vector3.new(0, low - high, 0))
		if hit and hit.Normal.Y > 0.8 then return hit, hit.Position.Y - feet end
	end

	local function onRope(pos)
		for _, rope in ipairs(M.ropes or {}) do
			local a, b = rope.Attachment0, rope.Attachment1
			if rope.Parent and a and b then
				local line = b.WorldPosition - a.WorldPosition
				local t = math.clamp((pos - a.WorldPosition):Dot(line) / math.max(line:Dot(line), 0.01), 0, 1)
				if (a.WorldPosition + line * t - pos).Magnitude < 5 then return unit(line) end
			end
		end
	end

	M.extra = function(dt, hum, root)
		local now = os.clock()
		local ground = onGround(hum)
		local v = root.AssemblyLinearVelocity
		local speed = flat(v).Magnitude
		local moving = hum.MoveDirection.Magnitude > 0.1

		if hang then
			if hang.root ~= root or not S.ledgeGrab then dropLedge() return false end
			return true
		end

		-- trampoline: части с tramp / bounce / jump в названии
		if ground then
			dashed, run = false, nil
			if S.trampoline and fallSpeed < -25 then
				local hit = ray(root.Position, Vector3.new(0, -feetOffset(hum, root) - 2, 0))
				local name = hit and string.lower(hit.Instance.Name) or ""
				if string.find(name, "tramp") or string.find(name, "bounce") or string.find(name, "jump") then
					hum:ChangeState(Enum.HumanoidStateType.Jumping)
					impulse(root, flat(v) + Vector3.new(0, -fallSpeed * 0.9, 0), 0.15, "TR")
					fallSpeed = 0
					return true
				end
			end
		end
		fallSpeed = ground and 0 or v.Y

		if now < hold then return true end

		if S.mantle and moving then
			local dir = moveDir(hum, root)
			local hit, height = findTop(hum, root, dir, 1.5, 6)
			if hit and findWall(root.Position, root.Position.Y - feetOffset(hum, root), dir) then
				local char = root.Parent
				char:PivotTo(char:GetPivot() + Vector3.new(0, height + 0.3, 0) + dir * 2)
				root.AssemblyLinearVelocity = dir * hum.WalkSpeed
				M.airVel, hold = nil, now + 0.3
				flash("MT")
				return true
			end
		end

		if S.slopeBoost and ground and moving and not M.slide then
			local hit = ray(root.Position, Vector3.new(0, -feetOffset(hum, root) - 1, 0))
			if hit and hit.Normal.Y < 0.97 and hum.MoveDirection:Dot(flat(hit.Normal)) > 0.05 then
				root.AssemblyLinearVelocity = hum.MoveDirection.Unit * math.max(speed, hum.WalkSpeed * 1.8) + Vector3.new(0, v.Y, 0)
			end
		end

		if ground then return false end

		if S.ledgeGrab and v.Y < -5 and now - lastBounce > 0.6 then
			local dir = moveDir(hum, root)
			local off = feetOffset(hum, root)
			if findTop(hum, root, dir, off + 0.5, off + 3) and ray(root.Position, dir * 2.5) then
				releaseSurf()
				local mover, destroy = newMover(root)
				hang = { root = root, destroy = destroy, dir = dir }
				M.airVel, M.long = nil, nil
				flash("LG")
				return true
			end
		end

		if speed > 18 and now - lastBounce > 0.3 then
			local dir = unit(flat(v))
			local hit = ray(root.Position, dir * (2 + speed * dt * 2))
			if hit and math.abs(hit.Normal.Y) < 0.2 then
				local n = unit(flat(hit.Normal))
				local side = Vector3.new(-n.Z, 0, n.X)
				local corner2 = ray(root.Position, side * 3) or ray(root.Position, -side * 3)
				if S.cornerBounce and corner2 then
					lastBounce = now
					impulse(root, -dir * speed + Vector3.new(0, 35, 0), 0.3, "CB")
					return true
				elseif S.wallBounce then
					lastBounce = now
					local out = flat(v) - n * (2 * flat(v):Dot(n))
					impulse(root, out + Vector3.new(0, math.max(v.Y, 15), 0), 0.25, "WB")
					return true
				end
			end
		end

		if S.wallRun and moving and not M.surf then
			local dir = moveDir(hum, root)
			local right = Vector3.new(-dir.Z, 0, dir.X)
			local hit = ray(root.Position, right * 3) or ray(root.Position, -right * 3)
			if hit and math.abs(hit.Normal.Y) < 0.2 then
				run = run or now
				if now - run < 1.5 then
					local n = unit(flat(hit.Normal))
					local along = unit(dir - n * dir:Dot(n))
					local out = along * math.max(speed, hum.WalkSpeed * 1.5)
					M.airVel = out
					root.AssemblyLinearVelocity = out - n * 3 + Vector3.new(0, -1, 0)
					flash("WR")
					return true
				end
			end
		end
		return false
	end

	local function airDash()
		local _, hum, root = getChar()
		if not root or root.Anchored or dashed or onGround(hum) then return end
		dashed = true
		dropLedge()
		releaseSurf()
		local out = moveDir(hum, root) * math.max(flat(root.AssemblyLinearVelocity).Magnitude, hum.WalkSpeed) * 2.5
		impulse(root, out + Vector3.new(0, 8, 0), 0.2, "AD")
	end

	local function dive()
		local _, hum, root = getChar()
		if not root or root.Anchored or onGround(hum) then return end
		dropLedge()
		releaseSurf()
		lastBounce = os.clock()
		impulse(root, moveDir(hum, root) * hum.WalkSpeed * 2 + Vector3.new(0, -90, 0), 0.2, "DV")
	end

	tapButton("btnDash", "AIR\nDASH", -350, -110, Enum.KeyCode.Q, airDash)
	tapButton("btnDive", "DIVE", -350, -190, Enum.KeyCode.E, dive)

	connect(UIS.JumpRequest, function()
		local _, hum, root = getChar()
		if not root or root.Anchored or M.replaying or M.ride or M.surf or os.clock() < M.blockUntil then return end
		local power = jumpPower(hum)
		local up = Vector3.new(0, power, 0)
		local rope = S.zipline and onRope(root.Position)

		if hang then
			local dir = hang.dir
			dropLedge()
			lastBounce = os.clock()
			impulse(root, dir * 12 + up * 1.2, 0.3, "MT")
		elseif rope then
			if rope:Dot(moveDir(hum, root)) < 0 then rope = -rope end
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
			impulse(root, rope * hum.WalkSpeed * 3 + up, 0.3, "ZL")
		elseif S.slideJump and M.slide then
			local out = M.slide.dir * M.slide.speed
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
			impulse(root, out + up, 0.2, "SJ")
		elseif S.wallJump and not onGround(hum) and os.clock() - lastBounce > 0.3 then
			local edge = findWall(root.Position, root.Position.Y - feetOffset(hum, root))
			if edge then
				lastBounce = os.clock()
				hum:ChangeState(Enum.HumanoidStateType.Jumping)
				impulse(root, edge.normal * 30 + up, 0.3, "WJ")
			end
		end
	end)

	-- список тросов обновляется только когда включён zipline
	local function scanRopes()
		M.ropes = {}
		for _, obj in ipairs(workspace:GetDescendants()) do
			if obj:IsA("RopeConstraint") then table.insert(M.ropes, obj) end
		end
	end

	local c = addCard(move[1], "СТЕНЫ")
	addToggle(c, "Wall jump", "wallJump")
	addToggle(c, "Wall bounce", "wallBounce")
	addToggle(c, "Wall run", "wallRun")
	addToggle(c, "Corner bounce", "cornerBounce")
	c = addCard(move[2], "ПАРКУР")
	addToggle(c, "Slope boost", "slopeBoost")
	addToggle(c, "Slide jump", "slideJump")
	addToggle(c, "Ledge grab", "ledgeGrab")
	addToggle(c, "Mantle", "mantle")
	addToggle(c, "Zipline launch", "zipline", function()
		if S.zipline then scanRopes() end
	end)
	addToggle(c, "Trampoline bounce", "trampoline")
	addToggle(c, "Кнопка Air dash", "btnDash", refreshButtons)
	addToggle(c, "Кнопка Dive", "btnDive", refreshButtons)

	-- velocity graph
	local BARS = 60
	local graph = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.82, 4), Size = UDim2.fromOffset(BARS * 3 + 8, 54),
		BackgroundColor3 = BG, BackgroundTransparency = 0.35, BorderSizePixel = 0, Active = true, Visible = false,
	}, gui)
	corner(graph, 8)
	graph.Name = "Graph"
	draggable(graph, graph)
	local peakText = label(graph, "", 10, { Size = UDim2.new(1, -8, 0, 12), Position = UDim2.fromOffset(4, 1), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = MUTED })
	local bars, history = {}, table.create(BARS, 0)
	for i = 1, BARS do
		bars[i] = make("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 4 + (i - 1) * 3, 1, -3), Size = UDim2.fromOffset(2, 1), BorderSizePixel = 0 }, graph)
	end
	addToggle(addCard(visual[1], "ГРАФИК"), "Velocity graph", "graph")
	local last = 0
	connect(RunService.RenderStepped, function()
		graph.Visible = S.graph
		if not S.graph or os.clock() - last < 0.08 then return end
		last = os.clock()
		local _, _, root = getChar()
		table.remove(history, 1)
		table.insert(history, root and flat(root.AssemblyLinearVelocity).Magnitude or 0)
		local peak = math.max(32, table.unpack(history))
		local color = colorOf(S.color)
		for i, bar in ipairs(bars) do
			bar.Size = UDim2.fromOffset(2, math.max(1, history[i] / peak * 38))
			bar.BackgroundColor3 = color
		end
		peakText.Text = string.format("%d  ·  пик %d", history[BARS], peak)
	end)
end)()

--============================== AIMBOT =============================
;(function()
	S.aim, S.aimTeam, S.aimWall, S.aimCircle, S.btnAim = false, true, true, true, true
	S.aimPart, S.aimFov, S.aimSmooth = "Head", 120, 0.35

	local tab = addTab("Aimbot")
	local c = addCard(tab[1], "AIMBOT")
	local drawAim
	local function drawButton()
		screen.btnAim.Text = S.aim and "AIM\nON" or "AIM\nOFF"
		screen.btnAim.BackgroundTransparency = S.aim and 0 or 0.25
	end
	drawAim = addToggle(c, "Включить", "aim", function() drawButton() end)
	addToggle(c, "Не целить в свою команду", "aimTeam")
	addToggle(c, "Только видимые", "aimWall")
	addToggle(c, "Круг FOV", "aimCircle")
	addToggle(c, "Кнопка AIM", "btnAim", refreshButtons)

	c = addCard(tab[2], "НАСТРОЙКИ")
	for _, item in ipairs({
		{ "Цель", "aimPart", { "Head", "HumanoidRootPart" } },
		{ "FOV", "aimFov", { 120, 200, 320, 60 } },
		{ "Плавность", "aimSmooth", { 0.35, 0.6, 1, 0.15 } },
	}) do
		addCycle(c, item[1], item[3], function() return S[item[2]] end, function(x) S[item[2]] = x end)
	end

	tapButton("btnAim", "", -350, -270, Enum.KeyCode.G, function()
		S.aim = not S.aim
		drawAim()
		drawButton()
	end)
	drawButton()

	local aimGui = make("ScreenGui", { Name = "MovementAim", ResetOnSpawn = false, DisplayOrder = 9 }, lp.PlayerGui)
	aimGui.ScreenInsets = Enum.ScreenInsets.None
	local circle = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Visible = false }, aimGui)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, circle)
	make("UIStroke", { Color = ACCENT, Transparency = 0.4 }, circle)

	local sight = RaycastParams.new()
	sight.FilterType = Enum.RaycastFilterType.Exclude

	local function findTarget(camera)
		local middle = camera.ViewportSize / 2
		local best, bestDist = nil, S.aimFov
		for _, player in ipairs(Players:GetPlayers()) do
			if player == lp then continue end
			if S.aimTeam and player.Team ~= nil and player.Team == lp.Team then continue end
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local part = char and char:FindFirstChild(S.aimPart)
			if not part or not hum or hum.Health <= 0 or char:FindFirstChildOfClass("ForceField") then continue end
			local point, visible = camera:WorldToViewportPoint(part.Position)
			local dist = (Vector2.new(point.X, point.Y) - middle).Magnitude
			if not visible or dist >= bestDist then continue end
			if S.aimWall then
				sight.FilterDescendantsInstances = { lp.Character }
				local origin = camera.CFrame.Position
				local hit = workspace:Raycast(origin, part.Position - origin, sight)
				if hit and not hit.Instance:IsDescendantOf(char) then continue end
			end
			best, bestDist = part, dist
		end
		return best
	end

	RunService:BindToRenderStep("MovementAim", Enum.RenderPriority.Camera.Value + 2, function(dt)
		circle.Visible = S.aim and S.aimCircle
		circle.Size = UDim2.fromOffset(S.aimFov * 2, S.aimFov * 2)
		if not S.aim or M.replaying or not getChar() then return end
		local camera = workspace.CurrentCamera
		local target = findTarget(camera)
		if not target then return end
		local goal = CFrame.lookAt(camera.CFrame.Position, target.Position)
		local alpha = S.aimSmooth >= 1 and 1 or 1 - (1 - S.aimSmooth) ^ (dt * 60)
		camera.CFrame = camera.CFrame:Lerp(goal, alpha)
	end)

	onUnload(function()
		RunService:UnbindFromRenderStep("MovementAim")
		aimGui:Destroy()
	end)
end)()

--============================== ESP ================================
local espGui = make("ScreenGui", { Name = "MovementESP", ResetOnSpawn = false, DisplayOrder = 10 }, lp.PlayerGui)
espGui.ScreenInsets = Enum.ScreenInsets.None
local espRoot = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, espGui)
;(function()
	local espTab = addTab("ESP")
	local c = addCard(espTab[1], "ESP")
	addToggle(c, "Включить", "esp")
	addToggle(c, "Name tag", "espName")
	addToggle(c, "Бокс", "espBox")
	addToggle(c, "Скелетон", "espBone")
	c = addCard(espTab[2], "НАСТРОЙКИ")
	addToggle(c, "Дистанция", "espDist")
	addToggle(c, "Скрыть свою команду", "espTeam")
	for _, item in ipairs({
		{ "Цвет", "espColor", { "Красный", "Белый", "Зелёный", "Жёлтый", "Радуга" } },
		{ "Дальность", "espRange", { 300, 1000, 100 } },
		{ "Толщина", "espThick", { 1, 2, 3 } },
	}) do
		addCycle(c, item[1], item[3], function() return S[item[2]] end, function(x) S[item[2]] = x end)
	end

	local R15 = {
		{ "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
		{ "UpperTorso", "LeftUpperArm" }, { "LeftUpperArm", "LeftLowerArm" }, { "LeftLowerArm", "LeftHand" },
		{ "UpperTorso", "RightUpperArm" }, { "RightUpperArm", "RightLowerArm" }, { "RightLowerArm", "RightHand" },
		{ "LowerTorso", "LeftUpperLeg" }, { "LeftUpperLeg", "LeftLowerLeg" }, { "LeftLowerLeg", "LeftFoot" },
		{ "LowerTorso", "RightUpperLeg" }, { "RightUpperLeg", "RightLowerLeg" }, { "RightLowerLeg", "RightFoot" },
	}

	local function bones(char)
		local list = {}
		local torso = char:FindFirstChild("Torso")
		if not torso then
			for _, pair in ipairs(R15) do
				local a, b = char:FindFirstChild(pair[1]), char:FindFirstChild(pair[2])
				if a and b then table.insert(list, { a.Position, b.Position }) end
			end
			return list
		end
		local neck = torso.CFrame:PointToWorldSpace(Vector3.new(0, 1, 0))
		local hip = torso.CFrame:PointToWorldSpace(Vector3.new(0, -1, 0))
		local head = char:FindFirstChild("Head")
		if head then table.insert(list, { head.Position, neck }) end
		table.insert(list, { neck, hip })
		for _, name in ipairs({ "Left Arm", "Right Arm", "Left Leg", "Right Leg" }) do
			local limb = char:FindFirstChild(name)
			if limb then
				local joint = limb.CFrame:PointToWorldSpace(Vector3.new(0, 0.6, 0))
				table.insert(list, { string.find(name, "Arm") and neck or hip, joint })
				table.insert(list, { joint, limb.CFrame:PointToWorldSpace(Vector3.new(0, -1, 0)) })
			end
		end
		return list
	end

	local objects = {}
	local function create(player)
		local folder = make("Folder", { Name = player.Name }, espRoot)
		local box = make("Frame", { BackgroundTransparency = 1, Visible = false }, folder)
		local name = label(folder, "", 13, {
			AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(220, 16),
			Font = Enum.Font.GothamBold, TextStrokeTransparency = 0.3, Visible = false,
		})
		local lines = {}
		for i = 1, #R15 do
			lines[i] = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, Visible = false }, folder)
		end
		local o = { folder = folder, box = box, stroke = make("UIStroke", {}, box), name = name, lines = lines }
		o.round = make("UICorner", { CornerRadius = UDim.new(0, 0) }, box)
		o.grad = make("UIGradient", { Color = ColorSequence.new(WHITE, ACCENT), Rotation = 90, Enabled = false }, o.stroke)
		o.dot = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(6, 6), BorderSizePixel = 0, Visible = false }, folder)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, o.dot)
		o.snap = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, Visible = false }, folder)
		o.info = label(folder, "", 11, { AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(220, 14), Visible = false })
		objects[player] = o
		return o
	end

	local function update()
		local camera = workspace.CurrentCamera
		local center = camera:WorldToViewportPoint(camera.CFrame.Position + camera.CFrame.LookVector * 10)
		local shift = espRoot.AbsoluteSize / 2 - Vector2.new(center.X, center.Y)
		local function project(pos)
			local p, visible = camera:WorldToViewportPoint(pos)
			return Vector3.new(p.X + shift.X, p.Y + shift.Y, p.Z), visible
		end
		local color = colorOf(S.espColor)
		for _, player in ipairs(Players:GetPlayers()) do
			if player == lp then continue end
			local o = objects[player] or create(player)
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local show = S.esp and root ~= nil and hum ~= nil and hum.Health > 0
				and not (S.espTeam and player.Team ~= nil and player.Team == lp.Team)
			local dist, mid, onScreen = 0, nil, false
			if show then
				dist = (camera.CFrame.Position - root.Position).Magnitude
				mid, onScreen = project(root.Position)
				show = onScreen and dist <= S.espRange
			end
			if show and S.espVisible then
				local sp = RaycastParams.new()
				sp.FilterType = Enum.RaycastFilterType.Exclude
				sp.FilterDescendantsInstances = { lp.Character }
				local origin = camera.CFrame.Position
				local hit = workspace:Raycast(origin, root.Position - origin, sp)
				show = not hit or hit.Instance:IsDescendantOf(char)
			end
			o.dot.Visible, o.snap.Visible, o.info.Visible = false, false, false
			if show then
				local alpha = 1 - S.espOpacity
				local font = Enum.Font[S.espFont]
				o.name.Font, o.info.Font = font, font
				o.name.TextTransparency, o.info.TextTransparency = alpha, alpha
				o.stroke.Transparency, o.dot.BackgroundTransparency, o.snap.BackgroundTransparency = alpha, alpha, alpha
				o.round.CornerRadius = UDim.new(0, S.espRound)
				o.grad.Enabled = S.espGradient
				local headPart = char:FindFirstChild("Head")
				if S.espHeadDot and headPart then
					local hp = project(headPart.Position)
					o.dot.Position, o.dot.BackgroundColor3, o.dot.Visible = UDim2.fromOffset(hp.X, hp.Y), color, true
				end
				if S.espSnap then
					local from = Vector2.new(espRoot.AbsoluteSize.X / 2, espRoot.AbsoluteSize.Y)
					local d = Vector2.new(mid.X, mid.Y) - from
					o.snap.Position = UDim2.fromOffset(from.X + d.X / 2, from.Y + d.Y / 2)
					o.snap.Size = UDim2.fromOffset(d.Magnitude, S.espThick)
					o.snap.Rotation = math.deg(math.atan2(d.Y, d.X))
					o.snap.BackgroundColor3, o.snap.Visible = color, true
				end
				local tool = char:FindFirstChildOfClass("Tool")
				if tool and (S.espWeapon or S.espAmmo) then
					local ammo = tool:GetAttribute("Ammo")
					local value = tool:FindFirstChild("Ammo")
					if ammo == nil and value and value:IsA("ValueBase") then ammo = value.Value end
					local low = project(root.Position - Vector3.new(0, 3.4, 0))
					o.info.Text = (S.espWeapon and tool.Name or "") .. (S.espAmmo and ammo ~= nil and ("  [" .. tostring(ammo) .. "]") or "")
					o.info.TextColor3, o.info.Position, o.info.Visible = color, UDim2.fromOffset(low.X, low.Y), true
				end
			end
			o.box.Visible = show and S.espBox
			o.name.Visible = show and (S.espName or S.espDist)
			if show then
				local head = project(root.Position + Vector3.new(0, 2.8, 0))
				local feet = project(root.Position - Vector3.new(0, 3.2, 0))
				local h = math.abs(feet.Y - head.Y)
				o.box.Position = UDim2.fromOffset(mid.X - h * 0.275, head.Y)
				o.box.Size = UDim2.fromOffset(h * 0.55, h)
				o.stroke.Color, o.stroke.Thickness = color, S.espThick
				o.name.Text = (S.espName and player.DisplayName or "") .. (S.espDist and " [" .. math.floor(dist) .. "]" or "")
				o.name.TextColor3 = color
				o.name.Position = UDim2.fromOffset(mid.X, head.Y - 2)
			end
			local list = (show and S.espBone) and bones(char) or {}
			for i, line in ipairs(o.lines) do
				local visible = false
				if list[i] then
					local a, b = project(list[i][1]), project(list[i][2])
					if a.Z > 0 and b.Z > 0 then
						local d = Vector2.new(b.X - a.X, b.Y - a.Y)
						line.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
						line.Size = UDim2.fromOffset(d.Magnitude, S.espThick)
						line.Rotation = math.deg(math.atan2(d.Y, d.X))
						line.BackgroundColor3 = color
						visible = true
					end
				end
				line.Visible = visible
			end
		end
	end

	RunService:BindToRenderStep("MovementESP", Enum.RenderPriority.Camera.Value + 1, update)
	connect(Players.PlayerRemoving, function(player)
		if objects[player] then
			objects[player].folder:Destroy()
			objects[player] = nil
		end
	end)
	onUnload(function()
		RunService:UnbindFromRenderStep("MovementESP")
		espGui:Destroy()
	end)
end)()

--============================ recorder =============================
;(function()
	local tab = addTab("Recorder")
	local controls, info = addCard(tab[1], "RECORDER"), addCard(tab[2], "СТАТУС")
	local frames, mode, clock, index = {}, "idle", 0, 1
	local ghost, playChar, lastPoint
	local trail = Instance.new("Folder")
	local status = addAction(info, "Нет записи")
	local timer = addAction(info, "00:00.0")
	addToggle(info, "Повтор призраком", "ghost")
	addToggle(info, "Линии следов", "trail", function()
		trail.Parent = S.trail and workspace.CurrentCamera or nil
	end)

	local function stop()
		mode, playChar, M.replaying = "idle", nil, false
		if ghost then
			ghost:Destroy()
			ghost = nil
		end
		status.Text = #frames > 0 and "Запись готова" or "Нет записи"
	end

	local function makeGhost(char)
		local old = char.Archivable
		char.Archivable = true
		local copy = char:Clone()
		char.Archivable = old
		for _, obj in ipairs(copy:GetDescendants()) do
			if obj:IsA("LuaSourceContainer") then
				obj:Destroy()
			elseif obj:IsA("BasePart") then
				obj.Anchored, obj.CanCollide, obj.CanQuery, obj.CanTouch = true, false, false, false
				obj.Transparency = obj.Name == "HumanoidRootPart" and 1 or 0.6
			end
		end
		copy.Parent = workspace.CurrentCamera
		return copy
	end

	local function play()
		local char = getChar()
		if not char or #frames < 2 or mode == "record" then return end
		if mode ~= "pause" then
			clock, index, playChar = 0, 1, char
			if S.ghost then ghost = makeGhost(char) end
		end
		mode, status.Text = "play", "Повтор"
		M.replaying = ghost == nil
		if M.replaying then
			releaseSurf()
			releaseRide()
		end
	end

	addAction(controls, "● Начать запись", function()
		if not getChar() then return end
		stop()
		table.clear(frames)
		trail:ClearAllChildren()
		clock, lastPoint, mode, status.Text = 0, nil, "record", "Идёт запись"
	end)
	addAction(controls, "■ Остановить", stop)
	addAction(controls, "▶ Начать повтор", play)
	addAction(controls, "II Пауза повтора", function()
		if mode == "play" then mode, status.Text = "pause", "Пауза" end
	end)
	addAction(controls, "↺ Перезапустить повтор", function()
		if mode == "record" then return end
		stop()
		play()
	end)

	connect(RunService.Heartbeat, function(dt)
		if mode == "idle" then return end
		local char, hum, root = getChar()
		if not root or (mode ~= "record" and char ~= playChar) then return stop() end

		if mode == "record" then
			clock += dt
			table.insert(frames, { t = clock, cf = root.CFrame, v = root.AssemblyLinearVelocity })
			local point = root.Position - Vector3.new(0, feetOffset(hum, root) - 0.1, 0)
			if not lastPoint then
				lastPoint = point
			elseif (point - lastPoint).Magnitude >= 1 then
				make("Part", {
					Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
					Material = Enum.Material.Neon, Color = ACCENT,
					Size = Vector3.new(0.15, 0.15, (point - lastPoint).Magnitude),
					CFrame = CFrame.lookAt((lastPoint + point) / 2, point),
				}, trail)
				lastPoint = point
			end
			if clock >= 300 then stop() end
		else
			if mode == "play" then clock += dt end
			while index < #frames - 1 and frames[index + 1].t < clock do index += 1 end
			local a, b = frames[index], frames[index + 1]
			local cf = a.cf:Lerp(b.cf, math.clamp((clock - a.t) / math.max(b.t - a.t, 0.001), 0, 1))
			if ghost then
				local gRoot = ghost:FindFirstChild("HumanoidRootPart")
				if gRoot then ghost:PivotTo(cf * gRoot.CFrame:ToObjectSpace(ghost:GetPivot())) end
			else
				root.CFrame = cf
				root.AssemblyLinearVelocity = mode == "play" and a.v or Vector3.zero
			end
			if clock >= frames[#frames].t then stop() end
		end
		timer.Text = string.format("%02d:%04.1f", math.floor(clock / 60), clock % 60)
	end)

	onUnload(function()
		stop()
		trail:Destroy()
	end)
end)()

--===================== WORLD / CHAMS / EFFECTS / HUD ===============
;(function()
	local Lighting = game:GetService("Lighting")
	local Debris = game:GetService("Debris")
	local defaults = {
		espVisible = false, espHeadDot = false, espSnap = false, espWeapon = false, espAmmo = false,
		espGradient = false, espRound = 0, espFont = "GothamBold", espOpacity = 1,
		wDrop = false, wNade = false, wBomb = false, wKit = false, wHostage = false, wObj = false, wNames = true, wTimer = true,
		chams = false, chamsVis = true, chamsTeam = false, chamsWire = false, chamsOutline = true, chamsGlow = 0.5,
		chamsColor = "Красный", chamsHidden = "Жёлтый", chamsSelf = false, chamsLight = false, chamsSelfColor = "Белый",
		hitMarker = false, hitSoundFx = false, dmgNumbers = false, killFx = false, tracers = false, impacts = false, nadeArc = false,
		keyList = false, statPanel = false,
		world = false, time = "Как в игре", skyColor = "Как в игре", sunColor = "Как в игре", tint = "Нет",
		desat = false, bloom = false, ambient = "Как в игре", fog = 0, stars = 3000, skyRotate = false, clouds = "Как в игре",
		fxStars = false, fxFireflies = false, fxAsh = false, fxDust = false, fxWind = false, fxLeaves = false,
		fxFloat = false, fxLightning = false, fxAurora = false, fxPower = 1, fxDensity = 1, fxSpeed = 1,
	}
	for k, v in pairs(defaults) do S[k] = v end

	local TINTS = {
		["Фиолетовый"] = Color3.fromRGB(190, 160, 255), ["Синий"] = Color3.fromRGB(150, 185, 255),
		["Розовый"] = Color3.fromRGB(255, 165, 215), ["Оранжевый"] = Color3.fromRGB(255, 185, 120),
		["Бирюзовый"] = Color3.fromRGB(140, 240, 240), ["Красный"] = Color3.fromRGB(255, 130, 120),
	}
	local TINT_NAMES = { "Фиолетовый", "Синий", "Розовый", "Оранжевый", "Бирюзовый", "Красный" }
	local function options(first) local t = { first } for _, n in ipairs(TINT_NAMES) do table.insert(t, n) end return t end

	local function cycle(card, text, key, list)
		addCycle(card, text, list, function() return S[key] end, function(x) S[key] = x end)
	end
	local function toggles(card, list)
		for _, item in ipairs(list) do addToggle(card, item[1], item[2]) end
	end

	local folder = make("Folder", { Name = "GptWinWorld" }, workspace.CurrentCamera)
	local marks = make("Folder", { Name = "GptWinMarks" }, lp.PlayerGui)

	-- ----- меню -----
	local function column(page, i)
		local list = {}
		for _, child in ipairs(pages[page]:GetChildren()) do
			if child:IsA("Frame") then table.insert(list, child) end
		end
		table.sort(list, function(a, b) return a.Position.X.Scale < b.Position.X.Scale end)
		return list[i]
	end

	local c = addCard(column("ESP", 1), "ДОПОЛНИТЕЛЬНО")
	toggles(c, { { "Weapon ESP", "espWeapon" }, { "Ammo ESP", "espAmmo" }, { "Head dot", "espHeadDot" }, { "Snaplines", "espSnap" }, { "Только видимые", "espVisible" } })
	c = addCard(column("ESP", 2), "ОФОРМЛЕНИЕ")
	toggles(c, { { "Градиент", "espGradient" } })
	cycle(c, "Скругление", "espRound", { 0, 4, 8, 16 })
	cycle(c, "Шрифт", "espFont", { "GothamBold", "Gotham", "Code", "Arcade", "FredokaOne" })
	cycle(c, "Прозрачность", "espOpacity", { 1, 0.75, 0.5, 0.25 })
	c = addCard(column("ESP", 1), "CHAMS")
	toggles(c, { { "Player chams", "chams" }, { "Видимый / скрытый цвет", "chamsVis" }, { "Team chams", "chamsTeam" }, { "Wireframe", "chamsWire" }, { "Outline", "chamsOutline" } })
	cycle(c, "Заливка", "chamsGlow", { 0.5, 0.2, 0.8, 1 })
	toggles(c, { { "Glow (свечение)", "chamsLight" }, { "Чамсы на меня", "chamsSelf" } })
	cycle(c, "Мой цвет", "chamsSelfColor", { "Белый", "Зелёный", "Жёлтый", "Красный", "Радуга" })
	cycle(c, "Цвет видимых", "chamsColor", { "Красный", "Зелёный", "Белый", "Жёлтый", "Радуга" })
	cycle(c, "Цвет за стеной", "chamsHidden", { "Жёлтый", "Белый", "Красный", "Зелёный", "Радуга" })
	c = addCard(column("ESP", 2), "WORLD ESP")
	toggles(c, { { "Выпавшее оружие", "wDrop" }, { "Названия", "wNames" }, { "Гранаты", "wNade" }, { "Бомба", "wBomb" }, { "Таймер бомбы", "wTimer" }, { "Defuse kit", "wKit" }, { "Заложники", "wHostage" }, { "Objective", "wObj" } })

	c = addCard(column("Visuals", 1), "ЭФФЕКТЫ")
	toggles(c, { { "Hit marker", "hitMarker" }, { "Hit sound", "hitSoundFx" }, { "Damage indicator", "dmgNumbers" }, { "Kill effect", "killFx" }, { "Tracers", "tracers" }, { "Bullet impact", "impacts" }, { "Траектория гранаты", "nadeArc" } })
	c = addCard(column("Visuals", 2), "HUD")
	toggles(c, { { "Keybind list", "keyList" }, { "FPS / Ping / координаты", "statPanel" } })

	local world = addTab("World")
	c = addCard(world[1], "МИР")
	addToggle(c, "Включить изменения мира", "world")
	cycle(c, "Время", "time", { "Как в игре", "Ночь", "Закат", "Рассвет", "День" })
	cycle(c, "Перекраска", "tint", options("Нет"))
	cycle(c, "Ambient light", "ambient", options("Как в игре"))
	toggles(c, { { "Desaturation", "desat" } })
	c = addCard(world[1], "НЕБО")
	cycle(c, "Цвет неба", "skyColor", options("Как в игре"))
	cycle(c, "Цвет солнца", "sunColor", options("Как в игре"))
	cycle(c, "Облака", "clouds", { "Как в игре", "Нет", "Лёгкие", "Густые" })
	cycle(c, "Звёзды", "stars", { 3000, 0, 5000 })
	cycle(c, "Туман", "fog", { 0, 0.3, 0.45, 0.6 })
	toggles(c, { { "Вращение неба", "skyRotate" } })
	local function preset(name, values)
		addAction(c, name, function()
			for k, v in pairs(values) do S[k] = v end
			for _, redraw in ipairs(redraws) do redraw() end
		end)
	end
	preset("🌇 Sunset Sky", { world = true, time = "Закат", skyColor = "Розовый", sunColor = "Оранжевый", clouds = "Густые", fog = 0.3 })
	preset("🌌 Galaxy Sky", { world = true, time = "Ночь", skyColor = "Синий", clouds = "Нет", stars = 5000, fog = 0 })
	preset("🔥 Apocalypse Sky", { world = true, time = "Закат", skyColor = "Красный", tint = "Оранжевый", clouds = "Густые", fog = 0.45 })
	preset("☁ Clean Sky", { world = true, time = "День", skyColor = "Бирюзовый", tint = "Нет", clouds = "Лёгкие", fog = 0 })

	c = addCard(world[2], "АТМОСФЕРА")
	toggles(c, { { "Падающие звёзды", "fxStars" }, { "Пыль", "fxDust" }, { "Ветер", "fxWind" }, { "Листья", "fxLeaves" }, { "Молнии", "fxLightning" }, { "Северное сияние", "fxAurora" } })
	c = addCard(world[2], "НАСТРОЙКИ ЭФФЕКТОВ")
	cycle(c, "Интенсивность", "fxPower", { 1, 1.5, 2, 0.5 })
	cycle(c, "Плотность", "fxDensity", { 1, 2, 3, 0.5 })
	cycle(c, "Скорость", "fxSpeed", { 1, 1.5, 2, 0.5 })

	-- ----- мир: всё возвращается при выключении -----
	local original = {}
	for _, prop in ipairs({ "ClockTime", "Ambient", "OutdoorAmbient", "ColorShift_Top" }) do original[prop] = Lighting[prop] end
	local made, hidden = {}, {}
	local mySky
	local applied = false

	local function restoreWorld()
		for _, obj in ipairs(made) do obj:Destroy() end
		table.clear(made)
		for obj, parent in pairs(hidden) do obj.Parent = parent end
		table.clear(hidden)
		if applied then
			for prop, value in pairs(original) do Lighting[prop] = value end
		end
		applied, mySky = false, nil
	end
	local function add(class, props, parent)
		local obj = make(class, props, parent or Lighting)
		table.insert(made, obj)
		return obj
	end
	local function hide(obj)
		if obj then
			hidden[obj] = obj.Parent
			obj.Parent = nil
		end
	end

	local function applyWorld()
		restoreWorld()
		if not S.world then return end
		applied = true
		local times = { ["Ночь"] = 0.5, ["Закат"] = 17.8, ["Рассвет"] = 6.3, ["День"] = 13 }
		if times[S.time] then Lighting.ClockTime = times[S.time] end
		if TINTS[S.ambient] then
			Lighting.Ambient, Lighting.OutdoorAmbient = TINTS[S.ambient], TINTS[S.ambient]
		end
		if TINTS[S.sunColor] then
			Lighting.ColorShift_Top = TINTS[S.sunColor]
			add("SunRaysEffect", { Intensity = 0.1 })
		end
		if TINTS[S.tint] or S.desat then
			add("ColorCorrectionEffect", { TintColor = TINTS[S.tint] or WHITE, Saturation = S.desat and -0.6 or 0 })
		end
		if S.bloom then add("BloomEffect", { Intensity = 0.8, Size = 30, Threshold = 1.2 }) end
		if TINTS[S.skyColor] or S.fog > 0 then
			hide(Lighting:FindFirstChildOfClass("Atmosphere"))
			local color = TINTS[S.skyColor] or Color3.fromRGB(200, 205, 215)
			add("Atmosphere", { Color = color, Decay = color, Density = math.max(S.fog, 0.25), Haze = 2, Glare = 0.3 })
		end
		hide(Lighting:FindFirstChildOfClass("Sky"))
		mySky = add("Sky", { StarCount = S.stars })
		local terrain = workspace.Terrain
		if S.clouds ~= "Как в игре" then
			hide(terrain:FindFirstChildOfClass("Clouds"))
			if S.clouds ~= "Нет" then
				add("Clouds", { Cover = S.clouds == "Густые" and 0.75 or 0.45, Density = S.clouds == "Густые" and 0.7 or 0.3, Color = TINTS[S.skyColor] or WHITE }, terrain)
			end
		end
	end

	-- ----- частицы вокруг камеры -----
	local function emitterPart(height)
		return make("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.new(90, height, 90) }, folder)
	end
	local volume, sky = emitterPart(40), emitterPart(1)
	local FX = {
		fxStars = { sky, Color3.fromRGB(255, 245, 200), 6, 0.6, 1.5, 45, -1, 1 },
		fxFireflies = { volume, Color3.fromRGB(190, 255, 90), 18, 0.25, 4, 2, 0, 1 },
		fxAsh = { sky, Color3.fromRGB(120, 115, 110), 60, 0.25, 7, 6, -1, 0 },
		fxDust = { volume, Color3.fromRGB(210, 185, 140), 70, 0.12, 4, 1, 0, 0.3 },
		fxWind = { volume, Color3.fromRGB(235, 240, 255), 30, 0.15, 1.2, 55, 0, 0.5 },
		fxLeaves = { sky, Color3.fromRGB(230, 140, 50), 18, 0.5, 9, 5, -1, 0 },
		fxFloat = { volume, ACCENT, 35, 0.3, 5, 1.5, 1, 1 },
	}
	local emitters = {}
	for key, d in pairs(FX) do
		emitters[key] = make("ParticleEmitter", {
			Enabled = false, Color = ColorSequence.new(d[2]), LightEmission = d[8],
			Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		}, d[1])
	end

	local ribbons = {}
	for i = 1, 14 do
		ribbons[i] = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.Neon, Transparency = 1, Size = Vector3.new(26, 40, 0.2) }, folder)
	end

	local function beam(a, b, width, color, life)
		local part = make("Part", {
			Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
			Material = Enum.Material.Neon, Color = color, Size = Vector3.new(width, width, (b - a).Magnitude),
			CFrame = CFrame.lookAt((a + b) / 2, b),
		}, folder)
		tween(part, { Transparency = 1 }, life)
		Debris:AddItem(part, life)
	end

	-- ----- chams -----
	local chams = {}
	local function clearCham(player)
		local ch = chams[player]
		if ch then
			ch.highlight:Destroy()
			if ch.light then ch.light:Destroy() end
			for _, box in ipairs(ch.wires) do box:Destroy() end
			chams[player] = nil
		end
	end

	local function sees(camera, part, char)
		local sp = RaycastParams.new()
		sp.FilterType = Enum.RaycastFilterType.Exclude
		sp.FilterDescendantsInstances = { lp.Character, folder }
		local origin = camera.CFrame.Position
		local hit = workspace:Raycast(origin, part.Position - origin, sp)
		return not hit or hit.Instance:IsDescendantOf(char)
	end

	local function updateChams()
		local camera = workspace.CurrentCamera
		local used = 0
		for _, player in ipairs(Players:GetPlayers()) do
			local me = player == lp
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local mate = player.Team ~= nil and player.Team == lp.Team
			local wanted
			if me then
				wanted = S.chamsSelf
			else
				wanted = S.chams and (not mate or S.chamsTeam)
			end
			if not wanted or not root or used >= 30 then
				clearCham(player)
				continue
			end
			used += 1
			local ch = chams[player]
			if not ch or ch.char ~= char then
				clearCham(player)
				ch = { char = char, wires = {}, highlight = make("Highlight", { Adornee = char }, folder) }
				chams[player] = ch
			end
			local color
			if me then
				color = colorOf(S.chamsSelfColor)
			else
				color = colorOf((S.chamsVis and not sees(camera, root, char)) and S.chamsHidden or S.chamsColor)
			end
			if S.chamsLight then
				if not ch.light or ch.light.Parent ~= root then
					ch.light = make("PointLight", { Range = 12, Brightness = 3 }, root)
				end
				ch.light.Color = color
			elseif ch.light then
				ch.light:Destroy()
				ch.light = nil
			end
			local h = ch.highlight
			h.FillColor, h.OutlineColor = color, color
			h.FillTransparency = S.chamsWire and 1 or math.clamp(1 - S.chamsGlow, 0, 1)
			h.OutlineTransparency = S.chamsOutline and 0 or 1
			if S.chamsWire and #ch.wires == 0 then
				for _, part in ipairs(char:GetChildren()) do
					if part:IsA("BasePart") and part ~= root then
						table.insert(ch.wires, make("SelectionBox", { Adornee = part, LineThickness = 0.02 }, folder))
					end
				end
			elseif not S.chamsWire and #ch.wires > 0 then
				for _, box in ipairs(ch.wires) do box:Destroy() end
				table.clear(ch.wires)
			end
			for _, box in ipairs(ch.wires) do box.Color3 = color end
		end
	end
	connect(Players.PlayerRemoving, clearCham)
	onUnload(function()
		for player in pairs(chams) do clearCham(player) end
	end)

	-- ----- world esp: поиск по названиям объектов -----
	local KINDS = {
		{ "wBomb", { "bomb", "c4" }, "БОМБА", Color3.fromRGB(255, 70, 70) },
		{ "wNade", { "grenade", "nade", "molotov", "flashbang", "smoke" }, "ГРАНАТА", Color3.fromRGB(255, 170, 60) },
		{ "wKit", { "defuse", "kit" }, "KIT", Color3.fromRGB(80, 200, 255) },
		{ "wHostage", { "hostage" }, "ЗАЛОЖНИК", Color3.fromRGB(255, 225, 80) },
		{ "wObj", { "objective", "bombsite", "flag" }, "ЦЕЛЬ", Color3.fromRGB(120, 255, 140) },
	}
	local tracked = {}

	local function scan()
		local found = {}
		for _, obj in ipairs(workspace:GetDescendants()) do
			if not (obj:IsA("Model") or obj:IsA("BasePart") or obj:IsA("Tool")) or obj:IsDescendantOf(folder) then continue end
			local model = obj:FindFirstAncestorOfClass("Model")
			if model and model:FindFirstChildOfClass("Humanoid") then continue end
			if obj.Parent:IsA("Tool") or found[obj.Parent] then continue end
			local kind
			local name = string.lower(obj.Name)
			for _, k in ipairs(KINDS) do
				if S[k[1]] then
					for _, word in ipairs(k[2]) do
						if string.find(name, word, 1, true) then kind = k break end
					end
				end
				if kind then break end
			end
			if not kind and S.wDrop and obj:IsA("Tool") then kind = { "wDrop", nil, "ОРУЖИЕ", WHITE } end
			if kind then found[obj] = kind end
		end
		for obj, mark in pairs(tracked) do
			if not found[obj] then
				mark.gui:Destroy()
				tracked[obj] = nil
			end
		end
		for obj, kind in pairs(found) do
			if not tracked[obj] then
				local part = obj:IsA("BasePart") and obj or obj:FindFirstChildWhichIsA("BasePart", true)
				if part then
					local board = make("BillboardGui", { Adornee = part, AlwaysOnTop = true, Size = UDim2.fromOffset(160, 16) }, marks)
					tracked[obj] = { gui = board, kind = kind, born = os.clock(), text = label(board, "", 11, { Font = Enum.Font.GothamBold, TextColor3 = kind[4] }) }
				end
			end
		end
		for obj, mark in pairs(tracked) do
			local text = mark.kind[3] .. (S.wNames and (" · " .. obj.Name) or "")
			if mark.kind[1] == "wBomb" and S.wTimer then
				local left = obj:GetAttribute("TimeLeft") or obj:GetAttribute("Timer")
				text ..= left and ("  " .. tostring(left)) or string.format("  +%dс", math.floor(os.clock() - mark.born))
			end
			mark.text.Text = text
		end
	end

	-- ----- выстрелы и попадания -----
	local lastShot, health = 0, {}
	local overlay = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, espRoot)
	local cross = {}
	for i, data in ipairs({ { -9, -9, 45 }, { 9, -9, -45 }, { -9, 9, -45 }, { 9, 9, 45 } }) do
		cross[i] = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, data[1], 0.5, data[2]), Size = UDim2.fromOffset(10, 2), Rotation = data[3], BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0 }, overlay)
	end

	connect(UIS.InputBegan, function(input, processed)
		if processed or not isPress(input) then return end
		local char = getChar()
		local tool = char and char:FindFirstChildOfClass("Tool")
		if not tool then return end
		lastShot = os.clock()
		if not (S.tracers or S.impacts) then return end
		local camera = workspace.CurrentCamera
		local sp = RaycastParams.new()
		sp.FilterType = Enum.RaycastFilterType.Exclude
		sp.FilterDescendantsInstances = { char, folder }
		local hit = workspace:Raycast(camera.CFrame.Position, camera.CFrame.LookVector * 500, sp)
		local point = hit and hit.Position or camera.CFrame.Position + camera.CFrame.LookVector * 500
		local handle = tool:FindFirstChild("Handle")
		if S.tracers then beam(handle and handle.Position or char:GetPivot().Position, point, 0.08, colorOf(S.color), 0.5) end
		if S.impacts and hit then beam(point, point + hit.Normal * 0.4, 0.4, colorOf(S.color), 2) end
	end)

	local function onHit(player, char, damage, dead)
		if S.hitMarker then
			for _, line in ipairs(cross) do
				line.BackgroundTransparency = 0
				tween(line, { BackgroundTransparency = 1 }, 0.5)
			end
		end
		if S.hitSoundFx and hitSound.SoundId ~= "" then
			hitSound.TimePosition = 0
			hitSound:Play()
		end
		local root = char:FindFirstChild("HumanoidRootPart")
		if not root then return end
		if S.dmgNumbers then
			local board = make("BillboardGui", { Adornee = root, AlwaysOnTop = true, Size = UDim2.fromOffset(80, 20), StudsOffset = Vector3.new(0, 2, 0) }, marks)
			label(board, "-" .. math.floor(damage + 0.5), 14, { Font = Enum.Font.GothamBlack, TextColor3 = Color3.fromRGB(255, 90, 90) })
			tween(board, { StudsOffset = Vector3.new(0, 5, 0) }, 0.8)
			Debris:AddItem(board, 0.8)
		end
		if dead and S.killFx then
			for i = 1, 12 do
				local a = i * math.pi / 6
				beam(root.Position, root.Position + Vector3.new(math.cos(a) * 5, i % 3 * 2, math.sin(a) * 5), 0.2, colorOf("Радуга"), 0.8)
			end
		end
	end

	local function watchHits()
		local camera = workspace.CurrentCamera
		for _, player in ipairs(Players:GetPlayers()) do
			if player == lp then continue end
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not hum then
				health[player] = nil
				continue
			end
			local old = health[player]
			if old and old.hum == hum and hum.Health < old.value and os.clock() - lastShot < 0.6 then
				local point, visible = camera:WorldToViewportPoint(char:GetPivot().Position)
				if visible and (Vector2.new(point.X, point.Y) - camera.ViewportSize / 2).Magnitude < 180 then
					onHit(player, char, old.value - hum.Health, hum.Health <= 0)
				end
			end
			health[player] = { hum = hum, value = hum.Health }
		end
	end

	-- ----- траектория гранаты (оценка) -----
	local arc = {}
	for i = 1, 24 do
		arc[i] = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Size = Vector3.one * 0.3, Transparency = 1 }, folder)
	end
	local function updateArc()
		local char, _, root = getChar()
		local tool = char and char:FindFirstChildOfClass("Tool")
		local name = tool and string.lower(tool.Name) or ""
		local on = S.nadeArc and root and (string.find(name, "nade") or string.find(name, "molotov") or string.find(name, "smoke") or string.find(name, "flash"))
		local start = on and root.Position + Vector3.new(0, 1.5, 0)
		local velocity = on and workspace.CurrentCamera.CFrame.LookVector * 70 + Vector3.new(0, 15, 0)
		for i, ball in ipairs(arc) do
			ball.Transparency = on and 0.2 or 1
			if on then
				local t = i * 0.08
				ball.Position = start + velocity * t - Vector3.new(0, workspace.Gravity * t * t / 2, 0)
				ball.Color = colorOf(S.color)
			end
		end
	end

	-- ----- HUD-панели -----
	local function panel(name, x, y, w, h)
		local frame = make("Frame", { Name = name, Position = UDim2.new(0, x, y, 0), Size = UDim2.fromOffset(w, h), BackgroundColor3 = BG, BackgroundTransparency = 0.3, BorderSizePixel = 0, Active = true, Visible = false }, gui)
		corner(frame, 8)
		draggable(frame, frame)
		return frame, label(frame, "", 11, { Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -12, 1, 0), TextXAlignment = Enum.TextXAlignment.Left })
	end
	local keys, keysText = panel("Keybinds", 12, 0.48, 130, 156)
	keysText.Text = "C · Surf\nF · Wall surf\nV · Airstuck\nT · TP\nQ · Air dash\nE · Dive\nX · Mini jump\nZ · Slide\nG · Aimbot\nПрыжок · Bhop"
	local stats, statsText = panel("Stats", 12, 0.16, 190, 36)

	-- ----- общий цикл -----
	local signature, slow, scanTimer, flashTimer, frames, frameStart = "", 0, 0, 3, 0, os.clock()
	local WORLD_KEYS = { "world", "time", "skyColor", "sunColor", "tint", "desat", "bloom", "ambient", "fog", "stars", "clouds" }

	connect(RunService.RenderStepped, function(dt)
		local now = os.clock()
		local camera = workspace.CurrentCamera
		watchHits()
		updateArc()
		frames += 1

		if S.fxAurora or ribbons[1].Transparency < 1 then
			for i, part in ipairs(ribbons) do
				local t = now * 0.4 * S.fxSpeed + i * 0.5
				part.Transparency = S.fxAurora and math.clamp(0.86 - S.fxPower * 0.04, 0.6, 0.95) or 1
				part.Color = Color3.fromHSV(0.35 + math.sin(t) * 0.15, 0.8, 1)
				part.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new((i - 7.5) * 26, 190 + math.sin(t) * 18, -260 + math.cos(t * 0.7) * 30))
			end
		end

		volume.Position = camera.CFrame.Position
		sky.Position = camera.CFrame.Position + Vector3.new(0, 30, 0)
		if mySky and S.skyRotate then
			pcall(function() mySky.SkyboxOrientation = Vector3.new(0, now * 3 % 360, 0) end)
		end

		if S.fxLightning and now > flashTimer then
			flashTimer = now + math.random(3, 8) / S.fxSpeed
			local from = camera.CFrame.Position + Vector3.new(math.random(-150, 150), 120, math.random(-150, 150))
			for _ = 1, 7 do
				local to = from + Vector3.new(math.random(-9, 9), -18, math.random(-9, 9))
				beam(from, to, 0.5 * S.fxPower, Color3.fromRGB(200, 220, 255), 0.35)
				from = to
			end
			local flashFx = make("ColorCorrectionEffect", { Brightness = 0.15 * S.fxPower }, Lighting)
			tween(flashFx, { Brightness = 0 }, 0.3)
			Debris:AddItem(flashFx, 0.35)
		end

		if now - slow < 0.15 then return end
		slow = now
		updateChams()

		local values = {}
		for i, key in ipairs(WORLD_KEYS) do values[i] = tostring(S[key]) end
		local current = S.world and table.concat(values, "|") or "off"
		if current ~= signature then
			if not (signature == "" and current == "off") then applyWorld() end
			signature = current
		end

		for key, emitter in pairs(emitters) do
			local d = FX[key]
			emitter.Enabled = S[key]
			emitter.Rate = d[3] * S.fxDensity
			emitter.Size = NumberSequence.new(d[4] * S.fxPower)
			emitter.Lifetime = NumberRange.new(d[5])
			emitter.Speed = NumberRange.new(d[6] * S.fxSpeed)
			emitter.EmissionDirection = d[7] == -1 and Enum.NormalId.Bottom or d[7] == 1 and Enum.NormalId.Top or Enum.NormalId.Right
		end

		if now - scanTimer > 1.5 then
			scanTimer = now
			scan()
		end

		keys.Visible, stats.Visible = S.keyList, S.statPanel
		if now - frameStart >= 0.5 then
			local ping = 0
			pcall(function() ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5) end)
			local pos = camera.CFrame.Position
			statsText.Text = string.format("FPS %d  ·  Ping %d\nXYZ %d, %d, %d", math.floor(frames / (now - frameStart) + 0.5), ping, math.floor(pos.X), math.floor(pos.Y), math.floor(pos.Z))
			frames, frameStart = 0, now
		end
	end)

	onUnload(function()
		restoreWorld()
		folder:Destroy()
		marks:Destroy()
	end)
end)()

--========================== WINGS / BACKTRACK =====================
;(function()
	S.wings, S.btSelf, S.btEnemy = false, false, false
	S.wingSpeed, S.btTime = 1, 0.5

	local page = pages.Visuals
	local columns = {}
	for _, child in ipairs(page:GetChildren()) do
		if child:IsA("Frame") then table.insert(columns, child) end
	end
	table.sort(columns, function(a, b) return a.Position.X.Scale < b.Position.X.Scale end)

	local c = addCard(columns[1], "КРЫЛЬЯ АНГЕЛА")
	addToggle(c, "Белые крылья", "wings")
	addCycle(c, "Взмах", { 1, 1.6, 0.5 }, function() return S.wingSpeed end, function(x) S.wingSpeed = x end)
	c = addCard(columns[2], "BACKTRACK (визуал)")
	addToggle(c, "На меня", "btSelf")
	addToggle(c, "На противника", "btEnemy")
	addCycle(c, "Задержка, сек", { 0.5, 1, 0.25 }, function() return S.btTime end, function(x) S.btTime = x end)

	local folder = make("Folder", { Name = "GptWinFx" }, workspace.CurrentCamera)
	local function fxPart(props)
		props.Anchored, props.CanCollide, props.CanQuery, props.CanTouch, props.CastShadow = true, false, false, false, false
		return make("Part", props, folder)
	end

	-- крылья: два ряда перьев на каждой стороне
	local feathers = {}
	for _, side in ipairs({ -1, 1 }) do
		for row = 1, 2 do
			for i = 1, 10 do
				local length = row == 1 and (1.1 + i * 0.22) or (0.6 + i * 0.1)
				local part = fxPart({
					Material = Enum.Material.Neon, Color = row == 1 and Color3.fromRGB(225, 232, 255) or WHITE,
					Size = Vector3.new(0.45, length, 0.12), Transparency = 1,
				})
				make("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, part)
				table.insert(feathers, { part = part, side = side, row = row, i = i, length = length })
			end
		end
	end

	local wingsShown = false
	local function updateWings(now)
		local char = getChar()
		local torso = char and (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso"))
		local head = char and char:FindFirstChild("Head")
		local show = S.wings and torso ~= nil and head ~= nil
			and (workspace.CurrentCamera.CFrame.Position - head.Position).Magnitude > 1.5
		if not show then
			if wingsShown then
				wingsShown = false
				for _, f in ipairs(feathers) do f.part.Transparency = 1 end
			end
			return
		end
		wingsShown = true
		local t = now * 2.6 * S.wingSpeed
		for _, f in ipairs(feathers) do
			local k = f.i / 10
			local flap = math.sin(t - k * 0.9) -- кончики крыла чуть отстают
			local base = torso.CFrame * CFrame.new(f.side * 0.25, 0.45, 0.65 + f.row * 0.07)
				* CFrame.Angles(0, -f.side * (0.25 + flap * 0.45), f.side * flap * 0.18)
			local x = f.side * f.i * 0.34
			local y = math.sin(k * math.pi * 0.8) * 1.3 - (f.row - 1) * 0.1
			f.part.CFrame = base * CFrame.new(x, y, 0) * CFrame.Angles(0, 0, f.side * k * 0.85) * CFrame.new(0, -f.length / 2, 0)
			f.part.Transparency = f.row == 1 and 0.2 or 0.05
		end
	end

	-- backtrack: полупрозрачная копия позы с задержкой
	local tracks = {}
	local function drop(player)
		local track = tracks[player]
		if track then
			for _, part in pairs(track.ghost) do part:Destroy() end
			tracks[player] = nil
		end
	end

	local function updateBacktrack(now)
		for _, player in ipairs(Players:GetPlayers()) do
			local me = player == lp
			local mate = player.Team ~= nil and player.Team == lp.Team
			local wanted
			if me then
				wanted = S.btSelf
			else
				wanted = S.btEnemy and not mate
			end
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not wanted or not root or not hum or hum.Health <= 0 then
				drop(player)
				continue
			end
			local track = tracks[player]
			if not track or track.char ~= char then
				drop(player)
				track = { char = char, history = {}, ghost = {} }
				tracks[player] = track
			end
			local frame = { t = now, root = root.Position, parts = {} }
			for _, part in ipairs(char:GetChildren()) do
				if part:IsA("BasePart") and part ~= root then frame.parts[part] = part.CFrame end
			end
			table.insert(track.history, frame)
			-- оставляем самый старый кадр, который уже не моложе задержки
			while #track.history > 1 and track.history[2].t <= now - S.btTime do
				table.remove(track.history, 1)
			end
			local old = track.history[1]
			local show = (old.root - root.Position).Magnitude > 0.8
			local color = colorOf(me and "Белый" or "Красный")
			for part, cf in pairs(old.parts) do
				local ghost = track.ghost[part]
				if not ghost then
					ghost = fxPart({ Material = Enum.Material.Neon, Size = part.Size })
					if part.Name == "Head" then make("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, ghost) end
					track.ghost[part] = ghost
				end
				ghost.CFrame, ghost.Color, ghost.Transparency = cf, color, show and 0.65 or 1
			end
		end
	end
	connect(Players.PlayerRemoving, drop)

	connect(RunService.RenderStepped, function()
		local now = os.clock()
		updateWings(now)
		updateBacktrack(now)
	end)
	onUnload(function() folder:Destroy() end)
end)()

--============================ EFFECTS ==============================
;(function()
	local Lighting = game:GetService("Lighting")
	for _, key in ipairs({ "efBloom", "efMotion", "efDof", "efChroma", "efGrain", "efVignette", "efShake", "efHeat", "efFlare" }) do
		S[key] = false
	end
	S.efGrade, S.efPower = "Нет", 1

	local columns = {}
	for _, child in ipairs(pages.World:GetChildren()) do
		if child:IsA("Frame") then table.insert(columns, child) end
	end
	table.sort(columns, function(a, b) return a.Position.X.Scale < b.Position.X.Scale end)

	local c = addCard(columns[1], "EFFECTS")
	for _, item in ipairs({
		{ "Bloom", "efBloom" }, { "Motion blur", "efMotion" }, { "Depth of field", "efDof" },
		{ "Chromatic aberration", "efChroma" }, { "Film grain", "efGrain" }, { "Vignette", "efVignette" },
		{ "Screen shake", "efShake" }, { "Lens flare", "efFlare" }, { "Heat distortion", "efHeat" },
	}) do
		addToggle(c, item[1], item[2])
	end
	addCycle(c, "Color grading", { "Нет", "Кино", "Тёплый", "Холодный", "Сочный", "Ч/Б" }, function() return S.efGrade end, function(x) S.efGrade = x end)
	addCycle(c, "Сила эффектов", { 1, 1.5, 2, 0.5 }, function() return S.efPower end, function(x) S.efPower = x end)

	local overlay = make("ScreenGui", { Name = "MovementFxOverlay", ResetOnSpawn = false, DisplayOrder = 8 }, lp.PlayerGui)
	overlay.ScreenInsets = Enum.ScreenInsets.None

	-- края экрана: виньетка и цветная аберрация
	local function edge(position, size, anchor, rotation, color)
		local frame = make("Frame", { Position = position, Size = size, AnchorPoint = anchor, BackgroundColor3 = color, BorderSizePixel = 0, Visible = false }, overlay)
		make("UIGradient", { Rotation = rotation, Transparency = NumberSequence.new(0.25, 1) }, frame)
		return frame
	end
	local black, zero = Color3.new(0, 0, 0), Vector2.zero
	local vignette = {
		edge(UDim2.fromScale(0, 0), UDim2.fromScale(0.22, 1), zero, 0, black),
		edge(UDim2.fromScale(1, 0), UDim2.fromScale(0.22, 1), Vector2.new(1, 0), 180, black),
		edge(UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.25), zero, 90, black),
		edge(UDim2.fromScale(0, 1), UDim2.fromScale(1, 0.25), Vector2.new(0, 1), 270, black),
	}
	local chroma = {
		edge(UDim2.fromScale(0, 0), UDim2.fromScale(0.08, 1), zero, 0, Color3.fromRGB(255, 0, 60)),
		edge(UDim2.fromScale(1, 0), UDim2.fromScale(0.08, 1), Vector2.new(1, 0), 180, Color3.fromRGB(0, 180, 255)),
	}

	local grain = {}
	for i = 1, 140 do
		grain[i] = make("Frame", { Size = UDim2.fromOffset(2, 2), BorderSizePixel = 0, BackgroundTransparency = 0.6, Visible = false }, overlay)
	end

	local flares = {}
	for i, data in ipairs({ { 1, 90, 0.75 }, { 0.55, 26, 0.82 }, { 0.25, 14, 0.7 }, { -0.3, 44, 0.86 }, { -0.7, 20, 0.8 } }) do
		local dot = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(data[2], data[2]), BackgroundColor3 = Color3.fromRGB(255, 225, 170), BackgroundTransparency = data[3], BorderSizePixel = 0, Visible = false }, overlay)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
		flares[i] = { dot = dot, at = data[1] }
	end

	-- пост-эффекты создаются только пока включены
	local effects = {}
	local function effect(name, class, on)
		if on and not effects[name] then
			effects[name] = make(class, { Name = "GptWin" .. name }, Lighting)
		elseif not on and effects[name] then
			effects[name]:Destroy()
			effects[name] = nil
		end
		return effects[name]
	end

	local GRADES = {
		["Кино"] = { Color3.fromRGB(230, 240, 255), -0.15, 0.2 },
		["Тёплый"] = { Color3.fromRGB(255, 225, 190), 0.1, 0.05 },
		["Холодный"] = { Color3.fromRGB(190, 215, 255), 0, 0.05 },
		["Сочный"] = { WHITE, 0.4, 0.15 },
		["Ч/Б"] = { WHITE, -1, 0.2 },
	}

	local lastLook, blurSize, fovOffset, shookHum, baseOffset = nil, 0, 0, nil, nil

	local function stopShake()
		if shookHum then
			shookHum.CameraOffset = baseOffset
			shookHum = nil
		end
	end

	RunService:BindToRenderStep("MovementFx", Enum.RenderPriority.Camera.Value + 3, function(dt)
		local now, power = os.clock(), S.efPower
		local camera = workspace.CurrentCamera
		local _, hum = getChar()

		local bloom = effect("Bloom", "BloomEffect", S.efBloom)
		if bloom then
			bloom.Intensity, bloom.Size, bloom.Threshold = 0.7 * power, 28, 1.1
		end

		local look = camera.CFrame.LookVector
		local turn = lastLook and math.acos(math.clamp(look:Dot(lastLook), -1, 1)) / math.max(dt, 0.001) or 0
		lastLook = look
		local blur = effect("Blur", "BlurEffect", S.efMotion)
		if blur then
			blurSize += (math.min(turn * 2.5 * power, 20) - blurSize) * math.min(1, dt * 15)
			blur.Size = blurSize
		end

		local dof = effect("Dof", "DepthOfFieldEffect", S.efDof)
		if dof then
			dof.FocusDistance, dof.InFocusRadius = 20, 25
			dof.FarIntensity, dof.NearIntensity = math.min(0.35 * power, 1), 0
		end

		local grade = GRADES[S.efGrade]
		local color = effect("Grade", "ColorCorrectionEffect", grade ~= nil)
		if color then
			color.TintColor, color.Saturation, color.Contrast = grade[1], grade[2], grade[3]
		end

		for _, frame in ipairs(vignette) do frame.Visible = S.efVignette end
		for _, frame in ipairs(chroma) do frame.Visible = S.efChroma end

		for _, dot in ipairs(grain) do
			dot.Visible = S.efGrain
			if S.efGrain then
				dot.Position = UDim2.fromScale(math.random(), math.random())
				dot.BackgroundColor3 = math.random() > 0.5 and WHITE or black
			end
		end

		-- блик: только когда солнце в кадре и не закрыто
		local flareOn = false
		if S.efFlare then
			local sun = Lighting:GetSunDirection()
			local point, visible = camera:WorldToViewportPoint(camera.CFrame.Position + sun * 1000)
			if visible and sun.Y > 0 and not workspace:Raycast(camera.CFrame.Position, sun * 1000, params) then
				flareOn = true
				local middle = camera.ViewportSize / 2
				local away = Vector2.new(point.X, point.Y) - middle
				for _, f in ipairs(flares) do
					f.dot.Position = UDim2.fromOffset(middle.X + away.X * f.at, middle.Y + away.Y * f.at)
				end
			end
		end
		for _, f in ipairs(flares) do f.dot.Visible = flareOn end

		if S.efShake and hum then
			if shookHum ~= hum then
				stopShake()
				shookHum, baseOffset = hum, hum.CameraOffset
			end
			local amount = 0.08 * power
			hum.CameraOffset = baseOffset + Vector3.new(math.noise(now * 18, 0) * amount, math.noise(0, now * 18) * amount, 0)
		else
			stopShake()
		end

		-- искажение от жары: лёгкое "дыхание" FOV
		local wobble = S.efHeat and math.sin(now * 9) * 0.45 * power or 0
		if wobble ~= 0 or fovOffset ~= 0 then
			camera.FieldOfView = camera.FieldOfView - fovOffset + wobble
			fovOffset = wobble
		end
	end)

	onUnload(function()
		RunService:UnbindFromRenderStep("MovementFx")
		stopShake()
		workspace.CurrentCamera.FieldOfView -= fovOffset
		for _, obj in pairs(effects) do obj:Destroy() end
		overlay:Destroy()
	end)
end)()

--============================ WORLD FX =============================
;(function()
	local Lighting = game:GetService("Lighting")
	local Debris = game:GetService("Debris")
	local names = { "wfHeat", "wfFog", "wfStorm", "wfWater", "plTrail", "plSteps", "plLand", "plJump", "plLines", "plAura", "plHigh",
		"scRgb", "scVhs", "scGlitch", "scPixel", "scInvert", "scRetro", "fnMatrix", "fnPulse", "fnRainbow", "fnNeon", "fnGravity", "fnFreeze" }
	for _, key in ipairs(names) do S[key] = false end
	S.plColor = "Белый"

	local tab = addTab("World FX")
	local function card(column, title, list)
		local c = addCard(tab[column], title)
		for _, item in ipairs(list) do addToggle(c, item[1], item[2]) end
		return c
	end
	card(1, "WORLD EFFECTS", { { "Heat waves", "wfHeat" }, { "Ground fog", "wfFog" }, { "Falling ash", "fxAsh" }, { "Floating particles", "fxFloat" }, { "Fireflies", "fxFireflies" }, { "Dust storm", "wfStorm" }, { "Underwater", "wfWater" } })
	local c = card(2, "PLAYER EFFECTS", { { "Trail", "plTrail" }, { "Footsteps", "plSteps" }, { "Landing", "plLand" }, { "Jump effect", "plJump" }, { "Speed lines", "plLines" }, { "Aura", "plAura" }, { "Highlight", "plHigh" } })
	addCycle(c, "Цвет", { "Белый", "Зелёный", "Жёлтый", "Красный", "Радуга" }, function() return S.plColor end, function(x) S.plColor = x end)
	card(1, "SCREEN EFFECTS", { { "RGB split", "scRgb" }, { "VHS", "scVhs" }, { "Glitch", "scGlitch" }, { "Pixelation", "scPixel" }, { "Color inversion", "scInvert" }, { "Retro filter", "scRetro" } })
	card(2, "FUN VISUALS", { { "Matrix rain", "fnMatrix" }, { "Screen pulse", "fnPulse" }, { "Rainbow world", "fnRainbow" }, { "Neon world", "fnNeon" }, { "Low gravity", "fnGravity" }, { "Time freeze", "fnFreeze" } })

	local folder = make("Folder", { Name = "GptWinWorldFx" }, workspace.CurrentCamera)
	local overlay = make("ScreenGui", { Name = "MovementWorldFx", ResetOnSpawn = false, DisplayOrder = 7 }, lp.PlayerGui)
	overlay.ScreenInsets = Enum.ScreenInsets.None
	local function holder()
		return make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, overlay)
	end
	local function box(parent, props)
		props.BorderSizePixel = 0
		return make("Frame", props, parent)
	end
	local function fxPart(props)
		props.Anchored, props.CanCollide, props.CanQuery, props.CanTouch, props.CastShadow = true, false, false, false, false
		return make("Part", props, folder)
	end

	-- ----- частицы мира -----
	local function volume(size) return fxPart({ Transparency = 1, Size = size }) end
	local function emitter(parent, color, size, life, speed, rate, alpha)
		return make("ParticleEmitter", {
			Enabled = false, Color = ColorSequence.new(color), Size = NumberSequence.new(size), Lifetime = NumberRange.new(life),
			Speed = NumberRange.new(speed), Rate = rate, Transparency = NumberSequence.new(alpha), LightEmission = 0.5,
			Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		}, parent)
	end
	local heatBox, fogBox, stormBox = volume(Vector3.new(60, 1, 60)), volume(Vector3.new(70, 1, 70)), volume(Vector3.new(80, 30, 80))
	local heat = emitter(heatBox, Color3.fromRGB(255, 190, 130), 1.6, 3, 4, 25, 0.9)
	local fog = emitter(fogBox, Color3.fromRGB(205, 210, 220), 9, 6, 0.6, 18, 0.88)
	local storm = emitter(stormBox, Color3.fromRGB(190, 150, 95), 1.2, 2, 35, 220, 0.5)
	storm.EmissionDirection = Enum.NormalId.Right
	local bubbles = emitter(stormBox, Color3.fromRGB(190, 235, 255), 0.35, 4, 4, 40, 0.4)

	-- ----- эффекты на персонаже -----
	local rig -- trail / aura / highlight текущего персонажа
	local function destroyRig()
		if rig then
			for _, obj in ipairs(rig.list) do obj:Destroy() end
			rig = nil
		end
	end
	local function buildRig(char, root)
		destroyRig()
		local a0 = make("Attachment", { Position = Vector3.new(0, 1, 0) }, root)
		local a1 = make("Attachment", { Position = Vector3.new(0, -1.5, 0) }, root)
		local trail = make("Trail", { Attachment0 = a0, Attachment1 = a1, Lifetime = 0.8, LightEmission = 1, Transparency = NumberSequence.new(0.2, 1), Enabled = false }, root)
		local aura = emitter(root, WHITE, 0.45, 1, 2, 30, 0.3)
		aura.Shape = Enum.ParticleEmitterShape.Sphere
		local high = make("Highlight", { Adornee = char, FillTransparency = 0.8, Enabled = false }, folder)
		rig = { char = char, root = root, trail = trail, aura = aura, high = high, list = { a0, a1, trail, aura, high } }
	end

	local function puff(position, color, count, radius, life)
		for i = 1, count do
			local a = i / count * math.pi * 2
			local part = fxPart({ Material = Enum.Material.Neon, Color = color, Size = Vector3.one * 0.3, Position = position })
			tween(part, { Position = position + Vector3.new(math.cos(a) * radius, 0.3, math.sin(a) * radius), Transparency = 1 }, life)
			Debris:AddItem(part, life)
		end
	end

	-- ----- экранные слои -----
	local lines = holder()
	local speedBars = {}
	for i = 1, 26 do
		speedBars[i] = box(lines, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(70, 2), BackgroundColor3 = WHITE, BackgroundTransparency = 0.5 })
	end

	local rgb = holder()
	local rgbFrames = {}
	for i, color in ipairs({ Color3.fromRGB(255, 0, 0), Color3.fromRGB(0, 255, 0), Color3.fromRGB(0, 80, 255) }) do
		local frame = box(rgb, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
		make("UIStroke", { Color = color, Thickness = 7, Transparency = 0.55 }, frame)
		rgbFrames[i] = frame
	end

	local scan = holder()
	for i = 0, 59 do
		box(scan, { Position = UDim2.fromScale(0, i / 60), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.6 })
	end
	local vhs = holder()
	local band = box(vhs, { Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = WHITE, BackgroundTransparency = 0.88 })
	local vhsText = label(vhs, "", 18, { Position = UDim2.fromOffset(20, 90), Size = UDim2.fromOffset(220, 24), Font = Enum.Font.Code, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left })

	local glitch = holder()
	local glitchBars = {}
	for i = 1, 12 do glitchBars[i] = box(glitch, { BackgroundTransparency = 0.55, Visible = false }) end

	local pixel = holder()
	for i = 0, 79 do
		box(pixel, { Position = UDim2.fromScale(i / 80, 0), Size = UDim2.new(0, 2, 1, 0), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.55 })
	end
	for i = 0, 39 do
		box(pixel, { Position = UDim2.fromScale(0, i / 40), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.55 })
	end

	local matrix = holder()
	local columns = {}
	for i = 1, 24 do
		local text = label(matrix, "", 13, { Size = UDim2.fromOffset(16, 200), Font = Enum.Font.Code, TextColor3 = Color3.fromRGB(70, 255, 110), TextTransparency = 0.25, TextYAlignment = Enum.TextYAlignment.Bottom })
		columns[i] = { label = text, y = math.random(), speed = 0.15 + math.random() * 0.45 }
	end

	local pulse = box(overlay, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = ACCENT, BackgroundTransparency = 1 })

	-- ----- цветовые фильтры -----
	local effects = {}
	local function effect(name, class, on)
		if on and not effects[name] then
			effects[name] = make(class, { Name = "GptWinFx" .. name }, Lighting)
		elseif not on and effects[name] then
			effects[name]:Destroy()
			effects[name] = nil
		end
		return effects[name]
	end
	local function filter(name, on, tint, saturation, contrast)
		local e = effect(name, "ColorCorrectionEffect", on)
		if e then e.TintColor, e.Saturation, e.Contrast = tint, saturation, contrast end
	end

	-- ----- neon world / time freeze: с возвратом -----
	local neon, frozen = {}, {}
	local neonOn, freezeOn = false, false
	local function setNeon(on)
		neonOn = on
		if not on then
			for part, material in pairs(neon) do
				if part.Parent then part.Material = material end
			end
			table.clear(neon)
			return
		end
		local count = 0
		for _, part in ipairs(workspace:GetDescendants()) do
			if count >= 1200 then break end
			if part:IsA("BasePart") and not part:IsA("Terrain") and part.Transparency < 0.5 and not part:IsDescendantOf(folder) then
				local model = part:FindFirstAncestorOfClass("Model")
				if not (model and model:FindFirstChildOfClass("Humanoid")) then
					neon[part] = part.Material
					part.Material = Enum.Material.Neon
					count += 1
				end
			end
		end
	end
	local function setFreeze(on)
		freezeOn = on
		if on then
			for _, obj in ipairs(workspace:GetDescendants()) do
				if obj:IsA("ParticleEmitter") then
					frozen[obj] = obj.TimeScale
					obj.TimeScale = 0
				end
			end
		else
			for obj, value in pairs(frozen) do obj.TimeScale = value end
			table.clear(frozen)
		end
	end

	local wasGround, lastStep, lastGlitch, lastMatrix, lastDebris = true, 0, 0, 0, 0
	local glyphs = "01アイウエオカキ7Z$#"

	connect(RunService.RenderStepped, function(dt)
		local now = os.clock()
		local camera = workspace.CurrentCamera
		local view = camera.ViewportSize
		local char, hum, root = getChar()
		local color = colorOf(S.plColor)

		local base = root and root.Position - Vector3.new(0, feetOffset(hum, root), 0) or camera.CFrame.Position
		heatBox.Position, fogBox.Position = base, base + Vector3.new(0, 0.5, 0)
		stormBox.Position = camera.CFrame.Position
		heat.Enabled, fog.Enabled, storm.Enabled, bubbles.Enabled = S.wfHeat, S.wfFog, S.wfStorm, S.wfWater

		if root then
			if not rig or rig.char ~= char or rig.root ~= root then buildRig(char, root) end
			rig.trail.Enabled, rig.trail.Color = S.plTrail, ColorSequence.new(color)
			rig.aura.Enabled, rig.aura.Color = S.plAura, ColorSequence.new(color)
			rig.high.Enabled, rig.high.FillColor, rig.high.OutlineColor = S.plHigh, color, color

			local ground = onGround(hum)
			local speed = flat(root.AssemblyLinearVelocity).Magnitude
			if S.plSteps and ground and speed > 4 and now - lastStep > 0.28 then
				lastStep = now
				puff(base, color, 4, 1, 0.5)
			end
			if S.plLand and ground and not wasGround then puff(base, color, 16, 5, 0.6) end
			if S.plJump and not ground and wasGround and root.AssemblyLinearVelocity.Y > 3 then puff(base, color, 12, 3, 0.45) end
			wasGround = ground

			lines.Visible = S.plLines and speed > hum.WalkSpeed + 4
		else
			destroyRig()
			lines.Visible = false
		end

		if lines.Visible then
			for _, bar in ipairs(speedBars) do
				local a = math.random() * math.pi * 2
				local k = 0.38 + math.random() * 0.14
				bar.Position = UDim2.fromOffset(view.X / 2 + math.cos(a) * view.X * k, view.Y / 2 + math.sin(a) * view.Y * k)
				bar.Rotation = math.deg(math.atan2(math.sin(a) * view.Y, math.cos(a) * view.X))
			end
		end

		rgb.Visible = S.scRgb
		if S.scRgb then
			for i, frame in ipairs(rgbFrames) do
				frame.Position = UDim2.fromOffset(math.sin(now * 7 + i * 2) * 4 + (i - 2) * 4, math.cos(now * 5 + i) * 2)
			end
		end

		scan.Visible = S.scVhs or S.scRetro
		vhs.Visible = S.scVhs
		if S.scVhs then
			band.Position = UDim2.fromScale(0, (now * 0.25) % 1)
			vhsText.Text = "PLAY ▶  " .. os.date("%H:%M:%S")
		end

		glitch.Visible = S.scGlitch
		if S.scGlitch and now - lastGlitch > 0.09 then
			lastGlitch = now
			local burst = math.random() < 0.3
			for _, bar in ipairs(glitchBars) do
				bar.Visible = burst and math.random() < 0.7
				bar.Position = UDim2.fromScale(math.random() * 0.6 - 0.1, math.random())
				bar.Size = UDim2.new(0.2 + math.random() * 0.7, 0, 0, math.random(2, 16))
				bar.BackgroundColor3 = Color3.fromHSV(math.random(), 0.9, 1)
			end
		end
		pixel.Visible = S.scPixel

		matrix.Visible = S.fnMatrix
		if S.fnMatrix then
			local change = now - lastMatrix > 0.1
			if change then lastMatrix = now end
			for i, column in ipairs(columns) do
				column.y = (column.y + column.speed * dt) % 1.5
				column.label.Position = UDim2.new((i - 0.5) / #columns, -8, column.y, -200)
				if change then
					local chars = {}
					local list = {}
					for _, code in utf8.codes(glyphs) do table.insert(list, utf8.char(code)) end
					for j = 1, 13 do chars[j] = list[math.random(#list)] end
					column.label.Text = table.concat(chars, "\n")
				end
			end
		end

		pulse.BackgroundTransparency = S.fnPulse and 0.94 - math.max(0, math.sin(now * 4)) ^ 4 * 0.14 or 1

		filter("Water", S.wfWater, Color3.fromRGB(110, 190, 255), 0.1, 0.05)
		local waterBlur = effect("WaterBlur", "BlurEffect", S.wfWater)
		if waterBlur then waterBlur.Size = 4 + math.sin(now * 2) * 1.5 end
		filter("Storm", S.wfStorm, Color3.fromRGB(235, 200, 150), -0.2, 0)
		filter("Vhs", S.scVhs, Color3.fromRGB(235, 225, 255), -0.3, 0.1)
		filter("Retro", S.scRetro, Color3.fromRGB(255, 220, 165), -0.45, 0.2)
		filter("Invert", S.scInvert, WHITE, 0, -2)
		filter("Rainbow", S.fnRainbow, Color3.fromHSV(now * 0.15 % 1, 0.45, 1), 0.3, 0)
		filter("Freeze", S.fnFreeze, Color3.fromRGB(190, 215, 255), -0.85, 0.2)

		if S.fnNeon ~= neonOn then setNeon(S.fnNeon) end
		if S.fnFreeze ~= freezeOn then setFreeze(S.fnFreeze) end

		-- low gravity: только картинка, гравитация не меняется
		if S.fnGravity and root and now - lastDebris > 0.12 then
			lastDebris = now
			local start = base + Vector3.new(math.random(-18, 18), math.random(0, 3), math.random(-18, 18))
			local part = fxPart({ Material = Enum.Material.Neon, Color = color, Size = Vector3.one * (0.2 + math.random() * 0.5), Position = start, Transparency = 0.3 })
			tween(part, { Position = start + Vector3.new(0, 14, 0), Orientation = Vector3.new(180, 180, 0), Transparency = 1 }, 3)
			Debris:AddItem(part, 3)
		end
	end)

	onUnload(function()
		destroyRig()
		setNeon(false)
		setFreeze(false)
		for _, obj in pairs(effects) do obj:Destroy() end
		folder:Destroy()
		overlay:Destroy()
	end)
end)()

--============================ misc/info ============================
local miscTab
;(function()
	miscTab = addTab("Misc/Info")
	local tab = miscTab
	local c = addCard(tab[1], "INFO")
	addAction(c, "dc: egororror")
	addAction(c, "Автор/Author lua: Binced")
end)()

--===================== TRIGGERBOT / FPS / 35 FPS ===================
;(function()
	local Lighting = game:GetService("Lighting")
	S.trig, S.trigDelay = false, 0.05
	S.zeroLag, S.fpsBoost, S.wf35 = false, false, false

	local function column(page, i)
		local list = {}
		for _, child in ipairs(pages[page]:GetChildren()) do
			if child:IsA("Frame") then table.insert(list, child) end
		end
		table.sort(list, function(a, b) return a.Position.X.Scale < b.Position.X.Scale end)
		return list[i]
	end

	-- ---------- триггербот: кость берётся из настройки аимбота "Цель" ----------
	local c = addCard(column("Aimbot", 1), "TRIGGERBOT")
	addToggle(c, "Триггербот", "trig")
	addCycle(c, "Задержка, сек", { 0.05, 0.1, 0.2, 0 }, function() return S.trigDelay end, function(x) S.trigDelay = x end)

	local TORSO = { HumanoidRootPart = true, UpperTorso = true, LowerTorso = true, Torso = true }
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude

	local function onBone()
		local camera = workspace.CurrentCamera
		local ray = camera:ViewportPointToRay(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2)
		local ignore = { lp.Character, camera }
		for _ = 1, 6 do
			params.FilterDescendantsInstances = ignore
			local hit = workspace:Raycast(ray.Origin, ray.Direction * 1000, params)
			if not hit then return false end
			local part = hit.Instance
			-- аксессуары и невидимые детали пропускаем насквозь
			if part:FindFirstAncestorOfClass("Accessory") or (part.Transparency >= 0.95 and part.Name ~= "HumanoidRootPart") then
				table.insert(ignore, part)
				continue
			end
			local char = part.Parent
			local player = char and Players:GetPlayerFromCharacter(char)
			if not player or player == lp then return false end
			if S.aimTeam and player.Team ~= nil and player.Team == lp.Team then return false end
			local hum = char:FindFirstChildOfClass("Humanoid")
			if not hum or hum.Health <= 0 or char:FindFirstChildOfClass("ForceField") then return false end
			if S.aimPart == "Head" then return part.Name == "Head" end
			return TORSO[part.Name] == true
		end
		return false
	end

	local since, lastShot = nil, 0
	connect(RunService.RenderStepped, function()
		if not S.trig or M.replaying then since = nil return end
		local char = lp.Character
		local tool = char and char:FindFirstChildOfClass("Tool")
		if not tool or not onBone() then since = nil return end
		local now = os.clock()
		since = since or now
		if now - since < S.trigDelay or now - lastShot < 0.1 then return end
		lastShot = now
		tool:Activate()
		task.defer(function() tool:Deactivate() end)
	end)

	-- ---------- MISC: Zero input lag и FPS бустер ----------
	c = addCard(column("Misc/Info", 1), "ПРОИЗВОДИТЕЛЬНОСТЬ")

	local oldCap
	local function applyLag()
		if not setfpscap then return end
		if S.zeroLag then
			oldCap = oldCap or (getfpscap and getfpscap()) or 60
			setfpscap(999)
		elseif oldCap then
			setfpscap(oldCap)
			oldCap = nil
		end
	end
	addToggle(c, "Zero input lag (снять лимит FPS)", "zeroLag", applyLag)

	local saved = {} -- [объект] = { свойство = старое значение }
	local boosting, added = false, nil
	local function change(obj, prop, value)
		local old = saved[obj] or {}
		if old[prop] == nil then old[prop] = obj[prop] end
		saved[obj] = old
		obj[prop] = value
	end
	local function ours(obj)
		while obj and obj ~= workspace do
			if string.sub(obj.Name, 1, 6) == "GptWin" or obj.Name == "PixelMarker" then return true end
			obj = obj.Parent
		end
		return false
	end
	local function optimize(obj)
		if ours(obj) then return end
		if obj:IsA("BasePart") then
			change(obj, "CastShadow", false)
			if not obj:IsA("Terrain") then change(obj, "Material", Enum.Material.SmoothPlastic) end
		elseif obj:IsA("Decal") then
			change(obj, "Transparency", 1)
		elseif obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles") then
			change(obj, "Enabled", false)
		end
	end
	local function restore()
		boosting = false
		if added then added:Disconnect() added = nil end
		for obj, props in pairs(saved) do
			for prop, value in pairs(props) do pcall(function() obj[prop] = value end) end
		end
		table.clear(saved)
	end
	local function applyBoost()
		if S.fpsBoost == boosting then return end
		if not S.fpsBoost then restore() return end
		boosting = true
		change(Lighting, "GlobalShadows", false)
		added = workspace.DescendantAdded:Connect(function(obj) pcall(optimize, obj) end)
		task.spawn(function()
			for i, obj in ipairs(workspace:GetDescendants()) do
				if not boosting then return end
				pcall(optimize, obj)
				if i % 1000 == 0 then task.wait() end
			end
		end)
	end
	addToggle(c, "FPS бустер", "fpsBoost", applyBoost)

	-- ---------- WORLD FX: картинка 35 FPS ----------
	c = addCard(column("World FX", 1), "FPS EFFECT")
	addToggle(c, "Эффект 35 FPS", "wf35")
	local lastFrame = os.clock()
	RunService:BindToRenderStep("Movement35", Enum.RenderPriority.Last.Value + 10, function()
		if S.wf35 then
			while os.clock() - lastFrame < 1 / 35 do end -- придерживаем кадр
		end
		lastFrame = os.clock()
	end)

	onUnload(function()
		RunService:UnbindFromRenderStep("Movement35")
		S.zeroLag = false
		applyLag()
		restore()
	end)
end)()

--============================== HUD ================================
;(function()
	local hud = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.82, 0), Size = UDim2.fromOffset(240, 32), BackgroundTransparency = 1 }, gui)
	hud.Name = "Indicators"
	local speedLabel = label(hud, "", 15, { Size = UDim2.new(1, 0, 0, 18), Font = Enum.Font.GothamBold })
	local stateLabel = label(hud, "", 11, { Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 14), Font = Enum.Font.GothamBold })

	local marker = make("Part", {
		Name = "PixelMarker", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
		Material = Enum.Material.Neon, Size = Vector3.new(0.12, 0.12, 2), Transparency = 1,
	}, workspace.CurrentCamera)
	onUnload(function() marker:Destroy() end)

	-- ---------- ватермарка в стиле Interium ----------
	S.wmIcon, S.wmFps, S.wmPing, S.wmTime = true, true, true, true

	local EYE = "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"
	local function eyeAsset()
		if not (getcustomasset and writefile) then return nil end
		local ABC = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
		local out, n, bits = {}, 0, 0
		for char in string.gmatch(EYE, "[%w%+/]") do
			n = n * 64 + string.find(ABC, char, 1, true) - 1
			bits += 6
			if bits >= 8 then
				bits -= 8
				table.insert(out, string.char(math.floor(n / 2 ^ bits)))
				n %= 2 ^ bits
			end
		end
		local ok, asset = pcall(function()
			writefile("gpt_eye.png", table.concat(out))
			return getcustomasset("gpt_eye.png")
		end)
		return ok and asset or nil
	end

	local ICON = Color3.fromRGB(132, 126, 180)
	local wm = make("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 58), Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = Color3.fromRGB(24, 21, 23), BackgroundTransparency = 0.12, BorderSizePixel = 0, Active = true }, gui)
	corner(wm, 9)
	wm.Name = "Watermark"
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 10) }, wm)
	make("UIPadding", { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 11) }, wm)

	local function box(order, w)
		return make("Frame", { Size = UDim2.fromOffset(w, 18), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, LayoutOrder = order }, wm)
	end
	local function bar(parent, x, y, w, h, rotation, color)
		local f = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), Rotation = rotation, BackgroundColor3 = color or ICON, BorderSizePixel = 0 }, parent)
		corner(f, 1)
		return f
	end
	local function segment(order)
		local holder = box(order, 0)
		local value = make("TextLabel", { Position = UDim2.fromOffset(18, 0), Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Text = "", Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = Color3.fromRGB(235, 232, 236) }, holder)
		return holder, value
	end

	local eye = box(1, 19)
	eye.AutomaticSize = Enum.AutomaticSize.None
	local asset = eyeAsset()
	if asset then
		make("ImageLabel", { Size = UDim2.fromOffset(21, 21), Position = UDim2.fromOffset(-1, -2), BackgroundTransparency = 1, Image = asset }, eye)
	else -- экзекьютор без getcustomasset: глаз из фреймов
		bar(eye, 7, 7, 15, 3, -28, WHITE)
		bar(eye, 6, 13, 8, 2, -20, WHITE)
		corner(bar(eye, 11, 10, 7, 7, 0, Color3.fromRGB(35, 125, 220)), 4)
	end

	local fpsHolder, fpsText = segment(2)
	bar(fpsHolder, 2, 9, 2, 12, 0)          -- оси графика
	bar(fpsHolder, 7, 15, 12, 2, 0)
	bar(fpsHolder, 6, 9, 6, 2, -45)
	bar(fpsHolder, 10, 9, 5, 2, 35)
	bar(fpsHolder, 13, 7, 6, 2, -55)

	local pingHolder, pingText = segment(3)
	bar(pingHolder, 3, 13, 3, 4, 0)         -- столбики сигнала
	bar(pingHolder, 7, 11, 3, 8, 0)
	bar(pingHolder, 11, 9, 3, 12, 0)

	local timeHolder, timeText = segment(4)
	local dial = make("Frame", { Position = UDim2.fromOffset(1, 3), Size = UDim2.fromOffset(11, 11), BackgroundTransparency = 1 }, timeHolder)
	corner(dial, 6)
	stroke(dial, ICON, 1.5)
	bar(timeHolder, 6.5, 7, 1, 4, 0)
	bar(timeHolder, 8, 9, 4, 1, 0)

	local c = addCard(miscTab[1], "WATERMARK")
	addToggle(c, "Watermark", "watermark")
	addToggle(c, "FPS", "wmFps")
	addToggle(c, "PING", "wmPing")
	addToggle(c, "Cheat icon (глаз)", "wmIcon")
	addToggle(c, "Время", "wmTime")

	local frames, last, lastMarker = 0, os.clock(), 0
	connect(RunService.RenderStepped, function()
		local now = os.clock()
		local color = colorOf(S.color)
		local _, hum, root = getChar()

		wm.Visible = S.watermark and (S.wmIcon or S.wmFps or S.wmPing or S.wmTime)
		eye.Visible, fpsHolder.Visible, pingHolder.Visible, timeHolder.Visible = S.wmIcon, S.wmFps, S.wmPing, S.wmTime
		frames += 1
		if now - last >= 0.5 then
			local ping = 0
			pcall(function() ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5) end)
			fpsText.Text = math.floor(frames / (now - last) + 0.5) .. " FPS"
			pingText.Text = ping .. " MS"
			timeText.Text = os.date("%H:%M")
			frames, last = 0, now
		end

		hud.Visible = S.indicators
		speedLabel.TextColor3, stateLabel.TextColor3 = color, color
		speedLabel.Text = S.speed and tostring(root and math.floor(flat(root.AssemblyLinearVelocity).Magnitude + 0.5) or 0) or ""
		local parts = {}
		if M.surf and M.surf.mode == "surf" then table.insert(parts, "PS") end
		if M.ride then table.insert(parts, "WS") end
		if M.hs then table.insert(parts, "HS") end
		if S.bhop then table.insert(parts, "BH") end
		if S.longjump then table.insert(parts, "LJ") end
		if now < M.tagUntil then table.insert(parts, M.tag) end
		stateLabel.Text = table.concat(parts, "  ")

		if now - lastMarker > 0.1 then
			lastMarker = now
			local edge = root and S.marker and S.surf and findWall(root.Position, root.Position.Y - feetOffset(hum, root))
			marker.Transparency = edge and 0.2 or 1
			if edge then
				local point = Vector3.new(edge.point.X, edge.y, edge.point.Z)
				marker.CFrame = CFrame.lookAt(point, point + edge.along)
				marker.Color = color
			end
		end
	end)
end)()

--============================ CROSSHAIR ============================
;(function()
	S.xh, S.xhDot, S.xhT = true, false, false
	S.xhSize, S.xhGap, S.xhThick, S.xhAlpha = 6, 3, 2, 1
	S.xhColor = "Белый"

	local columns = {}
	for _, child in ipairs(pages.Visuals:GetChildren()) do
		if child:IsA("Frame") then table.insert(columns, child) end
	end
	table.sort(columns, function(a, b) return a.Position.X.Scale < b.Position.X.Scale end)

	-- строка с кнопками − и +
	local function stepper(card, text, key, min, max)
		local row, l = addRow(card, "")
		l.Size = UDim2.new(1, -80, 1, 0)
		local function draw() l.Text = text .. ": " .. tostring(S[key]) end
		for _, data in ipairs({ { "−", -1, -42 }, { "+", 1, -8 } }) do
			local b = button({
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, data[3], 0.5, 0),
				Size = UDim2.fromOffset(30, 28), BackgroundColor3 = LINE, Text = data[1], TextSize = 16,
			}, 6, row)
			connect(b.Activated, function()
				S[key] = math.clamp(S[key] + data[2], min, max)
				draw()
			end)
		end
		draw()
		table.insert(redraws, draw)
		addField(card, {
			kind = "number", label = text, lo = min, hi = max, fmt = "%d",
			get = function() return S[key] end,
			set = function(x) S[key] = x draw() end,
		})
	end

	local c = addCard(columns[1], "ПРИЦЕЛ")
	addToggle(c, "Включить", "xh")
	stepper(c, "Сайз", "xhSize", 1, 50)
	stepper(c, "Гэп", "xhGap", 0, 30)
	stepper(c, "Тхикнес", "xhThick", 1, 10)
	addCycle(c, "Цвет", { "Белый", "Зелёный", "Жёлтый", "Красный", "Радуга" }, function() return S.xhColor end, function(x) S.xhColor = x end)
	addCycle(c, "Непрозрачность", { 1, 0.75, 0.5, 0.25 }, function() return S.xhAlpha end, function(x) S.xhAlpha = x end)
	addToggle(c, "Точка в центре", "xhDot")
	addToggle(c, "T-образный", "xhT")

	local xhGui = make("ScreenGui", {
		Name = "MovementCrosshair", ResetOnSpawn = false, DisplayOrder = 20,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, lp.PlayerGui)
	xhGui.ScreenInsets = Enum.ScreenInsets.None
	local center = make("Frame", { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1 }, xhGui)

	local parts = {}
	for i = 1, 5 do -- 1 левая, 2 правая, 3 нижняя, 4 верхняя, 5 точка
		parts[i] = make("Frame", { BorderSizePixel = 0 }, center)
	end

	local function place(part, show, x, y, w, h, color)
		part.Visible = show
		part.Position = UDim2.fromOffset(x, y)
		part.Size = UDim2.fromOffset(w, h)
		part.BackgroundColor3 = color
		part.BackgroundTransparency = 1 - S.xhAlpha
	end

	connect(RunService.RenderStepped, function()
		xhGui.Enabled = S.xh
		if not S.xh then return end
		local size, gap, thick = S.xhSize, S.xhGap, S.xhThick
		local color = colorOf(S.xhColor)
		local low = -math.floor(thick / 2)
		local high = low + thick
		place(parts[1], true, low - gap - size, low, size, thick, color)
		place(parts[2], true, high + gap, low, size, thick, color)
		place(parts[3], true, low, high + gap, thick, size, color)
		place(parts[4], not S.xhT, low, low - gap - size, thick, size, color)
		place(parts[5], S.xhDot, low, low, thick, thick, color)
	end)

	onUnload(function() xhGui:Destroy() end)
end)()

--============================= запуск ==============================
local openBtn
;(function()
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "VeloShift_HUD"
ScreenGui.IgnoreGuiInset = true
ScreenGui.ResetOnSpawn = false
ScreenGui.DisplayOrder = 999
ScreenGui.Parent = (gethui and gethui()) or game:GetService("CoreGui") or lp:WaitForChild("PlayerGui")

local ACCENT = Color3.fromRGB(50, 145, 255)
local TEXT = Color3.fromRGB(232, 238, 248)
local BG = Color3.fromRGB(16, 19, 26)

local HudFrame = Instance.new("Frame")
HudFrame.Size = UDim2.new(0, 176, 0, 34)
HudFrame.Position = UDim2.new(0.5, 0, 0, 12)
HudFrame.AnchorPoint = Vector2.new(0.5, 0)
HudFrame.BackgroundColor3 = BG
HudFrame.BorderSizePixel = 0
HudFrame.ZIndex = 30
HudFrame.Parent = ScreenGui
Instance.new("UICorner", HudFrame).CornerRadius = UDim.new(0, 6)
local HudStroke = Instance.new("UIStroke", HudFrame)
HudStroke.Color = ACCENT
HudStroke.Thickness = 1.5

local logoHolder = Instance.new("Frame")
logoHolder.Size = UDim2.new(0, 14, 0, 14)
logoHolder.AnchorPoint = Vector2.new(0, 0.5)
logoHolder.Position = UDim2.new(0, 12, 0.5, 0)
logoHolder.BackgroundTransparency = 1
logoHolder.ZIndex = 31
logoHolder.Parent = HudFrame

local lg1 = Instance.new("Frame")
lg1.Size = UDim2.new(0, 2, 0, 8)
lg1.AnchorPoint = Vector2.new(0.5, 0.5)
lg1.Position = UDim2.new(0, 3.5, 0, 7)
lg1.BackgroundColor3 = ACCENT
lg1.BorderSizePixel = 0
lg1.Rotation = -45
lg1.Parent = logoHolder
Instance.new("UICorner", lg1).CornerRadius = UDim.new(1, 0)

local lg2 = Instance.new("Frame")
lg2.Size = UDim2.new(0, 2, 0, 8)
lg2.AnchorPoint = Vector2.new(0.5, 0.5)
lg2.Position = UDim2.new(0, 10.5, 0, 7)
lg2.BackgroundColor3 = ACCENT
lg2.BorderSizePixel = 0
lg2.Rotation = 45
lg2.Parent = logoHolder
Instance.new("UICorner", lg2).CornerRadius = UDim.new(1, 0)

local HudLabel = Instance.new("TextLabel")
HudLabel.Size = UDim2.new(1, -52, 1, 0)
HudLabel.Position = UDim2.new(0, 32, 0, 0)
HudLabel.BackgroundTransparency = 1
HudLabel.Text = "gpt.lua"
HudLabel.TextColor3 = TEXT
HudLabel.Font = Enum.Font.GothamBold
HudLabel.TextSize = 13
HudLabel.TextXAlignment = Enum.TextXAlignment.Left
HudLabel.ZIndex = 31
HudLabel.Parent = HudFrame

local chevHolder = Instance.new("Frame")
chevHolder.Size = UDim2.new(0, 11, 0, 11)
chevHolder.AnchorPoint = Vector2.new(1, 0.5)
chevHolder.Position = UDim2.new(1, -12, 0.5, 0)
chevHolder.BackgroundTransparency = 1
chevHolder.ZIndex = 31
chevHolder.Parent = HudFrame

local ch1 = Instance.new("Frame")
ch1.Size = UDim2.new(0, 1.5, 0, 5)
ch1.AnchorPoint = Vector2.new(0.5, 0.5)
ch1.Position = UDim2.new(0, 3.7, 0, 5.5)
ch1.BackgroundColor3 = Color3.fromRGB(118, 128, 148)
ch1.BorderSizePixel = 0
ch1.Rotation = -45
ch1.Parent = chevHolder
Instance.new("UICorner", ch1).CornerRadius = UDim.new(1, 0)

local ch2 = Instance.new("Frame")
ch2.Size = UDim2.new(0, 1.5, 0, 5)
ch2.AnchorPoint = Vector2.new(0.5, 0.5)
ch2.Position = UDim2.new(0, 7.3, 0, 5.5)
ch2.BackgroundColor3 = Color3.fromRGB(118, 128, 148)
ch2.BorderSizePixel = 0
ch2.Rotation = 45
ch2.Parent = chevHolder
Instance.new("UICorner", ch2).CornerRadius = UDim.new(1, 0)

local hDrag, hStart, hPos, clickedHud = false, nil, nil, false

HudFrame.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        hDrag, clickedHud, hStart, hPos = true, true, input.Position, HudFrame.Position
    end
end)

connect(UIS.InputChanged, function(input)
    if hDrag and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - hStart
        if delta.Magnitude > 5 then
            clickedHud = false
            HudFrame.Position = UDim2.new(hPos.X.Scale, hPos.X.Offset + delta.X, hPos.Y.Scale, hPos.Y.Offset + delta.Y)
        end
    end
end)

connect(UIS.InputEnded, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        hDrag = false
        if clickedHud then
            clickedHud = false
            setMenu(not menuOpen)
        end
    end
end)

-- стрелка повёрнута, пока меню открыто (и после закрытия крестиком тоже верно)
connect(RunService.RenderStepped, function()
    chevHolder.Rotation = menuOpen and 180 or 0
end)

openBtn = HudFrame
onUnload(function() ScreenGui:Destroy() end)
end)()

local function unload()
	for _, c in ipairs(connections) do c:Disconnect() end
	table.clear(connections)
	releaseSurf()
	releaseRide()
	unstick()
	restoreSpeed()
	for _, fn in ipairs(cleanups) do pcall(fn) end
	gui:Destroy()
	if shared.MovementUnload == unload then shared.MovementUnload = nil end
end

connect(unloadBtn.Activated, unload)
connect(RunService.PreSimulation, physics)
shared.MovementUnload = unload

--============================ HEADSURF =============================
-- серф по несуществующему пикселю: держишь кнопку и скользишь по воздуху
;(function()
	S.btnHead = true
	local head = nil

	local function stop()
		if not head then return end
		local h = head
		head = nil
		M.hs = false
		h.destroy()
		M.airVel = h.velocity
		M.blockUntil = os.clock() + 0.15
	end

	local function start()
		local _, hum, root = getChar()
		if not root or root.Anchored or M.replaying or head then return end
		releaseSurf()
		releaseRide()
		M.slide, M.long = nil, nil
		local velocity = flat(root.AssemblyLinearVelocity)
		if velocity.Magnitude < 1 then
			velocity = unit(flat(hum.MoveDirection)) * hum.WalkSpeed
		end
		local mover, destroy = newMover(root)
		mover.VectorVelocity = velocity
		head = { root = root, y = root.Position.Y, velocity = velocity, mover = mover, destroy = destroy, started = os.clock() }
		M.hs = true
		playHit()
	end

	M.headStep = function(dt, hum, root)
		local h = head
		if not h then return false end
		if h.root ~= root or not S.btnHead or hum.Health <= 0 then
			stop()
			return false
		end
		if M.jumpReq > h.started then -- прыжок во время серфа отцепляет вверх
			local velocity = h.velocity
			stop()
			doJump(hum, root, velocity + Vector3.new(0, jumpPower(hum), 0))
			return true
		end
		hum.Jump = false
		M.airVel = h.velocity
		M.blockUntil = os.clock() + 0.15 -- пока висим, стены не хватаем
		local vy = math.clamp((h.y - root.Position.Y) * 20, -30, 30)
		h.mover.VectorVelocity = h.velocity + Vector3.new(0, vy, 0)
		return true
	end

	local hold = holdButton("btnHead", "HEAD\nSURF", -430, -110, Enum.KeyCode.H, start, stop)

	-- перетаскивание: просто держишь = серф, увёл палец дальше 30 px = двигаешь кнопку
	local button = screen.btnHead
	local drag, from, origin, moving
	connect(button.InputBegan, function(input)
		if drag or not isPress(input) then return end
		drag, from, origin, moving = input, input.Position, button.Position, false
	end)
	connect(UIS.InputChanged, function(input)
		if not drag then return end
		local mouse = drag.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement
		if input ~= drag and not mouse then return end
		local d = input.Position - from
		if not moving and d.Magnitude > 30 then
			moving = true
			hold.release()
		end
		if moving then
			button.Position = origin + UDim2.fromOffset(d.X, d.Y)
		end
	end)
	connect(UIS.InputEnded, function(input)
		if drag and sameInput(drag, input) then drag = nil end
	end)

	local list = {}
	for _, child in ipairs(pages.Movement:GetChildren()) do
		if child:IsA("Frame") then table.insert(list, child) end
	end
	table.sort(list, function(a, b) return a.Position.X.Scale < b.Position.X.Scale end)
	local c = addCard(list[1], "HEADSURF")
	addToggle(c, "Кнопка HeadSurf", "btnHead", function()
		if not S.btnHead then hold.release() end
		refreshButtons()
	end)
	refreshButtons()
	onUnload(stop)
end)()

--========================= DPI SCALE И БИНДЫ =======================
;(function()
	local function column(page, i)
		local list = {}
		for _, child in ipairs(pages[page]:GetChildren()) do
			if child:IsA("Frame") then table.insert(list, child) end
		end
		table.sort(list, function(a, b) return a.Position.X.Scale < b.Position.X.Scale end)
		return list[i]
	end

	-- ---------- DPI: размер ватермарки и меню ----------
	S.dpi = "1.00x"
	local c = addCard(column("Misc/Info", 2), "DPI SCALE")
	addCycle(c, "DPI scale", { "0.50x", "0.75x", "1.00x", "1.25x", "1.50x", "1.75x", "2.00x", "2.50x" },
		function() return S.dpi end, function(x) S.dpi = x end)
	local function dpi() return tonumber((string.gsub(S.dpi, "x", ""))) or 1 end
	UI.dpi = dpi
	local wm = gui:FindFirstChild("Watermark")
	if wm then
		local wmScale = make("UIScale", {}, wm)
		connect(RunService.RenderStepped, function() wmScale.Scale = dpi() end)
	end

	-- ---------- бинды ----------
	-- собираем переключатели мувмента до того, как появятся сами строки биндов
	local toggles = {}
	for _, def in ipairs(UI.cards) do
		if def.pageName == "Movement" and def.title ~= "КНОПКИ" then
			for _, field in ipairs(def.fields) do
				if field.kind == "check" and not string.find(field.label, "Кнопка", 1, true) then
					table.insert(toggles, field)
				end
			end
		end
	end

	local listening = nil
	local function bindRow(card, title, key)
		local label
		local function draw()
			label.Text = title .. ": " .. (listening == key and "нажми клавишу..." or (S[key] ~= "" and S[key] or "—"))
		end
		label = addAction(card, title, function()
			local previous = listening
			listening = key
			if previous then
				for _, redraw in ipairs(redraws) do redraw() end
			end
			draw()
		end)
		draw()
		table.insert(redraws, draw)
	end

	c = addCard(column("Movement", 1), "БИНДЫ: ДЕЙСТВИЯ (ПК)")
	for _, item in ipairs({
		{ "Surf (держать)", "btnSurf" }, { "Wall surf (держать)", "btnWall" }, { "Airstuck (держать)", "btnStuck" },
		{ "TP", "btnTp" }, { "Mini jump", "btnMini" }, { "Slide", "btnSlide" }, { "Long jump", "btnLong" },
		{ "Air dash", "btnDash" }, { "Dive", "btnDive" }, { "HeadSurf (держать)", "btnHead" },
	}) do
		bindRow(c, item[1], "key_" .. item[2])
	end

	c = addCard(column("Movement", 2), "БИНДЫ: ФУНКЦИИ (ПК)")
	for _, field in ipairs(toggles) do
		field.bind = "key_t_" .. field.label
		S[field.bind] = ""
		bindRow(c, field.label, field.bind)
	end

	c = addCard(column("Aimbot", 2), "БИНД (ПК)")
	bindRow(c, "Аимбот вкл/выкл", "key_btnAim")

	connect(UIS.InputBegan, function(input)
		if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
		local name = input.KeyCode.Name
		if listening then
			local key = listening
			if name == "RightShift" then return end -- эта клавиша открывает меню
			-- назначаем чуть позже, чтобы это же нажатие не сработало как бинд
			task.defer(function()
				S[key] = name == "Escape" and "" or name
				listening = nil
				for _, redraw in ipairs(redraws) do redraw() end
			end)
			return
		end
		if UIS:GetFocusedTextBox() then return end
		for _, field in ipairs(toggles) do
			if S[field.bind] == name then field.set(field.get() == 1 and 0 or 1) end
		end
	end)
end)()

--========================== HUD REDACTOR ===========================
;(function()
	S.csHud, S.csScale, S.csColor, S.csAlpha = true, 1, "Белый", 0.6

	local StarterGui = game:GetService("StarterGui")
	local COLOR_NAMES = { "Белый", "Голубой", "Синий", "Фиолетовый", "Красный", "Оранжевый", "Жёлтый", "Зелёный" }
	local HUD_COLORS = {
		["Белый"] = Color3.fromRGB(232, 232, 232), ["Голубой"] = Color3.fromRGB(150, 205, 255),
		["Синий"] = Color3.fromRGB(80, 130, 255), ["Фиолетовый"] = Color3.fromRGB(190, 130, 255),
		["Красный"] = Color3.fromRGB(235, 75, 75), ["Оранжевый"] = Color3.fromRGB(255, 160, 60),
		["Жёлтый"] = Color3.fromRGB(240, 230, 90), ["Зелёный"] = Color3.fromRGB(160, 230, 100),
	}
	local LOW = Color3.fromRGB(255, 50, 50)
	local BLACK = Color3.new(0, 0, 0)

	local root = make("Frame", {
		Name = "CsGoHud", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -6),
		Size = UDim2.fromOffset(400, 36), BackgroundTransparency = 1, BorderSizePixel = 0,
	}, gui)
	local scale = make("UIScale", {}, root)
	local back = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, root)
	local backGradient = make("UIGradient", {}, back)

	local function part(parent, x, y, w, h, rotation)
		return make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
			Rotation = rotation or 0, BorderSizePixel = 0, ZIndex = 2,
		}, parent)
	end

	local function section(x)
		local icon = make("Frame", {
			Position = UDim2.fromOffset(x, 9), Size = UDim2.fromOffset(18, 18), BackgroundTransparency = 1, ZIndex = 2,
		}, root)
		local number = make("TextLabel", {
			Position = UDim2.fromOffset(x + 22, 0), Size = UDim2.fromOffset(54, 36), BackgroundTransparency = 1,
			Font = Enum.Font.Oswald, TextSize = 30, TextXAlignment = Enum.TextXAlignment.Right,
			TextStrokeTransparency = 0.7, Text = "0", ZIndex = 2,
		}, root)
		local track = make("Frame", {
			Position = UDim2.fromOffset(x + 84, 12), Size = UDim2.fromOffset(86, 12), BackgroundColor3 = BLACK,
			BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 2,
		}, root)
		stroke(track, BLACK, 1)
		local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BorderSizePixel = 0, ZIndex = 3 }, track)
		return { icon = icon, number = number, fill = fill, parts = {} }
	end

	local hp, armor = section(14), section(208)
	hp.parts = { part(hp.icon, 9, 9, 6, 18), part(hp.icon, 9, 9, 18, 6) }
	armor.parts = { part(armor.icon, 9, 6, 16, 10), part(armor.icon, 9, 10, 11, 11, 45) }

	local ARMOR_NAMES = { "Armor", "Armour", "Kevlar", "ArmorValue" }
	local function readArmor(char)
		local sources = { char, char:FindFirstChildOfClass("Humanoid"), lp, lp:FindFirstChild("leaderstats") }
		for i = 1, 4 do
			local source = sources[i]
			if source then
				for _, name in ipairs(ARMOR_NAMES) do
					local value = source:GetAttribute(name)
					if type(value) == "number" then return value end
					local object = source:FindFirstChild(name)
					if object and (object:IsA("NumberValue") or object:IsA("IntValue")) then return object.Value end
				end
			end
		end
		return 0
	end

	local function show(item, value, fraction, color)
		item.number.Text = tostring(math.ceil(value))
		item.number.TextColor3 = color
		item.fill.BackgroundColor3 = color
		item.fill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
		for _, frame in ipairs(item.parts) do frame.BackgroundColor3 = color end
	end

	local list = {}
	for _, child in ipairs(pages.Visuals:GetChildren()) do
		if child:IsA("Frame") then table.insert(list, child) end
	end
	table.sort(list, function(a, b) return a.Position.X.Scale < b.Position.X.Scale end)

	local card = addCard(list[1], "HUD REDACTOR")
	addToggle(card, "HUD как в CS:GO", "csHud")
	addCycle(card, "Цвет HUD", COLOR_NAMES, function() return S.csColor end, function(x) S.csColor = x end)
	addCycle(card, "Размер HUD", { 1, 1.1, 1.25, 0.75, 0.9 }, function() return S.csScale end, function(x) S.csScale = x end)
	addCycle(card, "Прозрачность фона", { 0.6, 0.8, 1, 0, 0.2, 0.4 }, function() return S.csAlpha end, function(x) S.csAlpha = x end)

	local healthHidden = false
	local function setRobloxHealth(hidden)
		if hidden == healthHidden then return end
		if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Health, not hidden) then
			healthHidden = hidden
		end
	end

	connect(RunService.RenderStepped, function()
		local char, hum = getChar()
		setRobloxHealth(S.csHud)
		root.Visible = S.csHud and char ~= nil
		if not root.Visible then return end
		scale.Scale = S.csScale
		local fraction = hum.Health / math.max(hum.MaxHealth, 1)
		local low = fraction <= 0.2
		local color = HUD_COLORS[S.csColor] or HUD_COLORS["Белый"]
		local edge = 1 - math.clamp(S.csAlpha, 0, 1)
		back.BackgroundColor3 = low and Color3.fromRGB(70, 0, 0) or BLACK
		backGradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, edge), NumberSequenceKeypoint.new(0.7, edge + (1 - edge) * 0.25),
			NumberSequenceKeypoint.new(1, 1),
		})
		show(hp, hum.Health, fraction, low and LOW or color)
		local protection = readArmor(char)
		show(armor, protection, protection / 100, color)
	end)

	onUnload(function() setRobloxHealth(false) end)
end)()

--============================== MODEL ==============================
;(function()
	S.vmOn, S.vmLeft, S.vmFirst, S.vmFingerless = false, true, true, true
	S.vmGlove, S.vmSleeve, S.vmSkin = "Чёрные", "Олива", "Светлая"
	S.vmX, S.vmY, S.vmZ = 0, 0, 0
	S.vmKnife, S.vmFinish = "M9 Bayonet", "Doppler"
	S.vmMesh, S.vmTex, S.vmMeshScale, S.vmRotX, S.vmRotY, S.vmRotZ = "", "", 1, 0, 0, 0

	local GLOVES = {
		["Чёрные"] = Color3.fromRGB(28, 28, 30), ["Хаки"] = Color3.fromRGB(92, 88, 58),
		["Коричневые"] = Color3.fromRGB(82, 55, 36), ["Красные"] = Color3.fromRGB(125, 28, 28),
	}
	local SLEEVES = {
		["Олива"] = Color3.fromRGB(76, 82, 54), ["Песок"] = Color3.fromRGB(158, 135, 96),
		["Чёрный"] = Color3.fromRGB(34, 34, 36), ["Серый"] = Color3.fromRGB(92, 96, 102),
	}
	local SKINS = {
		["Светлая"] = Color3.fromRGB(214, 164, 128), ["Загар"] = Color3.fromRGB(176, 122, 86),
		["Тёмная"] = Color3.fromRGB(110, 74, 52),
	}
	local rad = math.rad
	local NAME = "GptWinViewmodel"
	local model, parts, pivot = nil, {}, CFrame.new()
	local anim, animStart, lastTap, slashSide = nil, 0, -10, 1
	local gripFrame = CFrame.new()

	local ANIMS = {
		draw = { length = 0.6, keys = {
			{ 0, 0.3, -1.1, 0.15, -65, 0, -55 }, { 0.55, -0.04, 0.08, -0.08, 10, -8, 12 },
			{ 0.8, 0.01, -0.02, 0, -3, 3, -4 }, { 1, 0, 0, 0, 0, 0, 0 },
		} },
		slash1 = { length = 0.46, keys = {
			{ 0, 0, 0, 0, 0, 0, 0 }, { 0.16, 0.2, 0.2, 0.05, 8, -18, -38 }, { 0.38, -0.55, 0.05, -0.38, -45, 25, 65 },
			{ 0.55, -0.82, -0.2, -0.22, -55, 35, 98 }, { 1, 0, 0, 0, 0, 0, 0 },
		} },
		slash2 = { length = 0.46, keys = {
			{ 0, 0, 0, 0, 0, 0, 0 }, { 0.16, -0.48, 0.16, -0.08, -10, 22, 72 }, { 0.38, -0.05, 0.06, -0.42, -46, -8, -10 },
			{ 0.55, 0.34, -0.12, -0.2, -42, -28, -68 }, { 1, 0, 0, 0, 0, 0, 0 },
		} },
		stab = { length = 0.8, keys = {
			{ 0, 0, 0, 0, 0, 0, 0 }, { 0.22, 0.14, 0.08, 0.3, -18, -10, -12 }, { 0.4, -0.42, 0.28, -0.82, -64, 14, 22 },
			{ 0.58, -0.4, 0.25, -0.76, -60, 12, 20 }, { 1, 0, 0, 0, 0, 0, 0 },
		} },
		inspect = { length = 4.6, keys = {
			{ 0, 0, 0, 0, 0, 0, 0 }, { 0.13, -0.4, 0.2, 0.05, 4, 55, 18 }, { 0.24, -0.43, 0.23, 0.05, 9, 74, 28 },
			{ 0.38, -0.42, 0.22, 0.04, 6, 68, 24 }, { 0.5, -0.36, 0.18, 0, -6, -55, 34 }, { 0.66, -0.4, 0.22, 0, 4, -76, 26 },
			{ 0.82, -0.3, 0.14, 0, 12, -20, -14 }, { 1, 0, 0, 0, 0, 0, 0 },
		} },
	}

	local function play(name)
		anim, animStart = name, os.clock()
	end

	local function sample(keys, t)
		local i = 1
		while i < #keys - 1 and t > keys[i + 1][1] do i += 1 end
		local a, b = keys[i], keys[i + 1]
		local before, after = keys[math.max(i - 1, 1)], keys[math.min(i + 2, #keys)]
		local u = math.clamp((t - a[1]) / (b[1] - a[1]), 0, 1)
		u = u * u * (3 - 2 * u) * 0.5 + u * 0.5
		local out = {}
		for c = 2, 7 do
			local p0, p1, p2, p3 = before[c], a[c], b[c], after[c]
			out[c - 1] = 0.5 * (2 * p1 + (p2 - p0) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u * u + (3 * p1 - p0 - 3 * p2 + p3) * u * u * u)
		end
		return out
	end

	local function spinAngle(name, t)
		if name == "draw" then
			local u = 1 - math.clamp(t / 0.85, 0, 1)
			return u * u * math.pi * 4
		elseif name == "inspect" and t > 0.68 and t < 0.92 then
			local u = (t - 0.68) / 0.24
			return u * u * (3 - 2 * u) * math.pi * 6
		end
		return 0
	end
	local wasVisible = false

	local function add(group, role, cf, size, options)
		local part = Instance.new(options and options.wedge and "WedgePart" or "Part")
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		if options and options.shape then part.Shape = options.shape end
		part.Size = size
		part.Material = options and options.material or Enum.Material.SmoothPlastic
		if options and options.color then part.Color = options.color end
		part.Parent = model
		table.insert(parts, { part = part, group = group, role = role, offset = cf })
	end

	local function limb(group, role, a, b, diameter)
		local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, rad(90), 0)
		add(group, role, cf, Vector3.new((b - a).Magnitude, diameter, diameter), { shape = Enum.PartType.Cylinder })
	end

	local function joint(group, role, position, diameter)
		add(group, role, CFrame.new(position), Vector3.one * diameter, { shape = Enum.PartType.Ball })
	end

	local function arm(group, grip, side, elbow)
		local wrist = grip:PointToWorldSpace(Vector3.new(0.1 * side, -0.16, 0.12))
		local function at(t) return wrist:Lerp(elbow, t) end
		joint(group, "glove", wrist, 0.25)
		limb(group, "glove", wrist, at(0.16), 0.25)
		limb(group, "strap", at(0.11), at(0.15), 0.275)
		limb(group, "skin", at(0.16), at(0.42), 0.27)
		limb(group, "sleeve", at(0.4), at(0.45), 0.39)
		limb(group, "sleeve", at(0.45), at(0.75), 0.36)
		joint(group, "sleeve", at(0.75), 0.38)
		limb(group, "sleeve", at(0.75), elbow, 0.42)
	end

	local function hand(group, grip, side)
		local function put(role, x, y, z, sx, sy, sz, turn)
			add(group, role, grip * CFrame.new(x * side, y, z) * (turn or CFrame.new()), Vector3.new(sx, sy, sz))
		end
		put("glove", 0.115, -0.02, 0.02, 0.13, 0.36, 0.23)
		put("glove", 0.04, -0.03, 0.1, 0.17, 0.3, 0.08)
		put("plate", 0.19, 0, -0.03, 0.035, 0.28, 0.11)
		put("strap", 0.185, -0.15, 0.06, 0.03, 0.05, 0.16)
		for i = 0, 3 do
			local y = 0.125 - i * 0.085
			put("glove", 0.04, y, -0.13, 0.2, 0.074, 0.085)
			put("finger", -0.09, y, -0.085, 0.085, 0.07, 0.1, CFrame.Angles(0, rad(-35 * side), 0))
			put("finger", -0.11, y, -0.005, 0.075, 0.066, 0.1)
			put("plate", 0.14, y, -0.12, 0.05, 0.06, 0.06)
		end
		put("glove", 0.015, 0.14, 0.105, 0.09, 0.14, 0.09, CFrame.Angles(0, 0, rad(30 * side)))
		put("finger", -0.065, 0.2, 0.075, 0.075, 0.12, 0.08, CFrame.Angles(rad(-20), 0, rad(55 * side)))
	end

	local function knife(grip)
		local black, dark = Color3.fromRGB(20, 20, 22), Color3.fromRGB(44, 45, 49)
		local steel, edge = Color3.fromRGB(118, 123, 132), Color3.fromRGB(228, 232, 238)
		local metal, plastic = Enum.Material.Metal, Enum.Material.SmoothPlastic

		local function put(cf, size, color, material, options)
			options = options or {}
			options.color, options.material = color, material
			add("knife", nil, grip * cf, size, options)
			if color == steel then
				parts[#parts].finish = cf.Position
			end
		end

		local function triangle(a, b, c, thickness, color, material)
			if (b - a):Cross(c - a).Magnitude < 0.00002 then return end
			local ab, ac, bc = b - a, c - a, c - b
			local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
			if abd > acd and abd > bcd then
				c, a = a, c
			elseif acd > bcd and acd > abd then
				a, b = b, a
			end
			ab, ac, bc = b - a, c - a, c - b
			local right = ac:Cross(ab).Unit
			local up = bc:Cross(right).Unit
			local back = bc.Unit
			local height = math.abs(ab:Dot(up))
			put(CFrame.fromMatrix((a + b) / 2, right, up, back), Vector3.new(thickness, height, math.abs(ab:Dot(back))), color, material, { wedge = true })
			put(CFrame.fromMatrix((a + c) / 2, -right, up, -back), Vector3.new(thickness, height, math.abs(ac:Dot(back))), color, material, { wedge = true })
		end

		local function strip(rows, low, high, thickness, color, material)
			for i = 1, #rows - 1 do
				local r, n = rows[i], rows[i + 1]
				local a, b = Vector3.new(0, r[1], low(r)), Vector3.new(0, r[1], high(r))
				local c, d = Vector3.new(0, n[1], high(n)), Vector3.new(0, n[1], low(n))
				triangle(a, b, c, thickness, color, material)
				triangle(a, c, d, thickness, color, material)
			end
		end

		local function curve(rows, inset, width, thickness, color, material)
			local steps = 4
			for i = 1, #rows - 1 do
				for k = 0, steps - 1 do
					local function point(share, t)
						local r, n = rows[i], rows[i + 1]
						local spinePoint = Vector3.new(0, r[1], r[2]):Lerp(Vector3.new(0, n[1], n[2]), share)
						local edgePoint = Vector3.new(0, r[3], r[4]):Lerp(Vector3.new(0, n[3], n[4]), share)
						return spinePoint:Lerp(edgePoint, t)
					end
					local from, to = k / steps, (k + 1) / steps
					local a, b = point(from, inset), point(from, width)
					local c, d = point(to, width), point(to, inset)
					triangle(a, b, c, thickness, color, material)
					triangle(a, c, d, thickness, color, material)
				end
			end
		end

		local function ring(center, radius, segments, flatRing, color)
			local length = 2 * math.pi * radius / segments * 1.15
			for i = 1, segments do
				local t = i / segments * 2 * math.pi
				if flatRing then
					put(CFrame.new(center + Vector3.new(math.cos(t) * radius, 0, math.sin(t) * radius)) * CFrame.Angles(0, -t, 0),
						Vector3.new(0.028, 0.05, length), color, metal)
				else
					put(CFrame.new(center + Vector3.new(0, math.sin(t) * radius, math.cos(t) * radius)) * CFrame.Angles(math.pi / 2 - t, 0, 0),
						Vector3.new(0.075, 0.042, length), color, metal)
				end
			end
		end

		if S.vmKnife == "Karambit" then
			local claw = {
				{ 0.3, 0.095, 0.3, -0.085 }, { 0.46, 0.11, 0.42, -0.06 }, { 0.62, 0.085, 0.54, -0.078 },
				{ 0.76, 0.005, 0.65, -0.13 }, { 0.855, -0.115, 0.75, -0.2 }, { 0.875, -0.29, 0.875, -0.29 },
			}
			curve(claw, 0, 0.68, 0.042, steel, metal)
			curve(claw, 0.68, 1, 0.026, edge, metal)
			local body = {
				{ -0.27, 0.02, -0.27, -0.13 }, { -0.16, 0.07, -0.16, -0.08 }, { -0.04, 0.095, -0.04, -0.058 },
				{ 0.08, 0.098, 0.08, -0.068 }, { 0.2, 0.09, 0.2, -0.086 }, { 0.3, 0.098, 0.3, -0.09 },
			}
			curve(body, 0, 1, 0.12, black, plastic)
			curve(body, 0.28, 0.72, 0.132, dark, plastic)
			for _, y in ipairs({ -0.17, 0.2 }) do
				put(CFrame.new(0, y, 0), Vector3.new(0.144, 0.045, 0.045), steel, metal, { shape = Enum.PartType.Cylinder })
			end
			put(CFrame.new(0, 0.29, 0.002), Vector3.new(0.135, 0.035, 0.195), dark, metal)
			ring(Vector3.new(0, -0.365, -0.075), 0.095, 16, false, steel)
			return
		end

		if S.vmKnife == "M9 Bayonet" then
			local shape = {
				{ 0.30, 0.090, -0.090 }, { 0.43, 0.105, -0.115 }, { 0.58, 0.110, -0.135 }, { 0.72, 0.105, -0.150 },
				{ 0.84, 0.090, -0.145 }, { 0.94, 0.065, -0.125 }, { 1.03, 0.045, -0.095 }, { 1.11, 0.040, -0.045 },
				{ 1.17, 0.052, 0.000 }, { 1.21, 0.072, 0.072 },
			}
			local blade = {}
			for i = 1, #shape - 1 do
				for k = 0, 1 do
					local r, n, t = shape[i], shape[i + 1], k / 2
					table.insert(blade, { r[1] + (n[1] - r[1]) * t, r[2] + (n[2] - r[2]) * t, r[3] + (n[3] - r[3]) * t })
				end
			end
			table.insert(blade, shape[#shape])
			local function spine(r) return r[2] end
			local function edgeLine(r) return r[3] end
			local function bevel(r) return math.min(r[2], r[3] + 0.045) end
			strip(blade, bevel, spine, 0.045, steel, metal)
			strip(blade, edgeLine, bevel, 0.028, edge, metal)
			for i = 1, 5 do
				put(CFrame.new(0, 0.48 + i * 0.075, -0.015), Vector3.new(0.05, 0.065, 0.018), Color3.fromRGB(55, 58, 68), metal)
			end
			for i = 0, 6 do
				local y = 0.35 + i * 0.052
				triangle(Vector3.new(0, y, 0.09), Vector3.new(0, y + 0.045, 0.13), Vector3.new(0, y + 0.05, 0.09), 0.035, steel, metal)
			end
			put(CFrame.new(0, 0.285, 0), Vector3.new(0.17, 0.055, 0.29), Color3.fromRGB(48, 49, 55), metal)
			put(CFrame.new(0, 0.31, -0.145), Vector3.new(0.12, 0.10, 0.045), dark, metal)
			ring(Vector3.new(0, 0.285, 0.185), 0.06, 14, true, dark)
			local handle = {
				{ -0.29, 0.080, -0.085 }, { -0.22, 0.090, -0.095 }, { -0.14, 0.085, -0.080 }, { -0.06, 0.090, -0.095 },
				{ 0.02, 0.085, -0.080 }, { 0.10, 0.090, -0.095 }, { 0.19, 0.080, -0.085 }, { 0.26, 0.075, -0.080 },
			}
			strip(handle, edgeLine, spine, 0.135, black, plastic)
			put(CFrame.new(0, -0.32, 0), Vector3.new(0.15, 0.09, 0.20), dark, metal)
			put(CFrame.new(0, -0.385, 0.015), Vector3.new(0.10, 0.035, 0.12), steel, metal)
			return
		end

		local blade = {
			{ 0.31, 0.101, -0.101 }, { 0.4, 0.101, -0.116 }, { 0.54, 0.108, -0.132 }, { 0.68, 0.112, -0.149 },
			{ 0.8, 0.097, -0.157 }, { 0.9, 0.062, -0.149 }, { 0.99, 0.046, -0.121 }, { 1.07, 0.059, -0.073 },
			{ 1.12, 0.076, -0.016 }, { 1.17, 0.1, 0.097 },
		}
		local function spine(r) return r[2] end
		local function cutting(r) return r[3] end
		local function bevel(r) return math.min(r[2], r[3] + 0.048) end
		strip(blade, bevel, spine, 0.042, steel, metal)
		strip(blade, cutting, bevel, 0.026, edge, metal)

		put(CFrame.new(0, 0.6, 0.03), Vector3.new(0.048, 0.4, 0.028), dark, metal)
		for i = 0, 3 do
			local y = 0.37 + i * 0.05
			triangle(Vector3.new(0, y, 0.101), Vector3.new(0, y + 0.045, 0.142), Vector3.new(0, y + 0.048, 0.101), 0.036, steel, metal)
		end

		local handle = {
			{ -0.29, 0.082, -0.088 }, { -0.22, 0.076, -0.062 }, { -0.15, 0.09, -0.09 }, { -0.08, 0.086, -0.064 },
			{ -0.01, 0.092, -0.09 }, { 0.06, 0.086, -0.064 }, { 0.13, 0.09, -0.088 }, { 0.2, 0.076, -0.068 }, { 0.26, 0.08, -0.082 },
		}
		strip(handle, cutting, spine, 0.125, black, plastic)
		strip(handle, function(r) return r[3] + 0.04 end, function(r) return r[2] - 0.035 end, 0.138, dark, plastic)
		for _, y in ipairs({ -0.19, 0.16 }) do
			put(CFrame.new(0, y, 0.008), Vector3.new(0.148, 0.045, 0.045), steel, metal, { shape = Enum.PartType.Cylinder })
		end

		put(CFrame.new(0, 0.285, -0.012), Vector3.new(0.15, 0.05, 0.25), dark, metal)
		put(CFrame.new(0, 0.31, -0.14) * CFrame.Angles(rad(-28), 0, 0), Vector3.new(0.11, 0.09, 0.04), dark, metal)
		put(CFrame.new(0, -0.32, -0.004), Vector3.new(0.14, 0.065, 0.19), dark, metal)
		put(CFrame.new(0, -0.362, 0.035), Vector3.new(0.09, 0.03, 0.08), steel, metal)
	end

	local function build()
		if model then model:Destroy() end
		local old = workspace.CurrentCamera:FindFirstChild(NAME)
		if old then old:Destroy() end
		model = Instance.new("Model")
		model.Name = NAME
		parts = {}
		local right = CFrame.new(0.66, -0.66, -1.55) * CFrame.Angles(0, rad(8), 0) * CFrame.Angles(0, 0, rad(22)) * CFrame.Angles(rad(-48), 0, 0)
		local left = CFrame.new(-0.72, -0.86, -1.6) * CFrame.Angles(0, rad(-10), 0) * CFrame.Angles(0, 0, rad(-45)) * CFrame.Angles(rad(-60), 0, 0)
		pivot = right
		gripFrame = right * CFrame.Angles(0, rad(50), 0)
		if S.vmMesh == "" then
			knife(gripFrame)
		else
			add("knife", nil, right * CFrame.new(0, 0.3, 0) * CFrame.Angles(rad(S.vmRotX), rad(S.vmRotY), rad(S.vmRotZ)), Vector3.one * 0.2)
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.FileMesh
			mesh.MeshId = "rbxassetid://" .. S.vmMesh
			mesh.TextureId = S.vmTex ~= "" and "rbxassetid://" .. S.vmTex or ""
			mesh.Scale = Vector3.one * S.vmMeshScale
			mesh.Parent = parts[#parts].part
		end
		hand("right", right, 1)
		arm("right", right, 1, Vector3.new(1.15, -1.6, -0.55))
		hand("left", left, -1)
		arm("left", left, -1, Vector3.new(-1.3, -1.7, -0.6))
		model.Parent = workspace.CurrentCamera
	end

	local function paint()
		local glove = GLOVES[S.vmGlove] or GLOVES["Чёрные"]
		local skin = SKINS[S.vmSkin] or SKINS["Светлая"]
		local colors = {
			glove = glove, plate = glove:Lerp(Color3.new(1, 1, 1), 0.12), strap = glove:Lerp(Color3.new(0, 0, 0), 0.45),
			finger = S.vmFingerless and skin or glove, skin = skin, sleeve = SLEEVES[S.vmSleeve] or SLEEVES["Олива"],
		}
		local doppler = S.vmFinish == "Doppler"
		local shift = os.clock() * 0.6
		for _, item in ipairs(parts) do
			if doppler and item.finish then
				local p = item.finish
				local wave = math.sin(p.Y * 11 + p.Z * 17 + shift)
				local swirl = math.sin(p.Y * 6 - p.Z * 23 - shift * 0.7)
				item.part.Color = Color3.fromRGB(10, 8, 28)
					:Lerp(Color3.fromRGB(25, 95, 235), math.clamp(wave * 0.5 + 0.55, 0, 1))
					:Lerp(Color3.fromRGB(115, 40, 200), math.clamp(swirl, 0, 1))
				item.part.Material = Enum.Material.SmoothPlastic
				item.part.Reflectance = 0.18
			elseif item.role then
				item.part.Color = colors[item.role]
				item.part.Material = item.role == "sleeve" and Enum.Material.Fabric or Enum.Material.SmoothPlastic
			end
		end
	end

	local bobTime, bobPower, sway, lastLook = 0, 0, Vector2.zero, nil

	local function step(dt)
		local camera = workspace.CurrentCamera
		local char, hum, root = getChar()
		local head = char and char:FindFirstChild("Head")
		local visible = S.vmOn and head ~= nil
			and (not S.vmFirst or (camera.CFrame.Position - head.Position).Magnitude < 1.6)
		if not visible then
			if model then model:Destroy() model = nil end
			wasVisible = false
			return
		end
		if not model or model.Parent ~= camera then
			build()
		end
		local now = os.clock()
		if not wasVisible then
			wasVisible = true
			play("draw")
		end
		paint()

		local speed = flat(root.AssemblyLinearVelocity).Magnitude
		local moving = hum.FloorMaterial ~= Enum.Material.Air and speed > 1
		bobPower += ((moving and math.min(speed / 16, 1.3) or 0) - bobPower) * math.min(1, dt * 10)
		bobTime += dt * math.clamp(speed * 0.55, 0, 12)
		local look = camera.CFrame.LookVector
		local angle = Vector2.new(math.atan2(look.X, look.Z), math.asin(math.clamp(look.Y, -1, 1)))
		local delta = lastLook and Vector2.new((angle.X - lastLook.X + math.pi) % (2 * math.pi) - math.pi, angle.Y - lastLook.Y) or Vector2.zero
		lastLook = angle
		sway = sway:Lerp(Vector2.new(math.clamp(delta.X * 1.5, -0.12, 0.12), math.clamp(delta.Y * 1.5, -0.1, 0.1)), math.min(1, dt * 9))

		local breathe = math.sin(now * 1.6) * 0.008
		local base = CFrame.new(
			S.vmX + math.cos(bobTime) * 0.035 * bobPower - sway.X,
			S.vmY + math.abs(math.sin(bobTime)) * 0.045 * bobPower - sway.Y + breathe,
			-S.vmZ
		) * CFrame.new(pivot.Position)
			* CFrame.Angles(math.sin(now * 1.3) * 0.012 + sway.Y * 0.6, -sway.X * 0.8, math.sin(now * 0.9) * 0.015 + math.sin(bobTime) * 0.025 * bobPower)
			* CFrame.new(-pivot.Position)

		local action, spin = CFrame.new(), CFrame.new()
		if anim then
			local data = ANIMS[anim]
			local t = (now - animStart) / data.length
			if t >= 1 then
				anim = nil
			else
				local k = sample(data.keys, t)
				action = CFrame.new(pivot.Position + Vector3.new(k[1], k[2], k[3]))
					* CFrame.Angles(rad(k[4]), rad(k[5]), rad(k[6])) * CFrame.new(-pivot.Position)
				if S.vmKnife == "Karambit" and S.vmMesh == "" then
					local center = Vector3.new(0, -0.365, -0.075)
					spin = gripFrame * CFrame.new(center) * CFrame.Angles(spinAngle(anim, t), 0, 0)
						* CFrame.new(-center) * gripFrame:Inverse()
				end
			end
		end

		local origin = camera.CFrame * base
		for _, item in ipairs(parts) do
			local cf
			if item.group == "knife" then
				cf = origin * action * spin * item.offset
			elseif item.group == "right" then
				cf = origin * action * item.offset
			else
				cf = origin * item.offset
			end
			item.part.CFrame = cf
			item.part.Transparency = (item.group == "left" and not S.vmLeft) and 1 or 0
		end
	end

	local function attack(heavy)
		if not S.vmOn then return end
		local now = os.clock()
		if heavy then
			play("stab")
		elseif anim ~= "stab" and (anim == nil or anim == "inspect" or now - animStart > 0.3) then
			slashSide = -slashSide
			play(slashSide < 0 and "slash1" or "slash2")
		end
	end
	connect(UIS.TouchTap, function(_, processed)
		if processed then return end
		local now = os.clock()
		local double = now - lastTap < 0.28
		lastTap = double and -10 or now
		attack(double)
	end)
	connect(UIS.InputBegan, function(input, processed)
		if processed then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			attack(false)
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			attack(true)
		end
	end)

	local list = {}
	for _, child in ipairs(pages.Visuals:GetChildren()) do
		if child:IsA("Frame") then table.insert(list, child) end
	end
	table.sort(list, function(a, b) return a.Position.X.Scale < b.Position.X.Scale end)

	local card = addCard(list[2], "MODEL")
	addToggle(card, "Руки и T knife", "vmOn")
	addToggle(card, "Левая рука", "vmLeft")
	addToggle(card, "Только от 1 лица", "vmFirst")
	addToggle(card, "Перчатки без пальцев", "vmFingerless")
	local function cycle(text, key, options)
		addCycle(card, text, options, function() return S[key] end, function(x) S[key] = x end)
	end
	cycle("Перчатки", "vmGlove", { "Чёрные", "Хаки", "Коричневые", "Красные" })
	cycle("Рукава", "vmSleeve", { "Олива", "Песок", "Чёрный", "Серый" })
	cycle("Кожа", "vmSkin", { "Светлая", "Загар", "Тёмная" })
	cycle("Вбок", "vmX", { 0, 0.15, 0.3, -0.3, -0.15 })
	cycle("Вверх / вниз", "vmY", { 0, 0.1, 0.2, -0.2, -0.1 })
	cycle("Дальше / ближе", "vmZ", { 0, 0.2, 0.4, -0.2 })
	local function rebuild()
		if model then model:Destroy() model = nil end
		wasVisible = false
	end
	local function idBox(text, key)
		local row = addRow(card, "")
		local box = make("TextBox", {
			Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 1, -12), BackgroundColor3 = BG,
			BorderSizePixel = 0, ClearTextOnFocus = false, PlaceholderText = text, Text = S[key],
			Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = TEXT,
		}, row)
		corner(box, 6)
		local function commit()
			S[key] = string.match(box.Text, "%d+") or ""
			box.Text = S[key]
			rebuild()
		end
		connect(box.FocusLost, commit)
		addField(card, {
			kind = "edit", label = text, placeholder = text, commit = commit,
			get = function() return box.Text end,
			set = function(x) box.Text = x end,
		})
		table.insert(redraws, function()
			box.Text = S[key]
			rebuild()
		end)
	end
	local function meshCycle(text, key, options)
		addCycle(card, text, options, function() return S[key] end, function(x)
			S[key] = x
			rebuild()
		end)
	end
	meshCycle("Нож", "vmKnife", { "Karambit", "M9 Bayonet", "Тактический" })
	meshCycle("Раскраска", "vmFinish", { "Doppler", "Обычная" })
	idBox("ID меша ножа", "vmMesh")
	idBox("ID текстуры ножа", "vmTex")
	meshCycle("Размер ножа", "vmMeshScale", { 1, 0.5, 0.25, 0.1, 0.05, 0.01, 2 })
	meshCycle("Поворот X", "vmRotX", { 0, 90, 180, 270 })
	meshCycle("Поворот Y", "vmRotY", { 0, 90, 180, 270 })
	meshCycle("Поворот Z", "vmRotZ", { 0, 90, 180, 270 })
	addAction(card, "Осмотреть нож", function()
		play("inspect")
	end)

	RunService:BindToRenderStep(NAME, Enum.RenderPriority.Camera.Value + 2, step)
	onUnload(function()
		RunService:UnbindFromRenderStep(NAME)
		if model then model:Destroy() model = nil end
	end)
end)()

--=============================== КФГ ===============================
-- Файлы лежат в папке workspace экзекьютора. Загрузка идёт по именам настроек,
-- поэтому после обновления старые значения сохраняются, а новые берутся по умолчанию.
;(function()
	local Http = game:GetService("HttpService")
	local supported = writefile ~= nil and readfile ~= nil and isfile ~= nil
	local slot, lastData, broken = 1, "", false
	local CFG_KEYS = { "BhopMax", "LongBoost", "TpDist", "WallClimb" }
	local WINDOWS = { Plate = openBtn, Menu = menu }

	for name, b in pairs(screen) do b.Name = name end
	openBtn.Name, menu.Name = "Plate", "Menu"

	local function movable()
		local list = {}
		for _, obj in ipairs(gui:GetChildren()) do
			if screen[obj.Name] or WINDOWS[obj.Name] or obj.Name == "Graph" or obj.Name == "Keybinds" or obj.Name == "Stats"
				or obj.Name == "Watermark" then
				list[obj.Name] = obj
			end
		end
		list.Plate = openBtn
		return list
	end

	local function snapshot()
		local data = { S = table.clone(S), CFG = {}, pos = {}, sound = hitSound.SoundId }
		for _, key in ipairs(CFG_KEYS) do data.CFG[key] = CFG[key] end
		for name, obj in pairs(movable()) do
			local p = obj.Position
			data.pos[name] = { p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset }
		end
		return data
	end

	local function apply(data)
		for key, value in pairs(type(data.S) == "table" and data.S or {}) do
			if S[key] ~= nil and type(S[key]) == type(value) then S[key] = value end
		end
		for _, key in ipairs(CFG_KEYS) do
			local value = type(data.CFG) == "table" and data.CFG[key]
			if type(value) == "number" then CFG[key] = value end
		end
		local objects = movable()
		for name, p in pairs(type(data.pos) == "table" and data.pos or {}) do
			if objects[name] then objects[name].Position = UDim2.new(p[1], p[2], p[3], p[4]) end
		end
		if type(data.sound) == "string" and string.find(data.sound, "rbxassetid://") then
			hitSound.SoundId = data.sound
		end
		for _, redraw in ipairs(redraws) do redraw() end
		refreshButtons()
		drawLong()
	end

	local defaults = snapshot()
	local function path() return "gptwin_cfg_" .. slot .. ".json" end

	local card = addCard(miscTab[2], "КОНФИГ")
	local status
	local function say(text) status.Text = text end

	local function save()
		if not supported or broken then return false end
		local ok, json = pcall(Http.JSONEncode, Http, snapshot())
		if not ok or json == lastData then return ok end
		ok = pcall(writefile, path(), json)
		if ok then lastData = json end
		return ok
	end

	local function load()
		broken, lastData = false, ""
		if not supported or not isfile(path()) then return false end
		local ok, data = pcall(function() return Http:JSONDecode(readfile(path())) end)
		if not ok or type(data) ~= "table" then
			broken = true -- повреждённый файл не перезаписываем
			say("Файл повреждён")
			return false
		end
		apply(data)
		return true
	end

	local slotLabel
	slotLabel = addAction(card, "Слот: 1", function()
		save()
		slot = slot % 3 + 1
		slotLabel.Text = "Слот: " .. slot
		if supported then pcall(writefile, "gptwin_cfg_slot.txt", tostring(slot)) end
		say(load() and "Слот загружен" or (broken and "Файл повреждён" or "Слот пустой"))
	end)
	addAction(card, "Сохранить", function()
		broken, lastData = false, ""
		say(save() and "Сохранено" or "Не удалось сохранить")
	end)
	addAction(card, "Загрузить", function()
		say(load() and "Загружено" or "Нет конфига")
	end)
	addAction(card, "Сбросить настройки", function()
		apply(defaults)
		broken = false
		say("Сброшено")
	end)
	status = addAction(card, supported and "Автосохранение включено" or "Экзекьютор без writefile")

	-- ----- обмен конфигами по коду -----
	local ABC = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	local function encode(text)
		local out = {}
		for i = 1, #text, 3 do
			local a, b, c = string.byte(text, i, i + 2)
			local n = a * 65536 + (b or 0) * 256 + (c or 0)
			local count = c and 4 or b and 3 or 2
			for j = 1, count do
				local index = math.floor(n / 64 ^ (4 - j)) % 64 + 1
				table.insert(out, string.sub(ABC, index, index))
			end
		end
		return table.concat(out)
	end
	local function decode(code)
		local out, n, bits = {}, 0, 0
		for char in string.gmatch(code, "[%w%+/]") do
			n = n * 64 + string.find(ABC, char, 1, true) - 1
			bits += 6
			if bits >= 8 then
				bits -= 8
				table.insert(out, string.char(math.floor(n / 2 ^ bits)))
				n %= 2 ^ bits
			end
		end
		return table.concat(out)
	end

	-- в код попадает только то, что отличается от стандартных настроек
	local function export()
		local now = snapshot()
		local data = { S = {}, CFG = {}, sound = now.sound }
		for k, v in pairs(now.S) do
			if defaults.S[k] ~= v then data.S[k] = v end
		end
		for k, v in pairs(now.CFG) do
			if defaults.CFG[k] ~= v then data.CFG[k] = v end
		end
		return "GPTWIN:" .. encode(Http:JSONEncode(data))
	end

	local function import(code)
		local body = string.match(code, "GPTWIN:([%w%+/]+)")
		if not body then return false end
		local ok, data = pcall(function() return Http:JSONDecode(decode(body)) end)
		if not ok or type(data) ~= "table" or type(data.S) ~= "table" then return false end
		data.pos = nil -- расположение кнопок остаётся своим
		if data.S.espFont and not pcall(function() return Enum.Font[data.S.espFont] end) then
			data.S.espFont = nil
		end
		apply({ S = defaults.S, CFG = defaults.CFG })
		apply(data)
		return true
	end

	local row = addRow(card, "")
	local codeBox = make("TextBox", {
		Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 1, -12), BackgroundColor3 = BG,
		BorderSizePixel = 0, ClearTextOnFocus = false, PlaceholderText = "Вставь код сюда", Text = "",
		Font = Enum.Font.Code, TextSize = 11, TextColor3 = TEXT, ClipsDescendants = true,
	}, row)
	corner(codeBox, 6)
	addField(card, {
		kind = "edit", label = "Код конфига", placeholder = "Вставь код сюда",
		get = function() return codeBox.Text end,
		set = function(x) codeBox.Text = x end,
	})

	addAction(card, "Скопировать мой код", function()
		local code = export()
		codeBox.Text = code
		if setclipboard and pcall(setclipboard, code) then
			say("Код скопирован")
		else
			say("Скопируй код из поля")
		end
	end)
	addAction(card, "Загрузить по коду", function()
		say(import(codeBox.Text) and "Конфиг загружен" or "Неверный код")
	end)

	if supported then
		if isfile("gptwin_cfg_slot.txt") then
			slot = math.clamp(tonumber(readfile("gptwin_cfg_slot.txt")) or 1, 1, 3)
			slotLabel.Text = "Слот: " .. slot
		end
		load()
	end

	local alive = true
	task.spawn(function()
		while alive do
			task.wait(3)
			if alive then save() end
		end
	end)
	onUnload(function()
		save()
		alive = false
	end)
end)()

--============================ VELOCITY UI ==========================
do
	local order = { "Aimbot", "ESP", "Movement", "Visuals", "World", "World FX", "Recorder", "Misc/Info" }
	UI.glyphs = { "crosshair", "eye", "person", "sliders", "globe", "diamond", "keyboard", "menu" }
	local sorted, index = {}, {}
	for i, name in ipairs(order) do
		sorted[i] = { name = name, tabs = { "general" } }
		index[name] = i - 1
	end
	UI.pages = sorted
	for _, def in ipairs(UI.cards) do def.page = index[def.pageName] end
	UI.opened = function(open) menuOpen = open end
end
UI.velocity = (function()
--[[
    velocity_roblox.lua — Roblox/Luau port of the "velocity" ImGui menu.

    Single-file ScreenGui for third-party executors (uses gethui / syn.protect_gui when present).
    The UI layer stores every option in `Velocity`; hook your game logic to:

        Velocity.onChange = function(id, value) ... end
        Velocity.get("ragebot_aimbot/7@2")      -- effective value (hold binds included)
        Velocity.Hud.scoped = true              -- scope overlay
        Velocity.Hud.seconds = 32.5             -- bomb timer
        Velocity.Hud.spectators = { "neon" }    -- spectator list
        Velocity.logHit("neon", 42, "chest")    -- top-left notification
        Velocity.logMiss("spread")

    Controls:
        RightShift          open / close the window (or double-tap the logo)
        drag the logo       move the window
        Ctrl+F              search
        right-click a check bind it (toggle / hold on / hold off, Esc clears)
        "..." on a check    its nested options
        right-click an equipped skin (or "..." on it) — stattrak / wear / seed / remove
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TextService = game:GetService("TextService")
local HttpService = game:GetService("HttpService")
local Stats = game:GetService("Stats")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    task.wait(0.05)
    LocalPlayer = Players.LocalPlayer
end

-- ============================================================================
-- executor adapter
-- ============================================================================

local function rawGlobal(name)
    if name == "gethui" then local ok, v = pcall(function() return gethui end); return ok and v or nil end
    if name == "protect_gui" then local ok, v = pcall(function() return protect_gui end); return ok and v or nil end
    if name == "writefile" then local ok, v = pcall(function() return writefile end); return ok and v or nil end
    if name == "readfile" then local ok, v = pcall(function() return readfile end); return ok and v or nil end
    if name == "isfile" then local ok, v = pcall(function() return isfile end); return ok and v or nil end
    if name == "setclipboard" then local ok, v = pcall(function() return setclipboard end); return ok and v or nil end
    if name == "toclipboard" then local ok, v = pcall(function() return toclipboard end); return ok and v or nil end
    if name == "getclipboard" then local ok, v = pcall(function() return getclipboard end); return ok and v or nil end
    if name == "syn" then local ok, v = pcall(function() return syn end); return ok and v or nil end
    return nil
end

local function global(name)
    local ok, env = pcall(getfenv, 0)
    if ok and type(env) == "table" and env[name] ~= nil then
        return env[name]
    end
    local ok2, v = pcall(function() return _G[name] end)
    if ok2 and v ~= nil then
        return v
    end
    local v3 = rawGlobal(name)
    if v3 ~= nil then return v3 end
    return nil
end

local executor = {
    gethui = global("gethui"),
    protect_gui = global("protect_gui"),
    syn = global("syn"),
    writefile = global("writefile"),
    readfile = global("readfile"),
    isfile = global("isfile"),
}

local clipboardSet = global("setclipboard") or global("toclipboard") or global("writeclipboard")
local clipboardGet = global("getclipboard") or global("readclipboard")
local clipboardTable = global("Clipboard") or global("clipboard")
if not clipboardSet and type(clipboardTable) == "table" and type(clipboardTable.set) == "function" then
    clipboardSet = function(s) return clipboardTable.set(s) end
end
if not clipboardGet and type(clipboardTable) == "table" and type(clipboardTable.get) == "function" then
    clipboardGet = function() return clipboardTable.get() end
end

-- ============================================================================
-- small helpers
-- ============================================================================

local W, H = 700, 450
local GAP, SIDE, BAR = 8, 42, 35
local BODY_X, BODY_Y = 2 * GAP + SIDE, 2 * GAP + BAR
local BODY_W, BODY_H = W - BODY_X - GAP, H - BODY_Y - GAP

local FONT = Enum.Font.GothamMedium
local FONT_BOLD = Enum.Font.GothamBold
local TEXT = 13

local function rgb(r, g, b)
    return Color3.fromRGB(r, g, b)
end

local function A(a)
    return 1 - math.clamp(a, 0, 255) / 255
end

local function blend(fg, bg, t)
    t = math.clamp(t or 1, 0, 1)
    return Color3.new(
        fg.R * t + bg.R * (1 - t),
        fg.G * t + bg.G * (1 - t),
        fg.B * t + bg.B * (1 - t)
    )
end

local function now()
    return os.clock()
end

local widthCache, widthCacheCount = {}, 0
local function textWidth(s, size)
    s = tostring(s or "")
    size = size or TEXT
    local key = size .. "\0" .. s
    local cached = widthCache[key]
    if cached then return cached end
    local w
    if s == "" then
        w = 0
    else
        local ok, v = pcall(TextService.GetTextSize, TextService, s, size, FONT, Vector2.new(10000, 100))
        if ok and typeof(v) == "Vector2" then
            w = v.X
        else
            w = #s * size * 0.62
        end
    end
    if widthCacheCount > 4096 then
        widthCache = {}
        widthCacheCount = 0
    end
    widthCache[key] = w
    widthCacheCount = widthCacheCount + 1
    return w
end

local function corner(inst, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius)
    c.Parent = inst
    return c
end

local function rect(parent, x, y, w, h, color, transparency, radius)
    local f = Instance.new("Frame")
    f.BorderSizePixel = 0
    f.Position = UDim2.fromOffset(x or 0, y or 0)
    f.Size = UDim2.fromOffset(w or 0, h or 0)
    f.BackgroundColor3 = color or Color3.new(1, 1, 1)
    f.BackgroundTransparency = transparency or 0
    if radius and radius > 0 then
        local lim = math.min(radius, math.min(w or 0, h or 0) / 2)
        if lim > 0 then corner(f, lim) end
    end
    f.Parent = parent
    return f
end

local function circle(parent, cx, cy, size, color, transparency, z)
    local f = Instance.new("Frame")
    f.BorderSizePixel = 0
    f.AnchorPoint = Vector2.new(0.5, 0.5)
    f.Position = UDim2.fromOffset(cx, cy)
    f.Size = UDim2.fromOffset(size, size)
    f.BackgroundColor3 = color
    f.BackgroundTransparency = transparency or 0
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(1, 0)
    c.Parent = f
    if z then f.ZIndex = z end
    f.Parent = parent
    return f
end

local function textLabel(parent, s, x, y, w, h, color, size, align, font)
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.BorderSizePixel = 0
    l.Position = UDim2.fromOffset(x or 0, y or 0)
    l.Size = UDim2.fromOffset(w or 0, h or 0)
    l.Text = s or ""
    l.TextColor3 = color or Color3.new(1, 1, 1)
    l.TextSize = size or TEXT
    l.Font = font or FONT
    l.TextXAlignment = align or Enum.TextXAlignment.Left
    l.TextYAlignment = Enum.TextYAlignment.Center
    l.RichText = false
    l.TextTruncate = Enum.TextTruncate.AtEnd
    l.Parent = parent
    return l
end

local function button(parent, x, y, w, h)
    local b = Instance.new("TextButton")
    b.BackgroundTransparency = 1
    b.BorderSizePixel = 0
    b.AutoButtonColor = false
    b.Text = ""
    b.Size = UDim2.fromOffset(w or 0, h or 0)
    b.Position = UDim2.fromOffset(x or 0, y or 0)
    b.Parent = parent
    return b
end

local function lineBox(parent, x1, y1, x2, y2, thickness, color, transparency, z)
    local dx, dy = x2 - x1, y2 - y1
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 0.001 then len = 0.001 end
    local f = Instance.new("Frame")
    f.BorderSizePixel = 0
    f.AnchorPoint = Vector2.new(0.5, 0.5)
    f.Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2)
    f.Size = UDim2.fromOffset(len, thickness)
    f.BackgroundColor3 = color
    f.BackgroundTransparency = transparency or 0
    f.Rotation = math.deg(math.atan2(dy, dx))
    if z then f.ZIndex = z end
    f.Parent = parent
    return f
end

-- vector icons (drawn with frames, so no icon font is needed)
local function glyph(parent, kind, cx, cy, color, z)
    local function add(o)
        if z then o.ZIndex = z end
        return o
    end
    local function box(x, y, w, h, r)
        return add(rect(parent, cx + x, cy + y, w, h, color, 0, r or 0))
    end
    local function dot(x, y, d)
        return add(circle(parent, cx + x, cy + y, d, color, 0))
    end
    local function line(x1, y1, x2, y2, t)
        return add(lineBox(parent, cx + x1, cy + y1, cx + x2, cy + y2, t or 1.6, color, 0))
    end
    local function ringAt(x, y, r, t)
        local f = rect(parent, cx + x - r, cy + y - r, r * 2, r * 2, color, 1)
        corner(f, r)
        local s = Instance.new("UIStroke")
        s.Color = color
        s.Thickness = t or 1.5
        s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        s.Parent = f
        return add(f)
    end

    if kind == "logo" then
        line(-5, -4, -0.5, 4, 2.4)
        line(-0.5, 4, 6, -5, 2.4)
    elseif kind == "search" then
        ringAt(-1.5, -1.5, 5, 1.6)
        line(2.5, 2.5, 7, 7, 1.8)
    elseif kind == "close" then
        line(-5, -5, 5, 5, 1.8)
        line(5, -5, -5, 5, 1.8)
    elseif kind == "crosshair" then
        ringAt(0, 0, 6, 1.5)
        line(0, -9.5, 0, -4, 1.5)
        line(0, 4, 0, 9.5, 1.5)
        line(-9.5, 0, -4, 0, 1.5)
        line(4, 0, 9.5, 0, 1.5)
        dot(0, 0, 2.6)
    elseif kind == "eye" then
        local f = rect(parent, cx - 8.5, cy - 5.5, 17, 11, color, 1)
        corner(f, 5.5)
        local s = Instance.new("UIStroke")
        s.Color = color
        s.Thickness = 1.5
        s.Parent = f
        add(f)
        dot(0, 0, 4)
    elseif kind == "person" then
        dot(0, -4, 7.5)
        box(-6.5, 0.5, 13, 6.5, 3.2)
    elseif kind == "globe" then
        ringAt(0, 0, 7, 1.5)
        line(-6.5, 0, 6.5, 0, 1.3)
        local f = rect(parent, cx - 3.2, cy - 7, 6.4, 14, color, 1)
        corner(f, 3.2)
        local s = Instance.new("UIStroke")
        s.Color = color
        s.Thickness = 1.3
        s.Parent = f
        add(f)
    elseif kind == "diamond" then
        local f = box(-4.6, -4.6, 9.2, 9.2, 2)
        f.Rotation = 45
    elseif kind == "sliders" then
        line(-7.5, -5, 7.5, -5, 1.6)
        line(-7.5, 0, 7.5, 0, 1.6)
        line(-7.5, 5, 7.5, 5, 1.6)
        dot(2.5, -5, 4)
        dot(-3, 0, 4)
        dot(3, 5, 4)
    elseif kind == "menu" then
        for _, yy in ipairs({ -5, 0, 5 }) do
            dot(-6, yy, 2.8)
            line(-2.5, yy, 7, yy, 1.7)
        end
    elseif kind == "keyboard" then
        local f = rect(parent, cx - 8.5, cy - 5.5, 17, 11, color, 1)
        corner(f, 2.5)
        local s = Instance.new("UIStroke")
        s.Color = color
        s.Thickness = 1.4
        s.Parent = f
        add(f)
        dot(-4, -1.5, 1.8)
        dot(0, -1.5, 1.8)
        dot(4, -1.5, 1.8)
        line(-3.5, 2.2, 3.5, 2.2, 1.4)
    elseif kind == "check" then
        line(-4.5, 0, -1.5, 3.6, 2.1)
        line(-1.5, 3.6, 5, -4.2, 2.1)
    elseif kind == "cross" then
        line(-4.2, -4.2, 4.2, 4.2, 2.1)
        line(4.2, -4.2, -4.2, 4.2, 2.1)
    end
end

-- ============================================================================
-- themes
-- ============================================================================

local themes = {
    { accent = rgb(173, 192, 255), dark = rgb(17, 17, 17), text = rgb(221, 229, 255), elevated = rgb(31, 31, 35) },
    { accent = rgb(190, 164, 255), dark = rgb(18, 17, 23), text = rgb(235, 229, 255), elevated = rgb(34, 31, 43) },
    { accent = rgb(122, 224, 181), dark = rgb(14, 20, 19), text = rgb(222, 246, 238), elevated = rgb(25, 39, 35) },
    { accent = rgb(255, 171, 112), dark = rgb(22, 17, 15), text = rgb(255, 232, 214), elevated = rgb(43, 32, 26) },
    { accent = rgb(210, 214, 224), dark = rgb(18, 18, 20), text = rgb(232, 235, 242), elevated = rgb(35, 35, 39) },
}

local C = {}

local function setTheme(index)
    index = math.clamp(math.floor(index or 1), 1, #themes)
    local t = themes[index]
    C = {
        index = index,
        accent = t.accent,
        dark = t.dark,
        text = t.text,
        elevated = t.elevated,
        window = t.elevated,
        card = blend(t.dark, t.elevated, 118 / 255),
        input = blend(t.dark, t.elevated, 70 / 255),
        popup = t.elevated,
        child = blend(t.dark, t.elevated, 88 / 255),
        checkbox = blend(t.dark, t.elevated, 180 / 255),
        dim = blend(t.accent, t.dark, 145 / 255),
        muted = blend(t.accent, t.dark, 85 / 255),
        hoverCard = blend(t.accent, t.elevated, 30 / 255),
        selected = blend(t.accent, t.elevated, 42 / 255),
        hoverRow = blend(t.accent, t.elevated, 32 / 255),
    }
    return C
end

-- ============================================================================
-- persistent state
-- ============================================================================

local state = {
    open = false,
    page = 0, tab = 0,
    weapon = { [0] = 0, [1] = 0 },
    playerGroup = 0,
    searching = false, query = "", focusSearch = false,
    results = {},
    skin = -1, skinFilter = "",
    theme = 1,
    confirm = 0, confirmTimeout = 0,
    selectedConfig = "", configFilter = "", status = "",
    listening = "",
    target = nil, highlightUntil = 0, scrollTo = false,
    pillX = 0, pillPage = -1,
}

local values = {}
local downKeys = {}
local focusedBox = nil
local hoveredBind = nil
local hoveredCatalog = nil
local dragUpdate, dragFinish, dragActive = nil, nil, false

-- forward declarations
local Velocity = {}
local gui, hudLayer, window, content, body, windowStroke, windowScaleObj, hudScaleObj
local windowScale = 1
local bodyW, bodyH = BODY_W, BODY_H

local renderWindow, renderBody, renderPanels, renderSearch, renderCatalog, renderConfigs
local buildHud, updateHud, refreshAll, closePopup, openPopup, placePopup
local openBindPopup, openOptionsPopup, openNumberPopup, openColorPopup, openChoicePopup, openDetailsPopup
local updateScale, setOpen, clearBody, refreshSearchResults
local buildWidget, fieldHeight

local panelRegistry, popupRegistry = {}, {}
local animChecks, animHighlights = {}, {}
local animPill = nil
local widgetPositions = {}
local activePopup = nil

-- ============================================================================
-- layout (ported 1:1 from layout.inl)
-- ============================================================================

local pages = UI.pages
local pageGlyphs = UI.glyphs

local function check(label, initial, children, key, mode)
    return {
        kind = "check", label = label, initial = initial and 1 or 0,
        popup = children or {}, key = key, mode = mode or 0,
    }
end

local function number(label, lo, hi, default, fmt)
    return { kind = "number", label = label, initial = default, lo = lo, hi = hi, fmt = fmt }
end

local function choice(label, options, default)
    return { kind = "choice", label = label, options = options, initial = default or 0 }
end

local function multi(label, options, default)
    return { kind = "multi", label = label, options = options, initial = default or 0 }
end

local function picker(label)
    return { kind = "picker", label = label }
end

local function edit(label)
    return { kind = "edit", label = label }
end

local function sep()
    return { kind = "sep", label = "" }
end

local MATERIALS = {
    "liquid", "metallic", "matte", "flat", "bloom", "outlines", "glow", "electric", "distortion",
    "hologram", "pearl", "liquid (iz)", "matte (iz)", "flat (iz)", "bloom (iz)", "outlines (iz)",
    "glow (iz)", "distortion (iz)", "hologram (iz)",
}
local SOUND_TYPES = {
    "shop click", "home click", "bell", "killcard", "bullet casing", "coin pickup", "item drop",
    "popcan", "key press", "custom",
}

local function material()
    return choice("material", MATERIALS, 0)
end

local function barOptions()
    return {
        choice("position", { "left", "top", "bottom" }, 0),
        check("outline", false),
        check("gradient", false),
        check("show value", false),
        check("glow", true),
        picker("full color"),
        picker("low color"),
        picker("background"),
        picker("outline color"),
        picker("text color"),
        picker("glow color"),
        number("glow strength", 0.1, 1.0, 1, "%.2f"),
    }
end

local cards = UI.cards

-- ============================================================================
-- ids and value store
-- ============================================================================

local function fieldId(c, i)
    return c.name .. "/" .. tostring(i)
end

function fieldHeight(f)
    local k = f.kind
    if k == "sep" then return 1 end
    if k == "action" then return 24 end
    if k == "number" then return 30 end
    if k == "choice" or k == "multi" then return 38 end
    if k == "edit" then return 38 end
    return 16
end

local function newValue(initial, key, mode)
    return {
        n = initial or 0,
        key = key or "",
        mode = mode or 0,
        color = { 0.678, 0.753, 1, 1 },
        input = "",
    }
end

local function boundValue(f)
    local v = { key = "", mode = 0, color = { 0.678, 0.753, 1, 1 } }
    return setmetatable(v, {
        __index = function(_, k)
            if k == "n" and f.get then return f.get() end
            if k == "input" then return f.get and tostring(f.get()) or "" end
            return nil
        end,
        __newindex = function(t, k, value)
            if (k == "n" or k == "input") and f.set then f.set(value) else rawset(t, k, value) end
        end,
    })
end

local function initValue(f, id)
    local v = values[id]
    if not v and (f.get or f.kind == "action") then
        v = boundValue(f)
        values[id] = v
        return v
    end
    if not v then
        v = newValue(f.initial, f.key, f.mode)
        if id == "misc_hud/0/3" then
            v.color = { 15 / 255, 15 / 255, 25 / 255, 200 / 255 }
        end
        values[id] = v
    end
    if f.lo and f.hi and not f.get then
        v.n = math.clamp(v.n, f.lo, f.hi)
    end
    return v
end

local function rawNumber(id, fallback)
    local v = values[id]
    if not v then return fallback or 0 end
    return v.n
end

local function keyDownNow(key)
    if not key or key == "" then return false end
    if key == "alt" then
        return UserInputService:IsKeyDown(Enum.KeyCode.LeftAlt) or UserInputService:IsKeyDown(Enum.KeyCode.RightAlt)
    end
    return downKeys[key] == true
end

local function acceptKeys()
    return focusedBox == nil and state.listening == "" and activePopup == nil
end

local function checked(v)
    if v.key and v.key ~= "" and (v.mode or 0) ~= 0 and acceptKeys() and keyDownNow(v.key) then
        return v.mode == 1
    end
    return v.n ~= 0
end

local function valueOf(id, fallback)
    local v = values[id]
    if not v then return fallback end
    if v.key and v.key ~= "" then
        return checked(v) and 1 or 0
    end
    return v.n
end

local function colorOf(id)
    local v = values[id]
    if not v then
        if id == "misc_hud/0/3" then return Color3.fromRGB(15, 15, 25) end
        return rgb(173, 192, 255)
    end
    local c = v.color
    return Color3.new(c[1], c[2], c[3])
end

local function colorAlphaOf(id, fallback)
    local v = values[id]
    if not v then return fallback or 1 end
    return v.color[4] or 1
end

local function isHighlight(id)
    if not state.target or state.target == "" then return false end
    if now() >= state.highlightUntil then return false end
    if id == state.target then return true end
    return string.sub(id, 1, #state.target + 1) == state.target .. "@"
end

local function emitChange(id)
    local cb = Velocity.onChange
    if type(cb) == "function" then
        pcall(cb, id, valueOf(id))
    end
end

-- ============================================================================
-- drag plumbing + binding plumbing
-- ============================================================================

local function beginDrag(onUpdate, onFinish)
    dragUpdate, dragFinish, dragActive = onUpdate, onFinish, true
end

local function pointerX(input)
    if input and input.UserInputType == Enum.UserInputType.Touch then
        return input.Position.X
    end
    return UserInputService:GetMouseLocation().X
end

local sideMouse4 = nil
local sideMouse5 = nil
do
    local ok4, v4 = pcall(function() return Enum.UserInputType.MouseButton4 end)
    if ok4 then sideMouse4 = v4 end
    local ok5, v5 = pcall(function() return Enum.UserInputType.MouseButton5 end)
    if ok5 then sideMouse5 = v5 end
end

local function keyFromInput(input)
    local ut = input.UserInputType
    if ut == Enum.UserInputType.Keyboard then
        local kc = input.KeyCode
        if kc == Enum.KeyCode.Unknown then return nil end
        local n = kc.Name
        if n == "Space" then return "space" end
        if n == "LeftAlt" or n == "RightAlt" then return "alt" end
        return n
    elseif ut == Enum.UserInputType.MouseButton3 then
        return "m3"
    elseif sideMouse4 and ut == sideMouse4 then
        return "m4"
    elseif sideMouse5 and ut == sideMouse5 then
        return "m5"
    end
    return nil
end

local function keyDisplay(key)
    if key == nil or key == "" then return "none" end
    return tostring(key)
end

-- ============================================================================
-- popup manager
-- ============================================================================

function closePopup()
    if not activePopup then return end
    local p = activePopup
    activePopup = nil
    state.listening = ""
    if p.onClose then pcall(p.onClose) end
    if p.frame then p.frame:Destroy() end
    if p.blocker then p.blocker:Destroy() end
    popupRegistry = {}
end

function placePopup(popupFrame, anchor, width, height)
    local scale = windowScale > 0 and windowScale or 1
    local ax, ay = anchor.AbsolutePosition.X, anchor.AbsolutePosition.Y
    local ah = anchor.AbsoluteSize.Y
    local wx, wy = window.AbsolutePosition.X, window.AbsolutePosition.Y
    local lx = (ax - wx) / scale
    local ly = (ay - wy) / scale
    local lah = ah / scale
    local px = math.clamp(lx, 4, W - width - 4)
    local py = ly + lah + 4
    if py + height > H - 4 then
        py = ly - height - 4
    end
    py = math.clamp(py, 4, math.max(4, H - height - 4))
    popupFrame.Size = UDim2.fromOffset(width, height)
    popupFrame.Position = UDim2.fromOffset(math.floor(px), math.floor(py))
end

function openPopup(anchor, width, height, build, opts)
    closePopup()
    opts = opts or {}
    local blocker = button(window, 0, 0, W, H)
    blocker.ZIndex = 90
    blocker.Activated:Connect(function() closePopup() end)
    local popupFrame = rect(window, 0, 0, width, height, C.popup, 0, 8)
    popupFrame.ZIndex = 91
    -- transparent sink so clicks on popup padding do not reach the blocker
    local catcher = button(popupFrame, 0, 0, width, height)
    catcher.ZIndex = 0
    local st = Instance.new("UIStroke")
    st.Color = C.accent
    st.Transparency = 0.8
    st.Thickness = 1
    st.Parent = popupFrame
    local popup = {
        frame = popupFrame, blocker = blocker, anchor = anchor,
        width = width, height = height, id = opts.id, onClose = opts.onClose,
    }
    activePopup = popup
    placePopup(popupFrame, anchor, width, height)
    if build then build(popupFrame, function() closePopup() end, popup) end
    return popup
end

function refreshAll()
    for _, fn in ipairs(panelRegistry) do pcall(fn) end
    for _, fn in ipairs(popupRegistry) do pcall(fn) end
end

-- ============================================================================
-- popups: bind, number edit, choice list, color picker, check options
-- ============================================================================

local BIND_W, BIND_H = 190, 90

function openBindPopup(v, anchor, id)
    state.listening = ""
    openPopup(anchor, BIND_W, BIND_H, function(frame, close, popup)
        local function render()
            for _, ch in ipairs(frame:GetChildren()) do ch:Destroy() end
            local pad = 8
            local y = pad
            if state.listening == id then
                textLabel(frame, "press a key / esc to clear", pad, y, BIND_W - 16, 24, C.dim, 12)
                y = y + 28
            else
                local b = button(frame, pad, y, 140, 24)
                b.BackgroundColor3 = C.card
                b.BackgroundTransparency = 0
                corner(b, 5)
                textLabel(b, keyDisplay(v.key), 0, 0, 140, 24, C.text, TEXT, Enum.TextXAlignment.Center)
                b.Activated:Connect(function()
                    state.listening = id
                    render()
                end)
                y = y + 28
            end
            local modes = { "toggle" }
            for i = 1, 1 do
                local sel = (v.mode or 0) == i - 1
                local b = button(frame, pad, y, BIND_W - 16, 22)
                if sel then
                    b.BackgroundColor3 = C.accent
                    b.BackgroundTransparency = A(42)
                    corner(b, 4)
                end
                textLabel(b, modes[i], 8, 0, BIND_W - 32, 22, sel and C.accent or C.text, TEXT)
                b.Activated:Connect(function()
                    v.mode = i - 1
                    refreshAll()
                    render()
                    emitChange(id)
                end)
                y = y + 22
            end
            local clr = button(frame, pad, y, BIND_W - 16, 22)
            textLabel(clr, "clear", 8, 0, BIND_W - 32, 22, C.text, TEXT)
            clr.Activated:Connect(function()
                v.key = ""
                state.listening = ""
                refreshAll()
                render()
                emitChange(id)
            end)
        end
        render()
        popup.render = render
    end, { id = id })
end

function openNumberPopup(f, id, v, anchor, integer, onChange)
    local boxRef
    local applyRef = nil
    openPopup(anchor, 150, 44, function(frame, close)
        local box = Instance.new("TextBox")
        box.BackgroundColor3 = C.input
        box.BorderSizePixel = 0
        box.Position = UDim2.fromOffset(10, 8)
        box.Size = UDim2.fromOffset(130, 28)
        box.Font = FONT
        box.TextSize = TEXT
        box.TextColor3 = C.text
        box.ClearTextOnFocus = false
        box.Text = integer and tostring(math.floor(v.n + 0.5)) or string.format("%.3f", v.n)
        box.ZIndex = 3
        box.Parent = frame
        corner(box, 5)
        boxRef = box
        local done = false
        local function apply()
            if done then return end
            done = true
            local n = tonumber(box.Text)
            if n ~= nil and n == n and n ~= math.huge and n ~= -math.huge then
                if integer then n = math.floor(n + 0.5) end
                v.n = math.clamp(n, f.lo, f.hi)
            end
            if onChange then onChange() end
            emitChange(id)
        end
        applyRef = apply
        box.FocusLost:Connect(function()
            apply()
            close()
        end)
        focusedBox = box
        task.defer(function()
            if box.Parent then
                box:CaptureFocus()
                box.CursorPosition = #box.Text + 1
            end
        end)
    end, {
        id = id,
        onClose = function()
            if applyRef then applyRef() end
            if boxRef and focusedBox == boxRef then focusedBox = nil end
        end,
    })
end

function openChoicePopup(f, id, v, anchor, isMulti, onChange, onChanged)
    local n = #f.options
    local rowH = 22
    local contentH = n * rowH + 8
    local height = math.min(contentH, 224)
    openPopup(anchor, 220, height, function(frame, close)
        local scroll = Instance.new("ScrollingFrame")
        scroll.BackgroundTransparency = 1
        scroll.BorderSizePixel = 0
        scroll.Size = UDim2.fromScale(1, 1)
        scroll.CanvasSize = UDim2.fromOffset(0, contentH)
        scroll.ScrollBarThickness = 3
        scroll.ScrollBarImageColor3 = C.accent
        scroll.ScrollBarImageTransparency = 0.55
        scroll.ScrollingDirection = Enum.ScrollingDirection.Y
        scroll.Active = true
        scroll.ZIndex = 2
        scroll.Parent = frame
        local items = {}
        local function isSelected(i)
            if isMulti then
                return bit32.band(math.floor(v.n), bit32.lshift(1, i - 1)) ~= 0
            end
            return math.floor(v.n) == (i - 1)
        end
        local function paint()
            for i, it in ipairs(items) do
                local sel = isSelected(i)
                it.bg.BackgroundTransparency = sel and A(42) or 1
                it.lbl.TextColor3 = sel and C.accent or C.text
            end
        end
        for i, opt in ipairs(f.options) do
            local b = button(scroll, 4, 4 + (i - 1) * rowH, 208, rowH)
            local bg = rect(b, 0, 0, 208, rowH, C.accent, 1, 4)
            local l = textLabel(b, opt, 8, 0, 192, rowH, C.text, TEXT)
            items[i] = { bg = bg, lbl = l }
            b.Activated:Connect(function()
                if isMulti then
                    v.n = bit32.bxor(math.floor(v.n), bit32.lshift(1, i - 1))
                else
                    v.n = i - 1
                end
                if onChange then onChange() end
                emitChange(id)
                refreshAll()
                if isMulti then
                    paint()
                else
                    close()
                end
                if onChanged then onChanged() end
            end)
        end
        paint()
    end, { id = id })
end

function openColorPopup(v, anchor, id, onChange)
    local WIDTH, HEIGHT = 220, 208
    local sqW, sqH = 200, 120
    local c = v.color
    local h, s, val = Color3.toHSV(Color3.new(c[1], c[2], c[3]))
    local a = math.clamp(c[4] or 1, 0, 1)
    openPopup(anchor, WIDTH, HEIGHT, function(frame, close)
        local base = rect(frame, 10, 10, sqW, sqH, Color3.fromHSV(h, 1, 1), 0, 4)
        local white = rect(base, 0, 0, sqW, sqH, Color3.new(1, 1, 1), 0, 4)
        local gw = Instance.new("UIGradient")
        gw.Rotation = 0
        gw.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0),
            NumberSequenceKeypoint.new(1, 1),
        })
        gw.Parent = white
        local black = rect(base, 0, 0, sqW, sqH, Color3.new(0, 0, 0), 0, 4)
        local gb = Instance.new("UIGradient")
        gb.Rotation = 90
        gb.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(1, 0),
        })
        gb.Parent = black
        local cursor = Instance.new("Frame")
        cursor.AnchorPoint = Vector2.new(0.5, 0.5)
        cursor.Size = UDim2.fromOffset(10, 10)
        cursor.BackgroundTransparency = 1
        cursor.BorderSizePixel = 0
        cursor.ZIndex = 5
        cursor.Parent = base
        local cs = Instance.new("UIStroke")
        cs.Color = Color3.new(1, 1, 1)
        cs.Thickness = 2
        cs.Parent = cursor
        local cc = Instance.new("UICorner")
        cc.CornerRadius = UDim.new(1, 0)
        cc.Parent = cursor
        local hitSq = button(base, 0, 0, sqW, sqH)
        hitSq.ZIndex = 6

        local hueBar = rect(frame, 10, 140, 200, 14, Color3.new(1, 1, 1), 0, 3)
        local gh = Instance.new("UIGradient")
        gh.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0 / 6, Color3.fromHSV(0 / 6, 1, 1)),
            ColorSequenceKeypoint.new(1 / 6, Color3.fromHSV(1 / 6, 1, 1)),
            ColorSequenceKeypoint.new(2 / 6, Color3.fromHSV(2 / 6, 1, 1)),
            ColorSequenceKeypoint.new(3 / 6, Color3.fromHSV(3 / 6, 1, 1)),
            ColorSequenceKeypoint.new(4 / 6, Color3.fromHSV(4 / 6, 1, 1)),
            ColorSequenceKeypoint.new(5 / 6, Color3.fromHSV(5 / 6, 1, 1)),
            ColorSequenceKeypoint.new(6 / 6, Color3.fromHSV(0 / 6, 1, 1)),
        })
        gh.Parent = hueBar
        local hueMark = rect(frame, 8, 140, 4, 14, Color3.new(1, 1, 1), 0, 2)
        hueMark.ZIndex = 5
        local hitHue = button(frame, 10, 140, 200, 14)
        hitHue.ZIndex = 6

        local alphaBg = rect(frame, 10, 164, 200, 14, C.card, 0, 3)
        local alphaBar = rect(alphaBg, 0, 0, 200, 14, Color3.new(1, 1, 1), 0, 3)
        local ga = Instance.new("UIGradient")
        ga.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0),
            NumberSequenceKeypoint.new(1, 1),
        })
        ga.Parent = alphaBar
        local alphaMark = rect(frame, 8, 164, 4, 14, Color3.new(1, 1, 1), 0, 2)
        alphaMark.ZIndex = 5
        local hitAlpha = button(frame, 10, 164, 200, 14)
        hitAlpha.ZIndex = 6

        local info = textLabel(frame, "", 10, 184, 200, 16, C.text, 12, Enum.TextXAlignment.Left)
        info.ZIndex = 3

        local function sync()
            local col = Color3.fromHSV(h, s, val)
            base.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
            cursor.Position = UDim2.fromOffset(s * sqW, (1 - val) * sqH)
            hueMark.Position = UDim2.fromOffset(10 + h * 200 - 2, 140)
            alphaBar.BackgroundColor3 = col
            alphaMark.Position = UDim2.fromOffset(10 + a * 200 - 2, 164)
            v.color[1], v.color[2], v.color[3], v.color[4] = col.R, col.G, col.B, a
            info.Text = string.format(
                "%d  %d  %d  %d",
                math.floor(col.R * 255 + 0.5),
                math.floor(col.G * 255 + 0.5),
                math.floor(col.B * 255 + 0.5),
                math.floor(a * 255 + 0.5)
            )
            if onChange then onChange() end
            emitChange(id)
        end

        hitSq.InputBegan:Connect(function(input)
            local ut = input.UserInputType
            if ut ~= Enum.UserInputType.MouseButton1 and ut ~= Enum.UserInputType.Touch then return end
            local s0, v0, ax, ay = s, val, 0, 0
            beginDrag(function(inp)
                local d = inp.Delta
                ax = ax + (d and d.X or 0)
                ay = ay + (d and d.Y or 0)
                s = math.clamp(s0 + ax / sqW, 0, 1)
                val = math.clamp(v0 - ay / sqH, 0, 1)
                sync()
            end)
        end)
        hitHue.InputBegan:Connect(function(input)
            local ut = input.UserInputType
            if ut ~= Enum.UserInputType.MouseButton1 and ut ~= Enum.UserInputType.Touch then return end
            local h0, ax = h, 0
            beginDrag(function(inp)
                local d = inp.Delta
                ax = ax + (d and d.X or 0)
                h = (h0 + ax / 200) % 1
                if h < 0 then h = h + 1 end
                sync()
            end)
        end)
        hitAlpha.InputBegan:Connect(function(input)
            local ut = input.UserInputType
            if ut ~= Enum.UserInputType.MouseButton1 and ut ~= Enum.UserInputType.Touch then return end
            local a0, ax = a, 0
            beginDrag(function(inp)
                local d = inp.Delta
                ax = ax + (d and d.X or 0)
                a = math.clamp(a0 + ax / 200, 0, 1)
                sync()
            end)
        end)
        sync()
    end, { id = id })
end

function openOptionsPopup(f, id, anchorRow, group, labelText, onClose)
    local popupRef
    local function childVisible(child, k0)
        if labelText == "projectile esp" and k0 >= 4 then return false end
        if labelText == "inferno esp" and k0 < 4 then return false end
        if child.label == "file" and rawNumber(id .. "/0", 0) ~= 9 then return false end
        if labelText == "bullet impacts" then
            local t = rawNumber(id .. "/0", 0)
            if t == 1 and k0 >= 2 and k0 < 6 then return false end
            if t == 0 and k0 == 6 then return false end
            if k0 == 5 and rawNumber(id .. "/4", 0) == 0 then return false end
        end
        return true
    end
    local function visibleChildren()
        local list = {}
        for k, child in ipairs(f.popup) do
            local k0 = k - 1
            if childVisible(child, k0) then
                list[#list + 1] = { field = child, id = id .. "/" .. k0 }
            end
        end
        return list
    end
    local function rebuild()
        local p = activePopup
        if not p or p ~= popupRef then return end
        for _, ch in ipairs(p.frame:GetChildren()) do
            if ch:IsA("ScrollingFrame") then ch:Destroy() end
        end
        local list = visibleChildren()
        local total = 2 * 10 - 8
        for _, item in ipairs(list) do
            total = total + fieldHeight(item.field) + 8
        end
        local height = math.min(total, 395)
        placePopup(p.frame, anchorRow, 238, height)
        p.height = height
        local scroll = Instance.new("ScrollingFrame")
        scroll.BackgroundTransparency = 1
        scroll.BorderSizePixel = 0
        scroll.Size = UDim2.fromScale(1, 1)
        scroll.CanvasSize = UDim2.fromOffset(0, total)
        scroll.ScrollBarThickness = 3
        scroll.ScrollBarImageColor3 = C.accent
        scroll.ScrollBarImageTransparency = 0.55
        scroll.ScrollingDirection = Enum.ScrollingDirection.Y
        scroll.Active = true
        scroll.ZIndex = 2
        scroll.Parent = p.frame
        local registry = {}
        popupRegistry = registry
        local ctx = {
            group = group or 0,
            registry = registry,
        }
        ctx.onChanged = function()
            refreshAll()
            if activePopup == p then rebuild() end
        end
        local y = 10
        local w = 238 - 20 - 6
        for _, item in ipairs(list) do
            local h = buildWidget(scroll, item.field, item.id, 10, y, w, ctx)
            y = y + h + 8
        end
    end
    popupRef = openPopup(anchorRow, 238, 120, function(popupFrame, close, popup)
        popupRef = popup
        rebuild()
    end, { id = id, onClose = onClose })
end

-- ============================================================================
-- widgets
-- ============================================================================

local function fmtNumber(f, n)
    local integer = f.fmt:find("%%d") ~= nil
    local x = integer and math.floor(n + 0.5) or n
    local ok, s = pcall(string.format, f.fmt, x)
    if not ok then
        if integer then s = tostring(math.floor(x)) else s = string.format("%.2f", x) end
    end
    return s
end

local function widgetCheck(parent, f, id, x, y, w, ctx)
    local v = initValue(f, id)
    local reg = ctx.registry
    if ctx.scroll then widgetPositions[id] = { scroll = ctx.scroll, y = y } end
    local row = rect(parent, x, y, w, 16, C.dark, 1, 0)
    local hi = rect(row, -4, -3, w + 8, 22, C.accent, 1, 6)
    hi.ZIndex = 0
    local boxBase = rect(row, 0, 0, 16, 16, C.checkbox, 0, 4)
    boxBase.ZIndex = 1
    local boxFill = rect(row, 0, 0, 16, 16, C.accent, 0, 4)
    boxFill.BackgroundTransparency = 1
    boxFill.ZIndex = 2

    local displayLabel = f.label
    if ctx.group == 5 and displayLabel == "projectile esp" then displayLabel = "inferno esp" end
    if ctx.group == 5 and displayLabel == "landing indicator" then displayLabel = "indicator" end
    local tw = textWidth(displayLabel, TEXT)
    local lbl = textLabel(row, displayLabel, 24, 0, math.max(0, w - 24), 16, C.dim, TEXT)
    lbl.ZIndex = 2

    local hasPopup = f.popup and #f.popup > 0
    local hitW = math.min(w - (hasPopup and 24 or 0), tw + 24)
    local hit = button(row, 0, 0, math.max(1, hitW), 16)
    hit.ZIndex = 4

    local badge, badgeLbl = nil, nil
    local function updateBadge()
        local key = v.key or ""
        if key ~= "" then
            local kw = textWidth(key, TEXT) + 8
            if tw + kw + 50 < w then
                if not badge then
                    badge = Instance.new("TextButton")
                    badge.AutoButtonColor = false
                    badge.Text = ""
                    badge.BorderSizePixel = 0
                    badge.BackgroundColor3 = C.card
                    badge.BackgroundTransparency = 0
                    badge.Size = UDim2.fromOffset(kw, 16)
                    badge.Position = UDim2.fromOffset(24 + tw + 4, 0)
                    badge.ZIndex = 5
                    corner(badge, 4)
                    badge.Parent = row
                    badgeLbl = textLabel(badge, key, 0, 0, kw, 16, C.dim, TEXT, Enum.TextXAlignment.Center)
                    badgeLbl.ZIndex = 2
                    badge.Activated:Connect(function()
                        if activePopup and activePopup.id == id then
                            closePopup()
                            return
                        end
                        openBindPopup(v, badge, id)
                    end)
                end
                badge.Size = UDim2.fromOffset(kw, 16)
                badge.Visible = true
                badgeLbl.Text = key
            elseif badge then
                badge.Visible = false
            end
        elseif badge then
            badge.Visible = false
        end
    end

    hit.MouseEnter:Connect(function()
        hoveredBind = { v = v, anchor = row, id = id }
    end)
    hit.MouseLeave:Connect(function()
        if hoveredBind and hoveredBind.v == v then hoveredBind = nil end
    end)
    hit.Activated:Connect(function()
        v.n = (v.n ~= 0) and 0 or 1
        emitChange(id)
        refreshAll()
        if ctx.onChanged then ctx.onChanged() end
        if id == "legitbot_master/0" and state.page == 1 then
            renderWindow()
        end
    end)

    if hasPopup then
        local dots = button(row, w - 18, 0, 18, 16)
        dots.ZIndex = 5
        local dotParts = {}
        for j = 0, 2 do
            dotParts[#dotParts + 1] = circle(dots, 2 + j * 7, 8, 3.2, C.dim, 0, 2)
        end
        local dotsHover = false
        local function paintDots()
            local open = activePopup ~= nil and activePopup.id == id
            local col = (dotsHover or open) and C.accent or C.dim
            for _, d in ipairs(dotParts) do d.BackgroundColor3 = col end
        end
        dots.MouseEnter:Connect(function() dotsHover = true; paintDots() end)
        dots.MouseLeave:Connect(function() dotsHover = false; paintDots() end)
        dots.Activated:Connect(function()
            if activePopup and activePopup.id == id then
                closePopup()
                paintDots()
                return
            end
            openOptionsPopup(f, id, row, ctx.group or 0, displayLabel, paintDots)
            paintDots()
        end)
    end

    animChecks[#animChecks + 1] = {
        v = v, fill = boxFill, lbl = lbl, id = id,
        getHover = function()
            return hoveredBind ~= nil and hoveredBind.v == v
        end,
        t = checked(v) and 1 or 0,
    }
    animHighlights[#animHighlights + 1] = { id = id, hi = hi, maxA = 65 }
    updateBadge()
    reg[#reg + 1] = updateBadge
    return 16
end

local function widgetNumber(parent, f, id, x, y, w, ctx)
    local v = initValue(f, id)
    local reg = ctx.registry
    if ctx.scroll then widgetPositions[id] = { scroll = ctx.scroll, y = y } end
    local row = rect(parent, x, y, w, 30, C.dark, 1, 0)
    local hi = rect(row, -4, -3, w + 8, 22, C.accent, 1, 6)
    hi.ZIndex = 0
    local integer = f.fmt:find("%%d") ~= nil
    local lbl = textLabel(row, f.label, 0, 0, math.max(1, w - 70), 16, C.text, TEXT)
    lbl.ZIndex = 2
    local valLbl = textLabel(row, "", w - 90, 0, 90, 16, C.accent, TEXT, Enum.TextXAlignment.Right)
    valLbl.ZIndex = 2
    local valBtn = button(row, 0, 0, w, 16)
    valBtn.ZIndex = 4
    local track = rect(row, 0, 20, w, 7, C.card, 0, 4)
    track.ZIndex = 1
    local fill = rect(row, 0, 20, 4, 7, C.accent, 0, 4)
    fill.ZIndex = 1
    local slider = button(row, 0, 18, w, 12)
    slider.ZIndex = 4

    local function update()
        valLbl.Text = fmtNumber(f, v.n)
        local ratio = math.clamp((v.n - f.lo) / (f.hi - f.lo), 0, 1)
        fill.Size = UDim2.fromOffset(math.max(4, w * ratio), 7)
    end

    valBtn.MouseEnter:Connect(function() valLbl.TextColor3 = C.text end)
    valBtn.MouseLeave:Connect(function() valLbl.TextColor3 = C.accent end)
    valBtn.Activated:Connect(function()
        if activePopup and activePopup.id == id then
            closePopup()
            return
        end
        openNumberPopup(f, id, v, row, integer, update)
    end)

    local function setFromX(mx)
        local ratio = math.clamp((mx - slider.AbsolutePosition.X) / math.max(1, slider.AbsoluteSize.X), 0, 1)
        local nv = f.lo + ratio * (f.hi - f.lo)
        if integer then nv = math.floor(nv + 0.5) end
        v.n = math.clamp(nv, f.lo, f.hi)
        update()
        emitChange(id)
    end

    slider.InputBegan:Connect(function(input)
        local ut = input.UserInputType
        if ut == Enum.UserInputType.MouseButton1 or ut == Enum.UserInputType.Touch then
            setFromX(pointerX(input))
            beginDrag(function(inp) setFromX(pointerX(inp)) end)
        end
    end)

    update()
    reg[#reg + 1] = update
    animHighlights[#animHighlights + 1] = { id = id, hi = hi, maxA = 65 }
    return 30
end

local function widgetChoice(parent, f, id, x, y, w, ctx)
    local v = initValue(f, id)
    local reg = ctx.registry
    if ctx.scroll then widgetPositions[id] = { scroll = ctx.scroll, y = y } end
    local isMulti = f.kind == "multi"
    local row = rect(parent, x, y, w, 38, C.dark, 1, 0)
    local hi = rect(row, -4, -3, w + 8, 22, C.accent, 1, 6)
    hi.ZIndex = 0
    local lbl = textLabel(row, f.label, 0, 0, w, 16, C.text, TEXT)
    lbl.ZIndex = 2
    local combo = button(row, 0, 18, w, 20)
    combo.BackgroundColor3 = C.card
    combo.BackgroundTransparency = 0
    combo.ZIndex = 3
    corner(combo, 5)
    local prevLbl = textLabel(combo, "", 7, 0, math.max(1, w - 24), 20, C.text, TEXT)
    prevLbl.ZIndex = 2
    lineBox(combo, w - 15, 8, w - 12, 11, 1.5, C.dim, 0, 2)
    lineBox(combo, w - 12, 11, w - 9, 8, 1.5, C.dim, 0, 2)

    local function preview()
        if isMulti then
            local parts = {}
            for i, opt in ipairs(f.options) do
                if bit32.band(math.floor(v.n), bit32.lshift(1, i - 1)) ~= 0 then
                    parts[#parts + 1] = opt
                end
            end
            if #parts == 0 then return "none" end
            return table.concat(parts, ", ")
        end
        return f.options[math.floor(v.n) + 1] or ""
    end
    local function update()
        prevLbl.Text = preview()
    end
    combo.MouseEnter:Connect(function() combo.BackgroundColor3 = C.hoverCard end)
    combo.MouseLeave:Connect(function() combo.BackgroundColor3 = C.card end)
    combo.Activated:Connect(function()
        if activePopup and activePopup.id == id then
            closePopup()
            return
        end
        openChoicePopup(f, id, v, combo, isMulti, update, ctx.onChanged)
    end)
    update()
    reg[#reg + 1] = update
    animHighlights[#animHighlights + 1] = { id = id, hi = hi, maxA = 65 }
    return 38
end

local function widgetPicker(parent, f, id, x, y, w, ctx)
    local v = initValue(f, id)
    local reg = ctx.registry
    if ctx.scroll then widgetPositions[id] = { scroll = ctx.scroll, y = y } end
    local row = rect(parent, x, y, w, 16, C.dark, 1, 0)
    local hi = rect(row, -4, -3, w + 8, 22, C.accent, 1, 6)
    hi.ZIndex = 0
    local lbl = textLabel(row, f.label, 0, 0, math.max(1, w - 34), 16, C.text, TEXT)
    lbl.ZIndex = 2
    local sw = button(row, w - 30, 0, 26, 16)
    sw.BackgroundColor3 = Color3.new(v.color[1], v.color[2], v.color[3])
    sw.BackgroundTransparency = 1 - math.clamp(v.color[4], 0, 1)
    sw.ZIndex = 3
    corner(sw, 4)
    local st = Instance.new("UIStroke")
    st.Color = C.accent
    st.Thickness = 1
    st.Transparency = 0.75
    st.Parent = sw
    local function update()
        sw.BackgroundColor3 = Color3.new(v.color[1], v.color[2], v.color[3])
        sw.BackgroundTransparency = 1 - math.clamp(v.color[4], 0, 1)
    end
    sw.Activated:Connect(function()
        if activePopup and activePopup.id == id then
            closePopup()
            return
        end
        openColorPopup(v, sw, id, update)
    end)
    reg[#reg + 1] = update
    animHighlights[#animHighlights + 1] = { id = id, hi = hi, maxA = 65 }
    return 16
end

local function widgetEdit(parent, f, id, x, y, w, ctx)
    local v = initValue(f, id)
    local reg = ctx.registry
    if ctx.scroll then widgetPositions[id] = { scroll = ctx.scroll, y = y } end
    local row = rect(parent, x, y, w, 38, C.dark, 1, 0)
    local hi = rect(row, -4, -3, w + 8, 22, C.accent, 1, 6)
    hi.ZIndex = 0
    local lbl = textLabel(row, f.label, 0, 0, w, 16, C.text, TEXT)
    lbl.ZIndex = 2
    local box = Instance.new("TextBox")
    box.BackgroundColor3 = C.input
    box.BorderSizePixel = 0
    box.Position = UDim2.fromOffset(0, 18)
    box.Size = UDim2.fromOffset(w, 20)
    box.Font = FONT
    box.TextSize = TEXT
    box.TextColor3 = C.text
    box.PlaceholderColor3 = C.dim
    box.PlaceholderText = f.placeholder or ""
    box.Text = v.input or ""
    box.ClearTextOnFocus = false
    box.TextXAlignment = Enum.TextXAlignment.Left
    box.ClipsDescendants = true
    box.ZIndex = 3
    box.Parent = row
    corner(box, 5)
    local pad = Instance.new("UIPadding")
    pad.PaddingLeft = UDim.new(0, 6)
    pad.PaddingRight = UDim.new(0, 6)
    pad.Parent = box
    box:GetPropertyChangedSignal("Text"):Connect(function()
        if v.input ~= box.Text then
            v.input = box.Text
            emitChange(id)
        end
    end)
    box.Focused:Connect(function() focusedBox = box end)
    box.FocusLost:Connect(function()
        if focusedBox == box then focusedBox = nil end
        if f.commit then f.commit() end
    end)
    local function update()
        if focusedBox ~= box and box.Text ~= (v.input or "") then
            box.Text = v.input or ""
        end
    end
    reg[#reg + 1] = update
    animHighlights[#animHighlights + 1] = { id = id, hi = hi, maxA = 65 }
    return 38
end

local function widgetAction(parent, f, id, x, y, w, ctx)
    if ctx.scroll then widgetPositions[id] = { scroll = ctx.scroll, y = y } end
    local b = button(parent, x, y, w, 24)
    b.ZIndex = 4
    b.BackgroundColor3 = C.input
    b.BackgroundTransparency = f.run and 0 or 1
    corner(b, 5)
    local l = textLabel(b, "", 7, 0, w - 14, 24, f.run and C.text or C.dim, 12)
    l.ZIndex = 5
    local function update()
        l.Text = f.text()
    end
    if f.run then
        b.Activated:Connect(function()
            f.run()
            refreshAll()
        end)
    end
    update()
    ctx.registry[#ctx.registry + 1] = update
    return 24
end

function buildWidget(parent, f, id, x, y, w, ctx)
    local kind = f.kind
    if kind == "action" then return widgetAction(parent, f, id, x, y, w, ctx) end
    if kind == "sep" then
        local line = rect(parent, x, y, w, 1, C.accent, A(40))
        line.ZIndex = 1
        return 1
    elseif kind == "check" then
        return widgetCheck(parent, f, id, x, y, w, ctx)
    elseif kind == "number" then
        return widgetNumber(parent, f, id, x, y, w, ctx)
    elseif kind == "choice" or kind == "multi" then
        return widgetChoice(parent, f, id, x, y, w, ctx)
    elseif kind == "picker" then
        return widgetPicker(parent, f, id, x, y, w, ctx)
    end
    return widgetEdit(parent, f, id, x, y, w, ctx)
end

-- ============================================================================
-- panels page
-- ============================================================================

function clearBody()
    if not body then return end
    for _, ch in ipairs(body:GetChildren()) do ch:Destroy() end
    panelRegistry = {}
    animChecks = {}
    animHighlights = {}
    widgetPositions = {}
end

function renderPanels()
    local w = (bodyW - GAP) / 2
    widgetPositions = {}
    for col = 0, 1 do
        local scroll = Instance.new("ScrollingFrame")
        scroll.BackgroundTransparency = 1
        scroll.BorderSizePixel = 0
        scroll.Position = UDim2.fromOffset(col * (w + GAP), 0)
        scroll.Size = UDim2.fromOffset(w, bodyH)
        scroll.ScrollBarThickness = 3
        scroll.ScrollBarImageColor3 = C.accent
        scroll.ScrollBarImageTransparency = 0.55
        scroll.ScrollingDirection = Enum.ScrollingDirection.Y
        scroll.Active = true
        scroll.ZIndex = 2
        scroll.Parent = body
        local y = 0
        for _, c in ipairs(cards) do
            if c.page == state.page and c.column == col then
                local h = 34
                for _, f in ipairs(c.fields) do h = h + fieldHeight(f) + 8 end
                local card = rect(scroll, 0, y, w, h, C.card, 0, 10)
                textLabel(card, c.title, 10, 7, w - 20, 16, C.accent, 12, Enum.TextXAlignment.Left, FONT_BOLD)
                local ctx = { registry = panelRegistry, group = 0 }
                local wy = 31
                for i, f in ipairs(c.fields) do
                    local id = fieldId(c, i - 1)
                    widgetPositions[id] = { scroll = scroll, y = y + wy }
                    wy = wy + buildWidget(card, f, id, 10, wy, w - 20, ctx) + 8
                end
                y = y + h + GAP
            end
        end
        scroll.CanvasSize = UDim2.fromOffset(0, y)
    end
    if state.scrollTo and state.target then
        local pos = widgetPositions[state.target]
        if pos and pos.scroll.Parent then
            pos.scroll.CanvasPosition = Vector2.new(0, math.max(0, pos.y - bodyH * 0.45))
        end
        state.scrollTo = false
    end
end

-- ============================================================================
-- search
-- ============================================================================

local function collectResults(query)
    local q = string.lower(query or "")
    local res = {}
    for _, card in ipairs(cards) do
        local tabs = pages[card.page + 1].tabs
        for t = 0, #tabs - 1 do
            if bit32.band(card.mask, bit32.lshift(1, t)) ~= 0 then
                local category = pages[card.page + 1].name .. " / " .. tabs[t + 1]
                for i, f in ipairs(card.fields) do
                    if f.kind ~= "sep" and not (card.name == "player_chams" and t == 1 and (i - 1) >= 8) then
                        local label = f.label
                        local hay = string.lower(category .. " " .. label)
                        local matched = q == "" or string.find(hay, q, 1, true) ~= nil
                        local subLabel = nil
                        if not matched and f.popup and #f.popup > 0 then
                            for _, child in ipairs(f.popup) do
                                if string.find(string.lower(child.label), q, 1, true) ~= nil then
                                    matched = true
                                    subLabel = child.label
                                    break
                                end
                            end
                        end
                        if matched then
                            res[#res + 1] = {
                                card = card, page = card.page, tab = t,
                                index = i - 1, label = label, sub = subLabel, category = category,
                            }
                        end
                    end
                end
            end
        end
    end
    return res
end

local function selectResult(r)
    state.searching = false
    state.query = ""
    state.focusSearch = false
    state.page = r.page
    state.tab = r.tab
    if r.page < 2 then state.weapon[r.page] = r.tab end
    if r.page == 2 then state.playerGroup = r.tab end
    state.skin = -1
    state.skinFilter = ""
    if r.page == 1 and r.card.name ~= "legitbot_master" then
        if not values["legitbot_master/0"] then
            values["legitbot_master/0"] = newValue(1, "", 0)
        else
            values["legitbot_master/0"].n = 1
        end
    end
    state.target = r.card.name .. "/" .. tostring(r.index)
    state.highlightUntil = now() + 1.4
    state.scrollTo = true
    renderWindow()
end

function renderSearch()
    local results = collectResults(state.query)
    state.results = results
    local scroll = Instance.new("ScrollingFrame")
    scroll.BackgroundColor3 = C.card
    scroll.BorderSizePixel = 0
    scroll.Position = UDim2.fromOffset(0, 0)
    scroll.Size = UDim2.fromOffset(bodyW, bodyH)
    scroll.ScrollBarThickness = 3
    scroll.ScrollBarImageColor3 = C.accent
    scroll.ScrollBarImageTransparency = 0.55
    scroll.ScrollingDirection = Enum.ScrollingDirection.Y
    scroll.Active = true
    scroll.ZIndex = 2
    scroll.Parent = body
    corner(scroll, 10)
    if #results == 0 then
        textLabel(scroll, "no results", 10, 10, 200, 20, C.dim, TEXT)
        scroll.CanvasSize = UDim2.fromOffset(0, bodyH)
        return
    end
    local rowW = bodyW - 20 - 4
    local y = 10
    for _, r in ipairs(results) do
        local label = r.label
        if r.sub then label = label .. " / " .. r.sub end
        local b = button(scroll, 10, y, rowW, 44)
        local bg = rect(b, 0, 0, rowW, 44, C.hoverRow, 1, 8)
        textLabel(b, label, 8, 4, rowW - 16, 16, C.text, TEXT)
        textLabel(b, r.category, 8, 23, rowW - 16, 16, C.dim, TEXT)
        b.MouseEnter:Connect(function() bg.BackgroundTransparency = 0 end)
        b.MouseLeave:Connect(function() bg.BackgroundTransparency = 1 end)
        b.Activated:Connect(function() selectResult(r) end)
        y = y + 44 + 8
    end
    scroll.CanvasSize = UDim2.fromOffset(0, math.max(bodyH, y + 2))
end

function refreshSearchResults()
    if not state.searching then return end
    clearBody()
    renderSearch()
end

-- ============================================================================
-- skins catalog
-- ============================================================================

local catalogItems = {
    { "AK-47", "M4A4", "M4A1-S", "AWP", "Glock-18", "USP-S", "Desert Eagle", "P250", "P2000", "Five-SeveN",
      "Tec-9", "Dual Berettas", "CZ75-Auto", "R8 Revolver", "MAC-10", "MP9", "MP7", "MP5-SD", "UMP-45", "P90",
      "PP-Bizon", "FAMAS", "Galil AR", "AUG", "SG 553", "SSG 08", "SCAR-20", "G3SG1", "XM1014", "Nova", "MAG-7",
      "Sawed-Off", "M249", "Negev" },
    { "bayonet", "karambit", "butterfly", "flip", "gut", "huntsman", "falchion", "bowie", "m9 bayonet", "stiletto",
      "talon", "ursus", "skeleton", "kukri", "survival", "nomad", "paracord", "shadow daggers", "classic", "navaja" },
    { "sport", "specialist", "driver", "hand wraps", "moto", "bloodhound", "hydra", "broken fang" },
    { "counter-terrorists", "terrorists" },
}
local finishes = { "default", "slate", "aurora", "cobalt", "copper", "carbon", "jade", "ember", "tundra", "ocean", "orchid" }
local agents = { "default", "operator", "scout", "ranger", "veteran", "specialist" }
local paints = {
    rgb(150, 160, 180), rgb(103, 115, 135), rgb(136, 128, 245), rgb(96, 151, 248),
    rgb(226, 144, 99), rgb(112, 114, 124), rgb(81, 205, 172), rgb(241, 100, 92),
    rgb(202, 219, 232), rgb(64, 177, 226), rgb(211, 126, 230),
}

local function silhouette(parent, cx, cy, category, index, color)
    local function sb(x, y, w, h, r)
        return rect(parent, cx + x, cy + y, w, h, color, 0, r or 0)
    end
    local function sl(x1, y1, x2, y2, t)
        return lineBox(parent, cx + x1, cy + y1, cx + x2, cy + y2, t, color, 0)
    end
    if category == 0 then
        if index >= 4 and index <= 13 then
            sb(-21, -10, 43, 10, 2)
            sl(-11, -1, -17, 18, 10)
            sl(-5, 5, 4, 5, 2)
            sl(4, 5, 6, -2, 2)
        else
            sb(-20, -7, 43, 11, 2)
            sl(-16, -3, -39, 3, 9)
            sl(-11, 1, -17, 15, 7)
            sl(1, 2, 7, 17, 9)
            sl(19, -4, 40, -4, 4)
            if index == 3 or index >= 25 then
                sl(-15, -12, 8, -12, 5)
            end
        end
    elseif category == 1 then
        sl(-34, 13, -8, 3, 9)
        sl(-11, -2, -6, 9, 3)
        sl(-8, -1, 34, -16, 8)
        sl(-3, 8, 28, -11, 6)
    elseif category == 2 then
        sb(-13, -5, 28, 22, 7)
        sl(-11, 10, -22, -3, 8)
        for i = 0, 3 do
            sb(-13 + 7 * i, -18 + math.abs(i - 1) * 3, 6, 17, 3)
        end
    else
        circle(parent, cx, cy - 10, 20, color, 0)
        sb(-20, 3, 40, 15, 7)
    end
end

local function catalogValue(id, maxIndex)
    local v = values[id]
    if not v then
        v = newValue(0, "", 0)
        values[id] = v
    end
    v.n = math.clamp(math.floor(v.n + 0.5), 0, math.max(0, maxIndex))
    return v.n
end

local function fillCatalogGrid(grid)
    for _, ch in ipairs(grid:GetChildren()) do ch:Destroy() end
    hoveredCatalog = nil
    local tab = state.tab
    local viewingFinishes = state.skin >= 0
    local finishList = tab == 3 and agents or finishes
    local items = viewingFinishes and finishList or catalogItems[tab + 1]
    local filter = viewingFinishes and string.lower(state.skinFilter or "") or ""
    local w, h, gap = 116, 98, 8
    local top = viewingFinishes and 42 or 10
    local shown, row, col = 0, 0, 0
    local itemId = viewingFinishes and ("skin/" .. tab .. "/" .. tostring(state.skin)) or nil
    local equippedForItem = viewingFinishes and catalogValue(itemId, #finishList - 1) or nil
    if viewingFinishes and (tab == 1 or tab == 2) then
        for j = 1, #catalogItems[tab + 1] do
            catalogValue("skin/" .. tab .. "/" .. tostring(j - 1), #finishList - 1)
        end
    end
    for i, name in ipairs(items) do
        local item = i - 1
        if not viewingFinishes or filter == "" or string.find(string.lower(name), filter, 1, true) ~= nil then
            local x = 10 + col * (w + gap)
            local y = top + row * (h + gap)
            local id, paint, active
            if viewingFinishes then
                id = itemId
                paint = item
                active = (item == equippedForItem)
            else
                id = "skin/" .. tab .. "/" .. tostring(item)
                paint = catalogValue(id, #finishList - 1)
                active = paint ~= 0
            end
            local cardBtn = button(grid, x, y, w, h)
            cardBtn.ZIndex = 3
            local bg = rect(cardBtn, 0, 0, w, h, C.card, 0, 8)
            local pcol = paints[math.min(paint + 1, #paints)]
            local silIndex = viewingFinishes and state.skin or item
            silhouette(bg, w / 2, h * 0.36, tab, silIndex, pcol)
            rect(bg, 6, h * 0.68, w - 12, 2, active and C.accent or blend(pcol, C.card, 142 / 255), 0, 1)
            textLabel(bg, name, 2, math.floor(h * 0.70), w - 4, math.floor(h * 0.30),
                active and C.accent or C.text, 12, Enum.TextXAlignment.Center)
            cardBtn.MouseEnter:Connect(function()
                bg.BackgroundColor3 = C.hoverCard
                if not viewingFinishes and active then
                    hoveredCatalog = { item = item, id = id, btn = cardBtn, tab = tab }
                end
            end)
            cardBtn.MouseLeave:Connect(function()
                bg.BackgroundColor3 = C.card
                if hoveredCatalog and hoveredCatalog.btn == cardBtn then hoveredCatalog = nil end
            end)
            cardBtn.Activated:Connect(function()
                if viewingFinishes then
                    if tab == 1 or tab == 2 then
                        for j = 1, #catalogItems[tab + 1] do
                            local otherId = "skin/" .. tab .. "/" .. tostring(j - 1)
                            catalogValue(otherId, #finishList - 1)
                            values[otherId].n = 0
                        end
                    end
                    values[itemId].n = item
                    state.skin = -1
                    state.skinFilter = ""
                    emitChange(itemId)
                    renderBody()
                else
                    state.skin = item
                    state.skinFilter = ""
                    renderBody()
                end
            end)
            if not viewingFinishes and active then
                local more = button(cardBtn, w - 20, 3, 17, 16)
                more.ZIndex = 6
                for j = 0, 2 do
                    circle(more, 2.5 + j * 5.5, 8, 2.6, C.dim, 0, 2)
                end
                more.Activated:Connect(function()
                    openDetailsPopup(tab, item, id, cardBtn, paint)
                end)
            end
            shown = shown + 1
            col = col + 1
            if col >= 5 then
                col = 0
                row = row + 1
            end
        end
    end
    if shown == 0 then
        textLabel(grid, "no results", 10, top, 200, 20, C.dim, TEXT)
    end
    local rows = math.ceil(shown / 5)
    local total = top + rows * (h + gap) - gap + 10
    grid.CanvasSize = UDim2.fromOffset(0, math.max(bodyH, total))
    grid.CanvasPosition = Vector2.new(0, 0)
end

function renderCatalog()
    local viewingFinishes = state.skin >= 0
    local grid = Instance.new("ScrollingFrame")
    grid.BackgroundColor3 = C.card
    grid.BorderSizePixel = 0
    grid.Position = UDim2.fromOffset(0, 0)
    grid.Size = UDim2.fromOffset(bodyW, bodyH)
    grid.ScrollBarThickness = 3
    grid.ScrollBarImageColor3 = C.accent
    grid.ScrollBarImageTransparency = 0.55
    grid.ScrollingDirection = Enum.ScrollingDirection.Y
    grid.Active = true
    grid.ZIndex = 2
    grid.Parent = body
    corner(grid, 10)
    if viewingFinishes then
        local back = button(body, 10, 10, 72, 24)
        back.BackgroundColor3 = C.input
        back.BackgroundTransparency = 0
        back.ZIndex = 6
        corner(back, 5)
        textLabel(back, "< back", 0, 0, 72, 24, C.text, TEXT, Enum.TextXAlignment.Center)
        back.MouseEnter:Connect(function() back.BackgroundColor3 = C.hoverCard end)
        back.MouseLeave:Connect(function() back.BackgroundColor3 = C.input end)
        back.Activated:Connect(function()
            state.skin = -1
            state.skinFilter = ""
            renderBody()
        end)
        local filterBox = Instance.new("TextBox")
        filterBox.BackgroundColor3 = C.input
        filterBox.BorderSizePixel = 0
        filterBox.Position = UDim2.fromOffset(90, 10)
        filterBox.Size = UDim2.fromOffset(bodyW - 20 - 72 - 8, 24)
        filterBox.Font = FONT
        filterBox.TextSize = TEXT
        filterBox.TextColor3 = C.text
        filterBox.PlaceholderColor3 = C.dim
        filterBox.PlaceholderText = "search..."
        filterBox.Text = state.skinFilter or ""
        filterBox.ClearTextOnFocus = false
        filterBox.ZIndex = 6
        filterBox.Parent = body
        corner(filterBox, 5)
        local fbPad = Instance.new("UIPadding")
        fbPad.PaddingLeft = UDim.new(0, 8)
        fbPad.PaddingRight = UDim.new(0, 8)
        fbPad.Parent = filterBox
        filterBox.Focused:Connect(function() focusedBox = filterBox end)
        filterBox.FocusLost:Connect(function()
            if focusedBox == filterBox then focusedBox = nil end
        end)
        filterBox:GetPropertyChangedSignal("Text"):Connect(function()
            if state.skinFilter ~= filterBox.Text then
                state.skinFilter = filterBox.Text
                fillCatalogGrid(grid)
            end
        end)
    end
    fillCatalogGrid(grid)
end

function openDetailsPopup(tab, item, itemId, anchor, equipped)
    local finishList = tab == 3 and agents or finishes
    local title = finishList[math.clamp(equipped or 0, 0, #finishList - 1) + 1] or "?"
    local fields = {}
    if tab ~= 3 then
        fields[#fields + 1] = { field = check("stattrak", false), id = itemId .. "/track" }
        fields[#fields + 1] = { field = number("wear", 0, 1, 0.05, "%.3f"), id = itemId .. "/wear" }
        fields[#fields + 1] = { field = number("seed", 0, 1000, 0, "%d"), id = itemId .. "/seed" }
    end
    local pad, titleH = 10, 16
    local total = pad + titleH + 8
    for _, it in ipairs(fields) do
        total = total + fieldHeight(it.field) + 8
    end
    total = total + 22 + pad
    local WIDTH = 220
    openPopup(anchor, WIDTH, total, function(frame, close)
        textLabel(frame, title, pad, pad, WIDTH - pad * 2, titleH, C.text, TEXT)
        local y = pad + titleH + 8
        local reg = {}
        popupRegistry = reg
        local ctx = { registry = reg, group = 0 }
        for _, it in ipairs(fields) do
            local h = buildWidget(frame, it.field, it.id, pad, y, WIDTH - pad * 2, ctx)
            y = y + h + 8
        end
        local remove = button(frame, pad, y, WIDTH - pad * 2, 22)
        remove.ZIndex = 4
        textLabel(remove, "remove", 4, 0, WIDTH - 2 * pad - 8, 22, C.text, TEXT)
        remove.MouseEnter:Connect(function()
            remove.BackgroundColor3 = C.hoverRow
            remove.BackgroundTransparency = 0
        end)
        remove.MouseLeave:Connect(function()
            remove.BackgroundTransparency = 1
        end)
        remove.Activated:Connect(function()
            values[itemId].n = 0
            emitChange(itemId)
            closePopup()
            if body and body.Parent then
                clearBody()
                renderBody()
            end
        end)
    end, { id = itemId .. "/details" })
end

-- ============================================================================
-- configs (profiles in the executor workspace file)
-- ============================================================================

local PROFILE_FILE = "velocity-profiles.json"
local PROFILE_PREFIX = "velocity-ui-2 "
local profiles = {}

local function snapshotCurrent()
    local vals = {}
    for id, v in pairs(values) do
        vals[id] = {
            n = v.n,
            key = v.key or "",
            mode = v.mode or 0,
            color = { v.color[1], v.color[2], v.color[3], v.color[4] },
            input = v.input or "",
        }
    end
    return { theme = state.theme, values = vals }
end

local function applySnapshot(snap)
    local vals = {}
    if snap and type(snap.values) == "table" then
        for id, e in pairs(snap.values) do
            if type(id) == "string" and #id <= 100 and type(e) == "table" and type(e.n) == "number"
                and e.n == e.n and math.abs(e.n) <= 100000 then
                local col = e.color
                local okCol = type(col) == "table" and type(col[1]) == "number" and type(col[2]) == "number"
                    and type(col[3]) == "number" and type(col[4]) == "number"
                vals[id] = {
                    n = e.n,
                    key = type(e.key) == "string" and e.key or "",
                    mode = math.clamp(math.floor(tonumber(e.mode) or 0), 0, 2),
                    color = okCol
                        and { math.clamp(col[1], 0, 1), math.clamp(col[2], 0, 1), math.clamp(col[3], 0, 1), math.clamp(col[4], 0, 1) }
                        or { 0.678, 0.753, 1, 1 },
                    input = type(e.input) == "string" and string.sub(e.input, 1, 64) or "",
                }
            end
        end
    end
    values = vals
    state.theme = math.clamp(math.floor(tonumber(snap and snap.theme) or 1), 1, #themes)
    setTheme(state.theme)
end

local function encodeSnapshot(snap)
    local ok, data = pcall(HttpService.JSONEncode, HttpService, snap)
    return PROFILE_PREFIX .. (ok and type(data) == "string" and data or "{}")
end

local function decodeSnapshot(text)
    if type(text) ~= "string" or #text == 0 or #text > 1024 * 1024 then return nil end
    if string.sub(text, 1, #PROFILE_PREFIX) ~= PROFILE_PREFIX then return nil end
    local ok, t = pcall(HttpService.JSONDecode, HttpService, string.sub(text, #PROFILE_PREFIX + 1))
    if ok and type(t) == "table" and type(t.values) == "table" then
        return t
    end
    return nil
end

local function readProfiles()
    if type(executor.readfile) ~= "function" or type(executor.isfile) ~= "function" then return end
    local ok, exists = pcall(executor.isfile, PROFILE_FILE)
    if not ok or not exists then return end
    local ok2, data = pcall(executor.readfile, PROFILE_FILE)
    if not ok2 or type(data) ~= "string" or #data == 0 or #data > 1024 * 1024 then return end
    local ok3, decoded = pcall(HttpService.JSONDecode, HttpService, data)
    if ok3 and type(decoded) == "table" then
        for name, snap in pairs(decoded) do
            if type(name) == "string" and #name > 0 and #name <= 64 and type(snap) == "table" and type(snap.values) == "table" then
                profiles[name] = snap
            end
        end
    end
end

local function writeProfiles()
    if type(executor.writefile) ~= "function" then return false end
    local copy = {}
    for name, snap in pairs(profiles) do copy[name] = snap end
    local ok, data = pcall(HttpService.JSONEncode, HttpService, copy)
    if not ok or type(data) ~= "string" then return false end
    local ok2 = pcall(executor.writefile, PROFILE_FILE, data)
    return ok2
end

function renderConfigs()
    local panel = rect(body, 0, 0, bodyW, bodyH, C.card, 0, 10)
    panel.ZIndex = 2
    local listW = bodyW - 20 - 4
    local listY, listH = 40, 289
    local rowW = listW - 6
    local refresh

    local searchBox = Instance.new("TextBox")
    searchBox.BackgroundColor3 = C.input
    searchBox.BorderSizePixel = 0
    searchBox.Position = UDim2.fromOffset(10, 10)
    searchBox.Size = UDim2.fromOffset(bodyW - 20, 24)
    searchBox.Font = FONT
    searchBox.TextSize = TEXT
    searchBox.TextColor3 = C.text
    searchBox.PlaceholderColor3 = C.dim
    searchBox.PlaceholderText = "search configs..."
    searchBox.Text = state.configFilter or ""
    searchBox.ClearTextOnFocus = false
    searchBox.ZIndex = 3
    searchBox.Parent = panel
    corner(searchBox, 5)
    local spad = Instance.new("UIPadding")
    spad.PaddingLeft = UDim.new(0, 8)
    spad.PaddingRight = UDim.new(0, 8)
    spad.Parent = searchBox
    searchBox.Focused:Connect(function() focusedBox = searchBox end)
    searchBox.FocusLost:Connect(function()
        if focusedBox == searchBox then focusedBox = nil end
    end)
    searchBox:GetPropertyChangedSignal("Text"):Connect(function()
        if (state.configFilter or "") ~= searchBox.Text then
            state.configFilter = searchBox.Text
            state.selectedConfig = ""
            state.status = ""
            state.confirm = 0
            if refresh then refresh() end
        end
    end)

    local listScroll = Instance.new("ScrollingFrame")
    listScroll.BackgroundTransparency = 1
    listScroll.BorderSizePixel = 0
    listScroll.Position = UDim2.fromOffset(10, listY)
    listScroll.Size = UDim2.fromOffset(listW, listH)
    listScroll.ScrollBarThickness = 3
    listScroll.ScrollBarImageColor3 = C.accent
    listScroll.ScrollBarImageTransparency = 0.55
    listScroll.ScrollingDirection = Enum.ScrollingDirection.Y
    listScroll.Active = true
    listScroll.ZIndex = 3
    listScroll.Parent = panel

    local statusLbl = textLabel(panel, "", 10, 331, bodyW - 20, 16, C.dim, 12)
    statusLbl.ZIndex = 3

    local btnY = 353
    local btnW = math.floor((bodyW - 20 - 32) / 5)
    local btns = {}
    for i, key in ipairs({ "save", "reset", "delete", "import", "export" }) do
        local x = 10 + (i - 1) * (btnW + 8)
        local b = button(panel, x, btnY, btnW, 28)
        b.ZIndex = 4
        local bg = rect(b, 0, 0, btnW, 28, C.input, 0, 5)
        local lbl = textLabel(b, key, 0, 0, btnW, 28, C.text, TEXT, Enum.TextXAlignment.Center)
        lbl.ZIndex = 2
        local entry = { key = key, btn = b, bg = bg, label = lbl, disabled = false }
        btns[i] = entry
        b.MouseEnter:Connect(function()
            if not entry.disabled then bg.BackgroundColor3 = C.hoverCard end
        end)
        b.MouseLeave:Connect(function()
            bg.BackgroundColor3 = C.input
        end)
        b.Activated:Connect(function()
            if entry.disabled then return end
            local k = entry.key
            if k == "save" then
                local nm = state.selectedConfig ~= "" and state.selectedConfig or (state.configFilter or "")
                if nm:match("%S") == nil then return end
                profiles[nm] = snapshotCurrent()
                state.selectedConfig = nm
                state.status = writeProfiles() and "saved" or "could not write profiles"
                state.confirm = 0
                refresh()
            elseif k == "reset" then
                if state.confirm == 1 then
                    state.confirm = 0
                    applySnapshot({ theme = 1 })
                    state.status = "reset"
                    renderWindow()
                else
                    state.confirm = 1
                    state.confirmTimeout = now() + 3
                    refresh()
                    local stamp = state.confirmTimeout
                    task.delay(3.05, function()
                        if state.confirm ~= 0 and state.confirmTimeout == stamp and now() >= stamp - 0.1 then
                            state.confirm = 0
                            if gui and state.open and state.page == 6 and not state.searching
                                and focusedBox == nil and activePopup == nil and body and body.Parent then
                                clearBody()
                                renderConfigs()
                            end
                        end
                    end)
                end
            elseif k == "delete" then
                if state.selectedConfig == "" then return end
                if state.confirm == 2 then
                    profiles[state.selectedConfig] = nil
                    state.selectedConfig = ""
                    state.configFilter = ""
                    state.status = writeProfiles() and "deleted" or "could not write profiles"
                    state.confirm = 0
                    refresh()
                else
                    state.confirm = 2
                    state.confirmTimeout = now() + 3
                    refresh()
                    local stamp = state.confirmTimeout
                    task.delay(3.05, function()
                        if state.confirm ~= 0 and state.confirmTimeout == stamp and now() >= stamp - 0.1 then
                            state.confirm = 0
                            if gui and state.open and state.page == 6 and not state.searching
                                and focusedBox == nil and activePopup == nil and body and body.Parent then
                                clearBody()
                                renderConfigs()
                            end
                        end
                    end)
                end
            elseif k == "import" then
                local data = clipboardGet and clipboardGet() or nil
                local snap = decodeSnapshot(data)
                if snap then
                    applySnapshot(snap)
                    state.selectedConfig = ""
                    state.configFilter = ""
                    state.status = "imported / type a name to save"
                    state.confirm = 0
                    renderWindow()
                else
                    state.status = "invalid clipboard data"
                    state.confirm = 0
                    refresh()
                end
            elseif k == "export" then
                if clipboardSet then
                    local okc = pcall(clipboardSet, encodeSnapshot(snapshotCurrent()))
                    state.status = okc and "copied to clipboard" or "clipboard unavailable"
                else
                    state.status = "clipboard unavailable"
                end
                state.confirm = 0
                refresh()
            end
        end)
    end

    refresh = function()
        if searchBox.Text ~= (state.configFilter or "") then
            searchBox.Text = state.configFilter or ""
        end
        for _, ch in ipairs(listScroll:GetChildren()) do ch:Destroy() end
        local names = {}
        for name in pairs(profiles) do names[#names + 1] = name end
        table.sort(names)
        local filter = string.lower(state.configFilter or "")
        local y = 0
        local any = false
        for _, name in ipairs(names) do
            if filter == "" or string.find(string.lower(name), filter, 1, true) ~= nil then
                any = true
                local sel = state.selectedConfig == name
                local row = button(listScroll, 0, y, rowW, 28)
                row.ZIndex = 3
                local bg = rect(row, 0, 0, rowW, 28, sel and C.selected or C.hoverRow, sel and 0 or 1, 6)
                local l = textLabel(row, name, 8, 0, rowW - 16, 28, sel and C.accent or C.text, TEXT)
                l.ZIndex = 2
                row.MouseEnter:Connect(function()
                    if not sel then bg.BackgroundTransparency = 0 end
                end)
                row.MouseLeave:Connect(function()
                    if not sel then bg.BackgroundTransparency = 1 end
                end)
                row.Activated:Connect(function()
                    local snap = profiles[name]
                    if not snap then return end
                    applySnapshot(snap)
                    state.selectedConfig = name
                    state.status = "loaded"
                    state.confirm = 0
                    renderWindow()
                end)
                y = y + 28 + 8
            end
        end
        if not any then
            textLabel(listScroll, "no configs found", 0, 0, rowW, 20, C.dim, TEXT)
        end
        listScroll.CanvasSize = UDim2.fromOffset(0, math.max(listH, y))
        statusLbl.Text = (state.status ~= "" and state.status) or "type a name above to save / select a config to load"
        local nm = state.selectedConfig ~= "" and state.selectedConfig or (state.configFilter or "")
        local hasName = nm:match("%S") ~= nil
        for _, b in ipairs(btns) do
            local disabled = false
            local text = b.key
            if b.key == "save" then
                disabled = not hasName
            elseif b.key == "reset" then
                text = state.confirm == 1 and "confirm" or "reset"
            elseif b.key == "delete" then
                disabled = state.selectedConfig == ""
                text = state.confirm == 2 and "confirm" or "delete"
            end
            b.disabled = disabled
            b.label.Text = text
            b.label.TextColor3 = disabled and C.dim or C.text
            b.bg.BackgroundColor3 = C.input
        end
    end
    refresh()
end

function renderBody()
    clearBody()
    if state.searching then
        renderSearch()
    else
        renderPanels()
    end
end

-- ============================================================================
-- navigation chrome
-- ============================================================================

local winOffset = { x = 0, y = 0 }
local lastLogoTap = 0

function setOpen(v)
    state.open = v and true or false
    if UI.opened then UI.opened(state.open) end
    if window and state.open then window.Visible = true end
    if not state.open then
        closePopup()
        focusedBox = nil
        state.listening = ""
    end
end

local function toggleMenu()
    setOpen(not state.open)
end

local function paintTabs(pa)
    if not pa or not pa.pill or not pa.pill.Parent then return end
    for i, lab in ipairs(pa.labels) do
        local x = pa.w * (i - 1)
        if math.abs(state.pillX - x) < pa.w * 0.5 then
            lab.TextColor3 = C.dark
        elseif pa.hovered == i then
            lab.TextColor3 = C.text
        else
            lab.TextColor3 = C.dim
        end
    end
end

local function navigate(page, tab)
    state.page = page
    state.tab = tab
    if page < 2 then state.weapon[page] = tab end
    if page == 2 then state.playerGroup = tab end
    state.searching = false
    state.query = ""
    state.focusSearch = false
    state.skin = -1
    state.skinFilter = ""
    state.target = nil
    state.scrollTo = false
    renderWindow()
    body.Position = UDim2.fromOffset(BODY_X + 34, BODY_Y)
    game:GetService("TweenService"):Create(body, TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
        { Position = UDim2.fromOffset(BODY_X, BODY_Y) }):Play()
    do
        local veil = rect(content, BODY_X, BODY_Y, BODY_W, BODY_H, C.window, 0, 10)
        veil.ZIndex = 50
        local fade = game:GetService("TweenService"):Create(veil, TweenInfo.new(0.28, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 })
        fade.Completed:Connect(function() veil:Destroy() end)
        fade:Play()
    end
end

local function openSearch()
    state.searching = true
    state.query = ""
    state.focusSearch = true
    state.target = nil
    state.scrollTo = false
    if state.page == 4 then state.skin = -1; state.skinFilter = "" end
    renderWindow()
end

local function closeSearch()
    state.searching = false
    state.query = ""
    state.focusSearch = false
    state.target = nil
    renderWindow()
end

local function buildNav()
    local searching = state.searching

    -- logo (drag handle, double tap toggles the window)
    local logo = rect(content, GAP, GAP, SIDE, BAR, C.card, 0, 10)
    local logoAccent = rect(logo, 4, 4, SIDE - 8, BAR - 8, C.accent, 0, 8)
    glyph(logoAccent, "logo", (SIDE - 8) / 2, (BAR - 8) / 2, C.dark)
    local dragBtn = button(logo, 0, 0, SIDE, BAR)
    dragBtn.ZIndex = 5
    dragBtn.InputBegan:Connect(function(input)
        local ut = input.UserInputType
        if ut ~= Enum.UserInputType.MouseButton1 and ut ~= Enum.UserInputType.Touch then return end
        local t = now()
        if t - lastLogoTap < 0.35 then
            lastLogoTap = 0
            toggleMenu()
            return
        end
        lastLogoTap = t
        beginDrag(function(inp)
            local d = inp.Delta
            if not d then return end
            winOffset.x = winOffset.x + d.X
            winOffset.y = winOffset.y + d.Y
            local sz = gui.AbsoluteSize
            local limitX = math.max(0, (sz.X - W * windowScale) / 2)
            local limitY = math.max(0, (sz.Y - H * windowScale) / 2)
            winOffset.x = math.clamp(winOffset.x, -limitX, limitX)
            winOffset.y = math.clamp(winOffset.y, -limitY, limitY)
            window.Position = UDim2.new(0.5, winOffset.x, 0.5, winOffset.y)
        end)
    end)

    -- left rail
    local rail = rect(content, GAP, BODY_Y, SIDE, BODY_H, C.card, 0, 10)
    for i = 0, #pages - 1 do
        local active = state.page == i
        local btn = button(rail, 3.5, 4 + 33 * i, 35, 31)
        rect(btn, 0, 0, 35, 31, C.accent, active and 0 or 1, 8)
        glyph(btn, pageGlyphs[i + 1], 17.5, 15.5, active and C.dark or C.dim)
        btn.Activated:Connect(function()
            if state.page ~= i then navigate(i, 0) end
        end)
    end

    local avatarY = BODY_H - 21.5
    if not searching then
        for i = 1, 5 do
            local cy = avatarY - 66.5 + 9 * (i - 1)
            local active = state.theme == i
            local swBtn = button(rail, SIDE / 2 - 8, cy - 7, 16, 14)
            swBtn.ZIndex = 4
            if active then
                circle(swBtn, 8, 7, 11, C.text, 0, 2)
                circle(swBtn, 8, 7, 7.8, themes[i].accent, 0, 2)
            else
                circle(swBtn, 8, 7, 7.2, themes[i].accent, 0, 2)
            end
            swBtn.Activated:Connect(function()
                if state.theme ~= i then
                    state.theme = i
                    setTheme(i)
                    renderWindow()
                end
            end)
        end
    end
    local avatar = circle(rail, SIDE / 2, avatarY, 35, C.hoverRow, 0, 2)
    glyph(avatar, "person", 17.5, 17.5, C.accent)

    -- top bar
    local topW = BODY_W - BAR - GAP
    local top = rect(content, BODY_X, GAP, topW, BAR, C.card, 0, 10)

    local util = button(content, W - GAP - BAR, GAP, BAR, BAR)
    util.ZIndex = 6
    rect(util, 0, 0, BAR, BAR, C.card, 0, 10)
    local utilIcon = rect(util, 0, 0, BAR, BAR, C.dark, 1, 0)
    local function paintUtil(hovered)
        for _, ch in ipairs(utilIcon:GetChildren()) do ch:Destroy() end
        glyph(utilIcon, searching and "close" or "search", BAR / 2, BAR / 2, hovered and C.text or C.dim)
    end
    paintUtil(false)
    util.MouseEnter:Connect(function() paintUtil(true) end)
    util.MouseLeave:Connect(function() paintUtil(false) end)
    util.Activated:Connect(function()
        if state.searching then closeSearch() else openSearch() end
    end)

    if searching then
        animPill = nil
        local box = Instance.new("TextBox")
        box.BackgroundColor3 = C.input
        box.BorderSizePixel = 0
        box.Position = UDim2.fromOffset(5, 4)
        box.Size = UDim2.fromOffset(topW - 10, 27)
        box.Font = FONT
        box.TextSize = TEXT
        box.TextColor3 = C.text
        box.PlaceholderColor3 = C.dim
        box.PlaceholderText = "i want to find..."
        box.Text = state.query
        box.ClearTextOnFocus = false
        box.ZIndex = 5
        box.Parent = top
        corner(box, 5)
        local bp = Instance.new("UIPadding")
        bp.PaddingLeft = UDim.new(0, 8)
        bp.PaddingRight = UDim.new(0, 8)
        bp.Parent = box
        box.Focused:Connect(function() focusedBox = box end)
        box.FocusLost:Connect(function(enterPressed)
            if focusedBox == box then focusedBox = nil end
            if enterPressed and state.searching and state.results[1] then
                selectResult(state.results[1])
            end
        end)
        box:GetPropertyChangedSignal("Text"):Connect(function()
            if state.searching and state.query ~= box.Text then
                state.query = box.Text
                refreshSearchResults()
            end
        end)
        if state.focusSearch then
            state.focusSearch = false
            task.defer(function()
                if box.Parent then
                    box:CaptureFocus()
                    box.CursorPosition = #box.Text + 1
                end
            end)
        end
        return
    end

    local tabs = pages[state.page + 1].tabs
    local n = #tabs
    local w = (topW - 8) / n
    if state.pillPage ~= state.page then
        state.pillPage = state.page
        state.pillX = w * state.tab
    end
    state.pillX = math.clamp(state.pillX, 0, w * math.max(0, n - 1))
    local pill = rect(top, 4 + state.pillX, 4, w, 27, C.accent, 0, 8)
    pill.ZIndex = 3
    local pa = {
        pill = pill, w = w, target = w * state.tab, labels = {}, hovered = nil, n = n,
    }
    animPill = pa
    for i = 1, n do
        local x = 4 + w * (i - 1)
        local btn = button(top, x, 4, w, 27)
        btn.ZIndex = 5
        local lab = textLabel(btn, tabs[i], 0, 0, w, 27, C.dim, TEXT, Enum.TextXAlignment.Center)
        lab.ZIndex = 2
        btn.MouseEnter:Connect(function()
            pa.hovered = i
            paintTabs(pa)
        end)
        btn.MouseLeave:Connect(function()
            if pa.hovered == i then
                pa.hovered = nil
                paintTabs(pa)
            end
        end)
        btn.Activated:Connect(function()
            if state.tab ~= i - 1 then navigate(state.page, i - 1) end
        end)
        pa.labels[i] = lab
    end
    paintTabs(pa)
end

function updateScale()
    if not gui or not window then return end
    local sz = gui.AbsoluteSize
    if sz.X < 1 or sz.Y < 1 then return end
    local s = math.clamp(math.min(sz.X / 748, sz.Y / 480), 0.45, 1.6)
    s = math.min(s * (UI.dpi and UI.dpi() or 1), sz.X / W, sz.Y / H)
    windowScale = s
    if windowScaleObj then windowScaleObj.Scale = s end
    if hudScaleObj then hudScaleObj.Scale = s end
    if hudLayer then hudLayer.Size = UDim2.fromOffset(sz.X / s, sz.Y / s) end
    local limitX = math.max(0, (sz.X - W * s) / 2)
    local limitY = math.max(0, (sz.Y - H * s) / 2)
    winOffset.x = math.clamp(winOffset.x, -limitX, limitX)
    winOffset.y = math.clamp(winOffset.y, -limitY, limitY)
    window.Position = UDim2.new(0.5, winOffset.x, 0.5, winOffset.y)
end

function renderWindow()
    closePopup()
    if not content then return end
    for _, ch in ipairs(content:GetChildren()) do ch:Destroy() end
    state.listening = ""
    focusedBox = nil
    hoveredBind = nil
    hoveredCatalog = nil
    panelRegistry = {}
    popupRegistry = {}
    animChecks = {}
    animHighlights = {}
    animPill = nil
    widgetPositions = {}
    if windowStroke then windowStroke.Color = C.accent end
    window.BackgroundColor3 = C.window
    window.Visible = state.open or (state.anim or 0) > 0
    body = rect(content, BODY_X, BODY_Y, BODY_W, BODY_H, C.dark, 1, 0)
    buildNav()
    renderBody()
    updateScale()
end

-- ============================================================================
-- HUD data + builders
-- ============================================================================

local hud = {
    speed = -1, seconds = -1, duration = 40, damage = 0,
    siteB = false, lethal = false, defusing = false, scoped = false,
    spectators = {}, user = nil, map = nil, ping = -1, tickRate = 60,
    autoSpeed = true, autoPing = true,
}
Velocity.Hud = hud

local hudRefs = nil
local history = {}
local smoothedSpeed = 0
local chartScale = 50
local scopeVal = 0
local fpsSmooth = 60
local pingTimer = 0
local notices = {}

function buildHud()
    for _, ch in ipairs(hudLayer:GetChildren()) do ch:Destroy() end
    hudRefs = {}
    local r = hudRefs

    -- crosshair overlay
    local cross = rect(hudLayer, 0, 0, 0, 0, Color3.new(1, 1, 1), 1, 0)
    cross.AnchorPoint = Vector2.new(0.5, 0.5)
    cross.Position = UDim2.fromScale(0.5, 0.5)
    cross.ZIndex = 3
    local crossOuter = rect(cross, 0, 0, 0, 0, rgb(15, 15, 25), 0, 0)
    crossOuter.AnchorPoint = Vector2.new(0.5, 0.5)
    local crossInner = rect(cross, 0, 0, 0, 0, C.accent, 0, 0)
    crossInner.AnchorPoint = Vector2.new(0.5, 0.5)
    r.cross, r.crossOuter, r.crossInner = cross, crossOuter, crossInner

    -- scope overlay
    local scope = rect(hudLayer, 0, 0, 0, 0, Color3.new(1, 1, 1), 1, 0)
    scope.AnchorPoint = Vector2.new(0.5, 0.5)
    scope.Position = UDim2.fromScale(0.5, 0.5)
    scope.ZIndex = 2
    local scopeLines = {}
    for i = 1, 4 do
        local glows = {}
        for k = 1, 4 do
            glows[k] = rect(scope, 0, 0, 0, 0, C.accent, 0, 0)
        end
        local line = rect(scope, 0, 0, 0, 0, C.accent, 0, 0)
        local grad = Instance.new("UIGradient")
        grad.Parent = line
        scopeLines[i] = { glows = glows, line = line, grad = grad }
    end
    r.scope, r.scopeLines = scope, scopeLines

    -- bomb timer
    local bomb = rect(hudLayer, 0, 0, 0, 24, C.elevated, A(225), 8)
    bomb.AnchorPoint = Vector2.new(0.5, 0)
    bomb.Position = UDim2.new(0.5, 0, 0, 175)
    bomb.ZIndex = 4
    local bombPills = {}
    for i = 1, 3 do
        local bg = rect(bomb, 0, 2, 0, 20, C.child, 0, 6)
        local l = textLabel(bomb, "", 0, 0, 0, 24, C.accent, TEXT)
        local u = textLabel(bomb, "", 0, 0, 0, 24, C.muted, TEXT)
        bombPills[i] = { bg = bg, label = l, unit = u }
    end
    r.bomb, r.bombPills = bomb, bombPills

    -- watermark
    local wm = rect(hudLayer, 0, 0, 0, 24, C.elevated, A(225), 8)
    wm.AnchorPoint = Vector2.new(1, 0)
    wm.Position = UDim2.new(1, -10, 0, 10)
    wm.ZIndex = 4
    local logoText = "velocity.cat"
    local logoW = 37 + textWidth(logoText, TEXT)
    local wmLogo = rect(wm, 2, 2, logoW, 20, C.accent, 0, 6)
    glyph(wmLogo, "logo", 14.5, 10, C.dark)
    textLabel(wmLogo, logoText, 29, 0, textWidth(logoText, TEXT) + 4, 20, C.dark, TEXT)
    local wmPills = {}
    for i = 1, 7 do
        local bg = rect(wm, 0, 2, 0, 20, C.child, 0, 6)
        local l = textLabel(wm, "", 0, 0, 0, 24, C.accent, TEXT)
        local u = textLabel(wm, "", 0, 0, 0, 24, C.muted, TEXT)
        wmPills[i] = { bg = bg, label = l, unit = u }
    end
    r.wm, r.wmLogoW, r.wmPills = wm, logoW, wmPills

    -- spectators (right, vertically centred)
    local spec = rect(hudLayer, 0, 0, 0, 0, Color3.new(1, 1, 1), 1, 0)
    spec.AnchorPoint = Vector2.new(1, 0.5)
    spec.Position = UDim2.new(1, -14, 0.5, 0)
    spec.ZIndex = 4
    r.spec, r.specSig = spec, ""

    -- keybinds (left, vertically centred)
    local keys = rect(hudLayer, 0, 0, 0, 0, Color3.new(1, 1, 1), 1, 0)
    keys.AnchorPoint = Vector2.new(0, 0.5)
    keys.Position = UDim2.new(0, 10, 0.5, 0)
    keys.ZIndex = 4
    r.keys, r.keysSig = keys, ""

    -- velocity counter + chart (bottom centre)
    local vel = rect(hudLayer, 0, 0, 0, 0, C.elevated, A(225), 10)
    vel.AnchorPoint = Vector2.new(0.5, 1)
    vel.Position = UDim2.new(0.5, 0, 1, -80)
    vel.ZIndex = 4
    local velCounter = rect(vel, 0, 4, 0, 24, C.child, 0, 7)
    velCounter.ZIndex = 1
    local velSpeedLbl = textLabel(vel, "0", 0, 4, 0, 24, C.accent, TEXT)
    velSpeedLbl.ZIndex = 3
    local velUnitLbl = textLabel(vel, " u/s", 0, 4, 0, 24, C.muted, TEXT)
    velUnitLbl.ZIndex = 3
    local velChart = rect(vel, 4, 0, 0, 0, C.child, 0, 7)
    velChart.ZIndex = 1
    local velBase = rect(vel, 0, 0, 0, 1, Color3.new(1, 1, 1), 0, 0)
    velBase.ZIndex = 2
    local velDot = circle(vel, 0, 0, 4, C.accent, 0, 8)
    r.vel, r.velCounter, r.velSpeedLbl, r.velUnitLbl = vel, velCounter, velSpeedLbl, velUnitLbl
    r.velChart, r.velBase, r.velDot = velChart, velBase, velDot
    r.velBars, r.velSegs = {}, {}

    -- notifications (top-left)
    local notes = rect(hudLayer, 0, 15, 0, 0, Color3.new(1, 1, 1), 1, 0)
    notes.ZIndex = 6
    r.notes = notes
    for _, n in ipairs(notices) do n.frame = nil end
end

local function buildNoticeFrame(n, parent)
    local miss = n.miss
    local col = miss and rgb(255, 100, 100) or C.accent
    local spanW = 0
    for _, s in ipairs(n.spans) do spanW = spanW + textWidth(tostring(s), TEXT) end
    local w = 16 + spanW
    local totalW = w + 26
    local cg = Instance.new("CanvasGroup")
    cg.BackgroundTransparency = 1
    cg.BorderSizePixel = 0
    cg.Size = UDim2.fromOffset(totalW, 24)
    cg.Position = UDim2.fromOffset(-17, 0)
    cg.ZIndex = 6
    cg.Parent = parent
    rect(cg, 0, 0, totalW, 24, C.elevated, A(225), 8)
    rect(cg, 2, 2, 20, 20, col, 0, 6)
    glyph(cg, miss and "cross" or "check", 12, 12, C.dark)
    rect(cg, 24, 2, w, 20, C.child, 0, 6)
    local tx = 32
    for i, s in ipairs(n.spans) do
        local txt = tostring(s)
        local tw = textWidth(txt, TEXT)
        local target = (i % 2 == 1) and blend(col, C.child, 82 / 255) or col
        textLabel(cg, txt, tx, 0, tw + 4, 24, target, TEXT)
        tx = tx + tw
    end
    n.frame = cg
end

local function pushNotice(miss, spans)
    local id = miss and "misc_impacts/3" or "misc_impacts/0"
    local duration = math.clamp(valueOf(id .. "/0", miss and 4.5 or 3.5), 0.5, 10)
    notices[#notices + 1] = {
        start = now(), miss = miss and true or false, duration = duration,
        spans = spans, frame = nil,
    }
end

local function computeBindRows()
    local rows = {}
    local nextY = 27
    local maxY = 27 + 32 * 24
    for _, c in ipairs(cards) do
        local group = 0
        if c.page < 2 then
            group = state.weapon[c.page] or 0
        elseif c.page == 2 then
            group = state.playerGroup or 0
        end
        if not (c.page == 2 and bit32.band(c.mask, bit32.lshift(1, group)) == 0) then
            local selector = math.floor(valueOf(c.name .. "/0", 0) + 0.5)
            local function visit(f, id)
                if f.kind ~= "check" then return end
                if f.key and f.key ~= "" and not values[id] then
                    initValue(f, id)
                end
                local v = values[id]
                if v and v.key ~= "" then
                    local enabled = checked(v)
                    if c.page == 1 and c.name ~= "legitbot_master" and valueOf("legitbot_master/0", 0) == 0 then
                        enabled = false
                    end
                    if c.page == 0 and string.find(id, "@", 1, true) ~= nil and valueOf("ragebot_aimbot/0", 1) == 0 then
                        enabled = false
                    end
                    if c.name == "ragebot_antiaim" and valueOf("ragebot_antiaim/0", 1) == 0 then
                        enabled = false
                    end
                    if enabled and nextY < maxY then
                        local row = { label = f.label, toggle = (v.mode or 0) == 0, extra = "", y = nextY }
                        if f.label == "min damage override" or f.label == "hit chance override" then
                            local hc = f.label == "hit chance override"
                            local base = math.floor(valueOf(id .. "/0", hc and 75 or 11) + 0.5)
                            row.extra = tostring(base) .. (hc and "%" or "")
                        end
                        rows[#rows + 1] = row
                        nextY = nextY + 24
                    end
                end
                if f.popup and #f.popup > 0 then
                    for j, child in ipairs(f.popup) do
                        visit(child, id .. "/" .. tostring(j - 1))
                    end
                end
            end
            for i, f in ipairs(c.fields) do
                if c.name == "player_chams" and group == 1 and (i - 1) >= 8 then break end
                visit(f, fieldId(c, i - 1, group, selector))
            end
        end
    end
    return rows
end

local function buildKeybindRows(container, rows)
    for _, ch in ipairs(container:GetChildren()) do ch:Destroy() end
    local total = 27 + 24 * #rows
    local top = -total / 2
    local hs = "keybinds"
    local hw = textWidth(hs, TEXT) + 16
    local head = rect(container, 0, top, hw + 26, 24, C.elevated, A(225), 8)
    rect(head, 2, 2, hw, 20, C.child, 0, 6)
    textLabel(head, hs, 10, 0, hw, 24, C.accent, TEXT)
    local sq = rect(head, hw + 4, 2, 20, 20, C.accent, 0, 6)
    glyph(sq, "keyboard", 10, 10, C.dark)
    for _, row in ipairs(rows) do
        local y = top + row.y
        local lw = textWidth(row.label, TEXT) + 16
        local vw = row.extra ~= "" and (textWidth(row.extra, TEXT) + 18) or 0
        local bg = rect(container, 0, y, lw + 4 + vw, 21, C.elevated, A(215), 8)
        rect(bg, 2, 2, lw, 17, C.child, 0, 6)
        local col = (row.toggle and vw == 0) and C.muted or C.accent
        textLabel(bg, row.label, 10, 0, lw, 21, col, TEXT)
        if vw > 0 then
            local badge = rect(bg, 4 + lw, 2, vw - 2, 17, C.accent, 0, 5)
            textLabel(badge, row.extra, 8, 0, vw - 2, 17, C.dark, TEXT)
        end
    end
end

local function rebuildSpectators(container, list)
    for _, ch in ipairs(container:GetChildren()) do ch:Destroy() end
    local names = {}
    for i, person in ipairs(list) do
        if type(person) == "table" then
            names[i] = tostring(person.name or "?")
        else
            names[i] = tostring(person)
        end
    end
    local n = #names
    if n == 0 then return end
    local totalH = 27 * n + 24
    local y0 = -totalH / 2
    local hs = "spectators"
    local hw = textWidth(hs, TEXT) + 16
    local head = rect(container, 0, 0, hw + 26, 24, C.elevated, A(225), 8)
    head.AnchorPoint = Vector2.new(1, 0)
    head.Position = UDim2.fromOffset(0, y0)
    rect(head, 2, 2, hw, 20, C.child, 0, 6)
    textLabel(head, hs, 10, 0, hw, 24, C.accent, TEXT)
    local sq = rect(head, hw + 4, 2, 20, 20, C.accent, 0, 6)
    glyph(sq, "person", 10, 10, C.dark)
    for i, name in ipairs(names) do
        local y = y0 + 27 * i
        local rw = textWidth(name, TEXT) + 16
        local row = rect(container, 0, 0, rw + 4 + 22, 24, C.elevated, A(225), 8)
        row.AnchorPoint = Vector2.new(1, 0)
        row.Position = UDim2.fromOffset(0, y)
        rect(row, 2, 2, rw, 20, C.child, 0, 6)
        textLabel(row, name, 10, 0, rw, 24, C.accent, TEXT)
        local av = rect(row, 4 + rw, 2, 22, 22, C.accent, 0, 6)
        textLabel(av, string.upper(string.sub(name, 1, 1)), 0, 0, 22, 22, C.dark, 12, Enum.TextXAlignment.Center, FONT_BOLD)
    end
end

function updateHud(dt)
    local r = hudRefs
    if not r then return end

    -- live data ------------------------------------------------------------
    if hud.user == nil or hud.user == "" then
        hud.user = (LocalPlayer and (LocalPlayer.DisplayName or LocalPlayer.Name)) or "developer"
    end
    if hud.map == nil or hud.map == "" then
        local mapName = tostring(game.Name or "")
        if mapName == "" then mapName = "place " .. tostring(game.PlaceId) end
        if #mapName > 18 then mapName = string.sub(mapName, 1, 17) .. "..." end
        hud.map = mapName
    end
    if hud.autoSpeed ~= false then
        local spd = -1
        local char = LocalPlayer and LocalPlayer.Character
        if char then
            local hrp = char:FindFirstChild("HumanoidRootPart")
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hrp and hum and hum.Health > 0 then
                local v = hrp.AssemblyLinearVelocity
                local mag = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
                if mag < 1 then mag = 0 end
                spd = mag
            end
        end
        hud.speed = spd
    end
    if hud.autoPing ~= false then
        pingTimer = pingTimer - dt
        if pingTimer <= 0 then
            pingTimer = 0.5
            local ok, val = pcall(function()
                return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
            end)
            if ok and type(val) == "number" then
                hud.ping = math.floor(val + 0.5)
            else
                hud.ping = -1
            end
        end
    end
    if hud.speed >= 0 then
        smoothedSpeed = smoothedSpeed + (hud.speed - smoothedSpeed) * math.min(1, dt * 8)
    end

    -- crosshair overlay ----------------------------------------------------
    local crossOn = valueOf("misc_hud/0", 1) ~= 0
    r.cross.Visible = crossOn
    if crossOn then
        local s = math.clamp(valueOf("misc_hud/0/0", 1), 0.5, 10)
        local o = math.clamp(valueOf("misc_hud/0/1", 1), 0, 4)
        local osz = 2 * (s + o)
        r.crossOuter.Size = UDim2.fromOffset(osz, osz)
        r.crossOuter.BackgroundColor3 = colorOf("misc_hud/0/3")
        r.crossOuter.BackgroundTransparency = o > 0 and (1 - colorAlphaOf("misc_hud/0/3", 200 / 255)) or 1
        r.crossInner.Size = UDim2.fromOffset(2 * s, 2 * s)
        r.crossInner.BackgroundColor3 = colorOf("misc_hud/0/2")
        r.crossInner.BackgroundTransparency = 1 - colorAlphaOf("misc_hud/0/2", 1)
    end

    -- scope overlay --------------------------------------------------------
    local scopeOn = valueOf("misc_hud/1", 1) ~= 0 and hud.scoped
    local animSpeed = math.clamp(valueOf("misc_hud/1/3", 10), 1, 30)
    scopeVal = scopeVal + ((scopeOn and 1 or 0) - scopeVal) * math.min(1, dt * animSpeed)
    if scopeVal < 0.001 and not scopeOn then scopeVal = 0 end
    r.scope.Visible = scopeVal > 0.01
    if r.scope.Visible then
        local len = math.clamp(valueOf("misc_hud/1/0", 125), 10, 500) * scopeVal
        local space = math.clamp(valueOf("misc_hud/1/1", 8), 0, 50) + 40 * (1 - scopeVal)
        local th = math.clamp(valueOf("misc_hud/1/2", 0.5), 0.5, 5)
        local col = colorOf("misc_hud/1/4")
        local lineAlpha = scopeVal * colorAlphaOf("misc_hud/1/4", 1)
        local glow = valueOf("misc_hud/1/7", 1) ~= 0
        local gs = math.clamp(valueOf("misc_hud/1/8", 1), 0, 1)
        local fadeIn = valueOf("misc_hud/1/5", 1) ~= 0
        local dirs = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
        for i, sl in ipairs(r.scopeLines) do
            local d = dirs[i]
            local horizontal = d[1] ~= 0
            local px = d[1] * space
            local py = d[2] * space
            local lx, ly
            if horizontal then
                lx = (d[1] > 0) and px or (px - len)
                ly = -th / 2
            else
                lx = -th / 2
                ly = (d[2] > 0) and py or (py - len)
            end
            for k, g in ipairs(sl.glows) do
                g.Visible = glow
                if glow then
                    local gt = th + 3 * k
                    g.BackgroundColor3 = col
                    g.BackgroundTransparency = 1 - math.clamp(lineAlpha * 0.045 * gs, 0, 1)
                    if horizontal then
                        g.Position = UDim2.fromOffset(lx, -gt / 2)
                        g.Size = UDim2.fromOffset(len, gt)
                    else
                        g.Position = UDim2.fromOffset(-gt / 2, ly)
                        g.Size = UDim2.fromOffset(gt, len)
                    end
                end
            end
            sl.line.BackgroundColor3 = col
            sl.line.BackgroundTransparency = 0
            sl.line.Position = UDim2.fromOffset(lx, ly)
            sl.line.Size = UDim2.fromOffset(horizontal and len or th, horizontal and th or len)
            sl.grad.Rotation = horizontal and (d[1] > 0 and 0 or 180) or (d[2] > 0 and 90 or 270)
            if fadeIn then
                sl.grad.Transparency = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 1),
                    NumberSequenceKeypoint.new(0.5, 1 - lineAlpha),
                    NumberSequenceKeypoint.new(1, 1 - lineAlpha),
                })
            else
                sl.grad.Transparency = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 1 - lineAlpha),
                    NumberSequenceKeypoint.new(1, 1 - lineAlpha),
                })
            end
        end
    end

    -- bomb timer -----------------------------------------------------------
    local showBomb = valueOf("esp_other/0", 1) ~= 0 and hud.seconds >= 0
    r.bomb.Visible = showBomb
    if showBomb then
        local frac = math.clamp(hud.seconds / math.max(0.01, hud.duration or 40), 0, 1)
        local expired = hud.seconds <= 0
        local timerCol
        if expired then
            timerCol = rgb(255, 100, 100)
        elseif frac <= 0.2 then
            timerCol = rgb(255, math.floor(120 + 400 * frac), math.floor(100 + 200 * frac))
        elseif frac <= 0.5 then
            local t = (frac - 0.2) / 0.3
            timerCol = rgb(255,
                math.floor(200 + (C.accent.G * 255 - 200) * t),
                math.floor(140 + (C.accent.B * 255 - 140) * t))
        else
            timerCol = C.accent
        end
        local hp = hud.lethal and rgb(255, 120, 120) or rgb(160, 210, 140)
        local parts = {
            { hud.siteB and "B plant" or "A plant", "", C.accent, C.muted },
            { tostring(-(hud.damage or 0)), " health", hp, blend(hp, C.elevated, 120 / 255) },
            {
                string.format("%.1fs", hud.seconds),
                expired and " exploding" or ((hud.defusing or false) and " defusing" or " explosion"),
                timerCol,
                blend(timerCol, C.elevated, 120 / 255),
            },
        }
        local total = 2
        local widths = {}
        for i, part in ipairs(parts) do
            local pw = 16 + textWidth(part[1], TEXT) + textWidth(part[2], TEXT)
            widths[i] = pw
            total = total + pw + 2
        end
        r.bomb.Size = UDim2.fromOffset(total, 24)
        local x = 2
        for i, part in ipairs(parts) do
            local p = r.bombPills[i]
            local tw1 = textWidth(part[1], TEXT)
            local tw2 = textWidth(part[2], TEXT)
            p.bg.Visible = true
            p.bg.Position = UDim2.fromOffset(x, 2)
            p.bg.Size = UDim2.fromOffset(widths[i], 20)
            p.bg.BackgroundColor3 = C.child
            p.label.Visible = true
            p.label.Position = UDim2.fromOffset(x + 8, 0)
            p.label.Size = UDim2.fromOffset(math.max(1, tw1 + 4), 24)
            p.label.Text = part[1]
            p.label.TextColor3 = part[3]
            p.unit.Visible = true
            p.unit.Position = UDim2.fromOffset(x + 8 + tw1, 0)
            p.unit.Size = UDim2.fromOffset(math.max(1, tw2 + 4), 24)
            p.unit.Text = part[2]
            p.unit.TextColor3 = part[4]
            x = x + widths[i] + 2
        end
    end

    -- watermark ------------------------------------------------------------
    local wmOn = valueOf("misc_other/6", 1) ~= 0
    r.wm.Visible = wmOn
    if wmOn then
        local parts = {}
        local function addPart(idx, text, unit)
            if text ~= nil and text ~= "" and valueOf("misc_other/6/" .. idx, 1) ~= 0 then
                parts[#parts + 1] = { text, unit or "" }
            end
        end
        addPart(3, hud.user, "")
        addPart(4, hud.map, "")
        if hud.ping >= 0 then addPart(1, tostring(hud.ping), " ms") end
        if hud.speed >= 0 then addPart(6, tostring(math.floor(smoothedSpeed + 0.5)), " u/s") end
        addPart(0, tostring(math.floor(fpsSmooth + 0.5)), " fps")
        if (hud.tickRate or 0) > 0 then addPart(5, tostring(hud.tickRate), " tick") end
        addPart(2, os.date("%H:%M"), "")
        local pillsW = 0
        local widths = {}
        for i, part in ipairs(parts) do
            local pw = 16 + textWidth(part[1], TEXT) + textWidth(part[2], TEXT)
            widths[i] = pw
            pillsW = pillsW + pw + 2
        end
        r.wm.Size = UDim2.fromOffset(4 + r.wmLogoW + pillsW + 2, 24)
        local x = 4 + r.wmLogoW
        for i, part in ipairs(parts) do
            local p = r.wmPills[i]
            local tw1 = textWidth(part[1], TEXT)
            local tw2 = textWidth(part[2], TEXT)
            p.bg.Visible = true
            p.bg.Position = UDim2.fromOffset(x, 2)
            p.bg.Size = UDim2.fromOffset(widths[i], 20)
            p.bg.BackgroundColor3 = C.child
            p.label.Visible = true
            p.label.Position = UDim2.fromOffset(x + 8, 0)
            p.label.Size = UDim2.fromOffset(math.max(1, tw1 + 4), 24)
            p.label.Text = part[1]
            p.label.TextColor3 = C.accent
            p.unit.Visible = true
            p.unit.Position = UDim2.fromOffset(x + 8 + tw1, 0)
            p.unit.Size = UDim2.fromOffset(math.max(1, tw2 + 4), 24)
            p.unit.Text = part[2]
            p.unit.TextColor3 = C.muted
            x = x + widths[i] + 2
        end
        for i = #parts + 1, #r.wmPills do
            local p = r.wmPills[i]
            p.bg.Visible = false
            p.label.Visible = false
            p.unit.Visible = false
        end
    end

    -- keybinds list --------------------------------------------------------
    local rows = computeBindRows()
    local sigParts = {}
    for _, row in ipairs(rows) do
        sigParts[#sigParts + 1] = row.label .. (row.toggle and "|t" or "|h") .. "|" .. row.extra
    end
    local sig = tostring(#rows) .. ":" .. table.concat(sigParts, ";")
    local showKeys = valueOf("misc_hud/4", 1) ~= 0 and #rows > 0
    r.keys.Visible = showKeys
    if showKeys and sig ~= r.keysSig then
        r.keysSig = sig
        buildKeybindRows(r.keys, rows)
    elseif not showKeys then
        r.keysSig = ""
    end

    -- spectators -----------------------------------------------------------
    local specList = hud.spectators
    local specCount = type(specList) == "table" and #specList or 0
    local specOn = valueOf("esp_other/1", 1) ~= 0 and specCount > 0
    r.spec.Visible = specOn
    if specOn then
        local names = {}
        for i, person in ipairs(specList) do
            if type(person) == "table" then
                names[i] = tostring(person.name or "?")
            else
                names[i] = tostring(person)
            end
        end
        local specSig = table.concat(names, "\n")
        if specSig ~= r.specSig then
            r.specSig = specSig
            rebuildSpectators(r.spec, specList)
        end
    else
        r.specSig = ""
    end

    -- velocity counter + chart ---------------------------------------------
    local counterOn = valueOf("misc_hud/2", 0) ~= 0
    local chartOn = valueOf("misc_hud/3", 0) ~= 0
    local hasSpeed = hud.speed >= 0
    if hasSpeed and (counterOn or chartOn) then
        history[#history + 1] = smoothedSpeed
        if #history > 160 then table.remove(history, 1) end
    end
    local showVel = hasSpeed and (counterOn or chartOn) and #history > 0
    r.vel.Visible = showVel
    if showVel then
        local cw = math.clamp(valueOf("misc_hud/3/2", 200), 120, 320)
        local chh = math.clamp(valueOf("misc_hud/3/3", 44), 24, 80)
        local speedStr = tostring(math.floor(smoothedSpeed + 0.5))
        local unitStr = " u/s"
        local pw = textWidth(speedStr, TEXT) + textWidth(unitStr, TEXT) + 16
        local ph = 24
        local w = chartOn and cw or (pw + 8)
        local h = (counterOn and (ph + 8) or 0) + (chartOn and chh or 0) + ((counterOn and chartOn) and 4 or 0)
        local offset = math.clamp(valueOf("misc_hud/3/1", 80), 20, 200)
        r.vel.Size = UDim2.fromOffset(w, h)
        r.vel.Position = UDim2.new(0.5, 0, 1, -offset)
        local col = colorOf("misc_hud/3/0")
        r.velCounter.Visible = counterOn
        r.velSpeedLbl.Visible = counterOn
        r.velUnitLbl.Visible = counterOn
        local y = 0
        if counterOn then
            local px = math.floor((w - pw) / 2)
            local sw = textWidth(speedStr, TEXT)
            local uw = textWidth(unitStr, TEXT)
            r.velCounter.Position = UDim2.fromOffset(px, y + 4)
            r.velCounter.Size = UDim2.fromOffset(pw, ph)
            r.velCounter.BackgroundColor3 = C.child
            r.velSpeedLbl.Position = UDim2.fromOffset(px + 8, y + 4)
            r.velSpeedLbl.Size = UDim2.fromOffset(sw + 4, ph)
            r.velSpeedLbl.Text = speedStr
            r.velSpeedLbl.TextColor3 = col
            r.velUnitLbl.Position = UDim2.fromOffset(px + 8 + sw, y + 4)
            r.velUnitLbl.Size = UDim2.fromOffset(uw + 4, ph)
            r.velUnitLbl.Text = unitStr
            r.velUnitLbl.TextColor3 = blend(col, C.child, 0.45)
            y = y + ph + 12
        end
        local drawChart = chartOn and #history > 1
        r.velChart.Visible = drawChart
        r.velBase.Visible = drawChart
        r.velDot.Visible = drawChart
        if chartOn then
            r.velChart.Position = UDim2.fromOffset(4, y + 4)
            r.velChart.Size = UDim2.fromOffset(cw - 8, chh - 8)
            r.velChart.BackgroundColor3 = C.child
        end
        if drawChart then
            local n = #history
            local base = y + chh - 8
            local left = 8
            local plotH = chh - 16
            local peak = 50
            for _, sample in ipairs(history) do
                if sample > peak then peak = sample end
            end
            local targetScale = math.ceil(peak / 50) * 50
            chartScale = chartScale + (targetScale - chartScale) * math.min(1, dt * 6)
            local step = (cw - 16) / (n - 1)
            r.velBase.Position = UDim2.fromOffset(left, base)
            r.velBase.Size = UDim2.fromOffset(cw - 16, 1)
            r.velBase.BackgroundColor3 = blend(Color3.new(1, 1, 1), C.child, 18 / 255)
            local points = {}
            for i, sample in ipairs(history) do
                local py = math.floor(base - plotH * math.min(1, sample / chartScale))
                local px = left + (i - 1) * step
                points[i] = { px = px, py = py }
            end
            for i = 2, n do
                local bar = r.velBars[i]
                if not bar then
                    bar = rect(r.vel, 0, 0, 0, 0, col, 0, 0)
                    bar.ZIndex = 3
                    local g = Instance.new("UIGradient")
                    g.Rotation = 90
                    g.Transparency = NumberSequence.new({
                        NumberSequenceKeypoint.new(0, 0.82),
                        NumberSequenceKeypoint.new(1, 1),
                    })
                    g.Parent = bar
                    r.velBars[i] = bar
                end
                bar.Visible = true
                bar.BackgroundColor3 = col
                local top = points[i].py
                bar.Position = UDim2.fromOffset(left + (i - 2) * step, top)
                bar.Size = UDim2.fromOffset(step + 0.5, math.max(0, base - top))
            end
            for i = n + 1, #r.velBars do
                if r.velBars[i] then r.velBars[i].Visible = false end
            end
            for i = 2, n do
                local a, b = points[i - 1], points[i]
                local dx, dy = b.px - a.px, b.py - a.py
                local len = math.sqrt(dx * dx + dy * dy)
                local seg = r.velSegs[i]
                if not seg then
                    seg = Instance.new("Frame")
                    seg.BorderSizePixel = 0
                    seg.AnchorPoint = Vector2.new(0.5, 0.5)
                    seg.BackgroundColor3 = col
                    seg.ZIndex = 6
                    seg.Parent = r.vel
                    r.velSegs[i] = seg
                end
                seg.Visible = true
                seg.BackgroundColor3 = col
                seg.Position = UDim2.fromOffset((a.px + b.px) / 2, (a.py + b.py) / 2)
                seg.Size = UDim2.fromOffset(math.max(0.01, len), 1.5)
                seg.Rotation = math.deg(math.atan2(dy, dx))
            end
            for i = n + 1, #r.velSegs do
                if r.velSegs[i] then r.velSegs[i].Visible = false end
            end
            local last = points[n]
            r.velDot.Position = UDim2.fromOffset(last.px, last.py)
            r.velDot.BackgroundColor3 = col
            r.velDot.Size = UDim2.fromOffset(4, 4)
        else
            for i = 2, #r.velBars do
                if r.velBars[i] then r.velBars[i].Visible = false end
            end
            for i = 2, #r.velSegs do
                if r.velSegs[i] then r.velSegs[i].Visible = false end
            end
        end
    end

    -- notifications --------------------------------------------------------
    local y = 0
    local t = now()
    local i = 1
    while i <= #notices do
        local n = notices[i]
        local age = t - n.start
        if age > n.duration then
            if n.frame then n.frame:Destroy() end
            table.remove(notices, i)
        else
            if not n.frame or not n.frame.Parent then
                buildNoticeFrame(n, r.notes)
            end
            local a = math.clamp(math.min(age * 6, (n.duration - age) / (0.2 * n.duration)), 0, 1)
            n.frame.Position = UDim2.fromOffset(15 - 32 * (1 - a), y)
            n.frame.GroupTransparency = 1 - a
            y = y + 27
            i = i + 1
        end
    end
end

-- ============================================================================
-- input
-- ============================================================================

local function onInputBegan(input, gameProcessed)
    local ut = input.UserInputType
    local k = keyFromInput(input)
    if k and not gameProcessed then downKeys[k] = true end

    if state.listening ~= "" and state.open then
        if ut == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.Escape then
            local lid = state.listening
            local v = values[lid]
            if v then v.key = "" end
            state.listening = ""
            refreshAll()
            if activePopup and activePopup.render then activePopup.render() end
            emitChange(lid)
            return
        elseif k then
            local lid = state.listening
            local v = values[lid]
            if v then v.key = k end
            state.listening = ""
            refreshAll()
            if activePopup and activePopup.render then activePopup.render() end
            emitChange(lid)
            return
        end
    end

    if ut == Enum.UserInputType.Keyboard then
        local kc = input.KeyCode
        if kc == Enum.KeyCode.Escape then
            if activePopup then
                closePopup()
                return
            end
            if state.searching then
                closeSearch()
                return
            end
        end
        if not gameProcessed then
            if kc == Enum.KeyCode.RightShift and focusedBox == nil and state.listening == "" then
                toggleMenu()
                return
            end
            if state.open and kc == Enum.KeyCode.F and focusedBox == nil
                and (UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)) then
                if state.searching then closeSearch() else openSearch() end
                return
            end
            if k and acceptKeys() then
                local ids = {}
                for id, v in pairs(values) do
                    if v.key == k and (v.mode or 0) == 0 then
                        ids[#ids + 1] = id
                    end
                end
                if #ids > 0 then
                    local structural = false
                    for _, id in ipairs(ids) do
                        local v = values[id]
                        if v then
                            v.n = (v.n ~= 0) and 0 or 1
                            emitChange(id)
                            if id == "legitbot_master/0" then structural = true end
                        end
                    end
                    refreshAll()
                    if structural and state.page == 1 and state.open then
                        renderWindow()
                    end
                end
            end
        end
    elseif ut == Enum.UserInputType.MouseButton2 then
        if state.open and activePopup == nil and focusedBox == nil then
            if hoveredBind and hoveredBind.id then
                openBindPopup(hoveredBind.v, hoveredBind.anchor, hoveredBind.id)
            elseif hoveredCatalog and hoveredCatalog.btn and hoveredCatalog.btn.Parent then
                openDetailsPopup(
                    hoveredCatalog.tab, hoveredCatalog.item, hoveredCatalog.id,
                    hoveredCatalog.btn, rawNumber(hoveredCatalog.id, 0)
                )
            end
        end
    end
end

local function onInputEnded(input)
    local k = keyFromInput(input)
    if k then downKeys[k] = false end
    if dragActive and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
        dragActive = false
        local fin = dragFinish
        dragUpdate, dragFinish = nil, nil
        if fin then pcall(fin, input) end
    end
end

local function onInputChanged(input)
    if not dragActive then return end
    local ut = input.UserInputType
    if ut == Enum.UserInputType.MouseMovement or ut == Enum.UserInputType.Touch then
        if dragUpdate then dragUpdate(input) end
    end
end

-- ============================================================================
-- frame loop
-- ============================================================================

local lastGuiX, lastGuiY = -1, -1
local liveTimer = 0
local lastDpi = 1

local function frame(dt)
    if not gui then return end
    dt = math.min(math.max(dt, 0.001), 0.1)
    fpsSmooth = fpsSmooth + (1 / dt - fpsSmooth) * math.min(1, dt * 10)
    local sz = gui.AbsoluteSize
    if sz.X ~= lastGuiX or sz.Y ~= lastGuiY then
        lastGuiX, lastGuiY = sz.X, sz.Y
        updateScale()
    end
    if animPill and animPill.pill and animPill.pill.Parent then
        state.pillX = state.pillX + (animPill.target - state.pillX) * math.min(1, 18 * dt)
        if math.abs(animPill.target - state.pillX) < 0.05 then
            state.pillX = animPill.target
        end
        animPill.pill.Position = UDim2.fromOffset(4 + state.pillX, 4)
        paintTabs(animPill)
    end
    for _, c in ipairs(animChecks) do
        if c.fill.Parent then
            local on = checked(c.v)
            c.t = c.t + ((on and 1 or 0) - c.t) * math.min(1, 19 * dt)
            c.fill.BackgroundTransparency = 1 - c.t
            local col = (c.getHover() or on or isHighlight(c.id)) and C.text or C.dim
            if c.lbl.TextColor3 ~= col then c.lbl.TextColor3 = col end
        end
    end
    for _, h in ipairs(animHighlights) do
        if h.hi.Parent then
            local active = isHighlight(h.id)
            if active then
                local a = (h.maxA or 65) * math.min(1, math.max(0, state.highlightUntil - now()))
                h.hi.BackgroundTransparency = 1 - a / 255
                h.wasOn = true
            elseif h.wasOn then
                h.hi.BackgroundTransparency = 1
                h.wasOn = false
            end
        end
    end
    local wanted = UI.dpi and UI.dpi() or 1
    if wanted ~= lastDpi and not activePopup then
        lastDpi = wanted
        updateScale()
    end
    state.anim = math.clamp((state.anim or 0) + (state.open and dt / 0.3 or -dt / 0.22), 0, 1)
    window.Visible = state.anim > 0
    if state.anim > 0 then
        local eased = 1 - (1 - state.anim) ^ 3
        window.GroupTransparency = 1 - eased
        windowScaleObj.Scale = windowScale * (0.85 + 0.15 * eased)
        window.Position = UDim2.new(0.5, winOffset.x, 0.5, winOffset.y + (1 - eased) * 36)
    end
    liveTimer = liveTimer + dt
    if liveTimer > 0.25 and not dragActive then
        liveTimer = 0
        refreshAll()
    end
end

-- ============================================================================
-- public API
-- ============================================================================

local conns = {}

Velocity.state = state
Velocity.configs = profiles

Velocity.get = function(id, fallback)
    return valueOf(id, fallback)
end

Velocity.getRaw = function(id, fallback)
    local v = values[id]
    if not v then return fallback end
    return v.n
end

Velocity.getColor = function(id, fallbackAlpha)
    return colorOf(id), colorAlphaOf(id, fallbackAlpha or 1)
end

Velocity.set = function(id, n)
    local v = values[id]
    if not v then return false end
    v.n = tonumber(n) or v.n
    refreshAll()
    emitChange(id)
    return true
end

Velocity.setBind = function(id, key, mode)
    local v = values[id]
    if not v then return false end
    v.key = key or ""
    if mode ~= nil then v.mode = math.clamp(math.floor(mode), 0, 2) end
    refreshAll()
    emitChange(id)
    return true
end

Velocity.getBind = function(id)
    local v = values[id]
    if not v then return nil, 0 end
    return v.key, v.mode or 0
end

Velocity.toggle = toggleMenu

Velocity.open = function()
    setOpen(true)
end

Velocity.close = function()
    setOpen(false)
end

Velocity.setTheme = function(i)
    state.theme = math.clamp(math.floor(i or 1), 1, #themes)
    setTheme(state.theme)
    renderWindow()
end

Velocity.notify = function(spans, miss)
    if type(spans) == "string" then spans = { spans } end
    pushNotice(miss and true or false, spans)
end

Velocity.logHit = function(name, amount, region)
    if valueOf("misc_impacts/0", 1) == 0 then return end
    pushNotice(false, { "hit ", tostring(name), " for ", tostring(amount), " in ", tostring(region) })
end

Velocity.logMiss = function(reason)
    if valueOf("misc_impacts/3", 1) == 0 then return end
    pushNotice(true, { "missed ", "shot", " due to ", tostring(reason) })
end

Velocity.destroy = function()
    if not gui then return end
    closePopup()
    for _, c in ipairs(conns) do
        pcall(function() c:Disconnect() end)
    end
    conns = {}
    pcall(function() gui:Destroy() end)
    gui = nil
end

Velocity.onChange = nil

-- ============================================================================
-- bootstrap
-- ============================================================================

setTheme(state.theme)
readProfiles()

gui = Instance.new("ScreenGui")
gui.Name = "VelocityUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = 100000
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
do
    if executor.syn and type(executor.syn.protect_gui) == "function" then
        pcall(executor.syn.protect_gui, gui)
    end
    if type(executor.protect_gui) == "function" then
        pcall(executor.protect_gui, gui)
    end
    local parented = false
    if type(executor.gethui) == "function" then
        parented = pcall(function() gui.Parent = executor.gethui() end)
    end
    if not parented then
        parented = pcall(function() gui.Parent = game:GetService("CoreGui") end)
    end
    if not parented then
        gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
    end
end

hudLayer = Instance.new("Frame")
hudLayer.Name = "Hud"
hudLayer.BackgroundTransparency = 1
hudLayer.BorderSizePixel = 0
hudLayer.Position = UDim2.fromOffset(0, 0)
hudLayer.Size = UDim2.fromOffset(1280, 720)
hudLayer.ZIndex = 1
hudLayer.Parent = gui
hudScaleObj = Instance.new("UIScale")
hudScaleObj.Scale = 1
hudScaleObj.Parent = hudLayer

window = Instance.new("CanvasGroup")
window.Name = "Window"
window.AnchorPoint = Vector2.new(0.5, 0.5)
window.Position = UDim2.new(0.5, 0, 0.5, 0)
window.Size = UDim2.fromOffset(W, H)
window.BackgroundColor3 = C.window
window.BackgroundTransparency = 0
window.BorderSizePixel = 0
window.ClipsDescendants = false
window.ZIndex = 5
window.Parent = gui
corner(window, 12)
windowStroke = Instance.new("UIStroke")
windowStroke.Color = C.accent
windowStroke.Transparency = 0.86
windowStroke.Thickness = 1
windowStroke.Parent = window
windowScaleObj = Instance.new("UIScale")
windowScaleObj.Scale = 1
windowScaleObj.Parent = window

content = Instance.new("Frame")
content.Name = "Content"
content.BackgroundTransparency = 1
content.BorderSizePixel = 0
content.Size = UDim2.fromScale(1, 1)
content.Parent = window

updateScale()
renderWindow()

conns[#conns + 1] = RunService.RenderStepped:Connect(frame)
conns[#conns + 1] = UserInputService.InputBegan:Connect(onInputBegan)
conns[#conns + 1] = UserInputService.InputEnded:Connect(onInputEnded)
conns[#conns + 1] = UserInputService.InputChanged:Connect(onInputChanged)
conns[#conns + 1] = UserInputService.WindowFocusReleased:Connect(function()
    for k in pairs(downKeys) do downKeys[k] = false end
    dragActive = false
    dragUpdate, dragFinish = nil, nil
end)

return Velocity
end)()
onUnload(function() UI.velocity.destroy() end)

for i, name in ipairs({ "Aimbot", "ESP", "Movement", "Visuals", "World", "World FX", "Recorder", "Misc/Info" }) do
	tabs[name].Position = UDim2.fromOffset(8, 52 + (i - 1) * 32)
	tabs[name].Size = UDim2.new(1, -16, 0, 28)
end

showPage("Aimbot")
refreshButtons()
drawLong()
fit()

;(function()
	local intro = make("ScreenGui", {
		Name = "GptWinIntro", ResetOnSpawn = false, DisplayOrder = 200000, IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, lp:WaitForChild("PlayerGui"))
	onUnload(function() intro:Destroy() end)

	local shade = make("Frame", {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0,
	}, intro)
	local row = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 0, 130),
		BackgroundTransparency = 1,
	}, shade)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, row)
	local line = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 58), Size = UDim2.fromOffset(0, 4),
		BackgroundColor3 = Color3.fromRGB(45, 140, 255), BorderSizePixel = 0,
	}, shade)
	corner(line, 2)

	local letters = {}
	local function letter(order, text, size, color, offset)
		local holder = make("Frame", {
			Size = UDim2.fromOffset(0, 130), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, LayoutOrder = order,
		}, row)
		local label = make("TextLabel", {
			Position = UDim2.fromOffset(0, offset + 24), Size = UDim2.fromOffset(0, 110), AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, Text = text, TextSize = size, TextColor3 = color,
			TextYAlignment = Enum.TextYAlignment.Bottom, TextTransparency = 1,
		}, holder)
		local glow = make("UIStroke", { Color = color, Thickness = 3, Transparency = 1 }, label)
		table.insert(letters, { label = label, glow = glow, offset = offset })
		return letters[#letters]
	end

	local function play(object, time, goal, style)
		TweenService:Create(object, TweenInfo.new(time, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out), goal):Play()
	end

	local function appear(item)
		play(item.label, 0.35, { TextTransparency = 0, Position = UDim2.fromOffset(0, item.offset) }, Enum.EasingStyle.Back)
		play(item.glow, 0.35, { Transparency = 0.8 })
	end

	local first = letter(1, "G", 100, Color3.fromRGB(45, 140, 255), 7)
	local rest = { "p", "t", ".", "w", "i", "n" }
	for i, text in ipairs(rest) do
		letter(i + 1, text, 68, Color3.new(1, 1, 1), 0)
	end

	task.spawn(function()
		play(shade, 0.35, { BackgroundTransparency = 0.45 })
		task.wait(0.25)
		appear(first)
		task.wait(0.3)
		for i = 2, #letters do
			if not intro.Parent then return end
			appear(letters[i])
			task.wait(0.06)
		end
		play(line, 0.55, { Size = UDim2.fromOffset(260, 4) })
		task.wait(1.1)
		if not intro.Parent then return end
		for _, item in ipairs(letters) do
			play(item.label, 0.4, { TextTransparency = 1, Position = UDim2.fromOffset(0, item.offset - 18) })
			play(item.glow, 0.3, { Transparency = 1 })
		end
		play(line, 0.35, { Size = UDim2.fromOffset(0, 4) })
		play(shade, 0.45, { BackgroundTransparency = 1 })
		task.wait(0.5)
		intro:Destroy()
	end)
end)()
