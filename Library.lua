local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")

local env = (getgenv and getgenv()) or _G
if env.PhoneUI and env.PhoneUI.Unload then pcall(function() env.PhoneUI:Unload() end) end

local LP = Players.LocalPlayer
local Library = { Toggles = {}, Options = {}, Signals = {}, Apps = {}, Folder = "PhoneUI",
	ToggleKey = Enum.KeyCode.RightShift, AnimSpeed = 1, Size = 1, CharacterAnim = true }
env.PhoneUI = Library

local W, H = 390, 844
local Themes = {
	Dark = { bg = Color3.fromRGB(0,0,0), card = Color3.fromRGB(28,28,30), field = Color3.fromRGB(44,44,46),
		text = Color3.fromRGB(255,255,255), sub = Color3.fromRGB(142,142,147), line = Color3.fromRGB(56,56,58) },
	Light = { bg = Color3.fromRGB(242,242,247), card = Color3.fromRGB(255,255,255), field = Color3.fromRGB(229,229,234),
		text = Color3.fromRGB(0,0,0), sub = Color3.fromRGB(110,110,115), line = Color3.fromRGB(209,209,214) },
}
local Theme = table.clone(Themes.Dark)
Theme.accent = Color3.fromRGB(10,132,255)
Theme.green = Color3.fromRGB(48,209,88)
Theme.red = Color3.fromRGB(255,69,58)
local Bound = setmetatable({}, { __mode = "k" })

local function safe(fn, ...)
	if type(fn) ~= "function" then return end
	local ok, err = pcall(fn, ...)
	if not ok then warn("[PhoneUI] " .. tostring(err)) end
end
local function connect(signal, fn)
	local c = signal:Connect(fn)
	table.insert(Library.Signals, c)
	return c
end
local function tween(obj, t, goal, style, dir)
	if Library.AnimSpeed <= 0 or t <= 0 then
		for k, v in pairs(goal) do obj[k] = v end
		return
	end
	local tw = TweenService:Create(obj, TweenInfo.new(t / Library.AnimSpeed, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), goal)
	tw:Play()
	return tw
end
local function paint(obj, prop, key)
	Bound[obj] = Bound[obj] or {}
	Bound[obj][prop] = key
	obj[prop] = Theme[key]
end
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		if type(v) == "string" and k:sub(-6) == "Color3" then paint(o, k, v) else o[k] = v end
	end
	o.Parent = parent
	return o
end
local function corner(o, r) return new("UICorner", { CornerRadius = UDim.new(0, r) }, o) end
local function box(parent, x, y, w, h, color, r, t)
	local f = new("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BorderSizePixel = 0,
		BackgroundColor3 = color or "card", BackgroundTransparency = t or 0 }, parent)
	if r then corner(f, r) end
	return f
end
local function text(parent, str, x, y, w, h, size, color, align, bold)
	return new("TextLabel", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1,
		Text = tostring(str), TextSize = size or 17, TextColor3 = color or "text", TextTruncate = Enum.TextTruncate.AtEnd,
		Font = bold and Enum.Font.GothamBold or Enum.Font.GothamMedium, TextXAlignment = align or Enum.TextXAlignment.Left }, parent)
end
local function button(parent, x, y, w, h)
	return new("TextButton", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1,
		Text = "", AutoButtonColor = false }, parent)
end
local function pressable(hit, target)
	local s = new("UIScale", {}, target)
	hit.MouseButton1Down:Connect(function() tween(s, 0.1, { Scale = 0.93 }) end)
	local function up() tween(s, 0.3, { Scale = 1 }, Enum.EasingStyle.Back) end
	hit.MouseButton1Up:Connect(up)
	hit.MouseLeave:Connect(up)
end
local function scroller(parent, x, y, w, h)
	local s = new("ScrollingFrame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1,
		BorderSizePixel = 0, ScrollBarThickness = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y }, parent)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, s)
	new("UIPadding", { PaddingBottom = UDim.new(0, 50) }, s)
	return s
end
local function isPress(i) return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch end
local drag
local function startDrag(input, move, done)
	drag = { input = input, move = move, done = done }
	move(input.Position)
end

local Char = { token = 0, weight = 0 }
local A = CFrame.Angles
local rad = math.rad

local Poses = {
	rest = { 0, 0, 0, 0, 0 },
	pocket = { -12, 0, 6, 38, -12 },
	dig = { -4, 4, 4, 55, -18 },
	hold = { 38, 24, 0, 92, -22 },
}

function Char:motors()
	local c = LP.Character
	if not c then return end
	local function find(name)
		for _, d in ipairs(c:GetDescendants()) do
			if d:IsA("Motor6D") and d.Name == name then return d end
		end
	end
	if c:FindFirstChild("UpperTorso") then
		return { r15 = true, shoulder = find("RightShoulder"), elbow = find("RightElbow"), neck = find("Neck"), hand = c:FindFirstChild("RightHand") }
	end
	return { r15 = false, shoulder = find("Right Shoulder"), neck = find("Neck"), hand = c:FindFirstChild("Right Arm") }
end

function Char:makePhone(m)
	if self.phone then self.phone:Destroy() self.phone = nil end
	if not m.hand then return end
	local p = new("Part", { Name = "PhoneProp", Size = Vector3.new(0.55, 1.1, 0.09), Color = Color3.fromRGB(70, 70, 76),
		Material = Enum.Material.Metal, CanCollide = false, CanQuery = false, CanTouch = false, Massless = true }, nil)
	local offset = m.r15 and CFrame.new(0, -0.2, -0.2) * A(rad(-90), 0, 0) or CFrame.new(0, -1.1, -0.2) * A(rad(-90), 0, 0)
	p.CFrame = m.hand.CFrame * offset
	new("Weld", { Part0 = m.hand, Part1 = p, C0 = offset }, p)
	local sg = new("SurfaceGui", { Face = Enum.NormalId.Back, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, LightInfluence = 0 }, p)
	new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(40, 90, 200), BorderSizePixel = 0 }, sg)
	p.Parent = LP.Character
	self.phone = p
end

function Char:apply()
	local m, p = self.m, self.current
	if not m or not p or self.weight <= 0.001 then return end
	local pitch, yaw, roll, elbow, head = table.unpack(p)
	local function blend(motor, target)
		if motor and motor.Parent then motor.Transform = motor.Transform:Lerp(target, self.weight) end
	end
	if m.r15 then
		blend(m.shoulder, A(0, rad(yaw), 0) * A(rad(pitch), 0, rad(roll)))
		blend(m.elbow, A(rad(elbow), 0, 0))
		blend(m.neck, A(rad(head), 0, 0))
	else
		blend(m.shoulder, A(0, rad(yaw), rad(pitch + elbow * 0.35)))
		blend(m.neck, A(rad(-head), 0, 0))
	end
end

function Char:to(name, weight, duration, token)
	local from, fromW = self.current or Poses.rest, self.weight
	local goal, t = Poses[name], 0
	duration = duration / math.max(Library.AnimSpeed, 0.1)
	while t < duration do
		t = t + RunService.RenderStepped:Wait()
		if token ~= self.token then return false end
		local a = TweenService:GetValue(math.min(t / duration, 1), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		local pose = {}
		for i = 1, 5 do pose[i] = from[i] + (goal[i] - from[i]) * a end
		self.current = pose
		self.weight = fromW + (weight - fromW) * a
	end
	return token == self.token
end

function Char:takeOut(onShow)
	self.token = self.token + 1
	local token = self.token
	local m = Library.CharacterAnim and self:motors()
	if not m or not m.shoulder then onShow() return end
	self.m = m
	task.spawn(function()
		if not self:to("pocket", 1, 0.3, token) then return end
		if not self:to("dig", 1, 0.16, token) then return end
		if not self:to("pocket", 1, 0.14, token) then return end
		if not self:to("dig", 1, 0.14, token) then return end
		self:makePhone(m)
		if not self:to("hold", 1, 0.45, token) then return end
		task.wait(0.08)
		if token == self.token then onShow() end
	end)
end

function Char:putAway()
	self.token = self.token + 1
	local token = self.token
	if not self.m then return end
	task.spawn(function()
		if not self:to("pocket", 1, 0.45, token) then return end
		if self.phone then self.phone:Destroy() self.phone = nil end
		if not self:to("rest", 0, 0.3, token) then return end
		self.m = nil
	end)
end

function Char:reset()
	self.token = self.token + 1
	self.m, self.current, self.weight = nil, nil, 0
	if self.phone then self.phone:Destroy() self.phone = nil end
end

local Section = {}
Section.__index = Section

function Section:_row(height)
	self.count = self.count + 1
	local row = new("Frame", { Size = UDim2.fromOffset(358, height), BackgroundTransparency = 1, LayoutOrder = self.count }, self.card)
	if self.count > 1 then box(row, 16, 0, 342, 1, "line") end
	return row
end

local function element(kind, idx, info, value)
	local e = { Type = kind, Value = value, Default = value, Listeners = {} }
	function e:OnChanged(fn) table.insert(self.Listeners, fn) safe(fn, self.Value) return self end
	function e:Fire()
		safe(info.Callback, self.Value)
		for _, fn in ipairs(self.Listeners) do safe(fn, self.Value) end
	end
	if idx then (kind == "Toggle" and Library.Toggles or Library.Options)[idx] = e end
	return e
end

function Section:AddToggle(idx, info)
	info = info or {}
	local row = self:_row(50)
	local e = element("Toggle", idx, info, info.Default == true)
	text(row, info.Text or idx, 16, 0, 260, 50)
	local track = box(row, 291, 9, 51, 31, "field", 16)
	local knob = box(track, 2, 2, 27, 27, Color3.new(1, 1, 1), 14)
	local function render(t)
		tween(knob, t, { Position = UDim2.fromOffset(e.Value and 22 or 2, 2) }, Enum.EasingStyle.Back)
		Bound[track] = { BackgroundColor3 = e.Value and "green" or "field" }
		tween(track, t, { BackgroundColor3 = Theme[e.Value and "green" or "field"] })
	end
	function e:SetValue(v)
		v = v == true
		if v == self.Value then return end
		self.Value = v
		render(0.3)
		self:Fire()
	end
	button(row, 0, 0, 358, 50).MouseButton1Click:Connect(function() e:SetValue(not e.Value) end)
	render(0)
	return e
end

function Section:AddSlider(idx, info)
	info = info or {}
	local min, max, dec = info.Min or 0, info.Max or 100, info.Rounding or 0
	local row = self:_row(68)
	local e = element("Slider", idx, info, math.clamp(info.Default or min, min, max))
	text(row, info.Text or idx, 16, 8, 250, 22)
	local val = text(row, "", 242, 8, 100, 22, 15, "sub", Enum.TextXAlignment.Right)
	local track = box(row, 20, 46, 318, 4, "field", 2)
	local fill = box(track, 0, 0, 0, 4, "accent", 2)
	local knob = box(track, 0, 0, 24, 24, Color3.new(1, 1, 1), 12)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.85 }, knob)
	local function render(t)
		local a = max > min and (e.Value - min) / (max - min) or 0
		tween(fill, t, { Size = UDim2.new(a, 0, 1, 0) })
		tween(knob, t, { Position = UDim2.new(a, 0, 0.5, 0) })
		val.Text = string.format("%." .. dec .. "f", e.Value) .. (info.Suffix or "")
	end
	function e:SetValue(v, t)
		v = tonumber(v)
		if not v then return end
		local m = 10 ^ dec
		v = math.clamp(math.floor(v * m + 0.5) / m, min, max)
		if v == self.Value then return end
		self.Value = v
		render(t or 0.25)
		self:Fire()
	end
	button(row, 4, 30, 350, 36).InputBegan:Connect(function(input)
		if not isPress(input) then return end
		self.scroll.ScrollingEnabled = false
		tween(knob, 0.2, { Size = UDim2.fromOffset(29, 29) }, Enum.EasingStyle.Back)
		startDrag(input, function(p)
			e:SetValue(min + (max - min) * math.clamp((p.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1), 0.08)
		end, function()
			self.scroll.ScrollingEnabled = true
			tween(knob, 0.2, { Size = UDim2.fromOffset(24, 24) })
		end)
	end)
	render(0)
	return e
end

function Section:AddButton(info)
	info = info or {}
	local row = self:_row(50)
	local label = text(row, info.Text or "Button", 0, 0, 358, 50, 17, info.Danger and "red" or "accent", Enum.TextXAlignment.Center)
	local hit = button(row, 0, 0, 358, 50)
	pressable(hit, label)
	hit.MouseButton1Click:Connect(function()
		if info.Confirm then
			Library:Alert(info.Text or "Confirm", info.Confirm, { { Text = "Cancel" }, { Text = "OK", Func = info.Func } })
		else
			safe(info.Func or info.Callback)
		end
	end)
end

function Section:AddLabel(str)
	local row = self:_row(44)
	local l = text(row, str, 16, 0, 326, 44, 15, "sub")
	l.TextWrapped = true
	return { SetText = function(_, s) l.Text = tostring(s) end }
end

function Section:AddInput(idx, info)
	info = info or {}
	local row = self:_row(50)
	local e = element("Input", idx, info, tostring(info.Default or ""))
	text(row, info.Text or idx, 16, 0, 140, 50)
	local tb = new("TextBox", { Position = UDim2.fromOffset(160, 0), Size = UDim2.fromOffset(182, 50), BackgroundTransparency = 1,
		Text = e.Value, PlaceholderText = info.Placeholder or "Tap to type", TextColor3 = "accent", TextSize = 16,
		Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Right, ClearTextOnFocus = false, ClipsDescendants = true }, row)
	function e:SetValue(v) self.Value = tostring(v) tb.Text = self.Value self:Fire() end
	tb.FocusLost:Connect(function() e:SetValue(tb.Text) end)
	return e
end

function Section:AddDropdown(idx, info)
	info = info or {}
	local values = info.Values or {}
	local row = self:_row(50)
	local e = element("Dropdown", idx, info, info.Default)
	text(row, info.Text or idx, 16, 0, 170, 50)
	local shown = text(row, "", 180, 0, 162, 50, 16, "sub", Enum.TextXAlignment.Right)
	local function render() shown.Text = tostring(e.Value or "None") .. "  ›" end
	function e:SetValue(v) self.Value = v render() self:Fire() end
	function e:SetValues(v) values = v render() end
	button(row, 0, 0, 358, 50).MouseButton1Click:Connect(function()
		Library:Sheet(info.Text or idx, function(list, close)
			for i, v in ipairs(values) do
				local item = box(list, 0, 0, 358, 48, "field", 12)
				item.LayoutOrder = i
				text(item, v, 16, 0, 300, 48)
				if v == e.Value then text(item, "✓", 310, 0, 32, 48, 20, "accent", Enum.TextXAlignment.Right) end
				button(item, 0, 0, 358, 48).MouseButton1Click:Connect(function() e:SetValue(v) close() end)
			end
		end)
	end)
	render()
	return e
end

function Section:AddKeyPicker(idx, info)
	info = info or {}
	local row = self:_row(50)
	local e = element("KeyPicker", idx, info, info.Default or "None")
	e.State, e.Callback, e.Menu = false, info.Callback, info.Menu
	text(row, info.Text or idx, 16, 0, 220, 50)
	local pill = box(row, 242, 10, 100, 30, "field", 8)
	local shown = text(pill, e.Value, 0, 0, 100, 30, 14, "text", Enum.TextXAlignment.Center)
	function e:SetValue(v)
		self.Value = v
		shown.Text = v
		if self.Menu and Enum.KeyCode[v] then Library.ToggleKey = Enum.KeyCode[v] end
	end
	button(row, 0, 0, 358, 50).MouseButton1Click:Connect(function()
		shown.Text = "..."
		Library.Binding = e
	end)
	return e
end

function Section:AddColorPicker(idx, info)
	info = info or {}
	local row = self:_row(50)
	local e = element("ColorPicker", idx, info, info.Default or Theme.accent)
	text(row, info.Text or idx, 16, 0, 250, 50)
	local dot = box(row, 310, 9, 32, 32, e.Value, 16)
	function e:SetValue(c) self.Value = c dot.BackgroundColor3 = c self:Fire() end
	button(row, 0, 0, 358, 50).MouseButton1Click:Connect(function()
		Library:Sheet(info.Text or idx, function(list)
			local hsv = { e.Value:ToHSV() }
			local preview = box(list, 0, 0, 358, 60, e.Value, 14)
			preview.LayoutOrder = 0
			for i, name in ipairs({ "Hue", "Saturation", "Brightness" }) do
				local holder = box(list, 0, 0, 358, 56, "field", 12)
				holder.LayoutOrder = i
				text(holder, name, 14, 4, 200, 20, 13, "sub")
				local track = box(holder, 20, 36, 318, 8, Color3.new(1, 1, 1), 4)
				local grad = new("UIGradient", {}, track)
				if i == 1 then
					local keys = {}
					for k = 0, 6 do keys[#keys + 1] = ColorSequenceKeypoint.new(k / 6, Color3.fromHSV(k / 6, 1, 1)) end
					grad.Color = ColorSequence.new(keys)
				else
					grad.Color = ColorSequence.new(i == 2 and Color3.new(1, 1, 1) or Color3.new(0, 0, 0), Color3.fromHSV(hsv[1], 1, 1))
				end
				local knob = box(track, 0, 0, 22, 22, Color3.new(1, 1, 1), 11)
				knob.AnchorPoint = Vector2.new(0.5, 0.5)
				knob.Position = UDim2.new(hsv[i], 0, 0.5, 0)
				new("UIStroke", { Transparency = 0.6 }, knob)
				button(holder, 0, 22, 358, 34).InputBegan:Connect(function(input)
					if not isPress(input) then return end
					startDrag(input, function(p)
						hsv[i] = math.clamp((p.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
						knob.Position = UDim2.new(hsv[i], 0, 0.5, 0)
						e:SetValue(Color3.fromHSV(hsv[1], hsv[2], hsv[3]))
						preview.BackgroundColor3 = e.Value
					end)
				end)
			end
		end)
	end)
	return e
end

function Section:AddSegmented(idx, info)
	info = info or {}
	local values = info.Values or { "One", "Two" }
	local row = self:_row(76)
	local e = element("Segmented", idx, info, info.Default or values[1])
	text(row, info.Text or idx, 16, 6, 320, 24)
	local bar = box(row, 16, 36, 326, 32, "field", 9)
	local width = 322 / #values
	local slide = box(bar, 2, 2, width, 28, "accent", 7)
	local function render(t)
		local i = table.find(values, e.Value) or 1
		tween(slide, t, { Position = UDim2.fromOffset(2 + (i - 1) * width, 2) })
	end
	function e:SetValue(v)
		if not table.find(values, v) or v == self.Value then return end
		self.Value = v
		render(0.3)
		self:Fire()
	end
	for i, v in ipairs(values) do
		text(bar, v, 2 + (i - 1) * width, 2, width, 28, 13, "text", Enum.TextXAlignment.Center).ZIndex = 2
		local hit = button(bar, 2 + (i - 1) * width, 2, width, 28)
		hit.ZIndex = 3
		hit.MouseButton1Click:Connect(function() e:SetValue(v) end)
	end
	render(0)
	return e
end

function Section:AddStepper(idx, info)
	info = info or {}
	local min, max, step = info.Min or 0, info.Max or 10, info.Step or 1
	local row = self:_row(50)
	local e = element("Stepper", idx, info, math.clamp(info.Default or min, min, max))
	local label = text(row, "", 16, 0, 200, 50)
	local function render() label.Text = tostring(info.Text or idx) .. ": " .. tostring(e.Value) end
	function e:SetValue(v)
		v = math.clamp(tonumber(v) or self.Value, min, max)
		if v == self.Value then return end
		self.Value = v
		render()
		self:Fire()
	end
	for i, sign in ipairs({ "-", "+" }) do
		local pill = box(row, 246 + (i - 1) * 49, 9, 47, 32, "field", 8)
		text(pill, sign, 0, 0, 47, 32, 22, "text", Enum.TextXAlignment.Center)
		local hit = button(pill, 0, 0, 47, 32)
		pressable(hit, pill)
		hit.MouseButton1Click:Connect(function() e:SetValue(e.Value + (i == 1 and -step or step)) end)
	end
	render()
	return e
end

function Section:AddProgress(info)
	info = info or {}
	local row = self:_row(58)
	text(row, info.Text or "Progress", 16, 6, 250, 22)
	local amount = text(row, "0%", 242, 6, 100, 22, 14, "sub", Enum.TextXAlignment.Right)
	local track = box(row, 16, 38, 326, 8, "field", 4)
	local fill = box(track, 0, 0, 0, 8, "accent", 4)
	local object = {}
	function object:SetValue(p)
		p = math.clamp(tonumber(p) or 0, 0, 100)
		amount.Text = math.floor(p) .. "%"
		tween(fill, 0.35, { Size = UDim2.new(p / 100, 0, 1, 0) })
	end
	object:SetValue(info.Default or 0)
	return object
end

function Section:AddMultiDropdown(idx, info)
	info = info or {}
	local values = info.Values or {}
	local start = {}
	for _, v in ipairs(info.Default or {}) do start[v] = true end
	local row = self:_row(50)
	local e = element("Multi", idx, info, start)
	text(row, info.Text or idx, 16, 0, 160, 50)
	local shown = text(row, "", 170, 0, 172, 50, 15, "sub", Enum.TextXAlignment.Right)
	local function render()
		local list = {}
		for _, v in ipairs(values) do
			if e.Value[v] then table.insert(list, tostring(v)) end
		end
		shown.Text = (#list > 0 and table.concat(list, ", ") or "None") .. "  >"
	end
	function e:SetValue(v)
		local set = {}
		for k, on in pairs(v or {}) do
			if type(k) == "number" then set[on] = true elseif on then set[k] = true end
		end
		self.Value = set
		render()
		self:Fire()
	end
	button(row, 0, 0, 358, 50).MouseButton1Click:Connect(function()
		Library:Sheet(info.Text or idx, function(list)
			for i, v in ipairs(values) do
				local item = box(list, 0, 0, 358, 48, "field", 12)
				item.LayoutOrder = i
				text(item, v, 16, 0, 280, 48)
				local mark = text(item, e.Value[v] and "✓" or "", 300, 0, 42, 48, 20, "accent", Enum.TextXAlignment.Right)
				button(item, 0, 0, 358, 48).MouseButton1Click:Connect(function()
					local copy = table.clone(e.Value)
					copy[v] = (not copy[v]) or nil
					e:SetValue(copy)
					mark.Text = copy[v] and "✓" or ""
				end)
			end
		end)
	end)
	render()
	return e
end

function Section:AddParagraph(title, body)
	self.count = self.count + 1
	local row = new("Frame", { Size = UDim2.fromOffset(358, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = self.count }, self.card)
	new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, row)
	new("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10) }, row)
	local head = text(row, title, 0, 0, 326, 20, 16, "text", nil, true)
	local content = text(row, body, 0, 0, 326, 0, 14, "sub")
	content.TextWrapped, content.AutomaticSize, content.LayoutOrder = true, Enum.AutomaticSize.Y, 2
	content.TextTruncate = Enum.TextTruncate.None
	return { SetTitle = function(_, v) head.Text = v end, SetText = function(_, v) content.Text = v end }
end

function Library:Notify(title, body, time)
	if not self.Screen then return end
	self.History = self.History or {}
	table.insert(self.History, 1, { title = tostring(title), body = tostring(body or ""), at = os.date("%H:%M") })
	if #self.History > 20 then table.remove(self.History) end
	if self.Silent then return end
	if self.banner then self.banner:Destroy() end
	local b = box(self.Screen, 133, 11, 124, 36, Color3.fromRGB(12, 12, 12), 22)
	b.ZIndex, b.ClipsDescendants = 50, true
	self.banner = b
	text(b, title, 20, 10, 330, 20, 15, Color3.new(1, 1, 1), nil, true)
	text(b, body or "", 20, 32, 330, 20, 13, Color3.fromRGB(170, 170, 175))
	tween(b, 0.45, { Position = UDim2.fromOffset(10, 11), Size = UDim2.fromOffset(370, 66) }, Enum.EasingStyle.Back)
	task.delay(time or 2.5, function()
		if not b.Parent then return end
		tween(b, 0.35, { Position = UDim2.fromOffset(133, 11), Size = UDim2.fromOffset(124, 36) })
		task.delay(0.36, function() b:Destroy() end)
	end)
end

function Library:Sheet(title, build)
	if self.sheet then self.sheet:Destroy() end
	local dim = button(self.Screen, 0, 0, W, H)
	dim.ZIndex, dim.BackgroundColor3 = 30, Color3.new(0, 0, 0)
	self.sheet = dim
	tween(dim, 0.25, { BackgroundTransparency = 0.5 })
	local panel = box(dim, 0, H, W, 520, "card", 36)
	button(panel, 0, 0, W, 520)
	box(panel, 177, 8, 36, 5, "sub", 3)
	text(panel, title, 20, 20, 270, 30, 20, "text", nil, true)
	local function close()
		if self.sheet ~= dim then return end
		self.sheet = nil
		tween(panel, 0.3, { Position = UDim2.fromOffset(0, H) })
		tween(dim, 0.3, { BackgroundTransparency = 1 })
		task.delay(0.32, function() dim:Destroy() end)
	end
	local done = button(panel, 310, 20, 64, 30)
	text(done, "Done", 0, 0, 64, 30, 17, "accent", Enum.TextXAlignment.Center, true)
	done.MouseButton1Click:Connect(close)
	dim.MouseButton1Click:Connect(close)
	build(scroller(panel, 0, 62, W, 458), close)
	tween(panel, 0.45, { Position = UDim2.fromOffset(0, H - 500) })
end

function Library:Alert(title, body, buttons)
	local dim = button(self.Screen, 0, 0, W, H)
	dim.ZIndex, dim.BackgroundColor3 = 40, Color3.new(0, 0, 0)
	tween(dim, 0.2, { BackgroundTransparency = 0.55 })
	local a = box(dim, 60, 340, 270, 150, "card", 18)
	local s = new("UIScale", { Scale = 1.15 }, a)
	tween(s, 0.3, { Scale = 1 })
	text(a, title, 15, 14, 240, 24, 17, "text", Enum.TextXAlignment.Center, true)
	text(a, body, 15, 42, 240, 50, 13, "sub", Enum.TextXAlignment.Center).TextWrapped = true
	box(a, 0, 103, 270, 1, "line")
	local width = 270 / #buttons
	for i, b in ipairs(buttons) do
		local hit = button(a, (i - 1) * width, 104, width, 46)
		text(hit, b.Text, 0, 0, width, 46, 17, "accent", Enum.TextXAlignment.Center)
		hit.MouseButton1Click:Connect(function() dim:Destroy() safe(b.Func) end)
	end
end

function Library:Refresh()
	for obj, props in pairs(Bound) do
		for prop, key in pairs(props) do tween(obj, 0.3, { [prop] = Theme[key] }) end
	end
end
function Library:SetMode(mode)
	for k, v in pairs(Themes[mode] or Themes.Dark) do Theme[k] = v end
	self:Refresh()
end
function Library:SetAccent(c) Theme.accent = c self:Refresh() end
function Library:SetColor(key, c)
	if Theme[key] == nil then return end
	Theme[key] = c
	self:Refresh()
end
function Library:GetColor(key) return Theme[key] end
Library.Walls = {
	Aurora = { Color3.fromRGB(32, 20, 90), Color3.fromRGB(150, 60, 160), Color3.fromRGB(255, 140, 110) },
	Ocean = { Color3.fromRGB(5, 25, 60), Color3.fromRGB(10, 100, 160), Color3.fromRGB(100, 220, 210) },
	Forest = { Color3.fromRGB(5, 30, 20), Color3.fromRGB(20, 100, 60), Color3.fromRGB(180, 220, 110) },
	Midnight = { Color3.fromRGB(0, 0, 0), Color3.fromRGB(20, 20, 50), Color3.fromRGB(60, 60, 110) },
	Sunset = { Color3.fromRGB(60, 10, 60), Color3.fromRGB(220, 70, 80), Color3.fromRGB(255, 190, 90) },
	Candy = { Color3.fromRGB(90, 120, 255), Color3.fromRGB(230, 110, 220), Color3.fromRGB(255, 200, 210) },
	Graphite = { Color3.fromRGB(20, 20, 22), Color3.fromRGB(60, 60, 66), Color3.fromRGB(130, 130, 140) },
}
function Library:SetWallpaper(colors)
	if type(colors) == "string" then colors = self.Walls[colors] end
	if not colors or not self.WallGradient then return end
	self.Wallpaper = colors
	self.WallGradient.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, colors[1]), ColorSequenceKeypoint.new(0.55, colors[2]), ColorSequenceKeypoint.new(1, colors[3]) })
end

function Library:CreatePhone(config)
	config = config or {}
	self.ToggleKey = config.ToggleKey or self.ToggleKey

	local gui = new("ScreenGui", { Name = HttpService:GenerateGUID(false), ResetOnSpawn = false, IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999 }, nil)
	if not pcall(function() gui.Parent = (gethui and gethui()) or game:GetService("CoreGui") end) then
		gui.Parent = LP:WaitForChild("PlayerGui")
	end
	self.Gui = gui

	local blur = new("BlurEffect", { Size = 0 }, Lighting)
	self.Blur = blur

	local body = box(gui, 0, 0, W + 20, H + 20, Color3.fromRGB(88, 86, 92), 66)
	body.AnchorPoint, body.Visible = Vector2.new(0.5, 0.5), false
	body.Position = UDim2.fromScale(0.5, 1.8)
	local scale = new("UIScale", {}, body)
	local function fit()
		local v = gui.AbsoluteSize
		if v.Y > 0 then scale.Scale = math.min((v.Y - 24) / (H + 20), (v.X - 24) / (W + 20)) * math.clamp(self.Size, 0.5, 1) end
	end
	connect(gui:GetPropertyChangedSignal("AbsoluteSize"), fit)
	fit()
	for _, side in ipairs({ { -3, 160, 34 }, { -3, 215, 62 }, { -3, 292, 62 }, { W + 19, 240, 96 } }) do
		box(body, side[1], side[2], 4, side[3], Color3.fromRGB(70, 68, 74), 2)
	end
	box(body, 4, 4, W + 12, H + 12, Color3.new(0, 0, 0), 62)

	local screen = new("CanvasGroup", { Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(W, H),
		BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0 }, body)
	corner(screen, 56)
	self.Screen = screen

	local wall = box(screen, 0, 0, W, H, Color3.new(1, 1, 1))
	local grad = new("UIGradient", { Rotation = 65 }, wall)
	self.WallGradient = grad
	self:SetWallpaper("Aurora")

	local white = Color3.new(1, 1, 1)
	local home = box(screen, 0, 0, W, H, white, nil, 1)
	local homeScale = new("UIScale", {}, home)
	local grid = box(home, 24, 78, 342, 620, white, nil, 1)
	new("UIGridLayout", { CellSize = UDim2.fromOffset(70, 92), CellPadding = UDim2.fromOffset(20, 16), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	local dock = box(home, 14, 726, 362, 94, white, 34, 0.75)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 24), SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center }, dock)

	local Phone = { Current = nil, count = 0, docked = 0, List = {} }
	local openApp

	function Phone:CloseApp()
		local app = self.Current
		if not app then return end
		self.Current = nil
		if Library.sheet then Library.sheet:Destroy() Library.sheet = nil end
		tween(app.scale, 0.38, { Scale = 0.12 })
		tween(app.page, 0.38, { Position = app.origin })
		tween(app.page, 0.3, { GroupTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		tween(homeScale, 0.4, { Scale = 1 })
		task.delay(0.4 / math.max(Library.AnimSpeed, 0.1), function()
			if self.Current ~= app then app.page.Visible = false end
		end)
	end

	openApp = function(app, icon)
		if Phone.Current then return end
		Phone.Current = app
		local rel = (icon.AbsolutePosition + icon.AbsoluteSize / 2 - screen.AbsolutePosition) / math.max(scale.Scale, 0.01)
		app.origin = UDim2.fromOffset(rel.X, rel.Y)
		app.page.Visible, app.page.Position, app.page.GroupTransparency = true, app.origin, 1
		app.scale.Scale = 0.12
		tween(app.page, 0.45, { Position = UDim2.fromOffset(W / 2, H / 2), GroupTransparency = 0 })
		tween(app.scale, 0.45, { Scale = 1 })
		tween(homeScale, 0.45, { Scale = 1.08 })
	end

	function Phone:AddApp(name, info)
		info = info or {}
		self.count = self.count + 1
		local inDock = info.Dock and self.docked < 4
		if inDock then self.docked = self.docked + 1 end
		local cell = box(inDock and dock or grid, 0, 0, 66, inDock and 66 or 92, white, nil, 1)
		cell.LayoutOrder = self.count
		local icon = box(cell, 2, 0, 66, 66, white, 16)
		local base = info.Color or Color3.fromRGB(10, 132, 255)
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(base:Lerp(white, 0.25), base) }, icon)
		text(icon, info.Icon or name:sub(1, 1), 0, 0, 66, 66, 32, white, Enum.TextXAlignment.Center, true)
		if not inDock then text(cell, name, -10, 70, 90, 18, 12, white, Enum.TextXAlignment.Center) end

		local page = new("CanvasGroup", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(W, H),
			BackgroundColor3 = "bg", BorderSizePixel = 0, Visible = false, ZIndex = 5 }, screen)
		corner(page, 56)
		button(page, 0, 0, W, H)
		local app = { page = page, scale = new("UIScale", {}, page), tabs = {} }
		text(page, name, 20, 62, 350, 42, 34, "text", nil, true)
		local bar = box(page, 16, 112, 358, 34, "field", 10)
		local slider = box(bar, 2, 2, 0, 30, "card", 8)

		local hit = button(cell, 0, 0, 70, cell.Size.Y.Offset)
		pressable(hit, icon)
		hit.MouseButton1Click:Connect(function() openApp(app, icon) end)
		app.name = name
		app.open = function()
			if self.Current == app then return end
			self:CloseApp()
			openApp(app, icon)
		end
		table.insert(self.List, app)

		local function layout()
			local width = 354 / #app.tabs
			for i, t in ipairs(app.tabs) do
				t.label.Position, t.label.Size = UDim2.fromOffset(2 + (i - 1) * width, 2), UDim2.fromOffset(width, 30)
				t.hit.Position, t.hit.Size = t.label.Position, t.label.Size
				if t == app.active then
					slider.Size = UDim2.fromOffset(width, 30)
					tween(slider, 0.3, { Position = UDim2.fromOffset(2 + (i - 1) * width, 2) })
				end
			end
		end

		function app:AddTab(tabName)
			local tab = { sections = 0 }
			tab.scroll = scroller(page, 0, 158, W, H - 180)
			tab.scroll.Visible = false
			tab.label = text(bar, tabName, 0, 2, 10, 30, 14, "text", Enum.TextXAlignment.Center)
			tab.label.ZIndex = 2
			tab.hit = button(bar, 0, 2, 10, 30)
			tab.hit.ZIndex = 3
			local function select()
				app.active = tab
				for _, t in ipairs(app.tabs) do t.scroll.Visible = t == tab end
				tab.scroll.Position = UDim2.fromOffset(40, 158)
				tween(tab.scroll, 0.35, { Position = UDim2.fromOffset(0, 158) })
				layout()
			end
			tab.hit.MouseButton1Click:Connect(select)
			table.insert(app.tabs, tab)
			if not app.active then select() else layout() end

			function tab:AddSection(title)
				self.sections = self.sections + 1
				local wrap = new("Frame", { Size = UDim2.fromOffset(358, 0), AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1, LayoutOrder = self.sections }, self.scroll)
				new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, wrap)
				local head = text(wrap, "    " .. string.upper(title or ""), 0, 0, 358, 22, 12, "sub")
				head.LayoutOrder = 1
				local card = box(wrap, 0, 0, 358, 0, "card", 14)
				card.AutomaticSize, card.LayoutOrder = Enum.AutomaticSize.Y, 2
				new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, card)
				return setmetatable({ card = card, count = 0, scroll = self.scroll }, Section)
			end
			return tab
		end
		return app
	end

	local status = box(screen, 0, 0, W, 54, white, nil, 1)
	status.ZIndex = 20
	local clock = text(status, os.date("%H:%M"), 30, 17, 80, 22, 17, "text", Enum.TextXAlignment.Center, true)
	for i = 1, 4 do box(status, 290 + i * 5, 34 - i * 3, 3, i * 3, "text", 1) end
	local cell = box(status, 326, 22, 28, 13, "text", 4, 0.6)
	box(cell, 2, 2, 20, 9, "text", 2)
	box(screen, 133, 11, 124, 36, Color3.new(0, 0, 0), 20).ZIndex = 21

	local lock = button(screen, 0, 0, W, H)
	lock.ZIndex = 15
	local bigDate = text(lock, os.date("%A, %d %B"), 0, 92, W, 28, 20, white, Enum.TextXAlignment.Center)
	local bigTime = text(lock, os.date("%H:%M"), 0, 122, W, 100, 88, white, Enum.TextXAlignment.Center, true)
	local hint = text(lock, "Tap or swipe up to unlock", 0, 782, W, 24, 14, white, Enum.TextXAlignment.Center)
	local function unlock()
		tween(lock, 0.45, { Position = UDim2.fromOffset(0, -H) })
		homeScale.Scale = 1.18
		tween(homeScale, 0.6, { Scale = 1 })
	end
	lock.MouseButton1Click:Connect(unlock)

	local bar = box(screen, 125, 828, 140, 5, white, 3)
	bar.ZIndex = 25
	new("UIStroke", { Color = Color3.fromRGB(128, 128, 128), Transparency = 0.6 }, bar)
	local barHit = button(screen, 100, 808, 190, 36)
	barHit.ZIndex = 26
	barHit.MouseButton1Click:Connect(function()
		if lock.Position.Y.Offset == 0 then unlock() else Phone:CloseApp() end
	end)

	local visible, busy = false, 0
	local function show()
		body.Visible = true
		body.Position, body.Rotation = UDim2.fromScale(0.62, 1.7), 14
		tween(body, 0.65, { Position = UDim2.fromScale(0.5, 0.5), Rotation = 0 })
		tween(blur, 0.5, { Size = 12 })
	end
	function Phone:SetOpen(open)
		if open == visible then return end
		visible = open
		busy = busy + 1
		local token = busy
		if open then
			lock.Position = UDim2.fromOffset(0, 0)
			Char:takeOut(function() if visible and token == busy then show() end end)
		else
			tween(body, 0.4, { Position = UDim2.fromScale(0.62, 1.7), Rotation = 14 }, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
			tween(blur, 0.35, { Size = 0 })
			Char:putAway()
			task.delay(0.42 / math.max(Library.AnimSpeed, 0.1), function()
				if token == busy then body.Visible = false end
			end)
		end
	end

	connect(RunService.Stepped, function() Char:apply() end)
	connect(LP.CharacterAdded, function() Char:reset() if visible then Phone:SetOpen(false) end end)
	connect(RunService.Heartbeat, function()
		local t = os.date("%H:%M")
		if clock.Text ~= t then clock.Text, bigTime.Text, bigDate.Text = t, t, os.date("%A, %d %B") end
	end)
	connect(UIS.InputChanged, function(i)
		if drag and (i == drag.input or i.UserInputType == Enum.UserInputType.MouseMovement) then drag.move(i.Position) end
	end)
	connect(UIS.InputEnded, function(i)
		if drag and (i == drag.input or i.UserInputType == drag.input.UserInputType) then
			local done = drag.done
			drag = nil
			safe(done)
		end
	end)
	connect(UIS.InputBegan, function(input)
		if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
		local bind = Library.Binding
		if bind then
			Library.Binding = nil
			local n = input.KeyCode.Name
			bind:SetValue(n == "Escape" and bind.Value or (n == "Backspace" and "None" or n))
			return
		end
		if UIS:GetFocusedTextBox() then return end
		if input.KeyCode == Library.ToggleKey then Phone:SetOpen(not visible) return end
		for _, o in pairs(Library.Options) do
			if o.Type == "KeyPicker" and not o.Menu and o.Value == input.KeyCode.Name then
				o.State = not o.State
				safe(o.Callback, o.State)
			end
		end
	end)
	if UIS.TouchEnabled then
		local open = button(gui, 0, 0, 52, 52)
		open.Position, open.BackgroundTransparency = UDim2.new(0, 10, 0.5, 0), 0.2
		open.BackgroundColor3, open.Text, open.TextSize = Color3.new(0, 0, 0), "📱", 28
		corner(open, 14)
		open.MouseButton1Click:Connect(function() Phone:SetOpen(not visible) end)
	end

	local settings = Phone:AddApp("Settings", { Icon = "⚙️", Color = Color3.fromRGB(110, 110, 118), Dock = true })
	local general = settings:AddTab("General")
	local dev = general:AddSection("Phone")
	dev:AddSlider("_Size", { Text = "Phone size", Min = 50, Max = 100, Default = 100, Suffix = "%", Callback = function(v) Library.Size = v / 100 fit() end })
	dev:AddSlider("_Speed", { Text = "Animation speed", Min = 50, Max = 200, Default = 100, Suffix = "%", Callback = function(v) Library.AnimSpeed = v / 100 end })
	dev:AddToggle("_Pocket", { Text = "Pocket animation", Default = true, Callback = function(v) Library.CharacterAnim = v end })
	dev:AddKeyPicker("_Key", { Text = "Open key", Default = self.ToggleKey.Name, Menu = true })
	dev:AddButton({ Text = "Unload", Danger = true, Confirm = "Remove the phone?", Func = function() Library:Unload() end })

	self.Phone = Phone
	Library:Notify("PhoneUI", "Ready")
	task.defer(function() if config.AutoShow ~= false then Phone:SetOpen(true) end end)
	return Phone
end

local function overlay(height, fromTop)
	local white = Color3.new(1, 1, 1)
	local dim = button(Library.Screen, 0, 0, W, H)
	dim.ZIndex, dim.BackgroundColor3 = 35, Color3.new(0, 0, 0)
	tween(dim, 0.25, { BackgroundTransparency = 0.35 })
	local panel = box(dim, 12, fromTop and -height or H, 366, height, "card", 30, 0.05)
	button(panel, 0, 0, 366, height)
	tween(panel, 0.45, { Position = UDim2.fromOffset(12, fromTop and 58 or H - height - 30) }, Enum.EasingStyle.Back)
	local function close()
		tween(panel, 0.3, { Position = UDim2.fromOffset(12, fromTop and -height or H) })
		tween(dim, 0.3, { BackgroundTransparency = 1 })
		task.delay(0.32, function() dim:Destroy() end)
	end
	dim.MouseButton1Click:Connect(close)
	return panel, close, white
end

local function controlCenter(Phone, shade)
	local panel, close = overlay(230, true)
	text(panel, "Control Center", 20, 14, 300, 28, 20, "text", nil, true)
	local tiles = {
		{ "Glass", function(on) Library.Blur.Enabled = on end, true },
		{ "Pocket", function(on) Library.CharacterAnim = on end, Library.CharacterAnim },
		{ "Silent", function(on) Library.Silent = on end, Library.Silent == true },
		{ "Home", function() Phone:CloseApp() close() end, false },
	}
	for i, tile in ipairs(tiles) do
		local on = tile[3]
		local f = box(panel, 20 + (i - 1) * 84, 56, 74, 74, on and "accent" or "field", 20)
		text(f, tile[1], 0, 0, 74, 74, 13, "text", Enum.TextXAlignment.Center, true)
		local hit = button(f, 0, 0, 74, 74)
		pressable(hit, f)
		hit.MouseButton1Click:Connect(function()
			on = not on
			Bound[f] = { BackgroundColor3 = on and "accent" or "field" }
			tween(f, 0.2, { BackgroundColor3 = Theme[on and "accent" or "field"] })
			safe(tile[2], on)
		end)
	end
	local function bar(y, name, value, apply)
		text(panel, name, 22, y, 200, 20, 13, "sub")
		local track = box(panel, 20, y + 24, 326, 42, "field", 14)
		track.ClipsDescendants = true
		local fill = box(track, 0, 0, 326 * value, 42, "text", 14)
		button(track, 0, 0, 326, 42).InputBegan:Connect(function(input)
			if not isPress(input) then return end
			startDrag(input, function(p)
				local a = math.clamp((p.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
				fill.Size = UDim2.new(a, 0, 1, 0)
				apply(a)
			end)
		end)
	end
	bar(146, "Brightness", 1 - (shade.BackgroundTransparency < 1 and (1 - shade.BackgroundTransparency) / 0.7 or 0), function(a)
		shade.BackgroundTransparency = 1 - (1 - a) * 0.7
	end)
end

local function notificationCenter()
	local panel = overlay(520, true)
	text(panel, "Notifications", 20, 14, 240, 28, 20, "text", nil, true)
	local list = scroller(panel, 0, 54, 366, 456)
	local function fill()
		for _, child in ipairs(list:GetChildren()) do
			if child:IsA("Frame") then child:Destroy() end
		end
		for i, n in ipairs(Library.History or {}) do
			local card = box(list, 0, 0, 342, 62, "field", 16)
			card.LayoutOrder = i
			text(card, n.title, 14, 10, 250, 20, 15, "text", nil, true)
			text(card, n.at, 272, 10, 56, 20, 12, "sub", Enum.TextXAlignment.Right)
			text(card, n.body, 14, 32, 314, 20, 13, "sub")
		end
	end
	local clear = button(panel, 280, 14, 70, 28)
	text(clear, "Clear", 0, 0, 70, 28, 15, "accent", Enum.TextXAlignment.Right)
	clear.MouseButton1Click:Connect(function() Library.History = {} fill() end)
	fill()
end

local function spotlight(Phone)
	local panel, close = overlay(430, true)
	local field = box(panel, 16, 16, 334, 42, "field", 14)
	local input = new("TextBox", { Position = UDim2.fromOffset(14, 0), Size = UDim2.fromOffset(306, 42), BackgroundTransparency = 1,
		Text = "", PlaceholderText = "Search apps", TextColor3 = "text", TextSize = 17, Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false }, field)
	local list = scroller(panel, 0, 70, 366, 350)
	local function fill()
		for _, child in ipairs(list:GetChildren()) do
			if child:IsA("Frame") then child:Destroy() end
		end
		local query = input.Text:lower()
		for i, app in ipairs(Phone.List) do
			if app.name:lower():find(query, 1, true) then
				local item = box(list, 0, 0, 334, 46, "field", 12)
				item.LayoutOrder = i
				text(item, app.name, 16, 0, 300, 46)
				button(item, 0, 0, 334, 46).MouseButton1Click:Connect(function() close() app.open() end)
			end
		end
	end
	input:GetPropertyChangedSignal("Text"):Connect(fill)
	fill()
	input:CaptureFocus()
end

local function custom(tab, height)
	tab.sections = tab.sections + 1
	local holder = box(tab.scroll, 0, 0, 358, height, "card", 20)
	holder.LayoutOrder = tab.sections
	return holder
end

local function calculator(Phone)
	local tab = Phone:AddApp("Calculator", { Icon = "=", Color = Color3.fromRGB(255, 149, 0) }):AddTab("Basic")
	local holder = custom(tab, 540)
	local screenText = text(holder, "0", 16, 14, 326, 90, 54, "text", Enum.TextXAlignment.Right)
	local current, stored, op, fresh = "0", nil, nil, true
	local operations = {
		["+"] = function(a, b) return a + b end,
		["-"] = function(a, b) return a - b end,
		["x"] = function(a, b) return a * b end,
		["/"] = function(a, b) return b ~= 0 and a / b or 0 end,
	}
	local function press(key)
		if key:match("%d") then
			current = (fresh or current == "0") and key or current .. key
			fresh = false
		elseif key == "." then
			if fresh then current, fresh = "0.", false elseif not current:find(".", 1, true) then current = current .. "." end
		elseif key == "C" then
			current, stored, op, fresh = "0", nil, nil, true
		elseif key == "+/-" then
			current = tostring(-(tonumber(current) or 0))
		elseif key == "%" then
			current = tostring((tonumber(current) or 0) / 100)
		elseif key == "<" then
			current = #current > 1 and current:sub(1, -2) or "0"
		else
			if op and not fresh then current = tostring(operations[op](stored, tonumber(current) or 0)) end
			stored = tonumber(current) or 0
			op = operations[key] and key or nil
			fresh = true
		end
		screenText.Text = current
	end
	local keys = { "C", "+/-", "%", "/", "7", "8", "9", "x", "4", "5", "6", "-", "1", "2", "3", "+", "<", "0", ".", "=" }
	for i, key in ipairs(keys) do
		local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
		local f = box(holder, 15 + col * 84, 116 + row * 82, 76, 74, (col == 3) and "accent" or "field", 37)
		text(f, key, 0, 0, 76, 74, 26, "text", Enum.TextXAlignment.Center)
		local hit = button(f, 0, 0, 76, 74)
		pressable(hit, f)
		hit.MouseButton1Click:Connect(function() press(key) end)
	end
end

local function clockApp(Phone)
	local app = Phone:AddApp("Clock", { Icon = "◷", Color = Color3.fromRGB(40, 40, 44) })
	local tab = app:AddTab("Stopwatch")
	local holder = custom(tab, 130)
	local face = text(holder, "00:00.00", 0, 0, 358, 130, 56, "text", Enum.TextXAlignment.Center)
	local running, elapsed = false, 0
	local function format(t) return string.format("%02d:%05.2f", math.floor(t / 60), t % 60) end
	connect(RunService.Heartbeat, function(dt)
		if running then
			elapsed = elapsed + dt
			face.Text = format(elapsed)
		end
	end)
	local controls = tab:AddSection("Controls")
	local laps = {}
	local history
	controls:AddButton({ Text = "Start / Stop", Func = function() running = not running end })
	controls:AddButton({ Text = "Lap", Func = function()
		table.insert(laps, 1, "Lap " .. (#laps + 1) .. "   " .. format(elapsed))
		history:SetText(table.concat(laps, "\n"))
	end })
	controls:AddButton({ Text = "Reset", Danger = true, Func = function()
		running, elapsed, laps = false, 0, {}
		face.Text = format(0)
		history:SetText("No laps yet")
	end })
	history = tab:AddSection("Laps"):AddParagraph("History", "No laps yet")
	local timer = app:AddTab("Timer"):AddSection("Countdown")
	local seconds = timer:AddSlider("_TimerLength", { Text = "Length", Min = 5, Max = 600, Default = 60, Suffix = "s" })
	local progress = timer:AddProgress({ Text = "Elapsed" })
	local token = 0
	timer:AddButton({ Text = "Start timer", Func = function()
		token = token + 1
		local mine, total = token, seconds.Value
		task.spawn(function()
			local begin = os.clock()
			while mine == token and os.clock() - begin < total and Library.Screen do
				progress:SetValue((os.clock() - begin) / total * 100)
				task.wait(0.2)
			end
			if mine == token and Library.Screen then
				progress:SetValue(100)
				Library:Notify("Timer", "Time is up", 4)
			end
		end)
	end })
	timer:AddButton({ Text = "Cancel", Danger = true, Func = function() token = token + 1 progress:SetValue(0) end })
end

local function notesApp(Phone)
	local tab = Phone:AddApp("Notes", { Icon = "≡", Color = Color3.fromRGB(230, 180, 20) }):AddTab("My note")
	local holder = custom(tab, 440)
	local path = Library.Folder .. "/notes.txt"
	local saved = ""
	pcall(function() if isfile(path) then saved = readfile(path) end end)
	local input = new("TextBox", { Position = UDim2.fromOffset(16, 14), Size = UDim2.fromOffset(326, 412), BackgroundTransparency = 1,
		Text = saved, PlaceholderText = "Start typing...", TextColor3 = "text", TextSize = 16, Font = Enum.Font.Gotham,
		MultiLine = true, TextWrapped = true, ClearTextOnFocus = false, ClipsDescendants = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, holder)
	input.FocusLost:Connect(function()
		pcall(function()
			if not isfolder(Library.Folder) then makefolder(Library.Folder) end
			writefile(path, input.Text)
		end)
	end)
end

local createBase = Library.CreatePhone
function Library:CreatePhone(config)
	config = config or {}
	local Phone = createBase(self, config)
	local white = Color3.new(1, 1, 1)
	local shade = box(self.Screen, 0, 0, W, H, Color3.new(0, 0, 0), nil, 1)
	shade.ZIndex = 45
	local function corner_hit(x, y, w, h, fn)
		local hit = button(self.Screen, x, y, w, h)
		hit.ZIndex = 27
		hit.MouseButton1Click:Connect(fn)
		return hit
	end
	corner_hit(266, 0, 124, 54, function() controlCenter(Phone, shade) end)
	corner_hit(0, 0, 124, 54, notificationCenter)
	local search = corner_hit(150, 686, 90, 30, function()
		if not Phone.Current then spotlight(Phone) end
	end)
	search.ZIndex = 3
	search.BackgroundTransparency, search.BackgroundColor3 = 0.75, white
	search.Text, search.TextColor3, search.Font, search.TextSize = "Search", white, Enum.Font.GothamMedium, 13
	corner(search, 15)
	if config.BuiltInApps ~= false then
		calculator(Phone)
		clockApp(Phone)
		notesApp(Phone)
	end
	return Phone
end

function Library:Unload()
	for _, c in ipairs(self.Signals) do c:Disconnect() end
	self.Signals = {}
	Char:reset()
	if self.Blur then self.Blur:Destroy() end
	if self.Gui then self.Gui:Destroy() end
	self.Screen = nil
	env.PhoneUI = nil
end

do
	local white, black = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
	local rgb = Color3.fromRGB
	local Back, Out = Enum.EasingStyle.Back, Enum.EasingStyle.Quint

	local function grad(o, a, b, rot)
		return new("UIGradient", { Color = ColorSequence.new(a, b), Rotation = rot or 90 }, o)
	end
	local function dot(p, cx, cy, d, color, t)
		return box(p, cx - d / 2, cy - d / 2, d, d, color, d, t)
	end
	local function bar(p, cx, cy, w, h, color, rot, r)
		local f = box(p, cx, cy, w, h, color, r or 2)
		f.AnchorPoint, f.Rotation = Vector2.new(0.5, 0.5), rot or 0
		return f
	end

	local function clockFace(p, cx, cy, d)
		dot(p, cx, cy, d, white)
		for i = 0, 11 do
			local a = math.rad(i * 30)
			bar(p, cx + math.sin(a) * d * 0.41, cy - math.cos(a) * d * 0.41, 2, d * 0.07, black, i * 30, 1)
		end
		local hands = {}
		for i, h in ipairs({ { 0.26, 4, black }, { 0.38, 3, black }, { 0.42, 1, rgb(255, 149, 0) } }) do
			hands[i] = { f = bar(p, cx, cy, h[2], d * h[1], h[3]), len = d * h[1] }
		end
		dot(p, cx, cy, 5, rgb(255, 149, 0))
		local function set()
			local t = os.date("*t")
			local angles = { (t.hour % 12 + t.min / 60) * 30, t.min * 6, t.sec * 6 }
			for i, h in ipairs(hands) do
				local a = math.rad(angles[i])
				h.f.Position = UDim2.fromOffset(cx + math.sin(a) * h.len / 2, cy - math.cos(a) * h.len / 2)
				h.f.Rotation = angles[i]
			end
		end
		set()
		task.spawn(function()
			while p.Parent and task.wait(1) do set() end
		end)
	end

	local Icons = {
		Settings = function(i)
			grad(i, rgb(190, 192, 198), rgb(95, 97, 104))
			for k = 0, 7 do bar(i, 33, 33, 7, 52, rgb(45, 45, 50), k * 22.5) end
			dot(i, 33, 33, 44, rgb(45, 45, 50))
			dot(i, 33, 33, 35, rgb(215, 216, 222))
			for k = 0, 2 do bar(i, 33, 33, 4, 35, rgb(45, 45, 50), k * 60) end
			dot(i, 33, 33, 12, rgb(45, 45, 50))
			dot(i, 33, 33, 5, rgb(215, 216, 222))
		end,
		Themes = function(i)
			local colors = { rgb(255, 149, 0), rgb(255, 204, 0), rgb(120, 200, 65), rgb(50, 190, 170),
				rgb(60, 140, 240), rgb(130, 100, 220), rgb(215, 90, 180), rgb(245, 75, 75) }
			for k, c in ipairs(colors) do
				local a = math.rad((k - 1) * 45)
				local x, y = 33 + math.sin(a) * 14, 33 - math.cos(a) * 14
				local petal = bar(i, x, y, 17, 27, c, (k - 1) * 45, 9)
				petal.BackgroundTransparency = 0.2
			end
		end,
		Configs = function(i)
			box(i, 11, 17, 22, 12, rgb(60, 170, 245), 4)
			box(i, 11, 22, 44, 30, rgb(60, 170, 245), 6)
			grad(box(i, 11, 27, 44, 25, white, 6), rgb(120, 210, 255), rgb(30, 140, 235))
		end,
		Calculator = function(i)
			grad(i, rgb(70, 70, 74), rgb(20, 20, 22))
			for row = 0, 2 do
				for col = 0, 2 do
					dot(i, 17 + col * 16, 17 + row * 16, 13, col == 2 and rgb(255, 149, 0) or rgb(165, 165, 170))
				end
			end
		end,
		Clock = function(i)
			grad(i, rgb(45, 45, 48), black)
			clockFace(i, 33, 33, 56)
		end,
		Notes = function(i)
			grad(box(i, 0, 0, 66, 21, white, 15), rgb(255, 222, 70), rgb(255, 196, 0))
			box(i, 0, 12, 66, 9, rgb(255, 196, 0))
			for k = 0, 3 do box(i, 9, 29 + k * 9, 48, 1, rgb(190, 190, 195)) end
		end,
	}

	local function styleIcon(cell, name)
		local icon
		for _, c in ipairs(cell:GetChildren()) do
			if c:IsA("Frame") then icon = c break end
		end
		if not icon then return end
		local round = icon:FindFirstChildOfClass("UICorner")
		if round then round.CornerRadius = UDim.new(0, 15) end
		local draw = Icons[name]
		if not draw then return end
		for _, c in ipairs(icon:GetChildren()) do
			if c:IsA("UIGradient") or c:IsA("TextLabel") then c:Destroy() end
		end
		icon.BackgroundColor3 = white
		draw(icon)
	end

	-- overlap fixes: titles no longer run into values
	local function lastRow(section)
		for _, c in ipairs(section.card:GetChildren()) do
			if c:IsA("Frame") and c.LayoutOrder == section.count then return c end
		end
	end
	for method, width in pairs({ AddSlider = 220, AddDropdown = 158, AddMultiDropdown = 148, AddProgress = 220 }) do
		local old = Section[method]
		Section[method] = function(self, ...)
			local result = old(self, ...)
			local title = lastRow(self):FindFirstChildOfClass("TextLabel")
			title.Size = UDim2.new(0, width, title.Size.Y.Scale, title.Size.Y.Offset)
			return result
		end
	end
	local oldLabel = Section.AddLabel
	function Section:AddLabel(str)
		local result = oldLabel(self, str)
		local row = lastRow(self)
		local label = row:FindFirstChildOfClass("TextLabel")
		row.AutomaticSize, label.AutomaticSize = Enum.AutomaticSize.Y, Enum.AutomaticSize.Y
		label.TextTruncate = Enum.TextTruncate.None
		return result
	end

	-- Dynamic Island: works with phone open or closed
	function Library:Notify(title, body, time)
		if not self.Gui or not self.Screen then return end
		self.History = self.History or {}
		table.insert(self.History, 1, { title = tostring(title), body = tostring(body or ""), at = os.date("%H:%M") })
		if #self.History > 20 then table.remove(self.History) end
		if self.Silent then return end
		if self.banner then self.banner:Destroy() end

		local open = self.Screen.Parent.Visible
		local b = box(open and self.Screen or self.Gui, 0, 0, 124, 36, black, 30)
		b.AnchorPoint, b.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 11)
		b.ZIndex, b.ClipsDescendants = 50, true
		self.banner = b

		local app = box(b, 16, 17, 42, 42, white, 11)
		grad(app, rgb(90, 200, 250), rgb(10, 110, 255))
		text(app, tostring(title):sub(1, 1), 0, 0, 42, 42, 22, white, Enum.TextXAlignment.Center, true)
		local head = text(b, title, 70, 17, 230, 20, 16, white, nil, true)
		local sub = text(b, body or "", 70, 39, 280, 20, 14, rgb(170, 170, 175))
		local now = text(b, "now", 310, 17, 42, 20, 13, rgb(130, 130, 135), Enum.TextXAlignment.Right)
		app.Visible = false
		for _, l in ipairs({ head, sub, now }) do
			l.TextTransparency = 1
			tween(l, 0.5, { TextTransparency = 0 })
		end
		task.delay(0.12, function() app.Visible = true end)
		tween(b, 0.55, { Size = UDim2.fromOffset(370, 76) }, Back)

		task.delay(time or 3, function()
			if not b.Parent then return end
			for _, c in ipairs(b:GetChildren()) do
				if c:IsA("GuiObject") then c.Visible = false end
			end
			tween(b, 0.4, { Size = UDim2.fromOffset(124, 36) }, Out)
			task.delay(0.3, function()
				if not open then tween(b, 0.25, { Position = UDim2.new(0.5, 0, 0, -50) }) end
				task.delay(0.3, function() b:Destroy() end)
			end)
		end)
	end

	local function swoosh(parent)
		for _, s in ipairs({ { 40, 300, 300, 700, 35 }, { 330, 520, 260, 760, 48 }, { 190, 760, 380, 420, 20 } }) do
			local f = bar(parent, s[1], s[2], s[3], s[4], white, s[5], 150)
			new("UIGradient", { Rotation = 20, Transparency = NumberSequence.new(0.72, 1) }, f)
		end
	end

	local previous = Library.CreatePhone
	function Library:CreatePhone(config)
		local Phone = previous(self, config)
		local screen, gui = self.Screen, self.Gui
		local body = screen.Parent

		-- SF-like font everywhere
		local function font(o)
			if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
				o.Font = o.Font == Enum.Font.GothamBold and Enum.Font.BuilderSansBold or Enum.Font.BuilderSansMedium
			end
		end
		for _, o in ipairs(gui:GetDescendants()) do font(o) end
		connect(gui.DescendantAdded, font)

		local grid, dock, lock, wall
		for _, c in ipairs(screen:GetChildren()) do
			if c:IsA("TextButton") and c.ZIndex == 15 then lock = c end
			if c:IsA("Frame") and c:FindFirstChildOfClass("UIGradient") then wall = c end
			for _, g in ipairs(c:GetChildren()) do
				if g:FindFirstChildOfClass("UIGridLayout") then grid = g end
				local list = g:FindFirstChildOfClass("UIListLayout")
				if list and list.FillDirection == Enum.FillDirection.Horizontal then dock = g end
			end
		end

		swoosh(wall)

		-- lock screen was see-through (icons overlapped the clock)
		lock.BackgroundTransparency, lock.BackgroundColor3 = 0, white
		local lockGrad = new("UIGradient", { Rotation = 65, Color = self.WallGradient.Color }, lock)
		connect(self.WallGradient:GetPropertyChangedSignal("Color"), function() lockGrad.Color = self.WallGradient.Color end)
		local art = box(lock, 0, 0, W, H, white, 56, 1)
		art.ZIndex = 0
		swoosh(art)

		new("UIStroke", { Color = white, Transparency = 0.65, Thickness = 1 }, dock)

		-- widgets
		local home = grid.Parent
		grid.Position, grid.Size = UDim2.fromOffset(24, 268), UDim2.fromOffset(342, 420)
		local cal = box(home, 22, 72, 164, 164, white, 24)
		local day = text(cal, "", 16, 14, 132, 20, 15, rgb(255, 59, 48), nil, true)
		local num = text(cal, "", 16, 34, 132, 52, 46, black)
		text(cal, "No Events Today", 16, 124, 140, 22, 15, rgb(130, 130, 135))
		local function date()
			day.Text, num.Text = string.upper(os.date("%A")), tostring(tonumber(os.date("%d")))
		end
		date()
		local clock = box(home, 204, 72, 164, 164, rgb(28, 28, 30), 24)
		clockFace(clock, 82, 82, 140)
		text(home, "Calendar", 22, 240, 164, 18, 12, white, Enum.TextXAlignment.Center)
		text(home, "Clock", 204, 240, 164, 18, 12, white, Enum.TextXAlignment.Center)

		-- real icons, old and future apps
		for _, holder in ipairs({ grid, dock }) do
			for _, cell in ipairs(holder:GetChildren()) do
				if cell:IsA("Frame") then
					local app = Phone.List[cell.LayoutOrder]
					if app then styleIcon(cell, app.name) end
				end
			end
		end
		local addApp = Phone.AddApp
		function Phone:AddApp(name, info)
			local app = addApp(self, name, info)
			for _, holder in ipairs({ grid, dock }) do
				for _, cell in ipairs(holder:GetChildren()) do
					if cell:IsA("Frame") and cell.LayoutOrder == self.count then styleIcon(cell, name) end
				end
			end
			return app
		end

		-- new open animation: spring up, then screen wakes
		local sleep = box(screen, 0, 0, W, H, black, 56)
		sleep.ZIndex, sleep.Active = 48, false
		connect(body:GetPropertyChangedSignal("Visible"), function()
			if not body.Visible then return end
			date()
			sleep.Visible, sleep.BackgroundTransparency = true, 0
			task.defer(function()
				body.Position, body.Rotation = UDim2.fromScale(0.5, 1.6), 9
				tween(body, 0.8, { Position = UDim2.fromScale(0.5, 0.5), Rotation = 0 }, Back)
				task.delay(0.35 / math.max(Library.AnimSpeed, 0.1), function()
					tween(sleep, 0.45, { BackgroundTransparency = 1 })
					task.delay(0.5 / math.max(Library.AnimSpeed, 0.1), function() sleep.Visible = false end)
				end)
			end)
		end)

		return Phone
	end
end

return Library
