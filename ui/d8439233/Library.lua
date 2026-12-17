--!nonstrict

if getgenv and getgenv().Library and getgenv().Library.Unload then
	pcall(function()
		getgenv().Library:Unload()
	end)
end

local cloneref = cloneref or clonereference or function(instance)
	return instance
end
local Services = setmetatable({}, {
	__index = function(self, name)
		local success, result = pcall(game.GetService, game, name)
		if success then
			local service = cloneref(result)
			rawset(self, name, service)
			return service
		end
		warn("Invalid Service: " .. tostring(name))
	end,
})

local UserInputService = Services.UserInputService
local RunService = Services.RunService
local TweenService = Services.TweenService
local Players = Services.Players
local TextService = Services.TextService
local GuiService = Services.GuiService

local getgenv = getgenv or function()
	return shared
end
local protectgui = protectgui or function() end
local gethui = gethui or function()
	return Services.CoreGui
end
local setclipboard = setclipboard or function() end

local LocalPlayer = Players.LocalPlayer or Players.PlayerAdded:Wait()
local Mouse = cloneref(LocalPlayer:GetMouse())
local OriginalMouseIconEnabled = UserInputService.MouseIconEnabled

local PIXEL_FONT = "rbxassetid://12187371840"
local DEFAULT_FONT = "Jura"
local FONT = Font.fromEnum(Enum.Font[DEFAULT_FONT])

local Scheme = {
	Border = Color3.fromRGB(0, 0, 0),
	Outline = Color3.fromRGB(10, 10, 10),
	Accent = Color3.fromRGB(195, 33, 72),
	Body = Color3.fromRGB(20, 20, 20),
	Inline = Color3.fromRGB(30, 30, 30),
	FontColor = Color3.fromRGB(200, 200, 200),
	DimColor = Color3.fromRGB(170, 170, 170),
	Dark = Color3.fromRGB(8, 8, 8),
	DarkBorder = Color3.fromRGB(19, 19, 19),
	Element = Color3.fromRGB(38, 38, 38),
	ElementBorder = Color3.fromRGB(56, 56, 56),
	ElementFill = Color3.fromRGB(22, 22, 22),
	Pop = Color3.fromRGB(50, 50, 50),
	White = Color3.fromRGB(255, 255, 255),
	Divider = Color3.fromRGB(32, 32, 38),
	-- semantic warning colors; deliberately not in MasterShades so they stay constant across theme swaps
	Red = Color3.fromRGB(225, 65, 65),
	Orange = Color3.fromRGB(235, 145, 40),

	MainColor = Color3.fromRGB(38, 38, 38),
	AccentColor = Color3.fromRGB(195, 33, 72),
	BackgroundColor = Color3.fromRGB(20, 20, 20),
	OutlineColor = Color3.fromRGB(56, 56, 56),
}

local ColorProps = {
	BackgroundColor3 = true,
	TextColor3 = true,
	BorderColor3 = true,
	ScrollBarImageColor3 = true,
	ImageColor3 = true,
	PlaceholderColor3 = true,
	Color = true,
}

local MasterShades = {
	{ "Accent", "AccentColor", 0, 0, 0 },
	{ "FontColor", "FontColor", 0, 0, 0 },
	{ "DimColor", "FontColor", -30, -30, -30 },
	{ "Body", "BackgroundColor", 0, 0, 0 },
	{ "Dark", "BackgroundColor", -12, -12, -12 },
	{ "Inline", "BackgroundColor", 10, 10, 10 },
	{ "Outline", "BackgroundColor", -10, -10, -10 },
	{ "ElementFill", "BackgroundColor", 2, 2, 2 },
	{ "DarkBorder", "BackgroundColor", -1, -1, -1 },
	{ "Element", "MainColor", 0, 0, 0 },
	{ "Pop", "MainColor", 12, 12, 12 },
	{ "Border", "OutlineColor", -56, -56, -56 },
	{ "ElementBorder", "OutlineColor", 0, 0, 0 },
	{ "Divider", "OutlineColor", -24, -24, -18 },
}
local function byteOf(channel)
	return math.floor(channel * 255 + 0.5)
end
local function deriveScheme()
	for _, d in MasterShades do
		local master = Scheme[d[2]]
		if typeof(master) == "Color3" then
			Scheme[d[1]] = Color3.fromRGB(
				math.clamp(byteOf(master.R) + d[3], 0, 255),
				math.clamp(byteOf(master.G) + d[4], 0, 255),
				math.clamp(byteOf(master.B) + d[5], 0, 255)
			)
		end
	end
end

local Library = {
	Version = "1.0.0",
	Scheme = Scheme,
	Toggled = false,
	Unloaded = false,
	IsRobloxFocused = true,

	ToggleKeybind = Enum.KeyCode.RightControl,
	ShowCustomCursor = false,
	NotifySide = "Left",

	TweenInfo = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),

	Toggles = {},
	Options = {},

	Registry = {},
	Signals = {},
	UnloadSignals = {},

	Tabs = {},
	ActiveTab = nil,

	KeybindRows = {},

	SearchIndex = {},
	SearchBoxes = {},
	Searching = false,

	ScreenGui = nil,
	GuiScale = 1,
	ShowCursorBinding = string.sub(tostring({}), 8),
}

local Templates = {
	Frame = { BorderSizePixel = 0 },
	ScrollingFrame = { BorderSizePixel = 0 },
	ImageLabel = { BackgroundTransparency = 1, BorderSizePixel = 0 },
	TextLabel = { BorderSizePixel = 0, FontFace = FONT, RichText = false, TextSize = 12 },
	TextButton = { BorderSizePixel = 0, FontFace = FONT, AutoButtonColor = false, TextSize = 12 },
	TextBox = { BorderSizePixel = 0, FontFace = FONT, TextSize = 12, ClearTextOnFocus = false },
	UIListLayout = { SortOrder = Enum.SortOrder.LayoutOrder },
}

local function FillInstance(instance, props)
	local themeProps = Library.Registry[instance]
	for key, value in props do
		if key == "Parent" then
			continue
		end
		if ColorProps[key] and typeof(value) == "string" then
			themeProps = themeProps or {}
			themeProps[key] = value
			value = Scheme[value]
		end
		instance[key] = value
	end
	if themeProps then
		Library.Registry[instance] = themeProps
	end
end

local function New(class, props)
	local instance = Instance.new(class)
	if Templates[class] then
		FillInstance(instance, Templates[class])
	end
	if props then
		FillInstance(instance, props)
		if props.Parent then
			instance.Parent = props.Parent
		end
	end
	return instance
end

function Library:AddToRegistry(instance, properties)
	Library.Registry[instance] = properties
end

function Library:RemoveFromRegistry(instance)
	Library.Registry[instance] = nil
end

function Library:UpdateColorsUsingRegistry()
	deriveScheme()
	for instance, properties in Library.Registry do
		for property, key in properties do
			local value = Scheme[key]
			if value ~= nil then
				pcall(function()
					instance[property] = value
				end)
			end
		end
	end
end

function Library:SetAccent(color)
	Scheme.AccentColor = color
	Library:UpdateColorsUsingRegistry()
end

function Library:SetFont(font)
	if type(font) == "string" then
		if font == "Sentinel" then
			font = Font.new(PIXEL_FONT)
		else
			local ok, resolved = pcall(function()
				return Font.fromEnum(Enum.Font[font])
			end)
			font = ok and resolved or nil
		end
	elseif typeof(font) == "EnumItem" then
		font = Font.fromEnum(font)
	end
	if typeof(font) ~= "Font" then
		return
	end
	Library.Font = font
	Templates.TextLabel.FontFace = font
	Templates.TextButton.FontFace = font
	Templates.TextBox.FontFace = font
	if not Library.ScreenGui then
		return
	end
	for _, inst in Library.ScreenGui:GetDescendants() do
		if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
			pcall(function()
				inst.FontFace = font
			end)
		end
	end
end

-- windows that size their own text by how big they are dragged register here, so a font size loaded from a config never shrinks them back
Library.FontSizeHooks = {}

-- rows, buttons and headers are all fixed pixel heights, so past the middle teens the glyphs simply outgrow them; GUI Scale is what makes the whole menu bigger
function Library:SetFontSize(size)
	size = math.clamp(math.floor(tonumber(size) or 12), 8, 16)
	Library.FontSize = size
	Templates.TextLabel.TextSize = size
	Templates.TextButton.TextSize = size
	Templates.TextBox.TextSize = size
	if not Library.ScreenGui then
		return
	end
	for _, inst in Library.ScreenGui:GetDescendants() do
		if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
			pcall(function()
				inst.TextSize = size
			end)
		end
	end
	for _, hook in Library.FontSizeHooks do
		pcall(hook)
	end
end

local ScaleRoots = {}

-- one UIScale per top level window rather than one over everything, since a UIScale does not touch its own frame's Position and dragging stays in screen pixels
local function ScaleRoot(frame)
	local scale = New("UIScale", { Parent = frame, Scale = Library.GuiScale or 1 })
	table.insert(ScaleRoots, scale)
	return scale
end

function Library:SetGuiScale(scale)
	scale = math.clamp(tonumber(scale) or 1, 0.5, 2)
	Library.GuiScale = scale
	for i = #ScaleRoots, 1, -1 do
		local root = ScaleRoots[i]
		if root.Parent == nil then
			table.remove(ScaleRoots, i)
		else
			root.Scale = scale
		end
	end
	return scale
end

local function IsMouseInput(input, includeM2)
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or (includeM2 == true and input.UserInputType == Enum.UserInputType.MouseButton2)
		or input.UserInputType == Enum.UserInputType.Touch
end
local function IsClickInput(input, includeM2)
	return IsMouseInput(input, includeM2)
		and input.UserInputState == Enum.UserInputState.Begin
		and Library.IsRobloxFocused
end
local function IsHoverInput(input)
	return (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch)
		and input.UserInputState == Enum.UserInputState.Change
end
local function IsDragInput(input)
	return IsMouseInput(input)
		and (input.UserInputState == Enum.UserInputState.Begin or input.UserInputState == Enum.UserInputState.Change)
		and Library.IsRobloxFocused
end

local function Round(value, rounding)
	rounding = rounding or 0
	if rounding == 0 then
		return math.floor(value + 0.5)
	end
	local mult = 10 ^ rounding
	return math.floor(value * mult + 0.5) / mult
end

local function Trim(text)
	return text:match("^%s*(.-)%s*$")
end

local DISABLED_TEXT_FADE = 0.6
local DISABLED_FILL_FADE = 0.65

-- recolor by scheme key and repoint the registry so the color survives theme swaps
local function SetSchemeText(label, key, fallbackKey)
	key = key or fallbackKey
	local color = Scheme[key]
	if color == nil then
		return
	end
	label.TextColor3 = color
	local reg = Library.Registry[label]
	if not reg then
		reg = {}
		Library.Registry[label] = reg
	end
	reg.TextColor3 = key
end

-- greys via transparency only (never color props) so it can't fight the theme registry; fully reversible
local function MakeDisableable(handle, fades, setInteractive)
	handle.Disabled = handle.Disabled == true
	function handle:SetDisabled(state)
		state = state and true or false
		self.Disabled = state
		for _, f in fades do
			pcall(function()
				f[1][f[2]] = state and f[3] or f[4]
			end)
		end
		if setInteractive then
			setInteractive(not state)
		end
	end
end

local function MakeRecolorable(handle, label, defaultKey)
	handle.TextLabel = label
	handle.DefaultTextKey = defaultKey or "FontColor"
	function handle:SetTextColorKey(key)
		SetSchemeText(label, key, self.DefaultTextKey)
	end
end

function Library:GiveSignal(connection)
	local t = typeof(connection)
	if connection and (t == "RBXScriptConnection" or t == "RBXScriptSignal") then
		table.insert(Library.Signals, connection)
	end
	return connection
end

function Library:SafeCallback(func, ...)
	if typeof(func) ~= "function" then
		return
	end
	local args = { ... }
	local ok, err = pcall(function()
		return func(table.unpack(args))
	end)
	if not ok then
		warn("[Sentinel] callback error: " .. tostring(err))
	end
end

function Library:MouseIsOverFrame(frame, position)
	local pos, size = frame.AbsolutePosition, frame.AbsoluteSize
	return position.X >= pos.X
		and position.X <= pos.X + size.X
		and position.Y >= pos.Y
		and position.Y <= pos.Y + size.Y
end

function Library:Validate(table_, template)
	if typeof(table_) ~= "table" then
		table_ = {}
	end
	for key, value in template do
		if typeof(key) == "number" then
			continue
		end
		if typeof(value) == "table" then
			table_[key] = Library:Validate(table_[key], value)
		elseif table_[key] == nil then
			table_[key] = value
		end
	end
	return table_
end

local KeyShortNames = {
	[Enum.KeyCode.LeftControl] = "lc",
	[Enum.KeyCode.RightControl] = "rc",
	[Enum.KeyCode.LeftShift] = "ls",
	[Enum.KeyCode.RightShift] = "rs",
	[Enum.KeyCode.LeftAlt] = "la",
	[Enum.KeyCode.RightAlt] = "ra",
	[Enum.KeyCode.Space] = "space",
	[Enum.UserInputType.MouseButton1] = "mb1",
	[Enum.UserInputType.MouseButton2] = "mb2",
	[Enum.UserInputType.MouseButton3] = "mb3",
}
function Library:GetKeyString(key)
	if KeyShortNames[key] then
		return KeyShortNames[key]
	end
	if typeof(key) == "EnumItem" then
		return key.Name:lower()
	end
	return tostring(key):lower()
end

local WindowShells = {}
-- an editor window has to swallow every press its own controls do not, or a press on its rows lands on the window below and on the game's own M1
local function MakeWindowShell(parent, size, position, titleText, sinks)
	local Outline = New("Frame", {
		Parent = parent,
		BackgroundColor3 = "Outline",
		BorderColor3 = "Border",
		Position = position or UDim2.fromOffset(0, 0),
		Size = size,
		Active = sinks == true,
	})
	if sinks then
		-- Active only keeps a press out of the 3D world, a button in a window underneath still hovers and clicks unless a button covers it
		New("TextButton", {
			Parent = Outline,
			Name = "InputSink",
			Text = "",
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Selectable = false,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 0,
		})
	end
	if parent == Library.ScreenGui then
		ScaleRoot(Outline)
		table.insert(WindowShells, Outline)
	end
	local Accent = New("Frame", {
		Parent = Outline,
		BackgroundColor3 = "Accent",
		BorderColor3 = "Border",
		Position = UDim2.fromOffset(1, 1),
		Size = UDim2.new(1, -2, 1, -2),
	})
	local Body = New("Frame", {
		Parent = Accent,
		BackgroundColor3 = "Body",
		BorderColor3 = "Border",
		BackgroundTransparency = 0.76,
		Position = UDim2.fromOffset(1, 1),
		Size = UDim2.new(1, -2, 1, -2),
	})
	New("UIPadding", {
		Parent = Body,
		PaddingTop = UDim.new(0, 2),
		PaddingBottom = UDim.new(0, 4),
		PaddingLeft = UDim.new(0, 4),
		PaddingRight = UDim.new(0, 4),
	})
	local Title
	if titleText then
		Title = New("TextLabel", {
			Parent = Body,
			Name = "Title",
			Text = titleText,
			TextColor3 = "FontColor",
			TextStrokeTransparency = 0,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 12),
			Position = UDim2.fromOffset(0, 2),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Interactable = false,
		})
	end
	return { Outline = Outline, Accent = Accent, Body = Body, Title = Title }
end

local function MakePanel(parent, size, position)
	local Outline = New("Frame", {
		Parent = parent,
		BackgroundColor3 = "Outline",
		BorderColor3 = "Border",
		Size = size,
		Position = position or UDim2.fromOffset(0, 0),
	})
	local Inline = New("Frame", {
		Parent = Outline,
		BackgroundColor3 = "Inline",
		BorderColor3 = "Border",
		Position = UDim2.fromOffset(1, 1),
		Size = UDim2.new(1, -2, 1, -2),
		ZIndex = 2,
	})
	local Body = New("Frame", {
		Parent = Inline,
		BackgroundColor3 = "Body",
		BorderColor3 = "Border",
		Position = UDim2.fromOffset(1, 1),
		Size = UDim2.new(1, -2, 1, -2),
	})
	return Outline, Inline, Body
end

local function ParentUI(ui)
	pcall(protectgui, ui)
	local ok = pcall(function()
		ui.Parent = gethui()
	end)
	if not (ok and ui.Parent) then
		ui.Parent = LocalPlayer:WaitForChild("PlayerGui")
	end
end

local ScreenGui = New("ScreenGui", {
	Name = "\0" .. string.rep(" ", 6),
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	ResetOnSpawn = false,
	DisplayOrder = 999,
})
ParentUI(ScreenGui)
Library.ScreenGui = ScreenGui

Library:GiveSignal(ScreenGui.DescendantRemoving:Connect(function(instance)
	if Library.Registry[instance] then
		Library.Registry[instance] = nil
	end
end))

-- Drawing-based cursor in true screen space; the tip (PointA) lands exactly on the OS cursor
local Cursor, CursorOutline
do
	if Drawing then
		Cursor = Drawing.new("Triangle")
		Cursor.Filled = true
		Cursor.Thickness = 1
		Cursor.Color = Color3.fromRGB(255, 255, 255)
		Cursor.Visible = false
		Cursor.ZIndex = 11000
		CursorOutline = Drawing.new("Triangle")
		CursorOutline.Filled = false
		CursorOutline.Thickness = 1
		CursorOutline.Color = Color3.fromRGB(0, 0, 0)
		CursorOutline.Visible = false
		CursorOutline.ZIndex = 11001
	end
end
Library.Cursor = Cursor

local function drawCursor(visible)
	if not Cursor then
		return
	end
	if visible then
		local m = UserInputService:GetMouseLocation()
		local a = Vector2.new(m.X, m.Y)
		local b = Vector2.new(m.X + 14, m.Y + 5)
		local c = Vector2.new(m.X + 5, m.Y + 14)
		Cursor.PointA, Cursor.PointB, Cursor.PointC = a, b, c
		if CursorOutline then
			CursorOutline.PointA, CursorOutline.PointB, CursorOutline.PointC = a, b, c
		end
	end
	Cursor.Visible = visible
	if CursorOutline then
		CursorOutline.Visible = visible
	end
end

local Draggables = {}
local function KeepReachable(ui)
	local area = ScreenGui.AbsoluteSize
	if area.X < 100 or area.Y < 100 or not ui.Parent then
		return
	end
	local px, py = ui.AbsolutePosition.X - ScreenGui.AbsolutePosition.X, ui.AbsolutePosition.Y - ScreenGui.AbsolutePosition.Y
	local half = ui.AbsoluteSize.X / 2
	local dx = math.round(math.clamp(px, -half, math.max(-half, area.X - half)) - px)
	local dy = math.round(math.clamp(py, 0, math.max(0, area.Y - 24)) - py)
	if dx ~= 0 or dy ~= 0 then
		local p = ui.Position
		ui.Position = UDim2.new(p.X.Scale, p.X.Offset + dx, p.Y.Scale, p.Y.Offset + dy)
	end
end
Library:GiveSignal(ScreenGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	for i = #Draggables, 1, -1 do
		local ui = Draggables[i]
		if ui.Parent == nil then
			table.remove(Draggables, i)
		else
			KeepReachable(ui)
		end
	end
end))

function Library:MakeDraggable(ui, dragFrame, isMainWindow)
	local startPos, framePos
	local dragging = false
	local changed
	table.insert(Draggables, ui)
	KeepReachable(ui)

	dragFrame.InputBegan:Connect(function(input)
		if not IsClickInput(input) then
			return
		end
		startPos = input.Position
		framePos = ui.Position
		dragging = true
		changed = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				dragging = false
				if changed then
					changed:Disconnect()
					changed = nil
				end
			end
		end)
	end)

	Library:GiveSignal(UserInputService.InputChanged:Connect(function(input)
		if (isMainWindow and not Library.Toggled) or not (ScreenGui and ScreenGui.Parent) then
			dragging = false
			return
		end
		if dragging and IsHoverInput(input) then
			local delta = input.Position - startPos
			if isMainWindow then
				Library.WindowMoved = true
			end
			ui.Position = UDim2.new(
				framePos.X.Scale,
				framePos.X.Offset + delta.X,
				framePos.Y.Scale,
				framePos.Y.Offset + delta.Y
			)
			KeepReachable(ui)
		end
	end))
end

-- drag a corner handle to resize `ui`, clamped to min/max; returns a clamped setSize(w, h)
function Library:MakeResizable(ui, handle, minSize, maxSize)
	minSize = minSize or Vector2.new(120, 80)
	maxSize = maxSize or Vector2.new(800, 600)

	local function setSize(w, h)
		w = math.clamp(w, minSize.X, maxSize.X)
		h = math.clamp(h, minSize.Y, maxSize.Y)
		ui.Size = UDim2.fromOffset(w, h)
		return w, h
	end

	local startPos, startSize
	local resizing = false
	local changed

	handle.InputBegan:Connect(function(input)
		if not IsClickInput(input) then
			return
		end
		startPos = input.Position
		startSize = ui.Size
		resizing = true
		changed = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				resizing = false
				if changed then
					changed:Disconnect()
					changed = nil
				end
			end
		end)
	end)

	Library:GiveSignal(UserInputService.InputChanged:Connect(function(input)
		if not (ScreenGui and ScreenGui.Parent) then
			resizing = false
			return
		end
		if resizing and IsHoverInput(input) then
			local delta = input.Position - startPos
			setSize(startSize.X.Offset + delta.X, startSize.Y.Offset + delta.Y)
		end
	end))

	return setSize
end

-- the grip lives inside the window it scales, so the drag is measured against the unscaled size: pulling the corner out a tenth of the width is a tenth more scale
function Library:MakeScalable(ui, handle)
	local startPos, startScale
	local scaling = false
	local changed

	handle.InputBegan:Connect(function(input)
		if not IsClickInput(input) then
			return
		end
		startPos = input.Position
		startScale = Library.GuiScale or 1
		scaling = true
		changed = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				scaling = false
				if changed then
					changed:Disconnect()
					changed = nil
				end
			end
		end)
	end)

	Library:GiveSignal(UserInputService.InputChanged:Connect(function(input)
		if not (ScreenGui and ScreenGui.Parent) then
			scaling = false
			return
		end
		if not (scaling and IsHoverInput(input)) then
			return
		end
		local width, height = ui.Size.X.Offset, ui.Size.Y.Offset
		if width <= 0 or height <= 0 then
			return
		end
		local delta = input.Position - startPos
		local applied = Library:SetGuiScale(startScale + (delta.X / width + delta.Y / height) / 2)
		if Library.Options.MenuGuiScale then
			Library.Options.MenuGuiScale:SetValue(applied)
		end
	end))
end

local CurrentMenu
function Library:MouseIsOverWindow(position)
	for i = #WindowShells, 1, -1 do
		local outline = WindowShells[i]
		if not outline.Parent then
			table.remove(WindowShells, i)
		elseif outline.Visible and self:MouseIsOverFrame(outline, position) then
			return true
		end
	end
	return CurrentMenu ~= nil and CurrentMenu.Menu.Visible and self:MouseIsOverFrame(CurrentMenu.Menu, position)
end

function Library:AddContextMenu(holder, size, offset, list)
	local Menu
	if list then
		Menu = New("ScrollingFrame", {
			Parent = ScreenGui,
			BackgroundTransparency = 1,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.fromOffset(0, 0),
			ScrollBarThickness = 0,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			Size = typeof(size) == "function" and size() or size,
			Visible = false,
			ZIndex = 50,
		})
	else
		Menu = New("Frame", {
			Parent = ScreenGui,
			BackgroundTransparency = 1,
			Size = typeof(size) == "function" and size() or size,
			Visible = false,
			ZIndex = 50,
		})
	end
	ScaleRoot(Menu)

	local Table = { Active = false, Holder = holder, Menu = Menu, Signal = nil, Size = size }

	local function reposition()
		local o = typeof(offset) == "function" and offset() or offset
		Menu.Position = UDim2.fromOffset(
			math.floor(holder.AbsolutePosition.X + o[1]),
			math.floor(holder.AbsolutePosition.Y + o[2])
		)
	end

	function Table:Open()
		if CurrentMenu == Table then
			return
		elseif CurrentMenu then
			CurrentMenu:Close()
		end
		CurrentMenu = Table
		Table.Active = true
		Menu.Size = typeof(Table.Size) == "function" and Table.Size() or Table.Size
		reposition()
		Menu.Visible = true
		Table.Signal = holder:GetPropertyChangedSignal("AbsolutePosition"):Connect(reposition)
	end

	function Table:Close()
		if CurrentMenu ~= Table then
			return
		end
		Menu.Visible = false
		if Table.Signal then
			Table.Signal:Disconnect()
			Table.Signal = nil
		end
		Table.Active = false
		CurrentMenu = nil
	end

	function Table:Toggle()
		if Table.Active then
			Table:Close()
		else
			Table:Open()
		end
	end

	function Table:SetSize(newSize)
		Table.Size = newSize
		Menu.Size = typeof(newSize) == "function" and newSize() or newSize
	end

	return Table
end

Library:GiveSignal(UserInputService.InputBegan:Connect(function(input)
	if Library.Unloaded then
		return
	end
	if IsClickInput(input, true) and CurrentMenu then
		local pos = input.Position
		if
			not (
				Library:MouseIsOverFrame(CurrentMenu.Menu, pos)
				or Library:MouseIsOverFrame(CurrentMenu.Holder, pos)
			)
		then
			CurrentMenu:Close()
		end
	end
end))

local TooltipFrame = New("Frame", {
	Parent = ScreenGui,
	BackgroundColor3 = "Dark",
	BorderColor3 = "DarkBorder",
	AutomaticSize = Enum.AutomaticSize.XY,
	Size = UDim2.fromOffset(0, 0),
	Visible = false,
	ZIndex = 60,
})
ScaleRoot(TooltipFrame)
New("UIPadding", {
	Parent = TooltipFrame,
	PaddingTop = UDim.new(0, 1),
	PaddingBottom = UDim.new(0, 1),
	PaddingLeft = UDim.new(0, 1),
	PaddingRight = UDim.new(0, 1),
})
local TooltipInner = New("Frame", {
	Parent = TooltipFrame,
	BackgroundColor3 = "Element",
	BorderColor3 = "ElementBorder",
	BorderSizePixel = 1,
	AutomaticSize = Enum.AutomaticSize.XY,
	Size = UDim2.fromOffset(0, 0),
	ZIndex = 60,
})
New("UIPadding", {
	Parent = TooltipInner,
	PaddingTop = UDim.new(0, 2),
	PaddingBottom = UDim.new(0, 4),
	PaddingLeft = UDim.new(0, 4),
	PaddingRight = UDim.new(0, 4),
})
local TooltipLabel = New("TextLabel", {
	Parent = TooltipInner,
	Text = "",
	TextColor3 = "FontColor",
	TextStrokeTransparency = 0,
	BackgroundTransparency = 1,
	AutomaticSize = Enum.AutomaticSize.XY,
	Size = UDim2.fromOffset(0, 14),
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 61,
})
local CurrentHover
function Library:AddTooltip(infoStr, hoverInstance)
	if typeof(infoStr) ~= "string" then
		return
	end
	local tip = { Signals = {} }
	local function doHover()
		if CurrentHover == hoverInstance or (CurrentMenu and Library:MouseIsOverFrame(CurrentMenu.Menu, Mouse)) then
			return
		end
		if not (Library.Toggled and Library:MouseIsOverFrame(hoverInstance, Mouse)) then
			return
		end
		CurrentHover = hoverInstance
		TooltipLabel.Text = infoStr
		while
			Library.Toggled
			and Library:MouseIsOverFrame(hoverInstance, Mouse)
			and not (CurrentMenu and Library:MouseIsOverFrame(CurrentMenu.Menu, Mouse))
		do
			TooltipFrame.Visible = true
			TooltipFrame.Position = UDim2.fromOffset(Mouse.X + 14, Mouse.Y + 12)
			RunService.RenderStepped:Wait()
		end
		TooltipFrame.Visible = false
		CurrentHover = nil
	end
	table.insert(tip.Signals, hoverInstance.MouseEnter:Connect(doHover))
	table.insert(tip.Signals, hoverInstance.MouseMoved:Connect(doHover))
	table.insert(
		tip.Signals,
		hoverInstance.MouseLeave:Connect(function()
			if CurrentHover == hoverInstance then
				TooltipFrame.Visible = false
				CurrentHover = nil
			end
		end)
	)
	function tip:Destroy()
		for _, c in tip.Signals do
			if c.Connected then
				c:Disconnect()
			end
		end
	end
	Library:OnUnload(function()
		tip:Destroy()
	end)
	return tip
end

local NotifyHolder, NotifyLayout
local function notifyOnLeft()
	-- lenient: "Left"/"left"/"LeftSide" all count as left, anything else is right
	return tostring(Library.NotifySide):lower():sub(1, 1) == "l"
end
local function positionNotifyHolder()
	if not NotifyHolder then
		return
	end
	local left = notifyOnLeft()
	NotifyHolder.AnchorPoint = Vector2.new(left and 0 or 1, 0)
	NotifyHolder.Position = left and UDim2.fromOffset(16, 16) or UDim2.new(1, -16, 0, 16)
	NotifyLayout.HorizontalAlignment = left and Enum.HorizontalAlignment.Left or Enum.HorizontalAlignment.Right
end
function Library:SetNotifySide(side)
	Library.NotifySide = side
	positionNotifyHolder()
end
function Library:Notify(info, time)
	local title, body, persist
	local richText = false
	if typeof(info) == "table" then
		title = info.Title
		body = info.Description
		persist = info.Persist == true
		richText = info.RichText == true
		if info.Time ~= nil then
			time = info.Time
		end
	else
		title = tostring(info)
	end
	-- a lone Description (no Title) renders as the single line
	if title == nil and body ~= nil then
		title, body = body, nil
	end
	title = title or ""

	if time == nil then
		time = 3
	end
	if type(time) ~= "number" or time <= 0 then
		persist = true
	end

	if not NotifyHolder then
		NotifyHolder = New("Frame", {
			Parent = ScreenGui,
			BackgroundTransparency = 1,
			Size = UDim2.new(0, 260, 1, -32),
			ZIndex = 200,
		})
		ScaleRoot(NotifyHolder)
		NotifyLayout = New("UIListLayout", {
			Parent = NotifyHolder,
			Padding = UDim.new(0, 8),
		})
	end
	positionNotifyHolder()
	local onLeft = notifyOnLeft()

	local outer = New("Frame", {
		Parent = NotifyHolder,
		BackgroundColor3 = "Dark",
		BorderColor3 = "DarkBorder",
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(0, 248, 0, 0),
		ZIndex = 200,
		Active = true,
	})
	New("UIPadding", {
		Parent = outer,
		PaddingTop = UDim.new(0, 1),
		PaddingBottom = UDim.new(0, 1),
		PaddingLeft = UDim.new(0, 1),
		PaddingRight = UDim.new(0, 1),
	})
	local inner = New("Frame", {
		Parent = outer,
		BackgroundColor3 = "Element",
		BorderColor3 = "ElementBorder",
		BorderSizePixel = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		-- centered so the 2px slack splits 1px/1px (even dark frame) instead of all landing on the right edge
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(1, -2, 0, 0),
		ZIndex = 200,
	})
	local content = New("Frame", {
		Parent = inner,
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		ZIndex = 201,
	})
	New("UIListLayout", { Parent = content, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3) })
	New("UIPadding", {
		Parent = content,
		PaddingTop = UDim.new(0, 7),
		PaddingBottom = UDim.new(0, 9),
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
	})

	local titleLabel = New("TextLabel", {
		Parent = content,
		Text = title,
		TextColor3 = "FontColor",
		TextStrokeTransparency = 0,
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 14),
		TextSize = 14,
		RichText = richText,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		LayoutOrder = 1,
		ZIndex = 201,
	})

	local bodyLabel
	if body and body ~= "" then
		bodyLabel = New("TextLabel", {
			Parent = content,
			Text = body,
			TextColor3 = "DimColor",
			TextStrokeTransparency = 0.5,
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 12),
			TextSize = 12,
			RichText = richText,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextWrapped = true,
			LayoutOrder = 2,
			ZIndex = 201,
		})
	end

	-- anchored to the notify side's edge so the bar empties toward the nearest screen edge
	local bar = New("Frame", {
		Parent = inner,
		BackgroundColor3 = "Accent",
		BorderColor3 = "Border",
		AnchorPoint = Vector2.new(onLeft and 0 or 1, 1),
		Position = onLeft and UDim2.new(0, 0, 1, 0) or UDim2.new(1, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 2),
		ZIndex = 202,
	})

	local handle = { Object = outer, Inner = inner, AccentBar = bar, TitleLabel = titleLabel, BodyLabel = bodyLabel }

	local drain, dismissConn
	local function dismiss()
		if dismissConn then
			dismissConn:Disconnect()
			dismissConn = nil
		end
		if drain then
			pcall(function()
				drain:Cancel()
			end)
		end
		pcall(function()
			outer:Destroy()
		end)
	end
	outer.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dismiss()
		end
	end)
	if not persist then
		drain = TweenService:Create(
			bar,
			TweenInfo.new(time, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut),
			{ Size = UDim2.new(0, 0, 0, 2) }
		)
		-- these used to go to GiveSignal and OnUnload, so every notification ever shown grew both lists for good and the unload closure held the destroyed frame alive through the tween
		dismissConn = drain.Completed:Connect(dismiss)
		drain:Play()
		handle.Tween = drain
	end

	return handle
end

local Funcs = {}
local BaseAddons = {}

local function applyTooltip(handle, info, instance)
	if info.Tooltip then
		Library:AddTooltip(info.Tooltip, instance)
	end
end

local function indexElement(self, row, text)
	if not (row and self and self.Record) then
		return
	end
	local entry = {
		Text = tostring(text or ""):lower(),
		Row = row,
		Reveal = self.Reveal,
		Tab = self.Tab,
		Record = self.Record,
		Column = self.Column,
		Dimmed = false,
	}
	table.insert(Library.SearchIndex, entry)
	table.insert(self.Record.Entries, entry)
	return entry
end

function Funcs:AddLabel(info, doesWrap)
	if typeof(info) == "string" then
		info = { Text = info, DoesWrap = doesWrap }
	end
	info = Library:Validate(info, { Text = "Label", DoesWrap = false, Visible = true })

	local Holder = New("Frame", {
		Parent = self.Container,
		Name = "Label",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 12),
		AutomaticSize = info.DoesWrap and Enum.AutomaticSize.Y or Enum.AutomaticSize.None,
		Visible = info.Visible,
	})
	local TextLabel = New("TextLabel", {
		Parent = Holder,
		Text = info.Text,
		TextColor3 = "DimColor",
		TextStrokeTransparency = 0.5,
		BackgroundTransparency = 1,
		Size = info.DoesWrap and UDim2.new(1, 0, 0, 12) or UDim2.fromOffset(0, 12),
		AutomaticSize = info.DoesWrap and Enum.AutomaticSize.Y or Enum.AutomaticSize.X,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = info.DoesWrap,
	})

	local Label = { Text = info.Text, Type = "Label", TextLabel = TextLabel, Holder = Holder, AddonContainer = nil }
	Label.SearchEntry = indexElement(self, Holder, info.Text)

	local Right = New("Frame", {
		Parent = Holder,
		Name = "RightContainer",
		BackgroundTransparency = 1,
		Position = UDim2.new(1, 0, 0, 1),
		Size = UDim2.fromOffset(0, 12),
	})
	New("UIListLayout", {
		Parent = Right,
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 3),
	})
	Label.AddonContainer = Right

	function Label:SetText(text)
		Label.Text = text
		TextLabel.Text = text
	end
	function Label:SetVisible(v)
		Holder.Visible = v
	end

	MakeRecolorable(Label, TextLabel, "DimColor")
	MakeDisableable(Label, {
		{ TextLabel, "TextTransparency", DISABLED_TEXT_FADE, 0 },
	})

	applyTooltip(Label, info, TextLabel)
	setmetatable(Label, { __index = BaseAddons })
	return Label
end

function Funcs:AddDivider()
	local Holder = New("Frame", {
		Parent = self.Container,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 5),
	})
	New("Frame", {
		Parent = Holder,
		BackgroundColor3 = "Divider",
		BorderColor3 = "Border",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, 0, 0, 1),
	})
	return { Type = "Divider", Holder = Holder }
end

function Funcs:AddButton(info, func)
	if typeof(info) == "string" then
		info = { Text = info, Func = func }
	end
	info = Library:Validate(info, { Text = "Button", Func = function() end, DoubleClick = false, Disabled = false })

	local Holder = New("Frame", {
		Parent = self.Container,
		Name = "Button",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 16),
	})
	New("UIListLayout", {
		Parent = Holder,
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 3),
	})

	local Button = { Type = "Button", Holder = Holder }
	local bases = {}

	local function makeSub(subInfo)
		local Wrapper = New("Frame", {
			Parent = Holder,
			BackgroundColor3 = "Border",
			BorderColor3 = "DarkBorder",
			Size = UDim2.fromScale(1, 1),
		})
		New("UIFlexItem", { Parent = Wrapper, FlexMode = Enum.UIFlexMode.Fill })
		local Base = New("TextButton", {
			Parent = Wrapper,
			Text = subInfo.Text,
			TextColor3 = "DimColor",
			TextStrokeTransparency = 0,
			BackgroundColor3 = "Element",
			BorderColor3 = "ElementBorder",
			BorderSizePixel = 1,
			Position = UDim2.fromOffset(2, 2),
			Size = UDim2.new(1, -4, 1, -4),
		})

		local Sub = { Text = subInfo.Text, Func = subInfo.Func, Base = Base }
		table.insert(bases, Base)
		local lastClick = 0
		Base.MouseButton1Click:Connect(function()
			if subInfo.Disabled then
				return
			end
			if subInfo.DoubleClick then
				local now = os.clock()
				if now - lastClick > 0.4 then
					lastClick = now
					Base.Text = "are you sure?"
					return
				end
				Base.Text = subInfo.Text
			end
			Library:SafeCallback(Sub.Func)
		end)
		Base.MouseEnter:Connect(function()
			Base.BackgroundColor3 = Library.Scheme.ElementBorder
		end)
		Base.MouseLeave:Connect(function()
			Base.BackgroundColor3 = Library.Scheme.Element
			if subInfo.DoubleClick then
				Base.Text = subInfo.Text
			end
		end)
		function Sub:SetText(text)
			Sub.Text = text
			Base.Text = text
		end
		applyTooltip(Sub, subInfo, Base)
		return Sub
	end

	local main = makeSub(info)
	indexElement(self, Holder, info.Text)
	Button.SetText = function(_, text)
		main:SetText(text)
	end

	MakeRecolorable(Button, main.Base, "DimColor")
	local buttonFades = {}
	for _, b in bases do
		table.insert(buttonFades, { b, "TextTransparency", DISABLED_TEXT_FADE, 0 })
		table.insert(buttonFades, { b, "BackgroundTransparency", DISABLED_FILL_FADE, 0 })
	end
	MakeDisableable(Button, buttonFades, function(on)
		for _, b in bases do
			b.Interactable = on
		end
	end)
	if info.Disabled then
		Button:SetDisabled(true)
	end

	function Button:AddButton(subInfo, subFunc)
		if typeof(subInfo) == "string" then
			subInfo = { Text = subInfo, Func = subFunc }
		end
		subInfo = Library:Validate(subInfo, { Text = "Button", Func = function() end, DoubleClick = false, Disabled = false })
		return makeSub(subInfo)
	end

	return Button
end

function Funcs:AddToggle(idx, info)
	info = Library:Validate(info, {
		Text = "Toggle",
		Default = false,
		Callback = function() end,
		Changed = function() end,
		Disabled = false,
		Visible = true,
	})

	local Toggle = {
		Value = info.Default and true or false,
		Type = "Toggle",
		Text = info.Text,
		Callback = info.Callback,
		Changed = info.Changed,
		Addons = {},
		OnChangedFns = {},
	}

	local Holder = New("TextButton", {
		Parent = self.Container,
		Name = "Toggle",
		Text = "",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 14),
		Visible = info.Visible,
	})

	local Box = New("TextButton", {
		Parent = Holder,
		Text = "",
		BackgroundColor3 = "Dark",
		BorderColor3 = "DarkBorder",
		Position = UDim2.fromOffset(0, 1),
		Size = UDim2.fromOffset(10, 10),
	})
	local Inner = New("Frame", {
		Parent = Box,
		BackgroundColor3 = "ElementFill",
		BorderColor3 = "ElementBorder",
		BorderSizePixel = 1,
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
	})
	local Fill = New("Frame", {
		Parent = Inner,
		BackgroundColor3 = "Accent",
		BorderColor3 = "Border",
		Size = UDim2.fromScale(1, 1),
		Visible = Toggle.Value,
	})

	local Label = New("TextLabel", {
		Parent = Holder,
		Name = "Text",
		Text = info.Text,
		TextColor3 = "DimColor",
		TextStrokeTransparency = 0.5,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(14, 0),
		Size = UDim2.new(1, -14, 0, 14),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		AutomaticSize = Enum.AutomaticSize.Y,
	})

	local Right = New("Frame", {
		Parent = Holder,
		Name = "RightContainer",
		BackgroundTransparency = 1,
		Position = UDim2.new(1, 0, 0, 1),
		Size = UDim2.fromScale(0, 1),
	})
	New("UIListLayout", {
		Parent = Right,
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 3),
	})
	Toggle.AddonContainer = Right
	Toggle.TextLabel = Label
	Toggle.Holder = Holder
	Toggle.SearchEntry = indexElement(self, Holder, info.Text)

	function Toggle:Display()
		Fill.Visible = Toggle.Value
	end
	function Toggle:OnChanged(func)
		table.insert(Toggle.OnChangedFns, func)
		Library:SafeCallback(func, Toggle.Value)
	end
	function Toggle:SetValue(value)
		value = value and true or false
		-- features call SetValue(true) to mean "make sure this is on", and re-running the callback on a toggle already on is what stacked a second copy of its loop
		local changed = Toggle.Value ~= value
		Toggle.Value = value
		Toggle:Display()
		if not changed then
			return
		end
		Library:SafeCallback(Toggle.Changed, Toggle.Value)
		Library:SafeCallback(Toggle.Callback, Toggle.Value)
		for _, func in Toggle.OnChangedFns do
			Library:SafeCallback(func, Toggle.Value)
		end
	end
	function Toggle:GetValue()
		return Toggle.Value
	end
	function Toggle:SetText(text)
		Toggle.Text = text
		Label.Text = text
	end
	function Toggle:SetVisible(v)
		Holder.Visible = v
	end

	local function flip()
		if Toggle.Disabled then
			return
		end
		Toggle:SetValue(not Toggle.Value)
	end
	Holder.MouseButton1Click:Connect(flip)
	Box.MouseButton1Click:Connect(flip)

	MakeRecolorable(Toggle, Label, "DimColor")
	-- no setInteractive: the flip guard blocks clicks, but staying Interactable keeps the tooltip working
	MakeDisableable(Toggle, {
		{ Label, "TextTransparency", DISABLED_TEXT_FADE, 0 },
		{ Fill, "BackgroundTransparency", DISABLED_FILL_FADE, 0 },
	})
	if info.Disabled then
		Toggle:SetDisabled(true)
	end

	Toggle:Display()
	applyTooltip(Toggle, info, Holder)
	Library.Toggles[idx] = Toggle
	setmetatable(Toggle, { __index = BaseAddons })
	return Toggle
end

function Funcs:AddInput(idx, info)
	info = Library:Validate(info, {
		Text = "",
		Default = "",
		Placeholder = "type here...",
		Numeric = false,
		Finished = false,
		ClearTextOnFocus = false,
		Callback = function() end,
		Changed = function() end,
		Visible = true,
	})

	local Input = {
		Value = info.Default or "",
		Type = "Input",
		Callback = info.Callback,
		Changed = info.Changed,
		OnChangedFns = {},
	}

	local Caption
	if info.Text and info.Text ~= "" then
		Caption = Funcs.AddLabel(self, { Text = info.Text })
	end

	local Holder = New("Frame", {
		Parent = self.Container,
		Name = "Textbox",
		BackgroundColor3 = "Dark",
		BorderColor3 = "DarkBorder",
		Size = UDim2.new(1, 0, 0, 16),
		Visible = info.Visible,
	})
	local Box = New("TextBox", {
		Parent = Holder,
		Text = info.Default or "",
		PlaceholderText = info.Placeholder,
		PlaceholderColor3 = Color3.fromRGB(90, 90, 90),
		TextColor3 = "FontColor",
		TextStrokeTransparency = 0.5,
		BackgroundColor3 = "Element",
		BorderColor3 = "ElementBorder",
		BorderSizePixel = 1,
		ClearTextOnFocus = info.ClearTextOnFocus,
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	New("UIPadding", { Parent = Box, PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) })

	Input.Holder = Holder
	Input.TextBox = Box
	indexElement(self, Holder, info.Text)

	function Input:OnChanged(func)
		table.insert(Input.OnChangedFns, func)
		Library:SafeCallback(func, Input.Value)
	end
	local function fire()
		Library:SafeCallback(Input.Changed, Input.Value)
		Library:SafeCallback(Input.Callback, Input.Value)
		for _, func in Input.OnChangedFns do
			Library:SafeCallback(func, Input.Value)
		end
	end
	function Input:SetValue(text)
		text = tostring(text)
		if info.Numeric then
			text = text:gsub("[^%d%.%-]", "")
		end
		Input.Value = text
		Box.Text = text
		fire()
	end
	-- the caption is a separate element, so hiding the box alone would leave its label floating
	function Input:SetVisible(v)
		Holder.Visible = v and true or false
		if Caption and Caption.SetVisible then
			Caption:SetVisible(v)
		end
	end
	function Input:GetValue()
		return Input.Value
	end

	Box:GetPropertyChangedSignal("Text"):Connect(function()
		if info.Numeric then
			local cleaned = Box.Text:gsub("[^%d%.%-]", "")
			if cleaned ~= Box.Text then
				Box.Text = cleaned
				return
			end
		end
		if not info.Finished then
			Input.Value = Box.Text
			fire()
		end
	end)
	Box.FocusLost:Connect(function()
		Input.Value = Box.Text
		fire()
	end)

	MakeRecolorable(Input, Box, "FontColor")
	MakeDisableable(Input, {
		{ Box, "TextTransparency", DISABLED_TEXT_FADE, 0 },
		{ Box, "BackgroundTransparency", DISABLED_FILL_FADE, 0 },
	}, function(on)
		Box.TextEditable = on
	end)

	applyTooltip(Input, info, Holder)
	Library.Options[idx] = Input
	return Input
end

function Funcs:AddSlider(idx, info)
	info = Library:Validate(info, {
		Text = "Slider",
		Default = 0,
		Min = 0,
		Max = 100,
		Rounding = 0,
		Prefix = "",
		Suffix = "",
		Callback = function() end,
		Changed = function() end,
		Visible = true,
	})

	local Slider = {
		Value = info.Default,
		Min = info.Min,
		Max = info.Max,
		Rounding = info.Rounding,
		Prefix = info.Prefix,
		Suffix = info.Suffix,
		Type = "Slider",
		Text = info.Text,
		Callback = info.Callback,
		Changed = info.Changed,
		OnChangedFns = {},
	}

	local Holder = New("TextLabel", {
		Parent = self.Container,
		Name = "Slider",
		Text = info.Text,
		TextColor3 = "DimColor",
		TextStrokeTransparency = 0.5,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Visible = info.Visible,
	})

	local Bar = New("TextButton", {
		Parent = Holder,
		Text = "",
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = "Dark",
		BorderColor3 = "DarkBorder",
		Position = UDim2.new(0.5, 0, 0, 18),
		Size = UDim2.new(1, -26, 0, 8),
	})
	New("Frame", {
		Parent = Bar,
		BackgroundColor3 = "ElementFill",
		BorderColor3 = "ElementBorder",
		BorderSizePixel = 1,
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
	})
	local Fill = New("Frame", {
		Parent = Bar,
		BackgroundColor3 = "Accent",
		BorderColor3 = "Border",
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(0, 0, 1, -4),
		ZIndex = 2,
	})
	local ValueLabel = New("TextLabel", {
		Parent = Bar,
		Text = "0",
		TextColor3 = "DimColor",
		TextStrokeTransparency = 0,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 3,
		TextSize = 12,
	})

	local Minus = New("TextButton", {
		Parent = Bar,
		Text = "-",
		TextColor3 = "DimColor",
		TextStrokeTransparency = 0.5,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromOffset(-7, 4),
		Size = UDim2.fromOffset(8, 8),
	})
	local Plus = New("TextButton", {
		Parent = Bar,
		Text = "+",
		TextColor3 = "DimColor",
		TextStrokeTransparency = 0.5,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(1, 7, 0, 4),
		Size = UDim2.fromOffset(8, 8),
	})

	Slider.Holder = Holder
	indexElement(self, Holder, info.Text)

	function Slider:Display()
		local frac = (Slider.Max - Slider.Min) == 0 and 0 or (Slider.Value - Slider.Min) / (Slider.Max - Slider.Min)
		frac = math.clamp(frac, 0, 1)
		Fill.Size = UDim2.new(frac, frac > 0 and -4 or 0, 1, -4)
		ValueLabel.Text = string.format("%s%s%s", Slider.Prefix, tostring(Slider.Value), Slider.Suffix)
	end
	function Slider:OnChanged(func)
		table.insert(Slider.OnChangedFns, func)
		Library:SafeCallback(func, Slider.Value)
	end
	function Slider:SetValue(value)
		value = math.clamp(Round(value, Slider.Rounding), Slider.Min, Slider.Max)
		Slider.Value = value
		Slider:Display()
		Library:SafeCallback(Slider.Changed, Slider.Value)
		Library:SafeCallback(Slider.Callback, Slider.Value)
		for _, func in Slider.OnChangedFns do
			Library:SafeCallback(func, Slider.Value)
		end
	end
	function Slider:GetValue()
		return Slider.Value
	end
	function Slider:SetMin(v)
		Slider.Min = v
		Slider:SetValue(Slider.Value)
	end
	function Slider:SetMax(v)
		Slider.Max = v
		Slider:SetValue(Slider.Value)
	end
	function Slider:SetVisible(v)
		Holder.Visible = v
	end

	local step = Slider.Rounding == 0 and 1 or 10 ^ -Slider.Rounding
	Minus.MouseButton1Click:Connect(function()
		Slider:SetValue(Slider.Value - step)
	end)
	Plus.MouseButton1Click:Connect(function()
		Slider:SetValue(Slider.Value + step)
	end)

	local dragging = false
	local function moveTo(x)
		local rel = (x - Bar.AbsolutePosition.X) / Bar.AbsoluteSize.X
		Slider:SetValue(Slider.Min + math.clamp(rel, 0, 1) * (Slider.Max - Slider.Min))
	end
	Bar.InputBegan:Connect(function(input)
		if not IsClickInput(input) then
			return
		end
		dragging = true
		moveTo(input.Position.X)
	end)
	Bar.InputEnded:Connect(function(input)
		if IsMouseInput(input) then
			dragging = false
		end
	end)
	Library:GiveSignal(UserInputService.InputChanged:Connect(function(input)
		if dragging and IsHoverInput(input) then
			moveTo(input.Position.X)
		end
	end))

	MakeRecolorable(Slider, Holder, "DimColor")
	MakeDisableable(Slider, {
		{ Holder, "TextTransparency", DISABLED_TEXT_FADE, 0 },
		{ ValueLabel, "TextTransparency", DISABLED_TEXT_FADE, 0 },
		{ Minus, "TextTransparency", DISABLED_TEXT_FADE, 0 },
		{ Plus, "TextTransparency", DISABLED_TEXT_FADE, 0 },
		{ Fill, "BackgroundTransparency", DISABLED_FILL_FADE, 0 },
	}, function(on)
		Bar.Interactable = on
		Minus.Interactable = on
		Plus.Interactable = on
	end)

	Slider:Display()
	applyTooltip(Slider, info, Holder)
	Library.Options[idx] = Slider
	return Slider
end

-- a downscaled sprite smears at row height, so these are drawn in whole pixels from frames and stay sharp in any theme
local function PixelGlyph(parent, position, size, blocks)
	local holder = New("Frame", {
		Parent = parent,
		Name = "Icon",
		BackgroundTransparency = 1,
		Position = position,
		Size = UDim2.fromOffset(size.X, size.Y),
		ZIndex = 52,
	})
	for _, b in blocks do
		New("Frame", {
			Parent = holder,
			BackgroundColor3 = b[5],
			BackgroundTransparency = b[6] or 0,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(b[1], b[2]),
			Size = UDim2.fromOffset(b[3], b[4]),
			ZIndex = b[7] or 52,
		})
	end
	return holder
end
local function FolderGlyph(parent, open, position)
	if open then
		return PixelGlyph(parent, position, Vector2.new(13, 9), {
			{ 0, 0, 5, 2, "Accent", 0.35 },
			{ 0, 2, 11, 7, "Accent", 0.35 },
			{ 2, 4, 11, 5, "Accent", 0, 53 },
		})
	end
	return PixelGlyph(parent, position, Vector2.new(12, 9), {
		{ 0, 0, 5, 2, "Accent", 0.2 },
		{ 0, 2, 12, 7, "Accent", 0 },
	})
end
local function ChevronGlyph(parent, open, position)
	local dot = function(x, y)
		return { x, y, 1, 1, "DimColor", 0 }
	end
	if open then
		return PixelGlyph(parent, position, Vector2.new(5, 3), { dot(0, 0), dot(1, 1), dot(2, 2), dot(3, 1), dot(4, 0) })
	end
	return PixelGlyph(parent, position, Vector2.new(3, 5), { dot(0, 0), dot(1, 1), dot(2, 2), dot(1, 3), dot(0, 4) })
end

function Funcs:AddDropdown(idx, info)
	info = Library:Validate(info, {
		Text = "Dropdown",
		Values = {},
		Default = nil,
		Multi = false,
		MaxVisibleDropdownItems = 8,
		Grouped = false,
		Callback = function() end,
		Changed = function() end,
		Visible = true,
	})

	if idx == "FontFace" and not info.Multi then
		local function ensure(name, atFront)
			for _, v in info.Values do
				if v == name then
					return
				end
			end
			table.insert(info.Values, atFront and 1 or #info.Values + 1, name)
		end
		ensure("Sentinel", true)
		ensure(DEFAULT_FONT, false)
		info.Default = DEFAULT_FONT
	end

	local Dropdown = {
		Values = info.Values,
		Value = info.Multi and {} or nil,
		Multi = info.Multi,
		Type = "Dropdown",
		Text = info.Text,
		Callback = info.Callback,
		Changed = info.Changed,
		MaxVisibleDropdownItems = info.MaxVisibleDropdownItems,
		Grouped = info.Grouped,
		Expanded = {},
		OnChangedFns = {},
	}

	local Holder = New("Frame", {
		Parent = self.Container,
		Name = "Dropdown",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 30),
		Visible = info.Visible,
	})
	local TitleLabel = New("TextLabel", {
		Parent = Holder,
		Text = info.Text,
		TextColor3 = "DimColor",
		TextStrokeTransparency = 0,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 12),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local DisplayOuter = New("Frame", {
		Parent = Holder,
		BackgroundColor3 = "Dark",
		BorderColor3 = "DarkBorder",
		Position = UDim2.fromOffset(0, 14),
		Size = UDim2.new(1, 0, 0, 16),
	})
	local Button = New("TextButton", {
		Parent = DisplayOuter,
		Text = "---",
		TextColor3 = "DimColor",
		TextStrokeTransparency = 0.5,
		BackgroundColor3 = "Element",
		BorderColor3 = "ElementBorder",
		BorderSizePixel = 1,
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	New("UIPadding", { Parent = Button, PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 12) })
	New("TextLabel", {
		Parent = Button,
		Text = "+",
		TextColor3 = "DimColor",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 2, 0.5, 0),
		Size = UDim2.fromOffset(8, 12),
		TextXAlignment = Enum.TextXAlignment.Right,
	})

	Dropdown.Holder = Holder
	indexElement(self, Holder, info.Text)

	local Menu = Library:AddContextMenu(DisplayOuter, function()
		return UDim2.fromOffset(DisplayOuter.AbsoluteSize.X, 0)
	end, function()
		return { 0, DisplayOuter.AbsoluteSize.Y + 1 }
	end, 1)

	Menu.Menu.AutomaticCanvasSize = Enum.AutomaticSize.None
	local ListOuter = New("Frame", {
		Parent = Menu.Menu,
		BackgroundColor3 = "Dark",
		BorderColor3 = "DarkBorder",
		Size = UDim2.new(1, 0, 0, 0),
		ZIndex = 50,
	})
	New("UIPadding", {
		Parent = ListOuter,
		PaddingTop = UDim.new(0, 2),
		PaddingBottom = UDim.new(0, 2),
		PaddingLeft = UDim.new(0, 2),
		PaddingRight = UDim.new(0, 2),
	})
	local ListInner = New("Frame", {
		Parent = ListOuter,
		BackgroundColor3 = "Element",
		BorderColor3 = "ElementBorder",
		BorderSizePixel = 1,
		Size = UDim2.new(1, 0, 0, 0),
		ZIndex = 50,
	})
	New("UIPadding", {
		Parent = ListInner,
		PaddingTop = UDim.new(0, 2),
		PaddingBottom = UDim.new(0, 2),
		PaddingLeft = UDim.new(0, 2),
		PaddingRight = UDim.new(0, 2),
	})
	local ItemList = New("Frame", {
		Parent = ListInner,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		ZIndex = 50,
	})
	New("UIListLayout", { Parent = ItemList, Padding = UDim.new(0, 2) })
	New("UIPadding", { Parent = ItemList, PaddingBottom = UDim.new(0, 4) })
	Dropdown.ListBacking = ListOuter

	local ItemButtons = {}
	local GroupRows = {}
	-- a "Folder/name" value is shown under a collapsible folder row, so a long list reads as a handful of folders
	local SearchBox = info.Grouped and New("TextBox", {
		Parent = ItemList,
		Text = "",
		PlaceholderText = "search",
		PlaceholderColor3 = "DimColor",
		TextColor3 = "FontColor",
		TextStrokeTransparency = 0.5,
		BackgroundColor3 = "Dark",
		BorderColor3 = "DarkBorder",
		BorderSizePixel = 1,
		ClearTextOnFocus = false,
		Size = UDim2.new(1, 0, 0, 14),
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 0,
		ZIndex = 51,
	}) or nil
	if SearchBox then
		New("UIPadding", { Parent = SearchBox, PaddingLeft = UDim.new(0, 5) })
	end

	function Dropdown:GetActiveValues()
		if Dropdown.Multi then
			local out = {}
			for value, state in Dropdown.Value do
				if state then
					table.insert(out, value)
				end
			end
			table.sort(out)
			return out
		end
		return Dropdown.Value
	end

	function Dropdown:Display()
		local text
		if Dropdown.Multi then
			local active = Dropdown:GetActiveValues()
			text = #active > 0 and table.concat(active, ", ") or "---"
		else
			text = Dropdown.Value ~= nil and tostring(Dropdown.Value) or "---"
			if Dropdown.Grouped then
				text = text:gsub("/", " / ")
			end
		end
		Button.Text = text
		for value, btn in ItemButtons do
			local selected
			if Dropdown.Multi then
				selected = Dropdown.Value[value] == true
			else
				selected = Dropdown.Value == value
			end
			btn.TextColor3 = selected and Library.Scheme.FontColor or Library.Scheme.DimColor
			btn.BackgroundTransparency = selected and 0 or 1
		end
	end

	function Dropdown:OnChanged(func)
		table.insert(Dropdown.OnChangedFns, func)
		Library:SafeCallback(func, Dropdown.Value)
	end
	local function fire()
		Library:SafeCallback(Dropdown.Changed, Dropdown.Value)
		Library:SafeCallback(Dropdown.Callback, Dropdown.Value)
		for _, func in Dropdown.OnChangedFns do
			Library:SafeCallback(func, Dropdown.Value)
		end
	end

	function Dropdown:RecalculateListSize()
		local count = Dropdown.Grouped and (Dropdown.RowCount or 1) or #Dropdown.Values
		local visible = math.min(count, Dropdown.MaxVisibleDropdownItems)
		-- AutomaticSize inside the scrolling menu kept its old height after a folder opened, so every row is 14 tall with a 2 gap and the backing is sized by hand
		local rows = count * 16 + 2
		ItemList.Size = UDim2.new(1, 0, 0, rows)
		ListInner.Size = UDim2.new(1, 0, 0, rows + 4)
		ListOuter.Size = UDim2.new(1, 0, 0, rows + 8)
		Menu.Menu.CanvasSize = UDim2.fromOffset(0, rows + 8)
		Menu:SetSize(UDim2.fromOffset(DisplayOuter.AbsoluteSize.X, visible * 16 + 10))
	end

	local function addItem(value, text, order, indent)
		local Item = New("TextButton", {
			Parent = ItemList,
			Text = text,
			TextColor3 = "DimColor",
			TextStrokeTransparency = 0.5,
			BackgroundColor3 = "Pop",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 14),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			LayoutOrder = order,
			ZIndex = 51,
		})
		New("UIPadding", { Parent = Item, PaddingLeft = UDim.new(0, indent or 5) })
		ItemButtons[value] = Item
		Item.MouseButton1Click:Connect(function()
			if Dropdown.Multi then
				Dropdown.Value[value] = not Dropdown.Value[value]
			else
				Dropdown.Value = value
				Menu:Close()
			end
			Dropdown:Display()
			fire()
		end)
	end

	local function buildGrouped()
		local needle = SearchBox and SearchBox.Text:lower() or ""
		local roots, folders, folderOrder = {}, {}, {}
		for _, value in Dropdown.Values do
			local text = tostring(value)
			local folder, leaf = text:match("^(.-)/([^/]+)$")
			if needle ~= "" then
				if text:lower():find(needle, 1, true) then
					table.insert(roots, { value = value, text = folder and (folder .. " / " .. leaf) or text })
				end
			elseif folder and folder ~= "" then
				if not folders[folder] then
					folders[folder] = {}
					table.insert(folderOrder, folder)
				end
				table.insert(folders[folder], { value = value, text = leaf })
			else
				table.insert(roots, { value = value, text = text })
			end
		end
		table.sort(folderOrder, function(a, b)
			return a:lower() < b:lower()
		end)
		local order = 0
		for _, folder in folderOrder do
			order += 1
			local open = Dropdown.Expanded[folder] == true
			local header = New("TextButton", {
				Parent = ItemList,
				Name = "FolderRow",
				Text = "",
				AutoButtonColor = false,
				BackgroundColor3 = "Dark",
				BackgroundTransparency = 0.35,
				Size = UDim2.new(1, 0, 0, 14),
				LayoutOrder = order,
				ZIndex = 51,
			})
			ChevronGlyph(header, open, open and UDim2.fromOffset(3, 6) or UDim2.fromOffset(4, 5))
			FolderGlyph(header, open, UDim2.fromOffset(12, 3))
			New("TextLabel", {
				Parent = header,
				Name = "Name",
				Text = folder,
				TextColor3 = "FontColor",
				TextStrokeTransparency = 0.5,
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(27, 0),
				Size = UDim2.new(1, -55, 1, 0),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				ZIndex = 52,
			})
			New("TextLabel", {
				Parent = header,
				Name = "Count",
				Text = tostring(#folders[folder]),
				TextColor3 = "DimColor",
				TextStrokeTransparency = 0.6,
				BackgroundTransparency = 1,
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -4, 0, 0),
				Size = UDim2.fromOffset(26, 14),
				TextXAlignment = Enum.TextXAlignment.Right,
				ZIndex = 52,
			})
			header.MouseEnter:Connect(function()
				header.BackgroundTransparency = 0
			end)
			header.MouseLeave:Connect(function()
				header.BackgroundTransparency = 0.35
			end)
			table.insert(GroupRows, header)
			header.MouseButton1Click:Connect(function()
				Dropdown.Expanded[folder] = not open or nil
				Dropdown:BuildDropdownList()
				Dropdown:Display()
			end)
			if open then
				for _, entry in folders[folder] do
					order += 1
					addItem(entry.value, entry.text, order, 27)
				end
			end
		end
		for _, entry in roots do
			order += 1
			addItem(entry.value, entry.text, order, 5)
		end
		Dropdown.RowCount = order + 1
	end

	function Dropdown:BuildDropdownList()
		for _, btn in ItemButtons do
			btn:Destroy()
		end
		table.clear(ItemButtons)
		for _, row in GroupRows do
			row:Destroy()
		end
		table.clear(GroupRows)
		if Dropdown.Grouped then
			buildGrouped()
		else
			for order, value in Dropdown.Values do
				addItem(value, tostring(value), order, 5)
			end
		end
		Dropdown:RecalculateListSize()
	end
	if SearchBox then
		SearchBox:GetPropertyChangedSignal("Text"):Connect(function()
			Dropdown:BuildDropdownList()
			Dropdown:Display()
		end)
	end

	function Dropdown:SetValue(value)
		if Dropdown.Multi then
			Dropdown.Value = {}
			if typeof(value) == "table" then
				for k, v in value do
					if type(k) == "number" then
						Dropdown.Value[v] = true
					elseif v then
						Dropdown.Value[k] = true
					end
				end
			end
		else
			Dropdown.Value = value
		end
		Dropdown:Display()
		fire()
	end
	function Dropdown:GetValue()
		return Dropdown.Value
	end
	function Dropdown:SetValues(values)
		Dropdown.Values = values
		Dropdown:BuildDropdownList()
		Dropdown:Display()
	end
	function Dropdown:SetVisible(v)
		Holder.Visible = v
		if not v then
			Menu:Close()
		end
	end

	Button.MouseButton1Click:Connect(function()
		-- opening on a picked path shows its own folder open, so the current pick is never hidden inside a closed one
		if Dropdown.Grouped and not Dropdown.Multi then
			local folder = Dropdown.Value ~= nil and tostring(Dropdown.Value):match("^(.-)/[^/]+$")
			if folder and folder ~= "" then
				Dropdown.Expanded[folder] = true
			end
			SearchBox.Text = ""
			Dropdown:BuildDropdownList()
			Dropdown:Display()
		end
		Dropdown:RecalculateListSize()
		Menu:Toggle()
	end)

	Dropdown:BuildDropdownList()

	if info.Default ~= nil then
		if Dropdown.Multi then
			local def = typeof(info.Default) == "table" and info.Default or { info.Default }
			for _, v in def do
				local val = if typeof(v) == "number" then Dropdown.Values[v] else v
				if val ~= nil then
					Dropdown.Value[val] = true
				end
			end
		else
			local val = if typeof(info.Default) == "number" then Dropdown.Values[info.Default] else info.Default
			Dropdown.Value = val
		end
	end

	MakeRecolorable(Dropdown, TitleLabel, "DimColor")
	MakeDisableable(Dropdown, {
		{ TitleLabel, "TextTransparency", DISABLED_TEXT_FADE, 0 },
		{ Button, "TextTransparency", DISABLED_TEXT_FADE, 0 },
		{ Button, "BackgroundTransparency", DISABLED_FILL_FADE, 0 },
	}, function(on)
		Button.Interactable = on
	end)

	Dropdown:Display()
	applyTooltip(Dropdown, info, Holder)
	Library.Options[idx] = Dropdown
	return Dropdown
end

local SpecialInputs = {
	[Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.MouseButton2] = true,
	[Enum.UserInputType.MouseButton3] = true,
}
local MouseStrings = {
	MB1 = Enum.UserInputType.MouseButton1,
	MB2 = Enum.UserInputType.MouseButton2,
	MB3 = Enum.UserInputType.MouseButton3,
}
local MouseInputToString = {
	[Enum.UserInputType.MouseButton1] = "MB1",
	[Enum.UserInputType.MouseButton2] = "MB2",
	[Enum.UserInputType.MouseButton3] = "MB3",
}
local function ResolveKey(key)
	if typeof(key) == "EnumItem" then
		return key
	end
	if type(key) == "string" then
		if MouseStrings[key] then
			return MouseStrings[key]
		end
		if key == "None" or key == "" then
			return nil
		end
		local ok, code = pcall(function()
			return Enum.KeyCode[key]
		end)
		if ok then
			return code
		end
	end
	return nil
end
local function CanonicalKeyName(bind)
	if bind == nil then
		return "None"
	end
	if MouseInputToString[bind] then
		return MouseInputToString[bind]
	end
	if typeof(bind) == "EnumItem" then
		return bind.Name
	end
	return "None"
end

function BaseAddons:AddKeyPicker(idx, info)
	info = Library:Validate(info, {
		Text = "KeyPicker",
		Default = "None",
		Mode = "Toggle",
		Modes = { "Always", "Toggle", "Hold" },
		SyncToggleState = false,
		NoUI = false,
		Callback = function() end,
		ChangedCallback = function() end,
		Changed = function() end,
	})

	local container = self.AddonContainer
	assert(container, "KeyPicker can only be attached to a Toggle or Label.")

	local KeyPicker = {
		Value = info.Default,
		Mode = info.Mode,
		Modifiers = {},
		Toggled = false,
		Type = "KeyPicker",
		Text = info.Text ~= "KeyPicker" and info.Text or (self.Text or "KeyPicker"),
		Callback = info.Callback,
		ChangedCallback = info.ChangedCallback,
		Changed = info.Changed,
		OnChangedFns = {},
	}

	local function keyLabel()
		return "[" .. (KeyPicker.Value == "None" and "none" or Library:GetKeyString(KeyPicker.Bind or KeyPicker.Value)) .. "]"
	end

	local Picker = New("TextButton", {
		Parent = container,
		Name = "KeybindButton",
		Text = "[none]",
		TextColor3 = "DimColor",
		TextStrokeTransparency = 0.5,
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 16, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
	})

	local ModeMenu = Library:AddContextMenu(Picker, UDim2.fromOffset(62, 0), function()
		return { Picker.AbsoluteSize.X + 2, 0 }
	end, 1)
	local ModeOuter = New("Frame", {
		Parent = ModeMenu.Menu,
		BackgroundColor3 = "Dark",
		BorderColor3 = "DarkBorder",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 50,
	})
	local ModeInner = New("Frame", {
		Parent = ModeOuter,
		BackgroundColor3 = "Element",
		BorderColor3 = "ElementBorder",
		BorderSizePixel = 1,
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		ZIndex = 50,
	})
	New("UIListLayout", { Parent = ModeInner, Padding = UDim.new(0, 1) })
	KeyPicker.Bind = ResolveKey(info.Default)

	for _, mode in info.Modes do
		local btn = New("TextButton", {
			Parent = ModeInner,
			Text = mode,
			TextColor3 = "DimColor",
			TextStrokeTransparency = 0.5,
			BackgroundColor3 = "Pop",
			BackgroundTransparency = mode == KeyPicker.Mode and 0 or 1,
			Size = UDim2.new(1, 0, 0, 16),
			ZIndex = 51,
		})
		btn.MouseButton1Click:Connect(function()
			KeyPicker.Mode = mode
			for _, child in ModeInner:GetChildren() do
				if child:IsA("TextButton") then
					child.BackgroundTransparency = child.Text == mode and 0 or 1
				end
			end
			ModeMenu:Close()
			KeyPicker:Update()
		end)
	end

	function KeyPicker:Display()
		Picker.Text = keyLabel()
	end
	function KeyPicker:GetState()
		if KeyPicker.Value == "None" or not KeyPicker.Bind then
			return false
		end
		if KeyPicker.Mode == "Always" then
			return true
		elseif KeyPicker.Mode == "Toggle" then
			return KeyPicker.Toggled
		elseif KeyPicker.Mode == "Hold" then
			if SpecialInputs[KeyPicker.Bind] then
				return UserInputService:IsMouseButtonPressed(KeyPicker.Bind)
			end
			return UserInputService:IsKeyDown(KeyPicker.Bind)
		end
		return false
	end
	function KeyPicker:OnChanged(func)
		table.insert(KeyPicker.OnChangedFns, func)
	end
	function KeyPicker:SetValue(data)
		local key = data
		if type(data) == "table" then
			key = data[1]
			if data[2] then
				KeyPicker.Mode = data[2]
			end
		end
		local bind = ResolveKey(key)
		KeyPicker.Bind = bind
		KeyPicker.Value = CanonicalKeyName(bind)
		KeyPicker:Display()
		KeyPicker:Update()
		Library:SafeCallback(KeyPicker.ChangedCallback, KeyPicker.Value, KeyPicker.Bind)
	end

	local syncToggle = (info.SyncToggleState and self.Type == "Toggle") and self or nil

	local function fireState()
		local state = KeyPicker:GetState()
		Library:SafeCallback(KeyPicker.Callback, state)
		for _, func in KeyPicker.OnChangedFns do
			Library:SafeCallback(func, state)
		end
		Library:UpdateKeybindRow(KeyPicker)
	end

	function KeyPicker:Update()
		Library:UpdateKeybindRow(KeyPicker)
		if KeyPicker.Mode == "Always" then
			fireState()
		end
	end

	local picking = false
	Picker.MouseButton1Click:Connect(function()
		picking = true
		Picker.Text = "[...]"
	end)
	Picker.MouseButton2Click:Connect(function()
		ModeMenu:Toggle()
	end)

	Library:GiveSignal(UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if Library.Unloaded or KeyPicker.Disabled then
			return
		end
		if picking then
			if input.UserInputType == Enum.UserInputType.Keyboard then
				if input.KeyCode == Enum.KeyCode.Escape then
					KeyPicker:SetValue("None")
				else
					KeyPicker:SetValue(input.KeyCode)
				end
				picking = false
			elseif SpecialInputs[input.UserInputType] then
				KeyPicker:SetValue(input.UserInputType)
				picking = false
			end
			return
		end

		if gameProcessed or not KeyPicker.Bind or KeyPicker.Value == "None" then
			return
		end
		-- a greyed out toggle is one its gate has refused, and the key it is bound to must not be a way around that
		if KeyPicker.Disabled or (syncToggle and syncToggle.Disabled) then
			return
		end
		local matched = (input.KeyCode == KeyPicker.Bind) or (input.UserInputType == KeyPicker.Bind)
		if not matched then
			return
		end
		if KeyPicker.Mode == "Toggle" then
			KeyPicker.Toggled = not KeyPicker.Toggled
			if syncToggle then
				syncToggle:SetValue(KeyPicker.Toggled)
			else
				fireState()
			end
		elseif KeyPicker.Mode == "Hold" or KeyPicker.Mode == "Press" then
			-- Press: one-shot action fired on key-down (GetState stays false, no toggle state)
			fireState()
		end
	end))
	Library:GiveSignal(UserInputService.InputEnded:Connect(function(input)
		if Library.Unloaded or KeyPicker.Disabled or KeyPicker.Mode ~= "Hold" or not KeyPicker.Bind then
			return
		end
		if (input.KeyCode == KeyPicker.Bind) or (input.UserInputType == KeyPicker.Bind) then
			fireState()
		end
	end))

	MakeRecolorable(KeyPicker, Picker, "DimColor")
	MakeDisableable(KeyPicker, {
		{ Picker, "TextTransparency", DISABLED_TEXT_FADE, 0 },
	}, function(on)
		Picker.Interactable = on
	end)

	if syncToggle then
		syncToggle:OnChanged(function()
			KeyPicker.Toggled = syncToggle.Value
			Library:UpdateKeybindRow(KeyPicker)
		end)
	end

	KeyPicker:SetValue(info.Default)
	Library.Options[idx] = KeyPicker
	if not info.NoUI then
		Library:AddKeybindRow(KeyPicker)
	end
	if self.SearchEntry and KeyPicker.Text then
		self.SearchEntry.Text = self.SearchEntry.Text .. " " .. tostring(KeyPicker.Text):lower()
	end
	return self
end

local function HSVToColor(h, s, v)
	return Color3.fromHSV(h, s, v)
end

function BaseAddons:AddColorPicker(idx, info)
	local showAlpha = type(info) == "table" and info.Transparency ~= nil
	info = Library:Validate(info, {
		Default = Color3.new(1, 1, 1),
		Transparency = 0,
		Title = "Color",
		Callback = function() end,
		Changed = function() end,
	})

	local container = self.AddonContainer
	assert(container, "ColorPicker can only be attached to a Toggle or Label.")

	local ColorPicker = {
		Value = info.Default,
		Transparency = info.Transparency,
		Title = info.Title,
		Type = "ColorPicker",
		Callback = info.Callback,
		Changed = info.Changed,
		OnChangedFns = {},
	}
	local H, S, V = info.Default:ToHSV()
	ColorPicker.Hue, ColorPicker.Sat, ColorPicker.Vib = H, S, V

	local Display = New("TextButton", {
		Parent = container,
		Name = "ColorpickerButton",
		Text = "",
		BackgroundColor3 = "Border",
		BorderColor3 = "DarkBorder",
		Size = UDim2.fromOffset(16, 10),
		ZIndex = 3,
	})
	local Swatch = New("Frame", {
		Parent = Display,
		BackgroundColor3 = info.Default,
		BorderColor3 = "Border",
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		ZIndex = 4,
	})

	local Menu = Library:AddContextMenu(Display, UDim2.fromOffset(142, 146), function()
		return { -126, 14 }
	end, false)
	local Shell = MakeWindowShell(Menu.Menu, UDim2.fromScale(1, 1), UDim2.fromOffset(0, 0), info.Title)
	Shell.Outline.ZIndex = 50

	local SatOuter = New("Frame", {
		Parent = Shell.Body,
		BackgroundColor3 = "Outline",
		BorderColor3 = "DarkBorder",
		Position = UDim2.fromOffset(0, 16),
		Size = UDim2.new(1, 0, 1, -50),
		ZIndex = 51,
	})
	local SatMap = New("TextButton", {
		Parent = SatOuter,
		Text = "",
		BackgroundColor3 = HSVToColor(H, 1, 1),
		BorderColor3 = "ElementBorder",
		BorderSizePixel = 1,
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		ZIndex = 51,
	})
	ColorPicker.SatMap = SatMap
	local SatGradientWhite = New("Frame", {
		Parent = SatMap,
		BackgroundColor3 = "White",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 51,
	})
	New("UIGradient", {
		Parent = SatGradientWhite,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})
	local SatGradientBlack = New("Frame", {
		Parent = SatMap,
		BackgroundColor3 = Color3.new(0, 0, 0),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 51,
	})
	New("UIGradient", {
		Parent = SatGradientBlack,
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(1, 0),
		}),
	})
	local SatCursor = New("Frame", {
		Parent = SatMap,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = "White",
		BorderColor3 = "Border",
		Size = UDim2.fromOffset(3, 3),
		ZIndex = 52,
	})

	local HueOuter = New("Frame", {
		Parent = Shell.Body,
		BackgroundColor3 = "Outline",
		BorderColor3 = "DarkBorder",
		Position = UDim2.new(0, 0, 1, -32),
		Size = UDim2.new(1, 0, 0, 10),
		ZIndex = 51,
	})
	local HueBar = New("TextButton", {
		Parent = HueOuter,
		Text = "",
		BackgroundColor3 = "White",
		BorderColor3 = "ElementBorder",
		BorderSizePixel = 1,
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		ZIndex = 51,
	})
	New("UIGradient", {
		Parent = HueBar,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 0)),
			ColorSequenceKeypoint.new(0.167, Color3.fromRGB(255, 255, 0)),
			ColorSequenceKeypoint.new(0.333, Color3.fromRGB(0, 255, 0)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(0, 255, 255)),
			ColorSequenceKeypoint.new(0.667, Color3.fromRGB(0, 0, 255)),
			ColorSequenceKeypoint.new(0.833, Color3.fromRGB(255, 0, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 0)),
		}),
	})
	local HueCursor = New("Frame", {
		Parent = HueBar,
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Color3.fromRGB(204, 41, 41),
		BorderColor3 = Color3.fromRGB(108, 22, 22),
		Size = UDim2.new(0, 1, 1, 0),
		ZIndex = 52,
	})

	local RgbaOuter = New("Frame", {
		Parent = Shell.Body,
		BackgroundColor3 = "Outline",
		BorderColor3 = "DarkBorder",
		Position = UDim2.new(0, 0, 1, -16),
		Size = UDim2.new(1, 0, 0, 14),
		ZIndex = 51,
	})
	local RgbaBox = New("TextBox", {
		Parent = RgbaOuter,
		Text = "",
		PlaceholderText = "r, g, b, a",
		PlaceholderColor3 = Color3.fromRGB(90, 90, 90),
		TextColor3 = "DimColor",
		TextStrokeTransparency = 0.5,
		BackgroundColor3 = "Inline",
		BorderColor3 = "ElementBorder",
		BorderSizePixel = 1,
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		ZIndex = 51,
	})

	function ColorPicker:Display()
		ColorPicker.Value = HSVToColor(ColorPicker.Hue, ColorPicker.Sat, ColorPicker.Vib)
		Swatch.BackgroundColor3 = ColorPicker.Value
		SatMap.BackgroundColor3 = HSVToColor(ColorPicker.Hue, 1, 1)
		SatCursor.Position = UDim2.fromScale(ColorPicker.Sat, 1 - ColorPicker.Vib)
		HueCursor.Position = UDim2.fromScale(ColorPicker.Hue, 0)
		local c = ColorPicker.Value
		local rgb = string.format("%d, %d, %d", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
		RgbaBox.Text = showAlpha and string.format("%s, %d", rgb, math.floor((1 - ColorPicker.Transparency) * 255 + 0.5)) or rgb
	end
	function ColorPicker:OnChanged(func)
		table.insert(ColorPicker.OnChangedFns, func)
		Library:SafeCallback(func, ColorPicker.Value)
	end
	local function fire()
		Library:SafeCallback(ColorPicker.Changed, ColorPicker.Value)
		Library:SafeCallback(ColorPicker.Callback, ColorPicker.Value)
		for _, func in ColorPicker.OnChangedFns do
			Library:SafeCallback(func, ColorPicker.Value)
		end
	end
	function ColorPicker:SetValueRGB(color, transparency)
		ColorPicker.Hue, ColorPicker.Sat, ColorPicker.Vib = color:ToHSV()
		ColorPicker.Transparency = transparency or ColorPicker.Transparency
		ColorPicker:Display()
		fire()
	end
	function ColorPicker:GetValue()
		return ColorPicker.Value
	end

	Display.MouseButton1Click:Connect(function()
		Menu:Toggle()
	end)

	local satDrag = false
	local function moveSat(pos)
		local rx = math.clamp((pos.X - SatMap.AbsolutePosition.X) / SatMap.AbsoluteSize.X, 0, 1)
		local ry = math.clamp((pos.Y - SatMap.AbsolutePosition.Y) / SatMap.AbsoluteSize.Y, 0, 1)
		ColorPicker.Sat = rx
		ColorPicker.Vib = 1 - ry
		ColorPicker:Display()
		fire()
	end
	SatMap.InputBegan:Connect(function(input)
		if IsClickInput(input) then
			satDrag = true
			moveSat(input.Position)
		end
	end)
	SatMap.InputEnded:Connect(function(input)
		if IsMouseInput(input) then
			satDrag = false
		end
	end)

	local hueDrag = false
	local function moveHue(pos)
		ColorPicker.Hue = math.clamp((pos.X - HueBar.AbsolutePosition.X) / HueBar.AbsoluteSize.X, 0, 1)
		ColorPicker:Display()
		fire()
	end
	HueBar.InputBegan:Connect(function(input)
		if IsClickInput(input) then
			hueDrag = true
			moveHue(input.Position)
		end
	end)
	HueBar.InputEnded:Connect(function(input)
		if IsMouseInput(input) then
			hueDrag = false
		end
	end)

	Library:GiveSignal(UserInputService.InputChanged:Connect(function(input)
		if not IsHoverInput(input) then
			return
		end
		if satDrag then
			moveSat(input.Position)
		elseif hueDrag then
			moveHue(input.Position)
		end
	end))

	RgbaBox.FocusLost:Connect(function()
		local nums = {}
		for token in RgbaBox.Text:gmatch("%-?%d+") do
			table.insert(nums, tonumber(token))
		end
		if #nums >= 3 then
			local color = Color3.fromRGB(
				math.clamp(nums[1], 0, 255),
				math.clamp(nums[2], 0, 255),
				math.clamp(nums[3], 0, 255)
			)
			local transparency = ColorPicker.Transparency
			if nums[4] then
				transparency = 1 - math.clamp(nums[4], 0, 255) / 255
			end
			ColorPicker:SetValueRGB(color, transparency)
		else
			ColorPicker:Display()
		end
	end)

	ColorPicker:Display()
	Library.Options[idx] = ColorPicker
	return self
end

local function MakeGroupbox(side, name, tab)
	local Outline, Inline, Body = MakePanel(side, UDim2.new(1, 0, 0, 0))
	Outline.AutomaticSize = Enum.AutomaticSize.Y
	Body.AutomaticSize = Enum.AutomaticSize.Y

	local Content = New("Frame", {
		Parent = Body,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	})
	New("UIListLayout", { Parent = Content, Padding = UDim.new(0, 8) })
	New("UIPadding", {
		Parent = Content,
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8),
	})

	local titleLabel
	if name then
		titleLabel = New("TextLabel", {
			Parent = Content,
			Text = name,
			TextColor3 = "FontColor",
			TextStrokeTransparency = 0,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 12),
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = -1,
		})
	end

	local Groupbox = { Container = Content, Holder = Outline, Type = "Groupbox", Tab = tab, Column = side }
	Groupbox.Reveal = function()
		if tab then
			tab:Show()
		end
	end
	-- the column is a list layout, so hiding the outline reflows the rest rather than leaving a hole
	Groupbox.SetVisible = function(_, visible)
		Outline.Visible = visible and true or false
	end
	Groupbox.Record = { Chrome = { Outline, Inline, Body, titleLabel }, Entries = {}, Tab = tab, Dimmed = false }
	table.insert(Library.SearchBoxes, Groupbox.Record)
	return setmetatable(Groupbox, { __index = Funcs })
end

local function MakeTabbox(side, tab)
	local Outline, Inline, Body = MakePanel(side, UDim2.new(1, 0, 0, 0))
	Outline.AutomaticSize = Enum.AutomaticSize.Y
	Body.AutomaticSize = Enum.AutomaticSize.Y

	New("UIPadding", {
		Parent = Body,
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8),
	})

	local Header = New("Frame", {
		Parent = Body,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 14),
	})
	New("UIListLayout", {
		Parent = Header,
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 6),
		VerticalAlignment = Enum.VerticalAlignment.Center,
	})
	local Pages = New("Frame", {
		Parent = Body,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 16),
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	})

	local Tabbox = { Tabs = {}, ActiveTab = nil, Holder = Outline, Body = Body }
	Tabbox.Record = { Chrome = { Outline, Inline, Body }, Entries = {}, Tab = tab, Owner = Tabbox, Dimmed = false }
	table.insert(Library.SearchBoxes, Tabbox.Record)

	function Tabbox:AddTab(name)
		local SelectButton = New("TextButton", {
			Parent = Header,
			Text = name,
			TextColor3 = "DimColor",
			TextStrokeTransparency = 0.5,
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		local Underline = New("Frame", {
			Parent = SelectButton,
			BackgroundColor3 = "Accent",
			BorderColor3 = "Border",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 1),
			Visible = false,
		})

		local Content = New("Frame", {
			Parent = Pages,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Visible = false,
		})
		New("UIListLayout", { Parent = Content, Padding = UDim.new(0, 8) })
		New("UIPadding", {
			Parent = Content,
			PaddingTop = UDim.new(0, 6),
			PaddingBottom = UDim.new(0, 8),
		})

		local SubTab = { Container = Content, Button = SelectButton, Tab = tab, Record = Tabbox.Record, Column = side }
		SubTab.Reveal = function()
			if tab then
				tab:Show()
			end
			SubTab:Show()
		end
		setmetatable(SubTab, { __index = Funcs })

		function SubTab:Show()
			for _, other in Tabbox.Tabs do
				other.Container.Visible = false
				other.Button.TextColor3 = Library.Scheme.DimColor
				other.Underline.Visible = false
			end
			Content.Visible = true
			SelectButton.TextColor3 = Library.Scheme.FontColor
			-- a lone section is always "active"; its underline conveys nothing, so only show it with 2+
			Underline.Visible = #Tabbox.Tabs > 1
			Tabbox.ActiveTab = SubTab
		end
		SubTab.Underline = Underline

		SelectButton.MouseButton1Click:Connect(function()
			SubTab:Show()
		end)

		table.insert(Tabbox.Tabs, SubTab)
		if not Tabbox.ActiveTab then
			SubTab:Show()
		end
		-- this section may have taken the count from 1 -> 2; refresh the active underline accordingly
		if Tabbox.ActiveTab then
			Tabbox.ActiveTab.Underline.Visible = #Tabbox.Tabs > 1
		end
		return SubTab
	end

	return Tabbox
end

local DIM_FACTOR = 0.62
local DimProps = { "BackgroundTransparency", "TextTransparency", "TextStrokeTransparency", "ImageTransparency" }
local DimState = {}
local DimPropsByClass = {}

local function dimPropsOf(inst)
	local class = inst.ClassName
	local props = DimPropsByClass[class]
	if not props then
		props = {}
		for _, prop in DimProps do
			local ok, value = pcall(function()
				return inst[prop]
			end)
			if ok and type(value) == "number" then
				table.insert(props, prop)
			end
		end
		DimPropsByClass[class] = props
	end
	return props
end

local function dimInstance(inst, on)
	if on then
		if DimState[inst] then
			return
		end
		local snap = {}
		for _, prop in dimPropsOf(inst) do
			local value = inst[prop]
			snap[prop] = value
			inst[prop] = value + (1 - value) * DIM_FACTOR
		end
		DimState[inst] = snap
	else
		local snap = DimState[inst]
		if not snap then
			return
		end
		for prop, value in snap do
			inst[prop] = value
		end
		DimState[inst] = nil
	end
end

local function dimTree(root, on)
	if not root then
		return
	end
	dimInstance(root, on)
	for _, child in root:GetDescendants() do
		dimInstance(child, on)
	end
end

local function dimChrome(record, on)
	if (record.Dimmed == true) == on then
		return
	end
	record.Dimmed = on
	for _, inst in record.Chrome do
		dimInstance(inst, on)
	end
end

function Library:ResetSearch()
	for _, entry in Library.SearchIndex do
		if entry.Dimmed then
			dimTree(entry.Row, false)
			entry.Dimmed = false
		end
	end
	for _, record in Library.SearchBoxes do
		dimChrome(record, false)
	end
	-- intentionally do NOT restore the pre-search tab/sections; leave the user where they are
	Library.Searching = false
end

-- scroll a matched element's column to it; deferred so a just-revealed tab has settled its layout first
local SEARCH_SCROLL_PAD = 8
local function scrollEntryIntoView(entry)
	if not entry then
		return
	end
	local row = entry.Row
	local column = entry.Column
	if not column and row then
		column = row:FindFirstAncestorOfClass("ScrollingFrame")
	end
	if not (row and column) then
		return
	end
	local function apply()
		local rowPos, rowSize = row.AbsolutePosition, row.AbsoluteSize
		local colPos, colSize = column.AbsolutePosition, column.AbsoluteSize
		if not (rowPos and rowSize and colPos and colSize) then
			return
		end
		local canvas = column.CanvasPosition or Vector2.new(0, 0)
		local rowTop = (rowPos.Y - colPos.Y) + canvas.Y
		-- already fully within the visible window: leave the scroll where it is
		if rowTop >= canvas.Y and (rowTop + rowSize.Y) <= (canvas.Y + colSize.Y) then
			return
		end
		local target = math.max(0, rowTop - SEARCH_SCROLL_PAD)
		column.CanvasPosition = Vector2.new(canvas.X, target)
	end
	if task and task.defer then
		task.defer(apply)
	else
		apply()
	end
end

function Library:UpdateSearch(query, enterPressed)
	query = tostring(query or ""):gsub("^%s*(.-)%s*$", "%1"):lower()

	if query == "" then
		Library:ResetSearch()
		return
	end

	Library.Searching = true

	local firstMatch, activeFirstMatch = nil, nil
	for _, entry in Library.SearchIndex do
		local matched = entry.Text:find(query, 1, true) ~= nil
		if entry.Dimmed == matched then
			entry.Dimmed = not matched
			dimTree(entry.Row, not matched)
		end
		if matched then
			firstMatch = firstMatch or entry
			if entry.Tab == Library.ActiveTab and not activeFirstMatch then
				activeFirstMatch = entry
			end
		end
	end

	for _, record in Library.SearchBoxes do
		local anyMatch = false
		for _, entry in record.Entries do
			if not entry.Dimmed then
				anyMatch = true
				break
			end
		end
		dimChrome(record, not anyMatch)
	end

	-- surface the same match the jump policy targets, then scroll its column to it
	local target
	if firstMatch and ((not activeFirstMatch) or enterPressed) then
		if firstMatch.Reveal then
			firstMatch.Reveal()
		end
		target = firstMatch
	elseif activeFirstMatch then
		target = activeFirstMatch
	end
	if target then
		scrollEntryIntoView(target)
	end
end

function Library:CreateWindow(windowInfo)
	windowInfo = Library:Validate(windowInfo, {
		Title = "Sentinel",
		Footer = "",
		Size = UDim2.fromOffset(582, 502),
		Position = UDim2.fromOffset(100, 100),
		ToggleKeybind = Enum.KeyCode.RightControl,
		ShowCustomCursor = false,
		NotifySide = "Left",
		Resizable = false,
		Center = false,
	})

	Library.ToggleKeybind = windowInfo.ToggleKeybind
	Library.ShowCustomCursor = windowInfo.ShowCustomCursor
	Library.NotifySide = windowInfo.NotifySide

	local Shell = MakeWindowShell(ScreenGui, windowInfo.Size, windowInfo.Position, windowInfo.Title, true)
	local MainOutline = Shell.Outline
	MainOutline.Visible = false

	if windowInfo.Center then
		local function center()
			local area = ScreenGui.AbsoluteSize
			if Library.WindowMoved or area.X < 100 or area.Y < 100 then
				return
			end
			local size = MainOutline.AbsoluteSize
			if size.X <= 0 or size.Y <= 0 then
				size = Vector2.new(windowInfo.Size.X.Offset, windowInfo.Size.Y.Offset)
			end
			MainOutline.Position = UDim2.fromOffset(math.floor((area.X - size.X) / 2), math.floor((area.Y - size.Y) / 2))
			KeepReachable(MainOutline)
		end
		center()
		Library:GiveSignal(ScreenGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(center))
	end

	local DragHandle = New("TextButton", {
		Parent = Shell.Body,
		Text = "",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, -165, 0, 16),
		ZIndex = 5,
	})
	Library:MakeDraggable(MainOutline, DragHandle, true)

	local ScaleHandle = New("Frame", {
		Parent = MainOutline,
		BackgroundColor3 = "Accent",
		BorderColor3 = "Border",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -1, 1, -1),
		Size = UDim2.fromOffset(10, 10),
		ZIndex = 50,
		Active = true,
	})
	Library:MakeScalable(MainOutline, ScaleHandle)

	if windowInfo.Footer and windowInfo.Footer ~= "" then
		New("TextLabel", {
			Parent = Shell.Body,
			Text = windowInfo.Footer,
			TextColor3 = "DimColor",
			TextStrokeTransparency = 0.5,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 2),
			Size = UDim2.new(0, 100, 0, 12),
			TextXAlignment = Enum.TextXAlignment.Right,
			Interactable = false,
		})
	end

	local SearchOuter = New("Frame", {
		Parent = Shell.Body,
		BackgroundColor3 = "Dark",
		BorderColor3 = "DarkBorder",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -36, 0, 1),
		Size = UDim2.fromOffset(120, 14),
		ZIndex = 6,
	})
	local SearchBox = New("TextBox", {
		Parent = SearchOuter,
		Text = "",
		PlaceholderText = "Search...",
		PlaceholderColor3 = Color3.fromRGB(90, 90, 90),
		TextColor3 = "FontColor",
		TextStrokeTransparency = 0.5,
		BackgroundColor3 = "Element",
		BorderColor3 = "ElementBorder",
		BorderSizePixel = 1,
		ClearTextOnFocus = false,
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 12,
		ZIndex = 6,
	})
	New("UIPadding", { Parent = SearchBox, PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 4) })
	Library.SearchBox = SearchBox

	Library:GiveSignal(SearchBox:GetPropertyChangedSignal("Text"):Connect(function()
		Library:UpdateSearch(SearchBox.Text)
	end))
	Library:GiveSignal(SearchBox.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			Library:UpdateSearch(SearchBox.Text, true)
		end
	end))

	local AccentRegion = New("Frame", {
		Parent = Shell.Body,
		BackgroundColor3 = "Accent",
		BorderColor3 = "Border",
		Position = UDim2.fromOffset(0, 18),
		Size = UDim2.new(1, 0, 1, -18),
	})
	local TabOutline = New("Frame", {
		Parent = AccentRegion,
		BackgroundColor3 = "Outline",
		BorderColor3 = "Border",
		Position = UDim2.fromOffset(1, 1),
		Size = UDim2.new(1, -2, 1, -2),
	})
	New("UIPadding", {
		Parent = TabOutline,
		PaddingTop = UDim.new(0, 1),
		PaddingBottom = UDim.new(0, 1),
		PaddingLeft = UDim.new(0, 1),
		PaddingRight = UDim.new(0, 1),
	})

	local TabStrip = New("Frame", {
		Parent = TabOutline,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 19),
	})
	New("UIListLayout", {
		Parent = TabStrip,
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 1),
	})

	local ContentArea = New("Frame", {
		Parent = TabOutline,
		BackgroundColor3 = "Inline",
		BorderColor3 = "Border",
		Position = UDim2.fromOffset(0, 20),
		Size = UDim2.new(1, 0, 1, -20),
	})

	local Window = { Tabs = {} }

	function Window:Toggle(value)
		if typeof(value) == "boolean" then
			Library.Toggled = value
		else
			Library.Toggled = not Library.Toggled
		end
		MainOutline.Visible = Library.Toggled

		if Library.Toggled then
			local binding = Library.ShowCursorBinding
			pcall(RunService.UnbindFromRenderStep, RunService, binding)
			RunService:BindToRenderStep(binding, Enum.RenderPriority.Last.Value, function()
				local show = Library.ShowCustomCursor and Cursor ~= nil
				UserInputService.MouseIconEnabled = not show
				drawCursor(show)
				if not (Library.Toggled and ScreenGui and ScreenGui.Parent) then
					UserInputService.MouseIconEnabled = OriginalMouseIconEnabled
					drawCursor(false)
					RunService:UnbindFromRenderStep(binding)
				end
			end)
		else
			TooltipFrame.Visible = false
			if CurrentMenu then
				CurrentMenu:Close()
			end
		end
	end
	function Library:Toggle(value)
		Window:Toggle(value)
	end

	function Window:ChangeTitle(title)
		Shell.Title.Text = title
	end

	function Window:AddTab(name)
		local TabButtonHolder = New("Frame", {
			Parent = TabStrip,
			Name = "TabInline",
			BackgroundColor3 = "Inline",
			BorderColor3 = "Border",
			Size = UDim2.new(0, 100, 1, 0),
			ZIndex = -1,
		})
		New("UIFlexItem", { Parent = TabButtonHolder, FlexMode = Enum.UIFlexMode.Fill })
		local TabButton = New("TextButton", {
			Parent = TabButtonHolder,
			Name = "TabBackground",
			Text = name,
			TextColor3 = "FontColor",
			TextStrokeTransparency = 0,
			BackgroundColor3 = "Body",
			BorderColor3 = "Border",
			Position = UDim2.fromOffset(1, 1),
			Size = UDim2.new(1, -2, 1, -2),
			ZIndex = 2,
		})

		local Container = New("Frame", {
			Parent = ContentArea,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Visible = false,
		})
		New("UIPadding", {
			Parent = Container,
			PaddingTop = UDim.new(0, 6),
			PaddingBottom = UDim.new(0, 6),
			PaddingLeft = UDim.new(0, 6),
			PaddingRight = UDim.new(0, 6),
		})
		New("UIListLayout", {
			Parent = Container,
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 6),
		})

		local function makeSide()
			local _, _, body = MakePanel(Container, UDim2.new(0.5, 0, 1, 0))
			New("UIFlexItem", { Parent = body.Parent.Parent, FlexMode = Enum.UIFlexMode.Fill })
			local Scroll = New("ScrollingFrame", {
				Parent = body,
				BackgroundTransparency = 1,
				BorderColor3 = "Border",
				Size = UDim2.fromScale(1, 1),
				CanvasSize = UDim2.fromOffset(0, 0),
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				ScrollBarThickness = 3,
				ScrollBarImageColor3 = "Accent",
				TopImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
				BottomImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
			})
			New("UIListLayout", { Parent = Scroll, Padding = UDim.new(0, 8) })
			New("UIPadding", {
				Parent = Scroll,
				PaddingTop = UDim.new(0, 8),
				PaddingBottom = UDim.new(0, 8),
				PaddingLeft = UDim.new(0, 8),
				PaddingRight = UDim.new(0, 8),
			})
			return Scroll
		end

		local LeftSide = makeSide()
		local RightSide = makeSide()

		local Tab = {
			Name = name,
			Container = Container,
			Button = TabButton,
			ButtonHolder = TabButtonHolder,
			LeftSide = LeftSide,
			RightSide = RightSide,
			Groupboxes = {},
		}

		-- set through the registry, or the theme applied at load paints the active tab back to Inline
		function Tab:Show()
			for _, other in Window.Tabs do
				other.Container.Visible = false
				FillInstance(other.ButtonHolder, { BackgroundColor3 = "Inline" })
				other.Button.BackgroundTransparency = 0
			end
			Container.Visible = true
			FillInstance(TabButtonHolder, { BackgroundColor3 = "Accent" })
			TabButton.BackgroundTransparency = 0.76
			Library.ActiveTab = Tab
		end

		function Tab:AddLeftGroupbox(boxName)
			return MakeGroupbox(LeftSide, boxName, Tab)
		end
		function Tab:AddRightGroupbox(boxName)
			return MakeGroupbox(RightSide, boxName, Tab)
		end
		function Tab:AddLeftTabbox()
			return MakeTabbox(LeftSide, Tab)
		end
		function Tab:AddRightTabbox()
			return MakeTabbox(RightSide, Tab)
		end

		TabButton.MouseButton1Click:Connect(function()
			Tab:Show()
		end)

		table.insert(Window.Tabs, Tab)
		Library.Tabs[name] = Tab
		if #Window.Tabs == 1 then
			Tab:Show()
		end
		return Tab
	end

	Library.Window = Window
	return Window
end

function Library:SetWatermarkVisibility(visible)
	if not Library.Watermark then
		local shell = MakeWindowShell(ScreenGui, UDim2.fromOffset(100, 24), UDim2.fromOffset(16, 16))
		shell.Outline.AutomaticSize = Enum.AutomaticSize.X
		shell.Body.AutomaticSize = Enum.AutomaticSize.X
		local label = New("TextLabel", {
			Parent = shell.Body,
			Text = "",
			TextColor3 = "FontColor",
			TextStrokeTransparency = 0,
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 0, 12),
			Position = UDim2.fromOffset(0, 2),
			TextXAlignment = Enum.TextXAlignment.Left,
			Interactable = false,
		})
		Library.Watermark = shell.Outline
		Library.WatermarkLabel = label
		Library:MakeDraggable(shell.Outline, shell.Body)
	end
	Library.Watermark.Visible = visible
end
function Library:SetWatermark(text)
	Library:SetWatermarkVisibility(true)
	Library.WatermarkLabel.Text = text
end

function Library:CreatePlayerList()
	local shell = MakeWindowShell(ScreenGui, UDim2.fromOffset(354, 282), UDim2.fromOffset(620, 16), "playerlist", true)
	Library:MakeDraggable(shell.Outline, shell.Body)

	local _, _, body = MakePanel(shell.Body, UDim2.new(1, 0, 1, -18), UDim2.fromOffset(0, 18))
	local Scroll = New("ScrollingFrame", {
		Parent = body,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = "Accent",
	})
	New("UIListLayout", { Parent = Scroll, Padding = UDim.new(0, 4) })
	New("UIPadding", {
		Parent = Scroll,
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 4),
		PaddingLeft = UDim.new(0, 4),
		PaddingRight = UDim.new(0, 4),
	})

	local PlayerList = { Holder = shell.Outline, Rows = {} }

	function PlayerList:SetPlayers(entries)
		for _, row in PlayerList.Rows do
			row:Destroy()
		end
		table.clear(PlayerList.Rows)
		for _, entry in entries do
			local Row = New("Frame", {
				Parent = Scroll,
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, 14),
			})
			New("UIListLayout", {
				Parent = Row,
				FillDirection = Enum.FillDirection.Horizontal,
			})
			New("UIPadding", { Parent = Row, PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 2) })
			local function col(text, withDivider)
				local lbl = New("TextLabel", {
					Parent = Row,
					Text = text,
					TextColor3 = Color3.fromRGB(180, 180, 180),
					BackgroundTransparency = 1,
					Size = UDim2.fromScale(0, 1),
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
				})
				New("UIStroke", { Parent = lbl })
				if withDivider then
					New("Frame", {
						Parent = lbl,
						BackgroundColor3 = "Divider",
						BorderColor3 = "Border",
						Position = UDim2.fromOffset(-10, 0),
						Size = UDim2.fromOffset(1, 12),
					})
				end
				New("UIFlexItem", { Parent = lbl, FlexMode = Enum.UIFlexMode.Fill })
			end
			col(entry.Name or "?")
			col(entry.Status or "None", true)
			col(entry.Team or "Neutral", true)
			table.insert(PlayerList.Rows, Row)
		end
	end

	function PlayerList:SetVisible(v)
		shell.Outline.Visible = v
	end

	function PlayerList:Refresh()
		local players = Players:GetPlayers()
		table.sort(players, function(a, b)
			return a.Name:lower() < b.Name:lower()
		end)
		local entries = {}
		for _, player in players do
			table.insert(entries, {
				Name = player.Name,
				Status = "None",
				Team = (player.Team and player.Team.Name) or "Neutral",
			})
		end
		PlayerList:SetPlayers(entries)
	end

	Library:GiveSignal(Players.PlayerAdded:Connect(function()
		PlayerList:Refresh()
	end))
	Library:GiveSignal(Players.PlayerRemoving:Connect(function()
		task.defer(function()
			PlayerList:Refresh()
		end)
	end))
	PlayerList:Refresh()

	Library.PlayerList = PlayerList
	return PlayerList
end

-- standalone draggable + corner-resizable chat/log window (not a groupbox component)
function Library:CreateChatLog(info)
	info = Library:Validate(info or {}, {
		Title = "chat",
		MaxLines = 100,
		Width = 300,
		Height = 180,
		Visible = false,
		ScaleText = false,
	})

	local shell = MakeWindowShell(ScreenGui, UDim2.fromOffset(info.Width, info.Height), info.Position or UDim2.fromOffset(300, 300), info.Title, true)
	shell.Outline.Visible = info.Visible and true or false

	-- drag only via the header strip, so the scroll area + resize handle stay free input regions
	local Header = New("Frame", {
		Parent = shell.Body,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 16),
		ZIndex = 5,
	})
	Library:MakeDraggable(shell.Outline, Header)

	local _, _, body = MakePanel(shell.Body, UDim2.new(1, 0, 1, -18), UDim2.fromOffset(0, 18))
	local Scroll = New("ScrollingFrame", {
		Parent = body,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = "Accent",
		TopImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
		BottomImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
	})
	New("UIListLayout", { Parent = Scroll, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 1) })
	New("UIPadding", {
		Parent = Scroll,
		PaddingTop = UDim.new(0, 2),
		PaddingBottom = UDim.new(0, 2),
		PaddingLeft = UDim.new(0, 3),
		PaddingRight = UDim.new(0, 3),
	})

	-- bottom-right resize grip; Active so it sinks input (doesn't scroll/drag underneath)
	local ResizeHandle = New("Frame", {
		Parent = shell.Outline,
		BackgroundColor3 = "Accent",
		BorderColor3 = "Border",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -1, 1, -1),
		Size = UDim2.fromOffset(10, 10),
		ZIndex = 20,
		Active = true,
	})

	local ChatLog = {
		Holder = shell.Outline,
		Scroll = Scroll,
		Header = Header,
		ResizeHandle = ResizeHandle,
		Lines = {},
		MaxLines = math.max(1, math.floor(info.MaxLines)),
		_counter = 0,
	}

	local setSize = Library:MakeResizable(shell.Outline, ResizeHandle, Vector2.new(160, 90), Vector2.new(720, 540))

	-- the grip only resizes the window, so scaled text follows its area against the size it opened at, from 12
	local baseArea = math.max(1, info.Width * info.Height)
	local function lineTextSize()
		local size = shell.Outline.Size
		return math.clamp(math.floor(12 * math.sqrt(size.X.Offset * size.Y.Offset / baseArea) + 0.5), 9, 32)
	end
	if info.ScaleText then
		local shownTextSize
		local function rescale(force)
			local textSize = lineTextSize()
			if textSize == shownTextSize and not force then
				return
			end
			shownTextSize = textSize
			for _, line in ChatLog.Lines do
				if line.Label then
					line.Label.TextSize = textSize
				end
			end
		end
		shell.Outline:GetPropertyChangedSignal("Size"):Connect(function()
			rescale()
		end)
		table.insert(Library.FontSizeHooks, function()
			if shell.Outline.Parent then
				rescale(true)
			end
		end)
	end

	-- pinned only when the user is already at/near the bottom; if they scrolled up, leave them
	local function isAtBottom()
		local ok, atBottom = pcall(function()
			local canvas = Scroll.AbsoluteCanvasSize
			local window = Scroll.AbsoluteWindowSize or Scroll.AbsoluteSize
			local maxScroll = math.max(0, canvas.Y - window.Y)
			return Scroll.CanvasPosition.Y >= maxScroll - 4
		end)
		return (not ok) or atBottom
	end
	local function pinBottom()
		local function apply()
			pcall(function()
				Scroll.CanvasPosition = Vector2.new(0, 1e7)
			end)
		end
		if task and task.defer then
			task.defer(apply)
		else
			apply()
		end
	end

	function ChatLog:Add(text)
		text = tostring(text)
		local pinned = isAtBottom()
		local order = self._counter
		self._counter = order + 1
		local label = New("TextLabel", {
			Parent = Scroll,
			Name = "Line",
			Text = text,
			TextColor3 = "FontColor",
			TextStrokeTransparency = 0,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextWrapped = true,
			LayoutOrder = order,
		})
		if info.ScaleText then
			label.TextSize = lineTextSize()
		end
		table.insert(self.Lines, { Text = text, Label = label })
		while #self.Lines > self.MaxLines do
			local oldest = table.remove(self.Lines, 1)
			if oldest and oldest.Label then
				pcall(function()
					oldest.Label:Destroy()
				end)
			end
		end
		if pinned then
			pinBottom()
		end
		return label
	end

	function ChatLog:Clear()
		for _, line in self.Lines do
			if line.Label then
				pcall(function()
					line.Label:Destroy()
				end)
			end
		end
		table.clear(self.Lines)
		self._counter = 0
	end

	function ChatLog:SetLines(lines)
		self:Clear()
		if type(lines) == "table" then
			for _, text in lines do
				self:Add(text)
			end
		end
	end

	function ChatLog:GetLines()
		local out = {}
		for i, line in self.Lines do
			out[i] = line.Text
		end
		return out
	end

	-- resize by a delta from the current size (clamped); the corner handle drives the same setSize
	function ChatLog:Resize(dx, dy)
		return setSize(shell.Outline.Size.X.Offset + (dx or 0), shell.Outline.Size.Y.Offset + (dy or 0))
	end

	function ChatLog:SetVisible(v)
		shell.Outline.Visible = v and true or false
	end
	function ChatLog:Show()
		self:SetVisible(true)
	end
	function ChatLog:Hide()
		self:SetVisible(false)
	end

	Library.ChatLog = ChatLog
	return ChatLog
end

-- answered once, by a button, Escape or a click outside the card, and nothing behind the dimmed screen takes a click until then
function Library:Confirm(info)
	info = Library:Validate(info, { Title = "Are you sure?", Rows = {}, Confirm = "Yes", Cancel = "No", Width = 400 })
	local function esc(s)
		return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
	end
	local MONO = Font.fromEnum(Enum.Font.RobotoMono)
	local rowsHeight = 0
	for _, row in info.Rows do
		rowsHeight += row.Mono and 24 or 19
	end
	local Scrim = New("TextButton", {
		Parent = ScreenGui,
		Text = "",
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 300,
	})
	local shell = MakeWindowShell(Scrim, UDim2.fromOffset(info.Width, 84 + rowsHeight), UDim2.new(0.5, 0, 0.5, 16), nil, true)
	shell.Outline.AnchorPoint = Vector2.new(0.5, 0.5)
	shell.Body.BackgroundTransparency = 0
	ScaleRoot(shell.Outline)
	-- the strip stops at the body's edge and draws no border of its own, so the accent frame still runs round the whole card
	New("Frame", {
		Parent = shell.Body,
		BackgroundColor3 = "Outline",
		Position = UDim2.fromOffset(-4, -2),
		Size = UDim2.new(1, 8, 0, 24),
	})
	New("Frame", {
		Parent = shell.Body,
		BackgroundColor3 = "Accent",
		BackgroundTransparency = 0.45,
		Position = UDim2.fromOffset(-4, 22),
		Size = UDim2.new(1, 8, 0, 1),
	})
	New("TextLabel", {
		Parent = shell.Body,
		Text = "<b>" .. esc(info.Title) .. "</b>",
		RichText = true,
		TextColor3 = "FontColor",
		TextStrokeTransparency = 0.4,
		TextSize = 14,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 0, 18),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})

	local Rows = New("Frame", {
		Parent = shell.Body,
		BackgroundColor3 = "Inline",
		BorderColor3 = "Border",
		BorderSizePixel = 1,
		Position = UDim2.fromOffset(0, 26),
		Size = UDim2.new(1, 0, 0, rowsHeight + 10),
	})
	New("UIPadding", { Parent = Rows, PaddingTop = UDim.new(0, 5), PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9) })
	New("UIListLayout", { Parent = Rows })
	for i, row in info.Rows do
		local Row = New("Frame", { Parent = Rows, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, row.Mono and 24 or 19), LayoutOrder = i })
		New("TextLabel", {
			Parent = Row,
			Text = tostring(row[1]),
			TextColor3 = "DimColor",
			TextStrokeTransparency = 0.6,
			TextSize = 13,
			BackgroundTransparency = 1,
			Size = UDim2.new(0, 78, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		if row.Mono then
			-- drawn like inline code, a dark rounded chip the value sits in, and a click copies the value
			local Chip = New("TextButton", {
				Parent = Row,
				Text = "",
				BackgroundColor3 = "Dark",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 78, 0.5, 0),
				Size = UDim2.fromOffset(0, 20),
				AutomaticSize = Enum.AutomaticSize.X,
			})
			New("UICorner", { Parent = Chip, CornerRadius = UDim.new(0, 4) })
			local ChipStroke = New("UIStroke", { Parent = Chip, Color = "DarkBorder", ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
			New("UIPadding", { Parent = Chip, PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) })
			local ChipText = New("TextLabel", {
				Parent = Chip,
				Text = tostring(row[2]),
				FontFace = MONO,
				TextColor3 = "FontColor",
				TextStrokeTransparency = 0.7,
				TextSize = 14,
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(0, 1),
				AutomaticSize = Enum.AutomaticSize.X,
			})
			Chip.MouseEnter:Connect(function()
				ChipStroke.Color = Library.Scheme.Accent
			end)
			Chip.MouseLeave:Connect(function()
				ChipStroke.Color = Library.Scheme.DarkBorder
			end)
			Chip.MouseButton1Click:Connect(function()
				local copy = setclipboard or toclipboard
				if not copy or not pcall(copy, tostring(row[2])) then
					return
				end
				ChipText.Text = "copied"
				task.delay(0.8, function()
					ChipText.Text = tostring(row[2])
				end)
			end)
		else
			local Value = New("TextLabel", {
				Parent = Row,
				Text = "<b>" .. esc(row[2]) .. "</b>",
				RichText = true,
				TextColor3 = row.Accent and "Accent" or "FontColor",
				TextStrokeTransparency = 0.6,
				TextSize = 13,
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(78, 0),
				Size = UDim2.new(1, -78, 1, 0),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
			})
			if typeof(row.Color) == "Color3" then
				Value.TextColor3 = row.Color
			end
		end
	end

	local function button(text, primary, side)
		local Button = New("TextButton", {
			Parent = shell.Body,
			Text = "<b>" .. esc(text) .. "</b>",
			RichText = true,
			TextColor3 = "FontColor",
			TextStrokeTransparency = primary and 0.3 or 0.5,
			TextSize = 13,
			BackgroundColor3 = primary and "Accent" or "Dark",
			AnchorPoint = Vector2.new(side, 1),
			Position = UDim2.new(side, 0, 1, 0),
			Size = UDim2.new(0.5, -3, 0, 28),
		})
		New("UICorner", { Parent = Button, CornerRadius = UDim.new(0, 4) })
		New("UIStroke", { Parent = Button, Color = primary and "Accent" or "ElementBorder", ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		local base, tint = primary and "Accent" or "Dark", primary and "White" or "FontColor"
		Button.MouseEnter:Connect(function()
			local hot = Library.Scheme[base]:Lerp(Library.Scheme[tint], primary and 0.15 or 0.08)
			TweenService:Create(Button, TweenInfo.new(0.12), { BackgroundColor3 = hot }):Play()
		end)
		Button.MouseLeave:Connect(function()
			TweenService:Create(Button, TweenInfo.new(0.12), { BackgroundColor3 = Library.Scheme[base] }):Play()
		end)
		return Button
	end
	-- Confirm = false leaves only the cancel button, across the whole card, for something that can only be looked at
	local Yes = info.Confirm ~= false and button(info.Confirm, true, 0) or nil
	local No = button(info.Cancel, false, 1)
	if not Yes then
		No.AnchorPoint = Vector2.new(0.5, 1)
		No.Position = UDim2.new(0.5, 0, 1, 0)
		No.Size = UDim2.new(1, 0, 0, 28)
	end

	local answered, escape = false, nil
	local function finish(answer)
		if answered then
			return
		end
		answered = true
		if escape then
			escape:Disconnect()
		end
		shell.Outline.Visible = false
		TweenService:Create(Scrim, TweenInfo.new(0.12), { BackgroundTransparency = 1 }):Play()
		task.delay(0.13, function()
			Scrim:Destroy()
		end)
		if type(info.Callback) == "function" then
			task.spawn(info.Callback, answer)
		end
	end
	if Yes then
		Yes.MouseButton1Click:Connect(function()
			finish(true)
		end)
	end
	No.MouseButton1Click:Connect(function()
		finish(false)
	end)
	Scrim.MouseButton1Click:Connect(function()
		finish(false)
	end)
	escape = Library:GiveSignal(UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Escape then
			finish(false)
		end
	end))

	TweenService:Create(Scrim, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { BackgroundTransparency = 0.35 }):Play()
	TweenService:Create(shell.Outline, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.5) }):Play()
	return {
		Close = function()
			finish(false)
		end,
	}
end

function Library:CreateChatWindow(info)
	info = info or {}
	local onSend, onTabClosed, onLineClicked, onLineCopied = info.OnSend, info.OnTabClosed, info.OnLineClicked, info.OnLineCopied
	local onSuggest, onTransform, onCommand = info.Suggest, info.Transform, info.Command
	info = Library:Validate(info, {
		Title = "chat",
		Width = 360,
		Height = 230,
		MaxLines = 200,
		Visible = false,
		Placeholder = "",
	})

	local shell = MakeWindowShell(ScreenGui, UDim2.fromOffset(info.Width, info.Height), info.Position or UDim2.fromOffset(640, 300), info.Title, true)
	shell.Outline.Visible = info.Visible and true or false

	local Header = New("Frame", {
		Parent = shell.Body,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 16),
		ZIndex = 5,
	})
	Library:MakeDraggable(shell.Outline, Header)
	local Status = New("TextLabel", {
		Parent = shell.Body,
		Text = "",
		RichText = true,
		TextColor3 = "FontColor",
		TextStrokeTransparency = 0.5,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 2),
		Size = UDim2.new(0.6, 0, 0, 12),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Interactable = false,
	})

	local AccentRegion = New("Frame", {
		Parent = shell.Body,
		BackgroundColor3 = "Accent",
		BorderColor3 = "Border",
		Position = UDim2.fromOffset(0, 18),
		Size = UDim2.new(1, 0, 1, -18),
	})
	local Frame = New("Frame", {
		Parent = AccentRegion,
		BackgroundColor3 = "Outline",
		BorderColor3 = "Border",
		Position = UDim2.fromOffset(1, 1),
		Size = UDim2.new(1, -2, 1, -2),
	})
	New("UIPadding", {
		Parent = Frame,
		PaddingTop = UDim.new(0, 1),
		PaddingBottom = UDim.new(0, 1),
		PaddingLeft = UDim.new(0, 1),
		PaddingRight = UDim.new(0, 1),
	})
	local TabStrip = New("ScrollingFrame", {
		Parent = Frame,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 19),
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 0,
		ElasticBehavior = Enum.ElasticBehavior.Never,
	})
	New("UIListLayout", {
		Parent = TabStrip,
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 1),
	})
	-- the wheel only scrolls a frame up and down by itself, so over the tab strip it is turned into a sideways scroll
	TabStrip.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			local maxX = math.max(0, TabStrip.AbsoluteCanvasSize.X - TabStrip.AbsoluteWindowSize.X)
			TabStrip.CanvasPosition = Vector2.new(math.clamp(TabStrip.CanvasPosition.X - input.Position.Z * 40, 0, maxX), 0)
		end
	end)
	local Content = New("Frame", {
		Parent = Frame,
		BackgroundColor3 = "Inline",
		BorderColor3 = "Border",
		Position = UDim2.fromOffset(0, 20),
		Size = UDim2.new(1, 0, 1, -20),
	})
	New("UIPadding", {
		Parent = Content,
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 4),
		PaddingLeft = UDim.new(0, 4),
		PaddingRight = UDim.new(0, 4),
	})
	local panel, _, body = MakePanel(Content, UDim2.new(1, 0, 1, -24))

	-- the outer frame clips, since a TextBox draws its own text past its edges once it is longer than the box
	local InputOuter = New("Frame", {
		Parent = Content,
		BackgroundColor3 = "Dark",
		BorderColor3 = "DarkBorder",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, -10, 0, 20),
		ClipsDescendants = true,
	})
	local Input = New("TextBox", {
		Parent = InputOuter,
		Text = "",
		PlaceholderText = info.Placeholder,
		PlaceholderColor3 = Color3.fromRGB(150, 150, 150),
		TextColor3 = "FontColor",
		TextStrokeTransparency = 0.5,
		BackgroundColor3 = "Element",
		BorderColor3 = "ElementBorder",
		BorderSizePixel = 1,
		ClearTextOnFocus = false,
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		TextXAlignment = Enum.TextXAlignment.Left,
		ClipsDescendants = true,
	})
	New("UIPadding", { Parent = Input, PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 5) })
	local commanding
	local Suggestions = New("Frame", {
		Parent = Content,
		BackgroundColor3 = "Dark",
		BorderColor3 = "Border",
		BorderSizePixel = 1,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -26),
		Size = UDim2.fromOffset(0, 20),
		AutomaticSize = Enum.AutomaticSize.X,
		Visible = false,
		ZIndex = 8,
	})
	New("UIListLayout", { Parent = Suggestions, FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 2), VerticalAlignment = Enum.VerticalAlignment.Center })
	New("UIPadding", { Parent = Suggestions, PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 2) })
	local shownSuggestions = {}
	local function applySuggestion(pick)
		Suggestions.Visible = false
		Input.Text = pick.text
		Input.CursorPosition = #pick.text + 1
		task.defer(function()
			pcall(function()
				Input:CaptureFocus()
			end)
		end)
	end
	local function showSuggestions(list)
		for _, old in Suggestions:GetChildren() do
			if old:IsA("TextButton") then
				old:Destroy()
			end
		end
		shownSuggestions = type(list) == "table" and list or {}
		for i, pick in shownSuggestions do
			local item = New("TextButton", {
				Parent = Suggestions,
				Text = tostring(pick.label),
				TextColor3 = "FontColor",
				TextStrokeTransparency = 0.6,
				BackgroundColor3 = i == 1 and "Accent" or "Element",
				BackgroundTransparency = i == 1 and 0.55 or 0,
				BorderColor3 = "ElementBorder",
				BorderSizePixel = 1,
				Size = UDim2.fromOffset(0, 16),
				AutomaticSize = Enum.AutomaticSize.X,
				LayoutOrder = i,
				ZIndex = 9,
			})
			New("UIPadding", { Parent = item, PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 5) })
			item.MouseButton1Click:Connect(function()
				applySuggestion(pick)
			end)
		end
		Suggestions.Visible = #shownSuggestions > 0
	end
	Input:GetPropertyChangedSignal("Text"):Connect(function()
		local text = Input.Text
		-- a finished :code: becomes its emoji as it is typed, and the caret follows it to the end of the line
		if type(onTransform) == "function" then
			local ok, changed = pcall(onTransform, text)
			if ok and type(changed) == "string" and changed ~= text then
				Input.Text = changed
				Input.CursorPosition = #changed + 1
				return
			end
		end
		local tint = text:sub(1, 1) == "/" or nil
		if type(onCommand) == "function" then
			local ok, got = pcall(onCommand, text)
			tint = ok and got or nil
		end
		local key = typeof(tint) == "Color3" and tint:ToHex() or tint
		if key ~= commanding then
			commanding = key
			FillInstance(InputOuter, { BackgroundColor3 = tint == true and "Accent" or "Dark" })
			FillInstance(Input, { TextColor3 = tint and "White" or "FontColor", BackgroundColor3 = "Element" })
			if typeof(tint) == "Color3" then
				InputOuter.BackgroundColor3 = tint
			end
			if tint then
				Input.BackgroundColor3 = Library.Scheme.Element:Lerp(typeof(tint) == "Color3" and tint or Library.Scheme.Accent, 0.4)
			end
		end
		if type(onSuggest) == "function" then
			local ok, list = pcall(onSuggest, text)
			showSuggestions(ok and list or nil)
		end
	end)
	-- Tab takes the first suggestion, and whatever tab character the box let in on the way is dropped with it
	Library:GiveSignal(UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Tab and Input:IsFocused() and #shownSuggestions > 0 then
			local pick = shownSuggestions[1]
			task.defer(function()
				applySuggestion(pick)
			end)
		end
	end))

	local ResizeHandle = New("Frame", {
		Parent = shell.Outline,
		BackgroundColor3 = "Accent",
		BorderColor3 = "Border",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -1, 1, -1),
		Size = UDim2.fromOffset(8, 8),
		ZIndex = 20,
		Active = true,
	})
	Library:MakeResizable(shell.Outline, ResizeHandle, Vector2.new(240, 140), Vector2.new(900, 640))

	local Chat = { Holder = shell.Outline, Input = Input, Tabs = {}, Order = {}, Current = nil }

	local baseArea = math.max(1, info.Width * info.Height)
	local function textSize()
		local size = shell.Outline.Size
		return math.clamp(math.floor(12 * math.sqrt(size.X.Offset * size.Y.Offset / baseArea) + 0.5), 10, 30)
	end
	local function isAtBottom(scroll)
		local ok, atBottom = pcall(function()
			local maxScroll = math.max(0, scroll.AbsoluteCanvasSize.Y - scroll.AbsoluteWindowSize.Y)
			return scroll.CanvasPosition.Y >= maxScroll - 4
		end)
		return (not ok) or atBottom
	end
	local function pinBottom(scroll)
		task.defer(function()
			pcall(function()
				scroll.CanvasPosition = Vector2.new(0, 1e7)
			end)
		end)
	end
	local function escText(s)
		return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
	end
	local function tabLabel(tab)
		return "<b>" .. escText(tab.Title) .. "</b>"
	end
	-- the unread badge is the constant Red rather than a theme colour, so no theme can make it blend into the tab
	local function styleTab(tab, active)
		FillInstance(tab.Holder, { BackgroundColor3 = active and "Accent" or "Inline" })
		tab.Button.BackgroundTransparency = active and 0.76 or 0
		tab.Badge.Visible = tab.Unread > 0
		tab.BadgeText.Text = "<b>" .. (tab.Unread > 99 and "99+" or tostring(tab.Unread)) .. "</b>"
	end

	-- the button lives in the line's right padding, so the text wraps short of it and the two grow together
	local function sizeAction(line, action, size)
		local width = math.floor(size * ((action:GetAttribute("Chars") or 4) * 0.62 + 1.8))
		action.TextSize = size
		action.Size = UDim2.fromOffset(width, size + 4)
		local pad = line:FindFirstChildOfClass("UIPadding")
		if pad then
			pad.PaddingRight = UDim.new(0, width + 8)
		end
	end

	local shownSize
	local function layout(force)
		local size = textSize()
		if size == shownSize and not force then
			return
		end
		shownSize = size
		local inputHeight = size + 8
		InputOuter.Size = UDim2.new(1, -10, 0, inputHeight)
		panel.Size = UDim2.new(1, 0, 1, -(inputHeight + 4))
		Suggestions.Position = UDim2.new(0, 0, 1, -(inputHeight + 6))
		Input.TextSize = size
		for _, tab in Chat.Tabs do
			for _, line in tab.Lines do
				line.TextSize = size
				local action = line:FindFirstChild("Action")
				if action then
					sizeAction(line, action, size)
				end
			end
			tab.BadgeText.TextSize = 12
			if tab.Close then
				tab.Close.TextSize = 15
			end
		end
	end
	shell.Outline:GetPropertyChangedSignal("Size"):Connect(function()
		layout()
	end)
	table.insert(Library.FontSizeHooks, function()
		if shell.Outline.Parent then
			layout(true)
		end
	end)

	-- tabs share the strip until they would get too narrow to read, then keep that width and the strip scrolls sideways
	local function layoutTabs()
		local count = #Chat.Order
		if count == 0 then
			return
		end
		-- the strip is measured on screen but sized before the gui scale, and the last tab takes the leftover pixels so it meets the edge
		local room = math.round(TabStrip.AbsoluteSize.X / (Library.GuiScale or 1)) - (count - 1)
		local width = math.max(84, math.floor(room / count))
		for i, id in Chat.Order do
			local tab = Chat.Tabs[id]
			if tab then
				local last = i == count and width * count <= room
				tab.Holder.Size = UDim2.new(0, last and room - width * (count - 1) or width, 1, 0)
			end
		end
	end
	TabStrip:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutTabs)
	local function revealTab(tab)
		task.defer(function()
			pcall(function()
				local left = tab.Holder.AbsolutePosition.X - TabStrip.AbsolutePosition.X + TabStrip.CanvasPosition.X
				local right = left + tab.Holder.AbsoluteSize.X
				local view = TabStrip.AbsoluteWindowSize.X
				local x = TabStrip.CanvasPosition.X
				if left < x then
					x = left
				elseif right > x + view then
					x = right - view
				end
				TabStrip.CanvasPosition = Vector2.new(math.max(0, x), 0)
			end)
		end)
	end

	function Chat:AddTab(id, title, opts)
		if self.Tabs[id] then
			return self.Tabs[id]
		end
		opts = opts or {}
		local Holder = New("Frame", {
			Parent = TabStrip,
			BackgroundColor3 = "Inline",
			BorderColor3 = "Border",
			Size = UDim2.new(0, 84, 1, 0),
		})
		local Button = New("TextButton", {
			Parent = Holder,
			Text = "",
			RichText = true,
			TextColor3 = "FontColor",
			TextStrokeTransparency = 0,
			BackgroundColor3 = "Body",
			BorderColor3 = "Border",
			Position = UDim2.fromOffset(1, 1),
			Size = UDim2.new(1, -2, 1, -2),
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 2,
		})
		-- sits well left of the cross and rounded, so the two never read as one shape
		local Badge = New("Frame", {
			Parent = Holder,
			BackgroundColor3 = "Red",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, opts.Closable and -25 or -6, 0.5, 0),
			Size = UDim2.fromOffset(0, 14),
			AutomaticSize = Enum.AutomaticSize.X,
			Visible = false,
			ZIndex = 3,
		})
		New("UICorner", { Parent = Badge, CornerRadius = UDim.new(0, 4) })
		New("UIPadding", { Parent = Badge, PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) })
		local BadgeScale = New("UIScale", { Parent = Badge })
		local BadgeText = New("TextLabel", {
			Parent = Badge,
			Text = "",
			RichText = true,
			TextColor3 = "White",
			TextStrokeTransparency = 0.6,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(6, 14),
			AutomaticSize = Enum.AutomaticSize.X,
			TextSize = 12,
			ZIndex = 4,
			Interactable = false,
		})
		local Scroll = New("ScrollingFrame", {
			Parent = body,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			CanvasSize = UDim2.fromOffset(0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ScrollBarThickness = 3,
			ScrollBarImageColor3 = "Accent",
			TopImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
			BottomImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
			Visible = false,
		})
		New("UIListLayout", { Parent = Scroll, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) })
		New("UIPadding", {
			Parent = Scroll,
			PaddingTop = UDim.new(0, 4),
			PaddingBottom = UDim.new(0, 4),
			PaddingLeft = UDim.new(0, 6),
			PaddingRight = UDim.new(0, 8),
		})
		local tab = {
			Id = id,
			Title = title,
			Unread = 0,
			Holder = Holder,
			Button = Button,
			Badge = Badge,
			BadgeText = BadgeText,
			BadgeScale = BadgeScale,
			Scroll = Scroll,
			Lines = {},
			Images = {},
			Counter = 0,
			Placeholder = opts.Placeholder,
		}
		Button.Text = tabLabel(tab)
		if opts.Closable then
			-- the button stays full width under the cross so the tab is one colour behind it, and the padding keeps the name clear of it
			New("UIPadding", { Parent = Button, PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16) })
			local Close = New("TextButton", {
				Parent = Holder,
				Text = "<b>X</b>",
				RichText = true,
				TextColor3 = "DimColor",
				TextStrokeTransparency = 0.5,
				TextSize = 15,
				BackgroundTransparency = 1,
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -3, 0.5, 0),
				Size = UDim2.fromOffset(14, 15),
				ZIndex = 3,
			})
			Close.MouseEnter:Connect(function()
				FillInstance(Close, { TextColor3 = "Red" })
			end)
			Close.MouseLeave:Connect(function()
				FillInstance(Close, { TextColor3 = "DimColor" })
			end)
			Close.MouseButton1Click:Connect(function()
				Chat:RemoveTab(id)
				if type(onTabClosed) == "function" then
					task.spawn(onTabClosed, id)
				end
			end)
			tab.Close = Close
		end
		Button.MouseButton1Click:Connect(function()
			Chat:SelectTab(id)
		end)
		self.Tabs[id] = tab
		table.insert(self.Order, id)
		Holder.LayoutOrder = #self.Order
		layoutTabs()
		if self.Current == nil then
			self:SelectTab(id)
		else
			styleTab(tab, false)
		end
		return tab
	end

	function Chat:SelectTab(id)
		local tab = self.Tabs[id]
		if not tab then
			return
		end
		self.Current = id
		tab.Unread = 0
		for _, other in self.Tabs do
			other.Scroll.Visible = other == tab
			styleTab(other, other == tab)
		end
		Input.PlaceholderText = tab.Placeholder or info.Placeholder
		pinBottom(tab.Scroll)
		revealTab(tab)
	end

	function Chat:RemoveTab(id)
		local tab = self.Tabs[id]
		if not tab or self.Order[1] == id then
			return
		end
		tab.Holder:Destroy()
		tab.Scroll:Destroy()
		self.Tabs[id] = nil
		table.remove(self.Order, table.find(self.Order, id))
		layoutTabs()
		if self.Current == id then
			self.Current = nil
			self:SelectTab(self.Order[1])
		end
	end

	function Chat:Add(id, text, meta, copyText, quiet)
		local tab = self.Tabs[id]
		if not tab then
			return nil
		end
		local pinned = isAtBottom(tab.Scroll)
		tab.Counter += 1
		local line = New("TextButton", {
			Parent = tab.Scroll,
			Text = text,
			RichText = true,
			TextColor3 = "FontColor",
			TextStrokeTransparency = 0.6,
			BackgroundColor3 = "Accent",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextWrapped = true,
			TextSize = textSize(),
			LayoutOrder = tab.Counter * 2,
		})
		if meta ~= nil and type(onLineClicked) == "function" then
			line.MouseEnter:Connect(function()
				line.BackgroundTransparency = 0.88
			end)
			line.MouseLeave:Connect(function()
				line.BackgroundTransparency = 1
			end)
			line.MouseButton1Click:Connect(function()
				task.spawn(onLineClicked, id, meta)
			end)
		end
		if type(copyText) == "string" and type(onLineCopied) == "function" then
			line.MouseButton2Click:Connect(function()
				line.BackgroundTransparency = 0.6
				task.delay(0.25, function()
					line.BackgroundTransparency = 1
				end)
				task.spawn(onLineCopied, id, copyText)
			end)
		end
		table.insert(tab.Lines, line)
		while #tab.Lines > info.MaxLines do
			local oldest = table.remove(tab.Lines, 1)
			local image = tab.Images[oldest]
			tab.Images[oldest] = nil
			pcall(function()
				oldest:Destroy()
				if image then
					image:Destroy()
				end
			end)
		end
		-- a quiet line is one the reader wrote themselves, which is never news to them
		if self.Current ~= id and not quiet then
			tab.Unread += 1
			styleTab(tab, false)
			tab.BadgeScale.Scale = 1.45
			TweenService:Create(tab.BadgeScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
		if pinned then
			pinBottom(tab.Scroll)
		end
		return line
	end

	function Chat:AddAction(id, text, label, onPress, quiet, meta, copyText)
		local line = self:Add(id, text, meta, copyText, quiet)
		if not line then
			return nil
		end
		New("UIPadding", { Parent = line })
		local Action = New("TextButton", {
			Parent = line,
			Name = "Action",
			Text = "<b>" .. escText(label) .. "</b>",
			RichText = true,
			TextColor3 = "FontColor",
			TextStrokeTransparency = 0.3,
			BackgroundColor3 = "Accent",
			Position = UDim2.new(1, 6, 0, -1),
		})
		Action:SetAttribute("Chars", #tostring(label))
		New("UICorner", { Parent = Action, CornerRadius = UDim.new(0, 4) })
		New("UIStroke", { Parent = Action, Color = "Accent", ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		sizeAction(line, Action, line.TextSize)
		Action.MouseEnter:Connect(function()
			TweenService:Create(Action, TweenInfo.new(0.12), { BackgroundColor3 = Library.Scheme.Accent:Lerp(Library.Scheme.White, 0.15) }):Play()
		end)
		Action.MouseLeave:Connect(function()
			TweenService:Create(Action, TweenInfo.new(0.12), { BackgroundColor3 = Library.Scheme.Accent }):Play()
		end)
		Action.MouseButton1Click:Connect(function()
			if type(onPress) == "function" then
				task.spawn(onPress)
			end
		end)
		return line, Action
	end

	-- the canvas offset is read while the tab is the one showing, since a hidden scroll frame reports no layout
	function Chat:Reveal(id, line)
		local tab = self.Tabs[id]
		if not (tab and line and line.Parent == tab.Scroll) then
			return false
		end
		if self.Current ~= id then
			self:SelectTab(id)
		end
		task.defer(function()
			local scroll = tab.Scroll
			local maxScroll = math.max(0, scroll.AbsoluteCanvasSize.Y - scroll.AbsoluteWindowSize.Y)
			local target = math.clamp(line.AbsolutePosition.Y - scroll.AbsolutePosition.Y + scroll.CanvasPosition.Y - 4, 0, maxScroll)
			TweenService:Create(scroll, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CanvasPosition = Vector2.new(0, target) }):Play()
			line.BackgroundTransparency = 0.55
			TweenService:Create(line, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
		end)
		return true
	end

	function Chat:Clear(id)
		local tab = self.Tabs[id]
		if not tab then
			return
		end
		for _, line in tab.Lines do
			pcall(function()
				line:Destroy()
			end)
		end
		for _, image in tab.Images do
			pcall(function()
				image:Destroy()
			end)
		end
		table.clear(tab.Lines)
		table.clear(tab.Images)
	end

	-- a sibling row rather than a child, since a child placed off the line's own size feeds back into its automatic height
	function Chat:SetImage(line, image, width, height)
		local tab
		for _, t in self.Tabs do
			if line and line.Parent == t.Scroll then
				tab = t
				break
			end
		end
		if not tab then
			return nil
		end
		local old = tab.Images[line]
		tab.Images[line] = nil
		if old then
			pcall(function()
				old:Destroy()
			end)
		end
		if not image then
			return nil
		end
		local pinned = isAtBottom(tab.Scroll)
		local holder = New("Frame", {
			Parent = tab.Scroll,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, height + 4),
			LayoutOrder = line.LayoutOrder + 1,
		})
		New("ImageLabel", {
			Parent = holder,
			Image = image,
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Fit,
			Position = UDim2.fromOffset(4, 2),
			Size = UDim2.fromOffset(width, height),
		})
		tab.Images[line] = holder
		if pinned then
			pinBottom(tab.Scroll)
		end
		return holder
	end
	function Chat:SetTitle(id, title)
		local tab = self.Tabs[id]
		if tab and type(title) == "string" then
			tab.Title = title
			tab.Button.Text = tabLabel(tab)
		end
	end
	function Chat:SetStatus(text)
		local plain = escText(text or "")
		Status.Text = plain ~= "" and ("<b>" .. plain .. "</b>") or ""
	end
	function Chat:Focus()
		pcall(function()
			Input:CaptureFocus()
		end)
	end
	-- a font size picked in settings rewrites every text size, so showing the window puts its own scaled size back
	function Chat:SetVisible(v)
		shell.Outline.Visible = v and true or false
		if v then
			layout(true)
		end
	end

	Input.FocusLost:Connect(function(enter)
		-- with suggestions showing, Enter takes the first one the way Tab does and the line stays to keep typing
		if enter and Suggestions.Visible and #shownSuggestions > 0 then
			applySuggestion(shownSuggestions[1])
			return
		end
		local text = Input.Text
		if not enter or text:match("^%s*$") then
			return
		end
		Input.Text = ""
		if type(onSend) == "function" then
			task.spawn(onSend, Chat.Current, text)
		end
	end)

	layout()
	return Chat
end

-- standalone, domain-neutral macro-creator window: an editable step sequence the consumer drives off GetSequence()
-- whether the topbar inset applies depends on the host ScreenGui, so a point counts as inside under either reading
function Library:PointerInside(frame)
	local p = UserInputService:GetMouseLocation()
	local inset = GuiService:GetGuiInset()
	local pos, size = frame.AbsolutePosition, frame.AbsoluteSize
	for _, y in { p.Y, p.Y - inset.Y } do
		if p.X >= pos.X and p.X <= pos.X + size.X and y >= pos.Y and y <= pos.Y + size.Y then
			return true
		end
	end
	return false
end

function Library:CreateMacroCreator(info)
	info = info or {}
	local onSave, onLoad, onDelete, onClear, onSelect = info.OnSave, info.OnLoad, info.OnDelete, info.OnClear, info.OnSelect
	info = Library:Validate(info, {
		Title = "macro creator",
		Width = 360,
		Height = 364,
		Visible = false,
	})

	local shell = MakeWindowShell(ScreenGui, UDim2.fromOffset(info.Width, info.Height), UDim2.fromOffset(330, 120), info.Title, true)
	shell.Outline.Visible = info.Visible and true or false

	local Header = New("Frame", {
		Parent = shell.Body,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 16),
		ZIndex = 5,
	})
	Library:MakeDraggable(shell.Outline, Header)

	local CloseBtn = New("TextButton", {
		Parent = shell.Body,
		Text = "X",
		TextColor3 = "FontColor",
		TextStrokeTransparency = 0.5,
		TextSize = 16,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.fromOffset(16, 16),
		ZIndex = 8,
	})

	-- name + saved-macro picker so the window is a self-contained editor (load/delete an existing macro)
	local NameBox = New("TextBox", {
		Parent = shell.Body,
		Text = "",
		PlaceholderText = "macro name",
		PlaceholderColor3 = Color3.fromRGB(90, 90, 90),
		TextColor3 = "FontColor",
		TextStrokeTransparency = 0.5,
		BackgroundColor3 = "Element",
		BorderColor3 = "ElementBorder",
		BorderSizePixel = 1,
		ClearTextOnFocus = false,
		Position = UDim2.fromOffset(0, 18),
		Size = UDim2.new(1, -18, 0, 15),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 6,
	})
	New("UIPadding", { Parent = NameBox, PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 4) })

	local SavedRow = New("Frame", {
		Parent = shell.Body,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 36),
		Size = UDim2.new(1, 0, 0, 15),
		ZIndex = 6,
	})
	New("UIListLayout", {
		Parent = SavedRow,
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 3),
		VerticalAlignment = Enum.VerticalAlignment.Center,
	})
	local SavedOuter = New("Frame", {
		Parent = SavedRow,
		BackgroundColor3 = "Dark",
		BorderColor3 = "DarkBorder",
		Size = UDim2.new(0, 0, 0, 15),
		ZIndex = 6,
	})
	New("UIFlexItem", { Parent = SavedOuter, FlexMode = Enum.UIFlexMode.Fill })
	local SavedBtn = New("TextButton", {
		Parent = SavedOuter,
		Text = "saved macros",
		TextColor3 = "DimColor",
		TextStrokeTransparency = 0.5,
		BackgroundColor3 = "Element",
		BorderColor3 = "ElementBorder",
		BorderSizePixel = 1,
		AutoButtonColor = false,
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 7,
	})
	New("UIPadding", { Parent = SavedBtn, PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 12) })
	New("TextLabel", {
		Parent = SavedBtn,
		Text = "+",
		TextColor3 = "DimColor",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 2, 0.5, 0),
		Size = UDim2.fromOffset(8, 12),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 7,
	})
	local function savedActionBtn(text, width)
		return New("TextButton", {
			Parent = SavedRow,
			Text = text,
			TextColor3 = "FontColor",
			TextStrokeTransparency = 0.5,
			BackgroundColor3 = "Element",
			BorderColor3 = "ElementBorder",
			BorderSizePixel = 1,
			AutoButtonColor = false,
			Size = UDim2.new(0, width, 0, 15),
			ZIndex = 7,
		})
	end
	local LoadBtn = savedActionBtn("Load", 40)
	local DeleteBtn = savedActionBtn("Delete", 50)

	local Toolbar = New("Frame", {
		Parent = shell.Body,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 54),
		Size = UDim2.new(1, 0, 0, 16),
		ZIndex = 6,
	})
	New("UIListLayout", {
		Parent = Toolbar,
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 3),
		VerticalAlignment = Enum.VerticalAlignment.Center,
	})
	local function toolButton(text, width)
		return New("TextButton", {
			Parent = Toolbar,
			Text = text,
			TextColor3 = "FontColor",
			TextStrokeTransparency = 0.5,
			BackgroundColor3 = "Element",
			BorderColor3 = "ElementBorder",
			BorderSizePixel = 1,
			AutoButtonColor = false,
			ClipsDescendants = true,
			Size = UDim2.new(0, width, 0, 15),
			TextSize = 11,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 7,
		})
	end
	local AddBtn = toolButton("+ Add", 50)
	-- the gate belongs on the toolbar, not as a step: it is one condition for the whole macro and the list stays a list
	local GateBtn = toolButton("Gate: off", 62)
	local SaveBtn = toolButton("Save", 44)
	local ClearBtn = toolButton("Clear", 44)

	local gateVars = {}
	for _, v in ipairs(info.GateVars or {}) do
		table.insert(gateVars, {
			label = type(v) == "table" and v.label or tostring(v),
			unit = (type(v) == "table" and v.unit) or "",
			ops = (type(v) == "table" and v.ops) or { ">=", "<=", ">", "<", "==" },
		})
	end

	local _, _, listBody = MakePanel(shell.Body, UDim2.new(1, 0, 1, -72), UDim2.fromOffset(0, 72))
	local Scroll = New("ScrollingFrame", {
		Parent = listBody,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = "Accent",
	})
	New("UIListLayout", { Parent = Scroll, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) })
	New("UIPadding", {
		Parent = Scroll,
		PaddingTop = UDim.new(0, 2),
		PaddingBottom = UDim.new(0, 2),
		PaddingLeft = UDim.new(0, 2),
		PaddingRight = UDim.new(0, 3),
	})

	local MACRO_ROW_H = 24
	local MACRO_DRAG_POLL, MACRO_DRAG_EDGE, MACRO_DRAG_SCROLL = 0.02, 20, 6
	local mDrag = { index = nil, target = nil, ghost = nil }
	-- the dragged row leaves the list, so this holds its gap open where it would land
	local Spacer = New("Frame", {
		Parent = Scroll,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, MACRO_ROW_H),
		Visible = false,
		LayoutOrder = 0,
	})
	local DropLine = New("Frame", {
		Parent = listBody,
		BackgroundColor3 = "Accent",
		BorderSizePixel = 0,
		Size = UDim2.new(1, -8, 0, 2),
		Visible = false,
		ZIndex = 30,
	})

	local Macro
	local function hoverable(button, idle, hot)
		button.MouseEnter:Connect(function()
			button.BackgroundColor3 = Library.Scheme[hot or "Pop"]
		end)
		button.MouseLeave:Connect(function()
			button.BackgroundColor3 = Library.Scheme[idle or "Element"]
		end)
		return button
	end
	for _, b in { AddBtn, GateBtn, SaveBtn, ClearBtn, LoadBtn, DeleteBtn } do
		hoverable(b)
	end
	local function scrim(z)
		return New("TextButton", {
			Parent = shell.Outline,
			Text = "",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			AutoButtonColor = false,
			Visible = false,
			ZIndex = z,
		})
	end
	local function popup(z)
		return New("Frame", {
			Parent = shell.Outline,
			BackgroundColor3 = "Dark",
			BorderColor3 = "Accent",
			BorderSizePixel = 1,
			Size = UDim2.fromOffset(150, 0),
			Visible = false,
			ZIndex = z,
		})
	end
	local function placeUnder(frame, button, width, height)
		local x = button.AbsolutePosition.X - shell.Outline.AbsolutePosition.X
		local y = button.AbsolutePosition.Y - shell.Outline.AbsolutePosition.Y + button.AbsoluteSize.Y + 2
		frame.Size = UDim2.fromOffset(width, height)
		frame.Position = UDim2.fromOffset(
			math.clamp(x, 2, math.max(2, shell.Outline.AbsoluteSize.X - width - 4)),
			math.clamp(y, 2, math.max(2, shell.Outline.AbsoluteSize.Y - height - 4))
		)
	end
	local function popupList(parent, position, size, z)
		local list = New("ScrollingFrame", {
			Parent = parent,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = position,
			Size = size,
			CanvasSize = UDim2.fromOffset(0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ScrollBarThickness = 3,
			ScrollBarImageColor3 = "Accent",
			ZIndex = z,
		})
		New("UIListLayout", { Parent = list, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 1) })
		return list
	end
	local function clearButtons(holder)
		for _, c in holder:GetChildren() do
			if c:IsA("TextButton") then
				c:Destroy()
			end
		end
	end

	-- one filtered list serves both adding a step and changing what a step is, so the two never drift apart
	local TypeScrim = scrim(69)
	local TypePicker = popup(70)
	local TypeFilter = New("TextBox", {
		Parent = TypePicker,
		Text = "",
		PlaceholderText = "filter",
		PlaceholderColor3 = "DimColor",
		TextColor3 = "FontColor",
		TextStrokeTransparency = 0.5,
		BackgroundColor3 = "Element",
		BorderColor3 = "ElementBorder",
		BorderSizePixel = 1,
		ClearTextOnFocus = false,
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 0, 17),
		TextSize = 11,
		ZIndex = 71,
	})
	local TypeList = popupList(TypePicker, UDim2.fromOffset(4, 24), UDim2.new(1, -8, 1, -28), 71)
	local typePicked, typeCurrent = nil, nil

	local function closeTypePicker()
		typePicked, typeCurrent = nil, nil
		TypePicker.Visible = false
		TypeScrim.Visible = false
	end
	TypeScrim.MouseButton1Click:Connect(closeTypePicker)

	local function paintTypePicker()
		clearButtons(TypeList)
		local needle = TypeFilter.Text:lower()
		local order = 0
		for _, key in ipairs(Macro._order) do
			local cfg = Macro.StepTypes[key] or {}
			local label = tostring(cfg.Label or key)
			if needle == "" or label:lower():find(needle, 1, true) or key:lower():find(needle, 1, true) then
				order += 1
				local idle = key == typeCurrent and "Pop" or "Element"
				local entry = hoverable(New("TextButton", {
					Parent = TypeList,
					Text = "",
					BackgroundColor3 = idle,
					BorderSizePixel = 0,
					AutoButtonColor = false,
					Size = UDim2.new(1, 0, 0, 17),
					LayoutOrder = order,
					ZIndex = 72,
				}), idle, "Pop")
				New("Frame", {
					Parent = entry,
					BackgroundColor3 = cfg.Color or "FontColor",
					BorderSizePixel = 0,
					Size = UDim2.new(0, 3, 1, 0),
					ZIndex = 73,
				})
				New("TextLabel", {
					Parent = entry,
					Text = label,
					TextColor3 = cfg.Color or "FontColor",
					TextStrokeTransparency = 0.4,
					BackgroundTransparency = 1,
					Position = UDim2.fromOffset(8, 0),
					Size = UDim2.new(1, -10, 1, 0),
					TextSize = 11,
					TextTruncate = Enum.TextTruncate.AtEnd,
					TextXAlignment = Enum.TextXAlignment.Left,
					ZIndex = 73,
				})
				entry.MouseButton1Click:Connect(function()
					local pick = typePicked
					closeTypePicker()
					if pick then
						pick(key)
					end
				end)
			end
		end
	end
	TypeFilter:GetPropertyChangedSignal("Text"):Connect(paintTypePicker)

	local function openTypePicker(button, current, onPick)
		typePicked, typeCurrent = onPick, current
		TypeFilter.Text = ""
		paintTypePicker()
		placeUnder(TypePicker, button, 150, math.clamp(#Macro._order * 18 + 30, 60, 230))
		TypeScrim.Visible = true
		TypePicker.Visible = true
	end

	local ChoiceScrim = scrim(73)
	local ChoicePicker = popup(74)
	local ChoiceList = popupList(ChoicePicker, UDim2.fromOffset(4, 4), UDim2.new(1, -8, 1, -8), 75)
	local function closeChoicePicker()
		ChoicePicker.Visible = false
		ChoiceScrim.Visible = false
	end
	ChoiceScrim.MouseButton1Click:Connect(closeChoicePicker)
	local function openChoicePicker(button, values, current, onPick)
		clearButtons(ChoiceList)
		for order, value in ipairs(values) do
			local idle = value == current and "Pop" or "Element"
			local entry = hoverable(New("TextButton", {
				Parent = ChoiceList,
				Text = tostring(value),
				TextColor3 = "FontColor",
				TextStrokeTransparency = 0.4,
				BackgroundColor3 = idle,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Size = UDim2.new(1, 0, 0, 17),
				TextSize = 11,
				TextTruncate = Enum.TextTruncate.AtEnd,
				LayoutOrder = order,
				ZIndex = 76,
			}), idle, "Pop")
			entry.MouseButton1Click:Connect(function()
				closeChoicePicker()
				onPick(value)
			end)
		end
		placeUnder(ChoicePicker, button, math.max(90, button.AbsoluteSize.X), math.clamp(#values * 18 + 8, 26, 180))
		ChoiceScrim.Visible = true
		ChoicePicker.Visible = true
	end

	local RowScrim = scrim(77)
	local RowMenu = New("Frame", {
		Parent = shell.Outline,
		BackgroundColor3 = "Dark",
		BorderColor3 = "Accent",
		BorderSizePixel = 1,
		Size = UDim2.fromOffset(112, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		ZIndex = 78,
	})
	New("UIListLayout", { Parent = RowMenu, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 1) })
	New("UIPadding", {
		Parent = RowMenu,
		PaddingTop = UDim.new(0, 2),
		PaddingBottom = UDim.new(0, 2),
		PaddingLeft = UDim.new(0, 2),
		PaddingRight = UDim.new(0, 2),
	})
	local function closeRowMenu()
		RowMenu.Visible = false
		RowScrim.Visible = false
	end
	RowScrim.MouseButton1Click:Connect(closeRowMenu)
	RowScrim.MouseButton2Click:Connect(closeRowMenu)
	local function openRowMenu(entries)
		clearButtons(RowMenu)
		for order, entry in ipairs(entries) do
			local item = hoverable(New("TextButton", {
				Parent = RowMenu,
				Text = entry.text,
				TextColor3 = entry.tint or "FontColor",
				TextStrokeTransparency = 0.4,
				BackgroundColor3 = "Element",
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Size = UDim2.new(1, 0, 0, 17),
				TextSize = 11,
				LayoutOrder = order,
				ZIndex = 79,
			}), "Element", "Pop")
			item.MouseButton1Click:Connect(function()
				closeRowMenu()
				entry.act()
			end)
		end
		local pointer = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
		local x = pointer.X - shell.Outline.AbsolutePosition.X
		local y = pointer.Y - shell.Outline.AbsolutePosition.Y
		RowMenu.Position = UDim2.fromOffset(
			math.clamp(x, 0, math.max(0, shell.Outline.AbsoluteSize.X - 116)),
			math.clamp(y, 0, math.max(0, shell.Outline.AbsoluteSize.Y - (#entries * 18 + 8)))
		)
		RowMenu.Visible = true
		RowScrim.Visible = true
	end
	local function closePopups()
		closeTypePicker()
		closeChoicePicker()
		closeRowMenu()
	end

	local ResizeHandle = New("Frame", {
		Parent = shell.Outline,
		BackgroundColor3 = "Accent",
		BorderColor3 = "Border",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -1, 1, -1),
		Size = UDim2.fromOffset(10, 10),
		ZIndex = 50,
		Active = true,
	})

	Macro = {
		Holder = shell.Outline,
		Scroll = Scroll,
		Header = Header,
		NameBox = NameBox,
		ResizeHandle = ResizeHandle,
		Steps = {},
		StepTypes = {},
		_order = {},
		OnSave = onSave,
		OnLoad = onLoad,
		OnDelete = onDelete,
		OnClear = onClear,
		OnSelect = onSelect,
	}

	local setSize = Library:MakeResizable(shell.Outline, ResizeHandle, Vector2.new(230, 210), Vector2.new(560, 560))

	local savedNames, selectedName = {}, nil
	local SavedMenu = Library:AddContextMenu(SavedOuter, function()
		return UDim2.fromOffset(SavedOuter.AbsoluteSize.X, 0)
	end, function()
		return { 0, SavedOuter.AbsoluteSize.Y + 1 }
	end, 1)
	local SListOuter = New("Frame", {
		Parent = SavedMenu.Menu,
		BackgroundColor3 = "Dark",
		BorderColor3 = "DarkBorder",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ZIndex = 50,
	})
	New("UIPadding", { Parent = SListOuter, PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 2) })
	local SListInner = New("Frame", {
		Parent = SListOuter,
		BackgroundColor3 = "Element",
		BorderColor3 = "ElementBorder",
		BorderSizePixel = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ZIndex = 50,
	})
	local SItemList = New("Frame", {
		Parent = SListInner,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ZIndex = 50,
	})
	New("UIListLayout", { Parent = SItemList, Padding = UDim.new(0, 2) })
	New("UIPadding", { Parent = SItemList, PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 2) })
	local function buildSavedMenu()
		for _, c in SItemList:GetChildren() do
			if c:IsA("TextButton") then
				c:Destroy()
			end
		end
		for _, name in ipairs(savedNames) do
			local item = New("TextButton", {
				Parent = SItemList,
				Text = name,
				TextColor3 = "DimColor",
				TextStrokeTransparency = 0.5,
				BackgroundColor3 = "Pop",
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, 14),
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 51,
			})
			New("UIPadding", { Parent = item, PaddingLeft = UDim.new(0, 5) })
			item.MouseButton1Click:Connect(function()
				selectedName = name
				SavedBtn.Text = name
				NameBox.Text = name
				SavedMenu:Close()
				if Macro.OnSelect then
					Library:SafeCallback(Macro.OnSelect, name)
				end
			end)
		end
		SavedMenu:SetSize(UDim2.fromOffset(SavedOuter.AbsoluteSize.X, math.min(#savedNames, 8) * 16 + 8))
	end
	SavedBtn.MouseButton1Click:Connect(function()
		if #savedNames == 0 then
			return
		end
		buildSavedMenu()
		SavedMenu:Toggle()
	end)

	local KEY_NONE = "None"
	local activeCapture, capturedInput
	Library:GiveSignal(UserInputService.InputBegan:Connect(function(input)
		if activeCapture and input.UserInputType == Enum.UserInputType.Keyboard then
			capturedInput = input
			local name = input.KeyCode == Enum.KeyCode.Escape and KEY_NONE or input.KeyCode.Name
			activeCapture(name)
			activeCapture = nil
		end
	end))

	-- field editor; writes straight back into step.data[field.Key] on edit. no hardcoded font.
	local function makeEditor(parent, field, step)
		local kind = field.Kind
		if kind == "number" or kind == "text" then
			local box = New("TextBox", {
				Parent = parent,
				Text = tostring(step.data[field.Key] ~= nil and step.data[field.Key] or (field.Default ~= nil and field.Default or "")),
				PlaceholderText = field.Placeholder or "",
				PlaceholderColor3 = Color3.fromRGB(90, 90, 90),
				TextColor3 = "FontColor",
				TextStrokeTransparency = 0.5,
				BackgroundColor3 = "Element",
				BorderColor3 = "ElementBorder",
				BorderSizePixel = 1,
				ClearTextOnFocus = false,
				Size = UDim2.new(0, math.clamp(field.Width or 96, 60, 104), 0, 17),
				TextSize = 11,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 12,
			})
			New("UIPadding", { Parent = box, PaddingLeft = UDim.new(0, 5) })
			box.FocusLost:Connect(function()
				if kind == "number" then
					local n = tonumber(box.Text)
					if n == nil then
						n = field.Default or 0
					end
					step.data[field.Key] = n
					box.Text = tostring(n)
				else
					-- a pasted name brings its line break along, and a tool called "Sigil Helmet\r" never matches the real one
					local text = box.Text:match("^%s*(.-)%s*$")
					step.data[field.Key] = text
					box.Text = text
				end
			end)
			return box
		elseif kind == "choice" then
			local options = field.Options or { "a", "b" }
			step.data[field.Key] = step.data[field.Key] or field.Default or options[1]
			local btn = hoverable(New("TextButton", {
				Parent = parent,
				Text = tostring(step.data[field.Key]),
				TextColor3 = "FontColor",
				TextStrokeTransparency = 0.5,
				BackgroundColor3 = "Element",
				BorderColor3 = "ElementBorder",
				BorderSizePixel = 1,
				AutoButtonColor = false,
				Size = UDim2.new(0, math.clamp(field.Width or 96, 60, 104), 0, 17),
				TextSize = 11,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 12,
			}))
			New("UIPadding", { Parent = btn, PaddingLeft = UDim.new(0, 5) })
			btn.MouseButton1Click:Connect(function()
				openChoicePicker(btn, options, step.data[field.Key], function(value)
					step.data[field.Key] = value
					btn.Text = tostring(value)
				end)
			end)
			return btn
		elseif kind == "key" then
			step.data[field.Key] = step.data[field.Key] or field.Default or KEY_NONE
			local btn = New("TextButton", {
				Parent = parent,
				Text = "[" .. tostring(step.data[field.Key]) .. "]",
				TextColor3 = "FontColor",
				TextStrokeTransparency = 0.5,
				BackgroundColor3 = "Element",
				BorderColor3 = "ElementBorder",
				BorderSizePixel = 1,
				AutoButtonColor = false,
				Size = UDim2.new(0, field.Width or 58, 0, 14),
				ZIndex = 12,
			})
			btn.MouseButton1Click:Connect(function()
				btn.Text = "[...]"
				activeCapture = function(name)
					step.data[field.Key] = name
					btn.Text = "[" .. name .. "]"
				end
			end)
			return btn
		end
	end

	local MACRO_DRAG_SLOP = 8
	local selected, selectionAnchor = {}, nil
	local clipboard = {}

	local EmptyState = New("TextLabel", {
		Parent = Scroll,
		Name = "EmptyState",
		Text = "No steps yet.\nUse + Add to start the macro.",
		TextColor3 = "DimColor",
		TextStrokeTransparency = 0.7,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 44),
		TextSize = 11,
		TextWrapped = true,
		LayoutOrder = -1,
	})

	local function indexOf(s)
		for i, st in ipairs(Macro.Steps) do
			if st == s then
				return i
			end
		end
		return nil
	end
	-- a picked row keeps its tint through a hover, so a block of picked rows still reads as one
	local function paintRow(st)
		local row = st.Row
		if not row then
			return
		end
		if selected[st] then
			row.BackgroundColor3 = Library.Scheme.Accent:Lerp(Library.Scheme.Element, st._hot and 0.55 or 0.7)
			row.BorderColor3 = Library.Scheme.Accent
		else
			row.BackgroundColor3 = st._hot and Library.Scheme.Pop or Library.Scheme.Element
			row.BorderColor3 = st._hot and Library.Scheme.Accent or Library.Scheme.ElementBorder
		end
	end
	local function renumber()
		for i, st in ipairs(Macro.Steps) do
			st.Row.LayoutOrder = i
			if st._index then
				st._index.Text = tostring(i)
			end
			paintRow(st)
		end
		EmptyState.Visible = #Macro.Steps == 0
		if shell.Title then
			shell.Title.Text = #Macro.Steps > 0 and (info.Title .. "  (" .. #Macro.Steps .. ")") or info.Title
		end
	end

	local function selectedSteps()
		local out = {}
		for _, st in ipairs(Macro.Steps) do
			if selected[st] then
				table.insert(out, st)
			end
		end
		return out
	end
	local function setSelection(list)
		table.clear(selected)
		for _, st in ipairs(list) do
			selected[st] = true
		end
		selectionAnchor = list[#list]
		renumber()
	end
	local function toggleSelected(st)
		selected[st] = not selected[st] or nil
		selectionAnchor = st
		renumber()
	end
	local function selectRange(st)
		local anchor = indexOf(selectionAnchor) and selectionAnchor or st
		local from, to = indexOf(anchor), indexOf(st)
		if not (from and to) then
			return
		end
		local range = {}
		for i = math.min(from, to), math.max(from, to) do
			table.insert(range, Macro.Steps[i])
		end
		setSelection(range)
		selectionAnchor = anchor
	end
	local function scrollToStep(st)
		local row = st and st.Row
		if not row then
			return
		end
		task.defer(function()
			local top = row.AbsolutePosition.Y - Scroll.AbsolutePosition.Y
			local view = (Scroll.AbsoluteWindowSize or Scroll.AbsoluteSize).Y
			if top < 0 or top + row.AbsoluteSize.Y > view then
				Scroll.CanvasPosition = Vector2.new(0, math.max(0, Scroll.CanvasPosition.Y + top - 4))
			end
		end)
	end

	-- the block keeps its own order and lands as one at the slot, which is counted with the block still in the list
	local function moveGroup(group, slot)
		local before = 0
		for _, g in ipairs(group) do
			local i = indexOf(g)
			if i and i < slot then
				before += 1
			end
		end
		for _, g in ipairs(group) do
			local i = indexOf(g)
			if i then
				table.remove(Macro.Steps, i)
			end
		end
		local at = math.clamp(slot - before, 1, #Macro.Steps + 1)
		for k, g in ipairs(group) do
			table.insert(Macro.Steps, at + k - 1, g)
		end
		setSelection(group)
	end

	local function macroPointerY()
		local raw = UserInputService:GetMouseLocation().Y
		local adjusted = raw - GuiService:GetGuiInset().Y
		local top = listBody.AbsolutePosition.Y
		local bottom = top + listBody.AbsoluteSize.Y
		if adjusted >= top and adjusted <= bottom then
			return adjusted
		end
		if raw >= top and raw <= bottom then
			return raw
		end
		return adjusted
	end

	-- the landing slot is whichever row the pointer is above the middle of, so dropping past the last one appends
	local function macroDropSlot()
		local y = macroPointerY()
		for index, st in ipairs(Macro.Steps) do
			local row = st.Row
			if row and row.Parent and row.Visible and y < row.AbsolutePosition.Y + row.AbsoluteSize.Y / 2 then
				return index
			end
		end
		return #Macro.Steps + 1
	end

	local function macroPaintDrop(slot)
		local steps = Macro.Steps
		local taken = mDrag.group and #mDrag.group or 1
		for index, st in ipairs(steps) do
			if st.Row and st.Row.Parent then
				st.Row.LayoutOrder = index >= slot and index + taken or index
			end
		end
		Spacer.Size = UDim2.new(1, 0, 0, MACRO_ROW_H * taken + 2 * (taken - 1))
		Spacer.LayoutOrder = slot
		Spacer.Visible = true
		local anchor = (steps[slot] or steps[#steps] or {}).Row
		if not (anchor and anchor.Parent) then
			DropLine.Visible = false
			return
		end
		local y = steps[slot] and anchor.AbsolutePosition.Y or (anchor.AbsolutePosition.Y + anchor.AbsoluteSize.Y)
		DropLine.Position = UDim2.fromOffset(3, y - listBody.AbsolutePosition.Y - 1)
		DropLine.Visible = true
	end

	local function macroAutoScroll()
		local y = macroPointerY()
		local top = listBody.AbsolutePosition.Y
		local bottom = top + listBody.AbsoluteSize.Y
		local step = 0
		if y < top + MACRO_DRAG_EDGE then
			step = -MACRO_DRAG_SCROLL
		elseif y > bottom - MACRO_DRAG_EDGE then
			step = MACRO_DRAG_SCROLL
		end
		if step ~= 0 then
			local maxScroll = math.max(0, Scroll.AbsoluteCanvasSize.Y - (Scroll.AbsoluteWindowSize or Scroll.AbsoluteSize).Y)
			Scroll.CanvasPosition = Vector2.new(0, math.clamp(Scroll.CanvasPosition.Y + step, 0, maxScroll))
		end
	end

	local function macroClearDrag()
		DropLine.Visible = false
		Spacer.Visible = false
		Spacer.Size = UDim2.new(1, 0, 0, MACRO_ROW_H)
		if mDrag.ghost then
			pcall(function()
				mDrag.ghost:Destroy()
			end)
			mDrag.ghost = nil
		end
		for index, st in ipairs(Macro.Steps) do
			if st.Row and st.Row.Parent then
				st.Row.LayoutOrder = index
				st.Row.Visible = true
			end
		end
		renumber()
	end

	local function macroBeginDrag(st)
		if mDrag.step then
			return
		end
		closePopups()
		mDrag.step, mDrag.target, mDrag.armed = st, nil, false
		mDrag.group = selected[st] and selectedSteps() or { st }
		mDrag.origin = UserInputService:GetMouseLocation()
		task.spawn(function()
			-- a press that never moved is a click, and reordering on one is what shuffled steps by accident
			while mDrag.step == st and not mDrag.armed do
				if #Macro.Steps > 1 and (UserInputService:GetMouseLocation() - mDrag.origin).Magnitude > MACRO_DRAG_SLOP then
					mDrag.armed = true
				end
				task.wait(MACRO_DRAG_POLL)
			end
			if mDrag.step ~= st then
				return
			end
			local carried = mDrag.group
			local row = st.Row
			local ok, ghost = pcall(function()
				return row:Clone()
			end)
			if ok and ghost then
				ghost.Name = "DragGhost"
				ghost.LayoutOrder = 0
				ghost.Visible = true
				ghost.BackgroundTransparency = 0.15
				ghost.AnchorPoint = Vector2.new(0, 0.5)
				ghost.Size = UDim2.fromOffset(row.AbsoluteSize.X, row.AbsoluteSize.Y)
				ghost.ZIndex = 60
				ghost.Parent = shell.Outline
				mDrag.ghost = ghost
				if #carried > 1 then
					New("TextLabel", {
						Parent = ghost,
						Text = "+" .. (#carried - 1),
						TextColor3 = "Accent",
						TextStrokeTransparency = 0.3,
						BackgroundColor3 = "Dark",
						BorderColor3 = "Accent",
						BorderSizePixel = 1,
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -60, 0, MACRO_ROW_H / 2),
						Size = UDim2.fromOffset(26, 15),
						TextSize = 11,
						ZIndex = 62,
					})
				end
			end
			for _, g in ipairs(carried) do
				if g.Row then
					g.Row.Visible = false
				end
			end
			while mDrag.step == st do
				mDrag.target = macroDropSlot()
				macroPaintDrop(mDrag.target)
				macroAutoScroll()
				if mDrag.ghost then
					mDrag.ghost.Position = UDim2.fromOffset(
						listBody.AbsolutePosition.X - shell.Outline.AbsolutePosition.X + 2,
						macroPointerY() - shell.Outline.AbsolutePosition.Y
					)
				end
				task.wait(MACRO_DRAG_POLL)
			end
		end)
	end

	local function macroEndDrag(commit)
		local st, to, armed, group = mDrag.step, mDrag.target, mDrag.armed, mDrag.group
		mDrag.step, mDrag.target, mDrag.armed, mDrag.group = nil, nil, false, nil
		macroClearDrag()
		if not st then
			return
		end
		-- pressing one of several picked rows drags the lot, so narrowing to the one pressed waits until the press is known to be a click
		if not armed then
			if commit and indexOf(st) then
				setSelection({ st })
			end
			return
		end
		if commit and to and group then
			moveGroup(group, to)
		end
	end

	local function makeRow(step)
		local row = New("Frame", {
			Parent = Scroll,
			Name = "Step",
			BackgroundColor3 = "Element",
			BorderColor3 = "ElementBorder",
			BorderSizePixel = 1,
			Size = UDim2.new(1, 0, 0, MACRO_ROW_H),
		})
		step.Row = row
		-- a frame only sees what its buttons and boxes did not take, so the whole row drags without stealing their clicks
		row.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton2 then
				if not selected[step] then
					setSelection({ step })
				end
				Macro:OpenStepMenu()
				return
			end
			if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
				return
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl) then
				toggleSelected(step)
				return
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift) then
				selectRange(step)
				return
			end
			if not selected[step] then
				setSelection({ step })
			end
			macroBeginDrag(step)
		end)
		local grip = New("Frame", {
			Parent = row,
			Name = "Grip",
			BackgroundColor3 = "Accent",
			BorderSizePixel = 0,
			Size = UDim2.new(0, 2, 1, 0),
			Visible = false,
			ZIndex = 11,
		})
		step._index = New("TextLabel", {
			Parent = row,
			Name = "Index",
			Text = "",
			TextColor3 = "DimColor",
			TextStrokeTransparency = 0.6,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(4, 0),
			Size = UDim2.fromOffset(14, MACRO_ROW_H),
			TextSize = 10,
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 11,
		})
		local cfg = Macro.StepTypes[step.type] or { Label = step.type }
		-- the type reads as a coloured chip rather than loose text, which is what gives the list a column to scan down
		local badgeColour = cfg.Color or Library.Scheme.FontColor
		local badge = New("TextButton", {
			Parent = row,
			Name = "Badge",
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = badgeColour,
			BackgroundTransparency = 0.62,
			BorderColor3 = badgeColour,
			BorderSizePixel = 1,
			Position = UDim2.fromOffset(21, 4),
			Size = UDim2.fromOffset(84, MACRO_ROW_H - 8),
			ZIndex = 11,
		})
		-- the label cannot be the same hue as the fill it sits on, which is what made these unreadable
		New("TextLabel", {
			Parent = badge,
			Name = "Type",
			Text = cfg.Label or step.type,
			TextColor3 = Color3.fromRGB(244, 244, 244),
			TextStrokeTransparency = 0.55,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(3, 0),
			Size = UDim2.new(1, -13, 1, 0),
			TextSize = 11,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 12,
		})
		-- the UI font has no ▾, so the caret is drawn in pixels like the folder chevrons
		local caretDot = function(x, y)
			return { x, y, 1, 1, Color3.fromRGB(244, 244, 244), 0.35, 12 }
		end
		PixelGlyph(badge, UDim2.new(1, -8, 0.5, -1), Vector2.new(5, 3), { caretDot(0, 0), caretDot(1, 1), caretDot(2, 2), caretDot(3, 1), caretDot(4, 0) }).Name = "Caret"
		badge.MouseEnter:Connect(function()
			badge.BackgroundTransparency = 0.4
		end)
		badge.MouseLeave:Connect(function()
			badge.BackgroundTransparency = 0.62
		end)
		badge.MouseButton1Click:Connect(function()
			openTypePicker(badge, step.type, function(key)
				Macro:SetStepType(step, key)
			end)
		end)
		local left = New("Frame", {
			Parent = row,
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Position = UDim2.fromOffset(111, 0),
			Size = UDim2.new(1, -169, 1, 0),
			ZIndex = 11,
		})
		New("UIListLayout", {
			Parent = left,
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 4),
			VerticalAlignment = Enum.VerticalAlignment.Center,
		})
		for _, field in ipairs(cfg.Fields or {}) do
			makeEditor(left, field, step)
		end
		local right = New("Frame", {
			Parent = row,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -3, 0.5, 0),
			Size = UDim2.fromOffset(54, 16),
			ZIndex = 11,
		})
		New("UIListLayout", {
			Parent = right,
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 2),
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		})
		local function actBtn(text, order, colour)
			local b = New("TextButton", {
				Parent = right,
				Text = text,
				TextColor3 = colour or "DimColor",
				TextStrokeTransparency = 0.5,
				TextSize = 11,
				BackgroundColor3 = "Dark",
				BorderColor3 = "DarkBorder",
				BorderSizePixel = 1,
				AutoButtonColor = false,
				Size = UDim2.fromOffset(16, 16),
				LayoutOrder = order,
				ZIndex = 12,
			})
			b.MouseEnter:Connect(function()
				b.BackgroundColor3 = Library.Scheme.Pop
				b.TextColor3 = colour or Library.Scheme.FontColor
			end)
			b.MouseLeave:Connect(function()
				b.BackgroundColor3 = Library.Scheme.Dark
				b.TextColor3 = colour or Library.Scheme.DimColor
			end)
			return b
		end
		local up, down = actBtn("▲", 1), actBtn("▼", 2)
		up.MouseButton1Click:Connect(function()
			Macro:MoveStep(step, -1)
		end)
		down.MouseButton1Click:Connect(function()
			Macro:MoveStep(step, 1)
		end)
		-- quiet until the row is under the cursor, so eight rows are not eight sets of buttons competing with the values
		local function fade(on)
			for _, b in right:GetChildren() do
				if b:IsA("TextButton") then
					b.TextTransparency = on and 0 or 0.45
					b.BackgroundTransparency = on and 0 or 0.5
				end
			end
		end
		row.MouseEnter:Connect(function()
			step._hot = true
			grip.Visible = true
			fade(true)
			paintRow(step)
		end)
		row.MouseLeave:Connect(function()
			step._hot = false
			grip.Visible = false
			fade(false)
			paintRow(step)
		end)
		fade(false)
		actBtn("X", 3, Color3.fromRGB(215, 90, 90)).MouseButton1Click:Connect(function()
			Macro:RemoveStep(step)
		end)
		return row
	end

	function Macro:RegisterStepType(name, config)
		config = config or {}
		if not self.StepTypes[name] then
			table.insert(self._order, name)
		end
		self.StepTypes[name] = config
		return self
	end

	function Macro:AddStep(typeKey, data, at)
		local cfg = self.StepTypes[typeKey]
		if not cfg then
			return nil
		end
		local step = { type = typeKey, data = {} }
		for _, field in ipairs(cfg.Fields or {}) do
			if data and data[field.Key] ~= nil then
				step.data[field.Key] = data[field.Key]
			else
				step.data[field.Key] = field.Default
			end
		end
		if data then
			for k, v in data do
				if k ~= "type" and step.data[k] == nil then
					step.data[k] = v
				end
			end
		end
		makeRow(step)
		if at then
			table.insert(self.Steps, math.clamp(at, 1, #self.Steps + 1), step)
		else
			table.insert(self.Steps, step)
		end
		renumber()
		return step
	end

	function Macro:RemoveStep(ref)
		local i = type(ref) == "number" and ref or indexOf(ref)
		if not i then
			return
		end
		local step = self.Steps[i]
		if step then
			selected[step] = nil
			if step.Row then
				pcall(function()
					step.Row:Destroy()
				end)
			end
		end
		table.remove(self.Steps, i)
		renumber()
	end

	function Macro:MoveStep(ref, delta)
		local i = type(ref) == "number" and ref or indexOf(ref)
		if not i then
			return
		end
		local j = i + delta
		if j < 1 or j > #self.Steps then
			return
		end
		self.Steps[i], self.Steps[j] = self.Steps[j], self.Steps[i]
		renumber()
	end

	-- a new type keeps whatever values it shares a field name with, so a Wait turned into a Loop Click keeps its duration
	function Macro:SetStepType(ref, typeKey)
		local step = type(ref) == "number" and self.Steps[ref] or ref
		local cfg = self.StepTypes[typeKey]
		if not (step and cfg and indexOf(step)) or step.type == typeKey then
			return
		end
		local old = step.data
		step.type = typeKey
		step.data = {}
		for _, field in ipairs(cfg.Fields or {}) do
			if old[field.Key] ~= nil then
				step.data[field.Key] = old[field.Key]
			else
				step.data[field.Key] = field.Default
			end
		end
		local was = step.Row
		makeRow(step)
		if was then
			pcall(function()
				was:Destroy()
			end)
		end
		renumber()
	end

	local function resolveSteps(list)
		local out = {}
		for _, v in ipairs(list or {}) do
			local st = type(v) == "number" and Macro.Steps[v] or v
			if st and indexOf(st) then
				table.insert(out, st)
			end
		end
		return out
	end
	function Macro:SetSelection(list)
		setSelection(resolveSteps(list))
	end
	function Macro:SelectedIndices()
		local out = {}
		for i, st in ipairs(self.Steps) do
			if selected[st] then
				table.insert(out, i)
			end
		end
		return out
	end
	function Macro:SelectAll()
		setSelection(table.clone(self.Steps))
	end
	function Macro:ClearSelection()
		setSelection({})
	end
	function Macro:MoveSelectedTo(slot)
		local picked = selectedSteps()
		if #picked > 0 then
			moveGroup(picked, slot)
		end
	end
	function Macro:DeleteSelected()
		local picked = selectedSteps()
		for i = #picked, 1, -1 do
			self:RemoveStep(picked[i])
		end
		setSelection({})
	end

	local function snapshot(st)
		local data = {}
		for k, v in st.data do
			data[k] = v
		end
		return { type = st.type, data = data }
	end
	local function insertCopies(copies, at)
		local fresh = {}
		for k, c in ipairs(copies) do
			local st = Macro:AddStep(c.type, c.data, at + k - 1)
			if st then
				table.insert(fresh, st)
			end
		end
		setSelection(fresh)
		scrollToStep(fresh[#fresh])
		return fresh
	end
	function Macro:CopySelected()
		local picked = selectedSteps()
		if #picked == 0 then
			return
		end
		table.clear(clipboard)
		for _, st in ipairs(picked) do
			table.insert(clipboard, snapshot(st))
		end
	end
	function Macro:Paste()
		if #clipboard == 0 then
			return
		end
		local picked = selectedSteps()
		insertCopies(clipboard, #picked > 0 and indexOf(picked[#picked]) + 1 or #self.Steps + 1)
	end
	function Macro:DuplicateSelected()
		local picked = selectedSteps()
		if #picked == 0 then
			return
		end
		local copies = {}
		for _, st in ipairs(picked) do
			table.insert(copies, snapshot(st))
		end
		insertCopies(copies, indexOf(picked[#picked]) + 1)
	end
	function Macro:CutSelected()
		self:CopySelected()
		self:DeleteSelected()
	end
	function Macro:OpenStepMenu()
		local many = #selectedSteps() > 1
		openRowMenu({
			{ text = many and "Duplicate all" or "Duplicate", act = function()
				self:DuplicateSelected()
			end },
			{ text = many and "Copy all" or "Copy", act = function()
				self:CopySelected()
			end },
			{ text = "Paste below", tint = #clipboard > 0 and "FontColor" or "DimColor", act = function()
				self:Paste()
			end },
			{ text = many and "Delete all" or "Delete", tint = Color3.fromRGB(255, 120, 120), act = function()
				self:DeleteSelected()
			end },
		})
	end

	function Macro:GetSequence()
		local out = {}
		for _, st in ipairs(self.Steps) do
			local s = { type = st.type }
			for k, v in st.data do
				s[k] = v
			end
			table.insert(out, s)
		end
		return out
	end

	function Macro:Clear()
		for _, st in ipairs(self.Steps) do
			if st.Row then
				pcall(function()
					st.Row:Destroy()
				end)
			end
		end
		table.clear(self.Steps)
		table.clear(selected)
		selectionAnchor = nil
		renumber()
		NameBox.Text = ""
		selectedName = nil
		SavedBtn.Text = "saved macros"
		if self.OnClear then
			Library:SafeCallback(self.OnClear)
		end
	end

	function Macro:SetSequence(list)
		self:Clear()
		if type(list) == "table" then
			for _, s in ipairs(list) do
				if type(s) == "table" and s.type then
					self:AddStep(s.type, s)
				end
			end
		end
	end

	function Macro:GetName()
		return NameBox.Text
	end
	function Macro:SetName(name)
		NameBox.Text = tostring(name or "")
	end
	function Macro:SetSavedList(names)
		savedNames = names or {}
		if #savedNames == 0 then
			SavedBtn.Text = "saved macros"
			selectedName = nil
		end
		buildSavedMenu()
	end

	function Macro:Save()
		if self.OnSave then
			Library:SafeCallback(self.OnSave, self:GetSequence())
		end
	end
	function Macro:Load(name)
		name = name or selectedName or NameBox.Text
		if self.OnLoad then
			local seq = self.OnLoad(name)
			if type(seq) == "table" then
				-- SetSequence->Clear wipes the name/selection and the gate OnLoad just set; restore them so it shows + Save keeps them
				local loaded = NameBox.Text ~= "" and NameBox.Text or name
				local loadedGate = self:GetGate()
				self:SetSequence(seq)
				self:SetGate(loadedGate)
				if loaded ~= "" then
					NameBox.Text = loaded
					selectedName = loaded
					SavedBtn.Text = loaded
					if self.OnSelect then
						Library:SafeCallback(self.OnSelect, loaded)
					end
				end
			end
		end
	end
	function Macro:Delete(name)
		name = name or selectedName or NameBox.Text
		if name ~= "" and self.OnDelete then
			Library:SafeCallback(self.OnDelete, name)
		end
	end

	function Macro:SetVisible(v)
		shell.Outline.Visible = v and true or false
		if not v then
			closePopups()
		end
	end
	function Macro:Show()
		self:SetVisible(true)
	end
	function Macro:Hide()
		self:SetVisible(false)
	end
	function Macro:Toggle()
		self:SetVisible(not shell.Outline.Visible)
	end
	function Macro:Resize(dx, dy)
		return setSize(shell.Outline.Size.X.Offset + (dx or 0), shell.Outline.Size.Y.Offset + (dy or 0))
	end

	CloseBtn.MouseButton1Click:Connect(function()
		Macro:Hide()
	end)
	-- a new step lands under whatever is picked, so building a macro top to bottom never means dragging each one down
	AddBtn.MouseButton1Click:Connect(function()
		openTypePicker(AddBtn, nil, function(key)
			local picked = selectedSteps()
			local st = Macro:AddStep(key, nil, #picked > 0 and indexOf(picked[#picked]) + 1 or nil)
			if st then
				setSelection({ st })
				scrollToStep(st)
			end
		end)
	end)
	SaveBtn.MouseButton1Click:Connect(function()
		Macro:Save()
	end)
	LoadBtn.MouseButton1Click:Connect(function()
		Macro:Load()
	end)
	DeleteBtn.MouseButton1Click:Connect(function()
		Macro:Delete()
	end)
	ClearBtn.MouseButton1Click:Connect(function()
		Macro:Clear()
	end)

	local GateScrim = New("TextButton", {
		Parent = shell.Outline,
		Text = "",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		AutoButtonColor = false,
		Visible = false,
		ZIndex = 39,
	})
	local GatePanel = New("Frame", {
		Parent = shell.Outline,
		BackgroundColor3 = "Dark",
		BorderColor3 = "Accent",
		BorderSizePixel = 1,
		Position = UDim2.fromOffset(55, 72),
		Size = UDim2.fromOffset(226, 46),
		Visible = false,
		ZIndex = 40,
	})
	New("TextLabel", {
		Parent = GatePanel,
		Text = "run only while",
		TextColor3 = "DimColor",
		TextStrokeTransparency = 0.7,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(6, 2),
		Size = UDim2.fromOffset(120, 12),
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 41,
	})
	local function gateCell(x, w, text)
		return New("TextButton", {
			Parent = GatePanel,
			Text = text,
			TextColor3 = "FontColor",
			TextStrokeTransparency = 0.4,
			BackgroundColor3 = "Element",
			BorderColor3 = "ElementBorder",
			BorderSizePixel = 1,
			AutoButtonColor = false,
			Position = UDim2.fromOffset(x, 16),
			Size = UDim2.fromOffset(w, 16),
			TextSize = 11,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 41,
		})
	end
	local GateVarBtn = gateCell(6, 96, "-")
	local GateOpBtn = gateCell(106, 34, ">=")
	local GateValBox = New("TextBox", {
		Parent = GatePanel,
		Text = "70",
		TextColor3 = "FontColor",
		TextStrokeTransparency = 0.4,
		BackgroundColor3 = "Element",
		BorderColor3 = "ElementBorder",
		BorderSizePixel = 1,
		ClearTextOnFocus = false,
		Position = UDim2.fromOffset(144, 16),
		Size = UDim2.fromOffset(42, 16),
		TextSize = 11,
		ZIndex = 41,
	})
	local GateOffBtn = gateCell(190, 30, "clear")

	local gate = nil

	local function gateLabel()
		return gate and "Gate: on" or "Gate: off"
	end
	local function paintGate()
		GateBtn.Text = gateLabel()
		GateBtn.TextColor3 = Library.Scheme[gate and "Accent" or "FontColor"]
		local entry = nil
		for _, v in ipairs(gateVars) do
			if gate and v.label == gate.var then
				entry = v
			end
		end
		GateVarBtn.Text = (gate and gate.var) or (gateVars[1] and gateVars[1].label) or "-"
		GateOpBtn.Text = (gate and gate.op) or ((entry or gateVars[1] or {}).ops or { ">=" })[1] or ">="
		GateValBox.Text = tostring((gate and gate.value) or 70)
	end
	local function varIndex(label)
		for i, v in ipairs(gateVars) do
			if v.label == label then
				return i
			end
		end
		return 1
	end
	local function ensureGate()
		if not gate then
			local first = gateVars[1]
			gate = { var = first and first.label or "", op = ((first or {}).ops or { ">=" })[1], value = tonumber(GateValBox.Text) or 70 }
		end
		return gate
	end

	GateBtn.MouseButton1Click:Connect(function()
		if #gateVars == 0 then
			return
		end
		if GatePanel.Visible then
			GatePanel.Visible = false
			GateScrim.Visible = false
			return
		end
		ensureGate()
		paintGate()
		-- a fixed spot runs off the edge as soon as the window is resized narrower
		local w = shell.Outline.AbsoluteSize.X
		GatePanel.Position = UDim2.fromOffset(math.max(4, math.min(4, w - 230)), 72)
		GateScrim.Visible = true
		GatePanel.Visible = true
	end)
	GateVarBtn.MouseButton1Click:Connect(function()
		local g = ensureGate()
		local nextVar = gateVars[(varIndex(g.var) % #gateVars) + 1]
		g.var = nextVar.label
		g.op = nextVar.ops[1]
		paintGate()
	end)
	GateOpBtn.MouseButton1Click:Connect(function()
		local g = ensureGate()
		local ops = (gateVars[varIndex(g.var)] or {}).ops or { ">=" }
		local at = 1
		for i, o in ipairs(ops) do
			if o == g.op then
				at = i
			end
		end
		g.op = ops[(at % #ops) + 1]
		paintGate()
	end)
	GateValBox.FocusLost:Connect(function()
		local g = ensureGate()
		g.value = tonumber(GateValBox.Text) or g.value
		paintGate()
	end)
	GateOffBtn.MouseButton1Click:Connect(function()
		gate = nil
		GatePanel.Visible = false
		GateScrim.Visible = false
		paintGate()
	end)
	GateScrim.MouseButton1Click:Connect(function()
		GatePanel.Visible = false
		GateScrim.Visible = false
	end)

	function Macro:GetGate()
		if not gate then
			return nil
		end
		return { var = gate.var, op = gate.op, value = gate.value }
	end
	function Macro:SetGate(cond)
		gate = (type(cond) == "table" and cond.var and { var = cond.var, op = cond.op or ">=", value = tonumber(cond.value) or 0 }) or nil
		GatePanel.Visible = false
		GateScrim.Visible = false
		paintGate()
	end
	paintGate()

	Library:GiveSignal(UserInputService.InputEnded:Connect(function(input)
		if mDrag.step and input.UserInputType == Enum.UserInputType.MouseButton1 then
			macroEndDrag(true)
		end
	end))

	local focused = false
	-- the path editor listens for the same keys, so these only act on the window that was clicked last
	Library:GiveSignal(UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 then
			focused = shell.Outline.Visible and Library:PointerInside(shell.Outline)
			return
		end
		if Library.Unloaded or not (focused and shell.Outline.Visible) or activeCapture or input == capturedInput then
			return
		end
		if UserInputService:GetFocusedTextBox() then
			return
		end
		local key = input.KeyCode
		if key == Enum.KeyCode.Escape then
			closePopups()
			Macro:ClearSelection()
			return
		end
		if key == Enum.KeyCode.Delete then
			Macro:DeleteSelected()
			return
		end
		if not (UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)) then
			return
		end
		if key == Enum.KeyCode.A then
			Macro:SelectAll()
		elseif key == Enum.KeyCode.C then
			Macro:CopySelected()
		elseif key == Enum.KeyCode.V then
			Macro:Paste()
		elseif key == Enum.KeyCode.X then
			Macro:CutSelected()
		elseif key == Enum.KeyCode.D then
			Macro:DuplicateSelected()
		end
	end))

	Macro:RegisterStepType("wait", { Label = "Wait", Color = Color3.fromRGB(255, 170, 0), Fields = { { Key = "duration", Kind = "number", Default = 0.1, Width = 38 } } })
	Macro:RegisterStepType("keypress", {
		Label = "Key Press",
		Color = Color3.fromRGB(68, 221, 255),
		Fields = { { Key = "key", Kind = "key", Default = "None" }, { Key = "hold", Kind = "number", Default = 0.05, Width = 38 } },
	})
	Macro:RegisterStepType("click", { Label = "Click", Color = Color3.fromRGB(80, 255, 120), Fields = { { Key = "button", Kind = "choice", Options = { "left", "right" }, Default = "left", Width = 40 } } })
	Macro:RegisterStepType("comment", { Label = "Comment", Color = Color3.fromRGB(150, 150, 150), Fields = { { Key = "text", Kind = "text", Default = "", Width = 130 } } })

	if not Macro.OnSave then
		SaveBtn.Visible = false
	end
	if not Macro.OnLoad then
		LoadBtn.Visible = false
	end
	if not Macro.OnDelete then
		DeleteBtn.Visible = false
	end

	Library.MacroCreator = Macro
	return Macro
end

-- standalone, domain-neutral waypoint-path editor: a point is a position + consumer-named kind, every edit routes through callbacks
function Library:CreatePathEditor(info)
	info = info or {}
	local cb = {
		Read = info.Read,
		OnField = info.OnField,
		OnKind = info.OnKind,
		OnMove = info.OnMove,
		OnReorder = info.OnReorder,
		OnReorderMany = info.OnReorderMany,
		OnDelete = info.OnDelete,
		OnRecapture = info.OnRecapture,
		OnInsert = info.OnInsert,
		OnAppend = info.OnAppend,
		OnAppendAction = info.OnAppendAction,
		OnAppendBranch = info.OnAppendBranch,
		OnAppendLoop = info.OnAppendLoop,
		OnSave = info.OnSave,
		OnCondition = info.OnCondition,
		OnRefresh = info.OnRefresh,
		OnTest = info.OnTest,
		OnUndo = info.OnUndo,
		OnRedo = info.OnRedo,
		OnCopy = info.OnCopy,
		OnPaste = info.OnPaste,
		OnSpectate = info.OnSpectate,
		OnTeleport = info.OnTeleport,
		OnCopyPosition = info.OnCopyPosition,
		OnClose = info.OnClose,
	}
	local kinds = info.Kinds or {}
	-- optional per-point condition: consumer supplies Vars/Ops, the editor renders an "if" sub-line
	local condCfg = info.Condition
	local condVars = (condCfg and condCfg.Vars) or {}
	local condOps = (condCfg and condCfg.Ops) or { ">=", "<=" }
	local condUnit = (condCfg and condCfg.Unit) or ""
	local condDefault = (condCfg and condCfg.Default) or 0
	-- a var may be a plain label or a table carrying its own unit, operators and text value, so a name can be compared as well as a number
	local condVarLabels, condVarUnit, condVarOps, condVarText, condVarDefault = {}, {}, {}, {}, {}
	for _, v in condVars do
		local label = type(v) == "table" and v.label or v
		table.insert(condVarLabels, label)
		condVarUnit[label] = (type(v) == "table" and v.unit) or condUnit
		condVarOps[label] = (type(v) == "table" and v.ops) or condOps
		condVarText[label] = type(v) == "table" and v.text == true
		local declared = type(v) == "table" and v.default
		condVarDefault[label] = declared ~= nil and declared or (condVarText[label] and "" or condDefault)
	end
	info = Library:Validate(info, {
		Title = "path editor",
		Width = 620,
		Height = 360,
		Visible = false,
	})

	-- header cells and row cells read the same offsets, so a column can only be moved in one place
	local COL_TYPE, COL_POS, COL_AREA, COL_FIELDS, COL_ACTIONS = 26, 96, 194, 292, 110
	local ROW_HEIGHT, LINE_HEIGHT = 24, 20
	-- nesting is shown by shrinking the type chip into its own column, so the data columns never drift
	local INDENT_STEP, MAX_INDENT_LEVELS = 8, 3
	local DRAG_POLL = 0.02
	local DRAG_EDGE, DRAG_SCROLL, DRAG_SLOP = 22, 6, 8

	local kindByKey, kindOrder = {}, {}
	local kindHints = false
	for _, k in ipairs(kinds) do
		kindByKey[k.key] = k
		table.insert(kindOrder, k.key)
		kindHints = kindHints or type(k.hint) == "string"
	end
	local function nextKind(key)
		if #kindOrder == 0 then
			return key
		end
		local i = table.find(kindOrder, key) or 0
		return kindOrder[(i % #kindOrder) + 1]
	end
	local BASE_TITLE = info.Title

	local shell = MakeWindowShell(ScreenGui, UDim2.fromOffset(info.Width, info.Height), UDim2.fromOffset(360, 130), info.Title, true)
	shell.Outline.Visible = info.Visible and true or false

	local Header = New("Frame", {
		Parent = shell.Body,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 16),
		ZIndex = 5,
	})
	Library:MakeDraggable(shell.Outline, Header)

	local CloseBtn = New("TextButton", {
		Parent = shell.Body,
		Text = "X",
		TextColor3 = "DimColor",
		TextStrokeTransparency = 0.5,
		TextSize = 16,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.fromOffset(16, 16),
		ZIndex = 8,
	})
	CloseBtn.MouseEnter:Connect(function()
		CloseBtn.TextColor3 = Library.Scheme.FontColor
	end)
	CloseBtn.MouseLeave:Connect(function()
		CloseBtn.TextColor3 = Library.Scheme.DimColor
	end)

	local Toolbar = New("Frame", {
		Parent = shell.Body,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 18),
		Size = UDim2.new(1, 0, 0, 17),
		ZIndex = 6,
	})
	local function toolGroup(alignment, width)
		local holder = New("Frame", {
			Parent = Toolbar,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(alignment == Enum.HorizontalAlignment.Right and 1 or 0, 0),
			Position = UDim2.fromScale(alignment == Enum.HorizontalAlignment.Right and 1 or 0, 0),
			Size = UDim2.new(width, 0, 1, 0),
			ZIndex = 6,
		})
		New("UIListLayout", {
			Parent = holder,
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = alignment,
			Padding = UDim.new(0, 4),
			VerticalAlignment = Enum.VerticalAlignment.Center,
		})
		return holder
	end
	local LeftTools = toolGroup(Enum.HorizontalAlignment.Left, 0.6)
	local RightTools = toolGroup(Enum.HorizontalAlignment.Right, 0.4)

	local function shade(value, fallback)
		return (typeof(value) == "Color3" and value) or Library.Scheme[value] or Library.Scheme[fallback]
	end
	-- omit hotText to leave the label alone on hover, which is what the colour-coded row buttons want
	local function hoverable(button, idle, hot, idleText, hotText)
		button.MouseEnter:Connect(function()
			button.BackgroundColor3 = shade(hot, "Pop")
			if hotText then
				button.TextColor3 = shade(hotText, "FontColor")
			end
		end)
		button.MouseLeave:Connect(function()
			button.BackgroundColor3 = shade(idle, "Element")
			if hotText then
				button.TextColor3 = shade(idleText, "FontColor")
			end
		end)
		return button
	end
	local function toolButton(parent, text, width, primary)
		return hoverable(
			New("TextButton", {
				Parent = parent,
				Text = text,
				TextColor3 = primary and "FontColor" or "DimColor",
				TextStrokeTransparency = 0.5,
				TextSize = 11,
				BackgroundColor3 = primary and "Pop" or "Element",
				BorderColor3 = "ElementBorder",
				BorderSizePixel = 1,
				AutoButtonColor = false,
				Size = UDim2.new(0, width, 0, 16),
				ZIndex = 7,
			}),
			primary and "Pop" or "Element",
			"Pop",
			primary and "FontColor" or "DimColor",
			"FontColor"
		)
	end
	local AddBtn = toolButton(LeftTools, "+ Add @ Me", 76, true)
	local ActionBtn = cb.OnAppendAction and toolButton(LeftTools, "+ Action", 58, false) or nil
	local BranchBtn = cb.OnAppendBranch and toolButton(LeftTools, "+ Branch", 60, false) or nil
	local LoopBtn = cb.OnAppendLoop and toolButton(LeftTools, "+ Loop", 46, false) or nil
	local CopyBtn = cb.OnCopy and toolButton(LeftTools, "Copy", 38, false) or nil
	local PasteBtn = cb.OnPaste and toolButton(LeftTools, "Paste", 40, false) or nil
	local TestBtn = cb.OnTest and toolButton(RightTools, "Test", 40, false) or nil
	local RefreshBtn = toolButton(RightTools, "Refresh", 52, false)
	local SaveBtn = toolButton(RightTools, "Save", 42, true)

	local _, _, listBody = MakePanel(shell.Body, UDim2.new(1, 0, 1, -39), UDim2.fromOffset(0, 39))

	-- a column header carries what the old glyph legend did, without a line of prose above every path
	local ColumnHeader = New("Frame", {
		Parent = listBody,
		BackgroundColor3 = "Dark",
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 17),
		ZIndex = 6,
	})
	-- matches the scroll's padding below, otherwise every header cell sits a few pixels off its column
	New("UIPadding", { Parent = ColumnHeader, PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 4) })
	local function headerCell(text, position, size, alignment)
		New("TextLabel", {
			Parent = ColumnHeader,
			Text = text,
			TextColor3 = "DimColor",
			TextStrokeTransparency = 0.7,
			BackgroundTransparency = 1,
			Position = position,
			Size = size,
			TextSize = 10,
			TextXAlignment = alignment or Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 7,
		})
	end
	headerCell("#", UDim2.fromOffset(8, 0), UDim2.fromOffset(18, 17))
	headerCell("TYPE", UDim2.fromOffset(COL_TYPE + 4, 0), UDim2.fromOffset(66, 17))
	headerCell("POSITION", UDim2.fromOffset(COL_POS + 4, 0), UDim2.fromOffset(94, 17))
	headerCell("AREA", UDim2.fromOffset(COL_AREA + 4, 0), UDim2.fromOffset(94, 17))
	headerCell("OPTIONS", UDim2.fromOffset(COL_FIELDS + 4, 0), UDim2.new(1, -(COL_FIELDS + COL_ACTIONS + 8), 0, 17))
	headerCell("ACTIONS", UDim2.new(1, -(COL_ACTIONS + 4), 0, 0), UDim2.fromOffset(COL_ACTIONS, 17), Enum.TextXAlignment.Right)

	local Scroll = New("ScrollingFrame", {
		Parent = listBody,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 18),
		Size = UDim2.new(1, 0, 1, -18),
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = "Accent",
	})
	New("UIListLayout", { Parent = Scroll, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3) })
	New("UIPadding", {
		Parent = Scroll,
		PaddingTop = UDim.new(0, 3),
		PaddingBottom = UDim.new(0, 4),
		PaddingLeft = UDim.new(0, 3),
		PaddingRight = UDim.new(0, 4),
	})

	local EmptyState = New("TextLabel", {
		Parent = Scroll,
		Name = "EmptyState",
		Text = "No points yet.\nUse + Add @ Me to drop one where you are standing.",
		TextColor3 = "DimColor",
		TextStrokeTransparency = 0.7,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 48),
		TextSize = 11,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Center,
		LayoutOrder = 0,
		Visible = false,
	})

	local ResizeHandle = New("Frame", {
		Parent = shell.Outline,
		BackgroundColor3 = "Accent",
		BorderColor3 = "Border",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -1, 1, -1),
		Size = UDim2.fromOffset(10, 10),
		ZIndex = 50,
		Active = true,
	})

	local DropLine = New("Frame", {
		Parent = listBody,
		Name = "DropLine",
		BackgroundColor3 = "Accent",
		BorderSizePixel = 0,
		Size = UDim2.new(1, -6, 0, 2),
		Position = UDim2.fromOffset(3, 0),
		ZIndex = 30,
		Visible = false,
	})
	-- the row that would be pushed aside is shown as a real gap, so the landing place is the shape of the thing landing
	local Spacer = New("Frame", {
		Parent = Scroll,
		Name = "DropSpacer",
		BackgroundColor3 = "Accent",
		BackgroundTransparency = 0.75,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -4, 0, ROW_HEIGHT),
		ZIndex = 2,
		Visible = false,
	})
	-- the picker's entries call back into PathEditor, which is built below them, so it is declared here or those calls read a nil global
	local PathEditor
	-- cycling a click at a time through thirty odd kinds is what made picking an action a chore, so they get a filtered list dismissed by anything outside it
	local KindScrim = New("TextButton", {
		Parent = shell.Outline,
		Text = "",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		AutoButtonColor = false,
		Visible = false,
		ZIndex = 69,
	})
	local KindPicker = New("Frame", {
		Parent = shell.Outline,
		BackgroundColor3 = "Dark",
		BorderColor3 = "Accent",
		BorderSizePixel = 1,
		Size = UDim2.fromOffset(kindHints and 420 or 168, 250),
		Visible = false,
		ZIndex = 70,
	})
	local KindFilter = New("TextBox", {
		Parent = KindPicker,
		Text = "",
		PlaceholderText = "filter",
		TextColor3 = "FontColor",
		PlaceholderColor3 = "DimColor",
		TextStrokeTransparency = 0.5,
		BackgroundColor3 = "Element",
		BorderColor3 = "ElementBorder",
		BorderSizePixel = 1,
		ClearTextOnFocus = false,
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(0, 160, 0, 17),
		TextSize = 11,
		ZIndex = 71,
	})
	local KindScroll = New("ScrollingFrame", {
		Parent = KindPicker,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(4, 24),
		Size = UDim2.new(0, 160, 1, -28),
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = "Accent",
		ZIndex = 71,
	})
	New("UIListLayout", { Parent = KindScroll, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 1) })
	-- thirty odd kinds mean nothing by name alone, so whatever the pointer rests on is explained beside the list
	local KindHint = kindHints and New("Frame", {
		Parent = KindPicker,
		BackgroundColor3 = "Inline",
		BorderColor3 = "Accent",
		BorderSizePixel = 1,
		Position = UDim2.fromOffset(170, 4),
		Size = UDim2.new(1, -174, 1, -8),
		ZIndex = 71,
	}) or nil
	local KindHintBar = KindHint and New("Frame", {
		Parent = KindHint,
		BackgroundColor3 = "Accent",
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 2),
		ZIndex = 72,
	}) or nil
	local KindHintStack = KindHint and New("Frame", {
		Parent = KindHint,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.new(1, -16, 1, -14),
		ZIndex = 72,
	}) or nil
	if KindHintStack then
		New("UIListLayout", { Parent = KindHintStack, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) })
	end
	local KindHintTitle = KindHint and New("TextLabel", {
		Parent = KindHintStack,
		Text = "",
		TextColor3 = "FontColor",
		TextStrokeTransparency = 0.4,
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 16),
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 72,
	}) or nil
	local KindHintBody = KindHint and New("TextLabel", {
		Parent = KindHintStack,
		Text = "",
		TextColor3 = "FontColor",
		TextStrokeTransparency = 0.5,
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		TextSize = 12,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 72,
	}) or nil
	local KindHintExample = KindHint and New("Frame", {
		Parent = KindHintStack,
		BackgroundColor3 = "Dark",
		BorderColor3 = "ElementBorder",
		BorderSizePixel = 1,
		LayoutOrder = 3,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		Visible = false,
		ZIndex = 72,
	}) or nil
	if KindHintExample then
		New("UIPadding", {
			Parent = KindHintExample,
			PaddingTop = UDim.new(0, 4),
			PaddingBottom = UDim.new(0, 5),
			PaddingLeft = UDim.new(0, 6),
			PaddingRight = UDim.new(0, 6),
		})
		New("UIListLayout", { Parent = KindHintExample, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3) })
		New("TextLabel", {
			Parent = KindHintExample,
			Text = "EXAMPLE",
			TextColor3 = "DimColor",
			TextStrokeTransparency = 0.7,
			BackgroundTransparency = 1,
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, 11),
			TextSize = 10,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 73,
		})
	end
	local KindHintExampleText = KindHintExample and New("TextLabel", {
		Parent = KindHintExample,
		Text = "",
		TextColor3 = "White",
		TextStrokeTransparency = 0.5,
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		TextSize = 14,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 73,
	}) or nil
	local function showKindHint(key)
		if not KindHint then
			return
		end
		local cfg = key and kindByKey[key]
		local color = cfg and cfg.color
		local tint = (typeof(color) == "Color3" and color) or Library.Scheme[color or "Accent"] or Library.Scheme.Accent
		KindHintTitle.Text = cfg and tostring(cfg.label or key) or "Point types"
		KindHintTitle.TextColor3 = cfg and tint or Library.Scheme.FontColor
		KindHintBar.BackgroundColor3 = tint
		KindHint.BorderColor3 = tint
		KindHintBody.Text = (cfg and cfg.hint) or "Hover a type to see what it does."
		local example = cfg and cfg.example
		KindHintExample.Visible = type(example) == "string" and example ~= ""
		KindHintExampleText.Text = KindHintExample.Visible and example or ""
	end
	-- the row buttons are sixteen pixels of target each, so the things you reach for least live behind a right click instead
	local RowScrim = New("TextButton", {
		Parent = shell.Outline,
		Text = "",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		AutoButtonColor = false,
		Visible = false,
		ZIndex = 74,
	})
	local RowMenu = New("Frame", {
		Parent = shell.Outline,
		BackgroundColor3 = "Dark",
		BorderColor3 = "Accent",
		BorderSizePixel = 1,
		Size = UDim2.fromOffset(112, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		ZIndex = 75,
	})
	New("UIListLayout", { Parent = RowMenu, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 1) })
	New("UIPadding", { Parent = RowMenu, PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 2) })

	local function closeRowMenu()
		RowMenu.Visible = false
		RowScrim.Visible = false
	end
	RowScrim.MouseButton1Click:Connect(closeRowMenu)
	RowScrim.MouseButton2Click:Connect(closeRowMenu)

	local function openRowMenu(index)
		for _, child in RowMenu:GetChildren() do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		local many = #PathEditor:SelectedIndices() > 1 and PathEditor.Selected[index] == true
		local entries = {
			{ text = "Spectate", tint = many and "DimColor" or "FontColor", off = many, act = function()
				PathEditor:Spectate(index)
			end },
		}
		if cb.OnTeleport then
			table.insert(entries, { text = "Teleport", tint = many and "DimColor" or "FontColor", off = many, act = function()
				PathEditor:Teleport(index)
			end })
		end
		if cb.OnCopyPosition then
			table.insert(entries, { text = "Copy Position", tint = many and "DimColor" or "FontColor", off = many, act = function()
				PathEditor:CopyPosition(index)
			end })
		end
		local mark = PathEditor.Marks[index]
		local markCfg = mark and kindByKey[mark.kind]
		if cb.OnJump and markCfg and markCfg.Jump then
			table.insert(entries, { text = "Jump", tint = many and "DimColor" or "FontColor", off = many, act = function()
				PathEditor:Jump(index)
			end })
		end
		table.insert(entries, { text = "Delete", tint = Color3.fromRGB(255, 120, 120), act = function()
			if many then
				PathEditor:DeleteSelected()
			else
				PathEditor:Delete(index)
			end
		end })
		local order = 0
		for _, entry in entries do
			order += 1
			local item = hoverable(
				New("TextButton", {
					Parent = RowMenu,
					Text = entry.text,
					TextColor3 = entry.tint,
					TextStrokeTransparency = 0.4,
					BackgroundColor3 = "Element",
					BorderSizePixel = 0,
					AutoButtonColor = false,
					Size = UDim2.new(1, -4, 0, 17),
					TextSize = 11,
					LayoutOrder = order,
					ZIndex = 76,
				}),
				"Element",
				"Pop"
			)
			item.MouseButton1Click:Connect(function()
				if entry.off then
					return
				end
				closeRowMenu()
				entry.act()
			end)
			if entry.text == "Spectate" then
				-- any row's entry stops it, so you never have to find the one you started from
				item.MouseButton2Click:Connect(function()
					closeRowMenu()
					PathEditor:Spectate(nil)
				end)
			end
		end
		local pointer = UserInputService:GetMouseLocation() - Vector2.new(0, GuiService:GetGuiInset().Y)
		local x = pointer.X - shell.Outline.AbsolutePosition.X
		local y = pointer.Y - shell.Outline.AbsolutePosition.Y
		RowMenu.Position = UDim2.fromOffset(
			math.clamp(x, 0, math.max(0, shell.Outline.AbsoluteSize.X - 116)),
			math.clamp(y, 0, math.max(0, shell.Outline.AbsoluteSize.Y - (#entries * 18 + 8)))
		)
		RowMenu.Visible = true
		RowScrim.Visible = true
	end

	local pickerFor = nil

	local function closeKindPicker()
		pickerFor = nil
		KindPicker.Visible = false
		KindScrim.Visible = false
	end
	KindScrim.MouseButton1Click:Connect(function()
		closeKindPicker()
	end)

	local function paintKindPicker()
		for _, c in KindScroll:GetChildren() do
			if c:IsA("TextButton") then
				c:Destroy()
			end
		end
		local needle = KindFilter.Text:lower()
		local order = 0
		for _, key in kindOrder do
			local cfg = kindByKey[key] or {}
			local label = tostring(cfg.label or key)
			if needle == "" or label:lower():find(needle, 1, true) or key:lower():find(needle, 1, true) then
				order += 1
				local entry = New("TextButton", {
					Parent = KindScroll,
					Text = "",
					BackgroundColor3 = "Element",
					BorderSizePixel = 0,
					AutoButtonColor = false,
					Size = UDim2.new(1, 0, 0, 17),
					LayoutOrder = order,
					ZIndex = 72,
				})
				New("Frame", {
					Parent = entry,
					BackgroundColor3 = cfg.color or "FontColor",
					BorderSizePixel = 0,
					Size = UDim2.new(0, 3, 1, 0),
					ZIndex = 73,
				})
				New("TextLabel", {
					Parent = entry,
					Text = label,
					TextColor3 = cfg.color or "FontColor",
					TextStrokeTransparency = 0.4,
					BackgroundTransparency = 1,
					Position = UDim2.fromOffset(8, 0),
					Size = UDim2.new(1, -10, 1, 0),
					TextSize = 11,
					TextTruncate = Enum.TextTruncate.AtEnd,
					TextXAlignment = Enum.TextXAlignment.Left,
					ZIndex = 73,
				})
				entry.MouseEnter:Connect(function()
					entry.BackgroundColor3 = Library.Scheme.Pop
					showKindHint(key)
				end)
				entry.MouseLeave:Connect(function()
					entry.BackgroundColor3 = Library.Scheme.Element
				end)
				entry.MouseButton1Click:Connect(function()
					local at = pickerFor
					closeKindPicker()
					if at then
						PathEditor:SetKind(at, key)
					end
				end)
			end
		end
	end

	local function openKindPicker(index, button)
		if pickerFor == index then
			closeKindPicker()
			return
		end
		pickerFor = index
		KindFilter.Text = ""
		paintKindPicker()
		local current = PathEditor.Marks[index]
		showKindHint(current and current.kind)
		local x = button.AbsolutePosition.X - shell.Outline.AbsolutePosition.X
		local y = button.AbsolutePosition.Y - shell.Outline.AbsolutePosition.Y + button.AbsoluteSize.Y + 2
		local maxY = shell.Outline.AbsoluteSize.Y - KindPicker.AbsoluteSize.Y - 4
		local maxX = shell.Outline.AbsoluteSize.X - KindPicker.AbsoluteSize.X - 4
		KindPicker.Position = UDim2.fromOffset(math.clamp(x, 2, math.max(2, maxX)), math.clamp(y, 2, math.max(2, maxY)))
		KindScrim.Visible = true
		KindPicker.Visible = true
	end
	KindFilter:GetPropertyChangedSignal("Text"):Connect(paintKindPicker)

	local drag = { index = nil, target = nil, ghost = nil }

	PathEditor = {
		Holder = shell.Outline,
		Scroll = Scroll,
		Header = Header,
		Title = shell.Title,
		ResizeHandle = ResizeHandle,
		Rows = {},
		Paints = {},
		Slots = {},
		Marks = {},
		Selected = {},
		Kinds = kinds,
	}
	local selectionAnchor = nil

	local setSize = Library:MakeResizable(shell.Outline, ResizeHandle, Vector2.new(520, 200), Vector2.new(980, 760))

	-- a field with a fixed set of answers gets its own popup, kept clear of the kind picker so neither can paint into the other's list
	local ChoiceScrim = New("TextButton", {
		Parent = shell.Outline,
		Text = "",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		AutoButtonColor = false,
		Visible = false,
		ZIndex = 73,
	})
	local ChoicePicker = New("Frame", {
		Parent = shell.Outline,
		BackgroundColor3 = "Dark",
		BorderColor3 = "Accent",
		BorderSizePixel = 1,
		Size = UDim2.fromOffset(168, 180),
		Visible = false,
		ZIndex = 74,
	})
	local ChoiceScroll = New("ScrollingFrame", {
		Parent = ChoicePicker,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 1, -8),
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = "Accent",
		ZIndex = 75,
	})
	New("UIListLayout", { Parent = ChoiceScroll, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 1) })

	local function closeChoicePicker()
		ChoicePicker.Visible = false
		ChoiceScrim.Visible = false
	end
	ChoiceScrim.MouseButton1Click:Connect(closeChoicePicker)

	local function openChoicePicker(button, values, onPick)
		for _, c in ChoiceScroll:GetChildren() do
			if c:IsA("TextButton") then
				c:Destroy()
			end
		end
		local order = 0
		for _, value in values do
			order += 1
			local entry = hoverable(New("TextButton", {
				Parent = ChoiceScroll,
				Text = tostring(value),
				TextColor3 = "FontColor",
				TextStrokeTransparency = 0.4,
				BackgroundColor3 = "Element",
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Size = UDim2.new(1, 0, 0, 17),
				TextSize = 11,
				TextTruncate = Enum.TextTruncate.AtEnd,
				LayoutOrder = order,
				ZIndex = 76,
			}), "Element", "Pop")
			entry.MouseButton1Click:Connect(function()
				closeChoicePicker()
				onPick(value)
			end)
		end
		local height = math.clamp(order * 18 + 8, 26, 180)
		ChoicePicker.Size = UDim2.fromOffset(168, height)
		local x = button.AbsolutePosition.X - shell.Outline.AbsolutePosition.X
		local y = button.AbsolutePosition.Y - shell.Outline.AbsolutePosition.Y + button.AbsoluteSize.Y + 2
		local maxY = shell.Outline.AbsoluteSize.Y - height - 4
		local maxX = shell.Outline.AbsoluteSize.X - 172
		ChoicePicker.Position = UDim2.fromOffset(math.clamp(x, 2, math.max(2, maxX)), math.clamp(y, 2, math.max(2, maxY)))
		ChoiceScrim.Visible = true
		ChoicePicker.Visible = true
	end

	-- inline field editor (number/text/choice); commits straight back through OnField on FocusLost
	local function makeEditor(parent, field, slot)
		if field.Kind == "choice" then
			local current = tostring(field.Value ~= nil and field.Value or (field.Default ~= nil and field.Default or ""))
			local btn
			btn = hoverable(New("TextButton", {
				Parent = parent,
				Text = current ~= "" and current or (field.Placeholder or "pick"),
				TextColor3 = current ~= "" and "FontColor" or "DimColor",
				TextStrokeTransparency = 0.5,
				BackgroundColor3 = "Element",
				BorderColor3 = "ElementBorder",
				BorderSizePixel = 1,
				AutoButtonColor = false,
				Size = UDim2.fromOffset(field.Width or 110, 16),
				TextSize = 11,
				TextTruncate = Enum.TextTruncate.AtEnd,
				ZIndex = 12,
			}), "Element", "Pop")
			btn.MouseButton1Click:Connect(function()
				-- a list that can change while the editor is open has to be asked for when the picker opens, not when the row was built
				local values = type(field.Values) == "function" and field.Values() or field.Values
				openChoicePicker(btn, values or {}, function(value)
					btn.Text = tostring(value)
					btn.TextColor3 = shade("FontColor", "FontColor")
					PathEditor:SetField(slot.i, field.Key, value)
				end)
			end)
			return btn
		end
		local baseWidth = field.Width or 44
		-- TextTruncate never touches PlaceholderText, so the box sits in a frame that clips and the frame is what grows
		local clip = New("Frame", {
			Parent = parent,
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Size = UDim2.fromOffset(baseWidth, 16),
			ZIndex = 12,
		})
		local box = New("TextBox", {
			Parent = clip,
			Text = tostring(field.Value ~= nil and field.Value or (field.Default ~= nil and field.Default or "")),
			PlaceholderText = field.Placeholder or "",
			PlaceholderColor3 = Color3.fromRGB(90, 90, 90),
			TextColor3 = "FontColor",
			TextStrokeTransparency = 0.5,
			BackgroundColor3 = "Element",
			BorderColor3 = "ElementBorder",
			BorderSizePixel = 1,
			ClearTextOnFocus = false,
			Size = UDim2.fromScale(1, 1),
			TextSize = 11,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 12,
		})
		-- the box you are typing in grows to fit what is in it and stops where the row's buttons start, since a long value read as gibberish over the field beside it
		local function fitWidth()
			if not box:IsFocused() then
				return
			end
			local measured = baseWidth
			pcall(function()
				measured = TextService:GetTextSize(box.Text, box.TextSize, box.Font, Vector2.new(9999, 100)).X + 10
			end)
			local room = parent.AbsoluteSize.X - (clip.AbsolutePosition.X - parent.AbsolutePosition.X)
			clip.Size = UDim2.fromOffset(math.clamp(measured, baseWidth, math.max(baseWidth, room)), 16)
		end
		box.Focused:Connect(function()
			box.TextTruncate = Enum.TextTruncate.None
			fitWidth()
		end)
		box:GetPropertyChangedSignal("Text"):Connect(fitWidth)
		box.FocusLost:Connect(function()
			box.TextTruncate = Enum.TextTruncate.AtEnd
			clip.Size = UDim2.fromOffset(baseWidth, 16)
			local value = box.Text
			if field.Kind == "number" then
				-- a number field with no default is allowed to be blank, and blank is its own setting rather than 0
				local n = tonumber(box.Text)
				if n == nil then
					n = field.Default
				end
				value = n
				box.Text = n ~= nil and tostring(n) or ""
			end
			PathEditor:SetField(slot.i, field.Key, value)
		end)
		return box
	end

	-- var/op/value controls, shared by the per-point "only if" line and a branch row's inline editor
	local function makeConditionControls(parent, cond, slot, varWidth)
		local unitLabel
		local function unitFor()
			return condVarUnit[cond.var] or condUnit
		end
		local function cycleBtn(source, key, width, order)
			local function options()
				return type(source) == "function" and source() or source
			end
			local btn = hoverable(
				New("TextButton", {
					Parent = parent,
					Text = tostring(cond[key]),
					TextColor3 = "FontColor",
					TextStrokeTransparency = 0.5,
					BackgroundColor3 = "Dark",
					BorderColor3 = "ElementBorder",
					BorderSizePixel = 1,
					AutoButtonColor = false,
					Size = UDim2.fromOffset(width, 16),
					TextSize = 11,
					TextTruncate = Enum.TextTruncate.AtEnd,
					LayoutOrder = order,
					ZIndex = 12,
				}),
				"Dark",
				"Pop"
			)
			local function step(delta)
				local list = options()
				if #list == 0 then
					return
				end
				local at = table.find(list, cond[key])
				if delta > 0 then
					cond[key] = list[((at or 0) % #list) + 1]
				else
					cond[key] = list[(((at or 1) - 2) % #list) + 1]
				end
				btn.Text = tostring(cond[key])
				if unitLabel then
					unitLabel.Text = unitFor()
				end
				PathEditor:SetCondition(slot.i, cond)
			end
			btn.MouseButton1Click:Connect(function()
				step(1)
			end)
			btn.MouseButton2Click:Connect(function()
				step(-1)
			end)
			return btn
		end
		local function opsFor()
			return condVarOps[cond.var] or condOps
		end
		local function isText()
			return condVarText[cond.var] == true
		end
		local function defaultFor()
			local d = condVarDefault[cond.var]
			if d == nil then
				return isText() and "" or condDefault
			end
			return d
		end
		local varBtn = cycleBtn(condVarLabels, "var", varWidth or 96, 2)
		local opBtn = cycleBtn(opsFor, "op", 44, 3)
		local function valueWidth()
			return isText() and 96 or 38
		end
		local valClip = New("Frame", {
			Parent = parent,
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Size = UDim2.fromOffset(valueWidth(), 16),
			LayoutOrder = 4,
			ZIndex = 12,
		})
		local valBox = New("TextBox", {
			Parent = valClip,
			Text = tostring(cond.value or 0),
			TextColor3 = "FontColor",
			TextStrokeTransparency = 0.5,
			BackgroundColor3 = "Element",
			BorderColor3 = "ElementBorder",
			BorderSizePixel = 1,
			ClearTextOnFocus = false,
			Size = UDim2.fromScale(1, 1),
			TextSize = 11,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 12,
		})
		-- a centred value wider than its box spilled out both sides over the op, so the box grows to its text and truncates only at the end of the line
		local function fitValue()
			local base = valueWidth()
			local measured = base
			pcall(function()
				measured = TextService:GetTextSize(valBox.Text, valBox.TextSize, valBox.Font, Vector2.new(9999, 100)).X + 10
			end)
			local after = unitLabel and unitLabel.AbsoluteSize.X > 0 and unitLabel.AbsoluteSize.X + 4 or 0
			local room = parent.AbsoluteSize.X - (valClip.AbsolutePosition.X - parent.AbsolutePosition.X) - after - 4
			valClip.Size = UDim2.fromOffset(math.clamp(measured, base, math.max(base, room)), 16)
		end
		valBox:GetPropertyChangedSignal("Text"):Connect(fitValue)
		valClip:GetPropertyChangedSignal("AbsolutePosition"):Connect(fitValue)
		parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitValue)
		valBox.Focused:Connect(function()
			valBox.TextTruncate = Enum.TextTruncate.None
		end)
		valBox.FocusLost:Connect(function()
			valBox.TextTruncate = Enum.TextTruncate.AtEnd
			if isText() then
				cond.value = valBox.Text
			else
				cond.value = tonumber(valBox.Text) or tonumber(cond.value) or 0
				valBox.Text = tostring(cond.value)
			end
			PathEditor:SetCondition(slot.i, cond)
		end)
		local lastText, lastUnit = isText(), unitFor()
		-- the previous var's parameters used to stay on screen, so "Day >= 30" swapped to Backpack read as a tool named 30; a value only survives a swap between vars that measure the same thing
		local function reconcileVar()
			local allowed = opsFor()
			local wantText, wantUnit = isText(), unitFor()
			local swapped = wantText ~= lastText or wantUnit ~= lastUnit or not table.find(allowed, cond.op)
			if not table.find(allowed, cond.op) then
				cond.op = allowed[1]
				opBtn.Text = tostring(cond.op)
			end
			if swapped then
				cond.value = defaultFor()
				valBox.Text = tostring(cond.value)
			end
			lastText, lastUnit = wantText, wantUnit
			fitValue()
			PathEditor:SetCondition(slot.i, cond)
		end
		varBtn.MouseButton1Click:Connect(reconcileVar)
		varBtn.MouseButton2Click:Connect(reconcileVar)
		unitLabel = New("TextLabel", {
			Parent = parent,
			Text = unitFor(),
			TextColor3 = "DimColor",
			TextStrokeTransparency = 0.6,
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 16),
			TextSize = 11,
			LayoutOrder = 5,
			ZIndex = 12,
		})
		unitLabel:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitValue)
		fitValue()
	end

	local function makeConditionLine(row, point, slot, indent)
		local line = New("Frame", {
			Parent = row,
			Name = "Condition",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, LINE_HEIGHT),
			LayoutOrder = 2,
		})
		New("UIListLayout", {
			Parent = line,
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 4),
			VerticalAlignment = Enum.VerticalAlignment.Center,
		})
		New("UIPadding", { Parent = line, PaddingLeft = UDim.new(0, COL_TYPE + indent + 2), PaddingBottom = UDim.new(0, 3) })
		New("Frame", {
			Parent = line,
			BackgroundColor3 = "Accent",
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(2, 12),
			LayoutOrder = 0,
		})
		New("TextLabel", {
			Parent = line,
			Text = "only if",
			TextColor3 = "DimColor",
			TextStrokeTransparency = 0.6,
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 16),
			TextSize = 11,
			LayoutOrder = 1,
			ZIndex = 12,
		})
		makeConditionControls(line, point.condition, slot)
		return line
	end

	local function makeRow(point, index)
		local slot = { i = index }
		PathEditor.Slots[index] = slot
		local kindKey = point.kind
		local kindCfg = kindByKey[kindKey]
		if not kindCfg then
			kindCfg = (kindOrder[1] and kindByKey[kindOrder[1]]) or { label = tostring(kindKey), color = "FontColor", fields = {} }
		end

		-- a fixed ROW_HEIGHT "Main" line + an optional "Condition" line; AutomaticSize.Y wraps both
		local row = New("Frame", {
			Parent = Scroll,
			Name = "Point",
			BackgroundColor3 = "ElementFill",
			BorderColor3 = "ElementBorder",
			BorderSizePixel = 1,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = slot.i,
		})
		New("UIListLayout", { Parent = row, SortOrder = Enum.SortOrder.LayoutOrder })
		-- a picked row keeps its tint through a hover, so a selection of twenty still reads as one block
		local function paint(hot)
			if PathEditor.Selected[slot.i] then
				-- tinted rather than faded, since a see through row shows the game behind the list
				row.BackgroundColor3 = Library.Scheme.Accent:Lerp(Library.Scheme.ElementFill, hot and 0.55 or 0.7)
				row.BackgroundTransparency = 0
				row.BorderColor3 = Library.Scheme.Accent
			else
				row.BackgroundColor3 = hot and Library.Scheme.Element or Library.Scheme.ElementFill
				row.BackgroundTransparency = 0
				row.BorderColor3 = Library.Scheme.ElementBorder
			end
		end
		PathEditor.Paints[slot.i] = paint
		paint(false)
		row.MouseEnter:Connect(function()
			paint(true)
		end)
		row.MouseLeave:Connect(function()
			paint(false)
		end)

		local main = New("Frame", {
			Parent = row,
			Name = "Main",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
			LayoutOrder = 1,
		})
		-- fixed-offset columns (index | type | coords | area | fields | buttons) so the edit fields line up
		local indent = math.clamp(tonumber(point.depth) or 0, 0, MAX_INDENT_LEVELS) * INDENT_STEP
		New("Frame", {
			Parent = main,
			Name = "KindStripe",
			BackgroundColor3 = kindCfg.color or "Accent",
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, 4),
			Size = UDim2.fromOffset(2, ROW_HEIGHT - 8),
			ZIndex = 11,
		})
		slot.label = New("TextLabel", {
			Parent = main,
			Name = "Index",
			Text = tostring(slot.i),
			TextColor3 = "DimColor",
			TextStrokeTransparency = 0.6,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(8, 0),
			Size = UDim2.fromOffset(18, ROW_HEIGHT),
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 11,
		})
		-- a frame only sees what its buttons and boxes did not take, so the whole row drags without stealing their clicks
		main.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton2 then
				openRowMenu(slot.i)
				return
			end
			if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
				return
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl) then
				PathEditor:ToggleSelected(slot.i)
				return
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift) then
				PathEditor:SelectRange(slot.i)
				return
			end
			-- pressing one of several picked rows drags the lot, so the narrowing waits until the press turns out to be a plain click
			if not PathEditor.Selected[slot.i] then
				PathEditor:SetSelection({ slot.i })
			end
			PathEditor:BeginDrag(slot.i)
		end)
		local TypeBtn = hoverable(
			New("TextButton", {
				Parent = main,
				Name = "Type",
				Text = kindCfg.label or kindKey,
				TextColor3 = kindCfg.color or "FontColor",
				TextStrokeTransparency = 0.25,
				BackgroundColor3 = "Dark",
				BorderColor3 = "ElementBorder",
				BorderSizePixel = 1,
				AutoButtonColor = false,
				Position = UDim2.fromOffset(COL_TYPE + indent, 4),
				Size = UDim2.fromOffset(66 - indent, ROW_HEIGHT - 8),
				TextSize = 11,
				TextTruncate = Enum.TextTruncate.AtEnd,
				ZIndex = 11,
			}),
			"Dark",
			"Pop"
		)
		TypeBtn.MouseButton1Click:Connect(function()
			openKindPicker(slot.i, TypeBtn)
		end)
		-- right click still steps through them, which beats the list when the next kind is the one you want
		TypeBtn.MouseButton2Click:Connect(function()
			PathEditor:SetKind(slot.i, nextKind(kindKey))
		end)
		local positional = kindCfg.Positional ~= false
		New("TextLabel", {
			Parent = main,
			Name = "Coords",
			Text = positional and string.format("%d, %d, %d", Round(point.x or 0), Round(point.y or 0), Round(point.z or 0)) or "",
			TextColor3 = "DimColor",
			TextStrokeTransparency = 0.6,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(COL_POS + 4, 0),
			Size = UDim2.fromOffset(94, ROW_HEIGHT),
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 11,
		})
		local hasArea = positional and point.area and point.area ~= ""
		New("TextLabel", {
			Parent = main,
			Name = "Area",
			Text = hasArea and tostring(point.area) or (positional and "-" or ""),
			TextColor3 = hasArea and "Accent" or "DimColor",
			TextStrokeTransparency = 0.6,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(COL_AREA + 4, 0),
			Size = UDim2.fromOffset(94, ROW_HEIGHT),
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 11,
		})
		-- an action row shows no coords or area, so its options take those columns rather than clipping a third box
		local fieldsAt = positional and COL_FIELDS or COL_POS
		local fieldHolder = New("Frame", {
			Parent = main,
			Name = "Fields",
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(fieldsAt + 4, 0),
			Size = UDim2.new(1, -(fieldsAt + COL_ACTIONS + 8), 1, 0),
			ClipsDescendants = true,
			ZIndex = 11,
		})
		New("UIListLayout", {
			Parent = fieldHolder,
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 4),
			VerticalAlignment = Enum.VerticalAlignment.Center,
		})
		-- a kind that carries its own test renders the condition inline instead of on a sub-line
		if kindCfg.Condition and point.condition then
			makeConditionControls(fieldHolder, point.condition, slot, 90)
		end
		for _, field in ipairs(kindCfg.fields or {}) do
			makeEditor(fieldHolder, {
				Key = field.Key,
				Kind = field.Kind,
				Default = field.Default,
				Width = field.Width,
				Placeholder = field.Placeholder,
				Values = field.Values,
				Value = point[field.Key],
			}, slot)
		end

		local right = New("Frame", {
			Parent = main,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -4, 0.5, 0),
			Size = UDim2.fromOffset(COL_ACTIONS, 16),
			ZIndex = 11,
		})
		New("UIListLayout", {
			Parent = right,
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 3),
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		})
		local function actBtn(text, order, tint)
			return hoverable(
				New("TextButton", {
					Parent = right,
					Text = text,
					TextColor3 = tint or "DimColor",
					TextStrokeTransparency = 0.5,
					TextSize = 11,
					BackgroundColor3 = "Dark",
					BorderColor3 = "DarkBorder",
					BorderSizePixel = 1,
					AutoButtonColor = false,
					Size = UDim2.fromOffset(16, 16),
					LayoutOrder = order,
					ZIndex = 12,
				}),
				"Dark",
				"Pop",
				tint or "DimColor",
				tint or "FontColor"
			)
		end
		actBtn("+", 1).MouseButton1Click:Connect(function()
			PathEditor:Insert(slot.i)
		end)
		actBtn("@", 2).MouseButton1Click:Connect(function()
			PathEditor:Recapture(slot.i)
		end)
		actBtn("\xE2\x96\xB2", 3).MouseButton1Click:Connect(function()
			PathEditor:Move(slot.i, -1)
		end)
		actBtn("\xE2\x96\xBC", 4).MouseButton1Click:Connect(function()
			PathEditor:Move(slot.i, 1)
		end)
		actBtn("X", 5, "Red").MouseButton1Click:Connect(function()
			PathEditor:Delete(slot.i)
		end)
		if condCfg and not kindCfg.Condition then
			local condBtn = actBtn("?", 6, point.condition and "Accent" or nil)
			condBtn.MouseButton1Click:Connect(function()
				if point.condition then
					PathEditor:SetCondition(slot.i, nil)
				else
					PathEditor:SetCondition(slot.i, { var = condVarLabels[1], op = condOps[1], value = condDefault })
				end
				PathEditor:Refresh()
			end)
		end

		if condCfg and point.condition and not kindCfg.Condition then
			makeConditionLine(row, point, slot, indent)
		end

		table.insert(PathEditor.Rows, row)
		return row
	end

	-- defer so AutomaticCanvasSize has settled before we read row/canvas extents; index nil means jump to the bottom
	local function scrollToIndex(index)
		local function apply()
			pcall(function()
				local row = index and PathEditor.Rows[index]
				if not row then
					Scroll.CanvasPosition = Vector2.new(0, 1e7)
					return
				end
				local maxScroll = math.max(0, Scroll.AbsoluteCanvasSize.Y - (Scroll.AbsoluteWindowSize or Scroll.AbsoluteSize).Y)
				local rel = row.AbsolutePosition.Y - Scroll.AbsolutePosition.Y + Scroll.CanvasPosition.Y
				Scroll.CanvasPosition = Vector2.new(0, math.clamp(rel, 0, maxScroll))
			end)
		end
		if task and task.defer then
			task.defer(apply)
		else
			apply()
		end
	end

	-- read field against field rather than building a string per point, since the string was costing more than the rows it saved
	local function sameFields(a, b)
		for key, value in pairs(a) do
			local other = b[key]
			if type(value) == "table" then
				if type(other) ~= "table" or not (sameFields(value, other) and sameFields(other, value)) then
					return false
				end
			elseif other ~= value then
				return false
			end
		end
		return true
	end
	local function samePoint(a, b)
		return a ~= nil and b ~= nil and sameFields(a, b) and sameFields(b, a)
	end

	function PathEditor:Refresh()
		closeKindPicker()
		closeChoicePicker()
		closeRowMenu()
		local points = {}
		if cb.Read then
			local ok, res = pcall(cb.Read)
			if ok and type(res) == "table" then
				points = res
			end
		end
		-- a row costs twenty instances to build, so only the run of points that actually changed is rebuilt
		local known = self.Marks
		local aligned = #self.Rows == #known
		local prefix, suffix = 0, 0
		if aligned then
			while prefix < #known and prefix < #points and samePoint(known[prefix + 1], points[prefix + 1]) do
				prefix += 1
			end
			while
				suffix < #known - prefix
				and suffix < #points - prefix
				and samePoint(known[#known - suffix], points[#points - suffix])
			do
				suffix += 1
			end
		end
		local reused = aligned and (prefix + suffix) > 0
		local tail = {}
		if reused then
			for i = #known - suffix + 1, #known do
				table.insert(tail, { row = self.Rows[i], paint = self.Paints[i], slot = self.Slots[i] })
			end
			for i = prefix + 1, #known - suffix do
				local doomed = self.Rows[i]
				if doomed then
					pcall(function()
						doomed:Destroy()
					end)
				end
			end
			while #self.Rows > prefix do
				table.remove(self.Rows)
				table.remove(self.Paints)
				table.remove(self.Slots)
			end
		else
			-- a row that fails to build is parented here without ever reaching the list, and only a sweep can take it back out
			for _, child in Scroll:GetChildren() do
				if child.Name == "Point" then
					pcall(function()
						child:Destroy()
					end)
				end
			end
			table.clear(self.Rows)
			table.clear(self.Paints)
			table.clear(self.Slots)
		end
		self.Marks = points
		-- a delete or a paste renumbers everything below it, so anything picked past the new end is no longer a row
		for i in pairs(self.Selected) do
			if i > #points then
				self.Selected[i] = nil
			end
		end
		local from = reused and prefix + 1 or 1
		local upto = reused and #points - suffix or #points
		if upto >= from then
			-- every row added re-measured the canvas and relaid the list, which is what stalled the editor on a long path
			Scroll.AutomaticCanvasSize = Enum.AutomaticSize.None
			Scroll.Visible = false
			for i = from, upto do
				makeRow(points[i], i)
			end
			Scroll.Visible = true
			Scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		end
		-- the rows below the change keep their instances and take a new number, which is the whole point of the slot
		for k, entry in ipairs(tail) do
			local at = #points - suffix + k
			table.insert(self.Rows, entry.row)
			table.insert(self.Paints, entry.paint)
			table.insert(self.Slots, entry.slot)
			entry.slot.i = at
			entry.slot.label.Text = tostring(at)
			entry.row.LayoutOrder = at
		end
		if reused then
			self:Repaint()
		end
		EmptyState.Visible = #points == 0
		if shell.Title then
			local n = #points
			shell.Title.Text = n > 0 and (BASE_TITLE .. "  (" .. n .. ")") or BASE_TITLE
		end
	end

	function PathEditor:Repaint()
		for i, paint in self.Paints do
			pcall(paint, false)
		end
	end
	function PathEditor:SelectedIndices()
		local out = {}
		for i in pairs(self.Selected) do
			table.insert(out, i)
		end
		table.sort(out)
		return out
	end
	function PathEditor:SetSelection(list)
		table.clear(self.Selected)
		for _, i in ipairs(list or {}) do
			self.Selected[i] = true
		end
		selectionAnchor = list and list[#list] or nil
		self:Repaint()
	end
	function PathEditor:ClearSelection()
		self:SetSelection({})
	end
	function PathEditor:SelectAll()
		local all = {}
		for i = 1, #self.Rows do
			table.insert(all, i)
		end
		self:SetSelection(all)
	end
	function PathEditor:ToggleSelected(index)
		self.Selected[index] = not self.Selected[index] or nil
		selectionAnchor = index
		self:Repaint()
	end
	function PathEditor:SelectRange(index)
		local from = selectionAnchor or index
		local range = {}
		for i = math.min(from, index), math.max(from, index) do
			table.insert(range, i)
		end
		self:SetSelection(range)
		selectionAnchor = from
		self:Repaint()
	end
	function PathEditor:Copy()
		local picked = self:SelectedIndices()
		if #picked == 0 or not cb.OnCopy then
			return
		end
		Library:SafeCallback(cb.OnCopy, picked)
	end
	-- the pasted block is what ends up picked, so holding ctrl+v walks a run of points down the path
	function PathEditor:Paste()
		if not cb.OnPaste then
			return
		end
		local picked = self:SelectedIndices()
		local at = picked[#picked]
		local ok, added = pcall(cb.OnPaste, at)
		self:Refresh()
		if ok and type(added) == "number" and added > 0 then
			local base = at or (#self.Rows - added)
			local fresh = {}
			for k = 1, added do
				table.insert(fresh, base + k)
			end
			self:SetSelection(fresh)
		end
	end
	function PathEditor:Test()
		if cb.OnTest then
			Library:SafeCallback(cb.OnTest)
		end
	end
	function PathEditor:Spectate(index)
		if cb.OnSpectate then
			Library:SafeCallback(cb.OnSpectate, index)
		end
	end
	function PathEditor:Teleport(index)
		if cb.OnTeleport then
			Library:SafeCallback(cb.OnTeleport, index)
		end
	end
	function PathEditor:CopyPosition(index)
		if cb.OnCopyPosition then
			Library:SafeCallback(cb.OnCopyPosition, index)
		end
	end
	function PathEditor:Jump(index)
		if cb.OnJump then
			Library:SafeCallback(cb.OnJump, index)
		end
	end
	-- the same button, since starting a test and stopping one are never both what you want
	function PathEditor:SetRunning(on)
		self.Running = on == true
		if TestBtn then
			TestBtn.Text = self.Running and "Stop" or "Test"
			TestBtn.TextColor3 = self.Running and Library.Scheme.Red or Library.Scheme.DimColor
		end
	end
	-- the consumer says which row the step landed on, so undoing a delete at the bottom of a long path shows you the delete
	local function stepped(callback)
		local ok, at, count = pcall(callback)
		PathEditor:ClearSelection()
		PathEditor:Refresh()
		if not (ok and type(at) == "number") then
			return
		end
		local last = math.max(1, #PathEditor.Rows)
		at = math.clamp(at, 1, last)
		if type(count) == "number" and count > 0 then
			local restored = {}
			for k = 0, count - 1 do
				if at + k <= last then
					table.insert(restored, at + k)
				end
			end
			PathEditor:SetSelection(restored)
		end
		scrollToIndex(at)
	end
	function PathEditor:Undo()
		if cb.OnUndo then
			stepped(cb.OnUndo)
		end
	end
	function PathEditor:Redo()
		if cb.OnRedo then
			stepped(cb.OnRedo)
		end
	end
	function PathEditor:DeleteSelected()
		local picked = self:SelectedIndices()
		if #picked == 0 or not cb.OnDelete then
			return
		end
		for i = #picked, 1, -1 do
			Library:SafeCallback(cb.OnDelete, picked[i])
		end
		self:ClearSelection()
		self:Refresh()
		scrollToIndex(math.clamp(picked[1], 1, math.max(1, #self.Rows)))
	end
	function PathEditor:Cut()
		local picked = self:SelectedIndices()
		if #picked == 0 then
			return
		end
		self:Copy()
		self:DeleteSelected()
	end

	-- field commits don't restructure the row, so no rebuild (the consumer updates its own view)
	function PathEditor:SetField(index, key, value)
		if cb.OnField then
			Library:SafeCallback(cb.OnField, index, key, value)
		end
	end
	-- cond is { var, op, value } or nil to clear; the ? toggle drives its own Refresh, field edits don't
	function PathEditor:SetCondition(index, cond)
		if cb.OnCondition then
			Library:SafeCallback(cb.OnCondition, index, cond)
		end
	end
	function PathEditor:SetKind(index, key)
		if cb.OnKind then
			Library:SafeCallback(cb.OnKind, index, key)
		end
		self:Refresh()
	end
	function PathEditor:Move(index, delta)
		local picked = self.Selected[index]
		if cb.OnMove then
			Library:SafeCallback(cb.OnMove, index, delta)
		end
		self:Refresh()
		if picked then
			self:SetSelection({ math.clamp(index + delta, 1, #self.Rows) })
		end
	end
	-- whether the topbar counts depends on the host ScreenGui, so the reading that lands on the list is the real one
	local function pointerY()
		local raw = UserInputService:GetMouseLocation().Y
		local adjusted = raw - GuiService:GetGuiInset().Y
		local top = listBody.AbsolutePosition.Y
		local bottom = top + listBody.AbsoluteSize.Y
		if adjusted >= top and adjusted <= bottom then
			return adjusted
		end
		if raw >= top and raw <= bottom then
			return raw
		end
		return adjusted
	end

	-- the landing slot is whichever row the pointer is above the middle of, so dropping past the last one appends
	local function dropSlot()
		local mouseY = pointerY()
		for index, row in PathEditor.Rows do
			if row.Parent and row.Visible and mouseY < row.AbsolutePosition.Y + row.AbsoluteSize.Y / 2 then
				return index
			end
		end
		return #PathEditor.Rows + 1
	end

	local function paintDrop(slot)
		local rows = PathEditor.Rows
		local taken = (drag.group and #drag.group) or 1
		for index, row in rows do
			if row.Parent then
				row.LayoutOrder = index >= slot and index + taken or index
			end
		end
		Spacer.LayoutOrder = slot
		Spacer.Visible = true
		local anchor = rows[slot] or rows[#rows]
		if not (anchor and anchor.Parent) then
			DropLine.Visible = false
			return
		end
		local y = rows[slot] and anchor.AbsolutePosition.Y or (anchor.AbsolutePosition.Y + anchor.AbsoluteSize.Y)
		DropLine.Position = UDim2.fromOffset(3, y - listBody.AbsolutePosition.Y - 1)
		DropLine.Visible = true
	end

	local function autoScroll()
		local y = pointerY()
		local top = listBody.AbsolutePosition.Y
		local bottom = top + listBody.AbsoluteSize.Y
		local step = 0
		if y < top + DRAG_EDGE then
			step = -DRAG_SCROLL
		elseif y > bottom - DRAG_EDGE then
			step = DRAG_SCROLL
		end
		if step == 0 then
			return
		end
		local maxScroll = math.max(0, Scroll.AbsoluteCanvasSize.Y - (Scroll.AbsoluteWindowSize or Scroll.AbsoluteSize).Y)
		Scroll.CanvasPosition = Vector2.new(0, math.clamp(Scroll.CanvasPosition.Y + step, 0, maxScroll))
	end

	local function clearDrag()
		DropLine.Visible = false
		Spacer.Visible = false
		if drag.ghost then
			pcall(function()
				drag.ghost:Destroy()
			end)
			drag.ghost = nil
		end
		Spacer.Size = UDim2.new(1, -4, 0, ROW_HEIGHT)
		for index, row in PathEditor.Rows do
			if row.Parent then
				row.LayoutOrder = index
				row.Visible = true
			end
		end
		PathEditor:Repaint()
	end

	function PathEditor:EndDrag(commit)
		local from, to, armed, group = drag.index, drag.target, drag.armed, drag.group
		drag.index, drag.target, drag.armed, drag.group = nil, nil, false, nil
		clearDrag()
		if not (commit and armed and from and to) then
			if from and not armed then
				self:SetSelection({ from })
			end
			return
		end
		if group and #group > 1 and cb.OnReorderMany then
			self:ReorderMany(group, to)
			return
		end
		-- pulling a row out shifts everything below it up, so dropping below where it started lands one short
		if to > from then
			to -= 1
		end
		self:Reorder(from, to)
	end

	function PathEditor:BeginDrag(index)
		if drag.index or #self.Rows < 2 then
			return
		end
		closeKindPicker()
		drag.index, drag.target, drag.armed = index, nil, false
		drag.group = self.Selected[index] and self:SelectedIndices() or { index }
		drag.origin = UserInputService:GetMouseLocation()
		task.spawn(function()
			-- a press that never moved is a click, and reordering the path on one is what shuffled points by accident
			while drag.index == index and not drag.armed do
				if (UserInputService:GetMouseLocation() - drag.origin).Magnitude > DRAG_SLOP then
					drag.armed = true
				end
				task.wait(DRAG_POLL)
			end
			if drag.index ~= index then
				return
			end
			local carried = drag.group or { index }
			local row = PathEditor.Rows[index]
			if row then
				-- the row leaves the list and rides the cursor, so the gap left behind is where it came from
				local ok, ghost = pcall(function()
					return row:Clone()
				end)
				if ok and ghost then
					ghost.Name = "DragGhost"
					ghost.LayoutOrder = 0
					ghost.Visible = true
					ghost.BackgroundTransparency = 0.25
					ghost.AnchorPoint = Vector2.new(0, 0.5)
					ghost.Size = UDim2.fromOffset(row.AbsoluteSize.X, row.AbsoluteSize.Y)
					ghost.ZIndex = 60
					ghost.Parent = shell.Outline
					drag.ghost = ghost
					if #carried > 1 then
						New("TextLabel", {
							Parent = ghost,
							Text = "+" .. (#carried - 1),
							TextColor3 = "Accent",
							TextStrokeTransparency = 0.3,
							BackgroundColor3 = "Dark",
							BorderColor3 = "Accent",
							BorderSizePixel = 1,
							AnchorPoint = Vector2.new(1, 0.5),
							Position = UDim2.new(1, -4, 0, ROW_HEIGHT / 2),
							Size = UDim2.fromOffset(28, 15),
							TextSize = 11,
							ZIndex = 62,
						})
					end
				end
				Spacer.Size = UDim2.new(1, -4, 0, ROW_HEIGHT * #carried)
				for _, picked in carried do
					local hide = PathEditor.Rows[picked]
					if hide then
						hide.Visible = false
					end
				end
			end
			while drag.index == index do
				drag.target = dropSlot()
				paintDrop(drag.target)
				autoScroll()
				if drag.ghost then
					drag.ghost.Position = UDim2.fromOffset(
						listBody.AbsolutePosition.X - shell.Outline.AbsolutePosition.X + 2,
						pointerY() - shell.Outline.AbsolutePosition.Y
					)
				end
				task.wait(DRAG_POLL)
			end
		end)
	end

	-- the block keeps its own order and lands as one, and stays picked so it can be shoved again
	function PathEditor:ReorderMany(indices, to)
		if not cb.OnReorderMany then
			return
		end
		local ok, at, count = pcall(cb.OnReorderMany, indices, to)
		self:Refresh()
		if ok and type(at) == "number" and type(count) == "number" and count > 0 then
			local fresh = {}
			for k = 0, count - 1 do
				table.insert(fresh, at + k)
			end
			self:SetSelection(fresh)
		end
	end
	function PathEditor:Reorder(from, to)
		if from == to or not cb.OnReorder then
			return
		end
		Library:SafeCallback(cb.OnReorder, from, to)
		self:Refresh()
		-- the point you dragged stays picked where it landed, not whatever row now sits where it came from
		self:SetSelection({ math.clamp(to, 1, #self.Rows) })
	end
	function PathEditor:Delete(index)
		if cb.OnDelete then
			Library:SafeCallback(cb.OnDelete, index)
		end
		self:Refresh()
	end
	function PathEditor:Recapture(index)
		if cb.OnRecapture then
			Library:SafeCallback(cb.OnRecapture, index)
		end
		self:Refresh()
	end
	function PathEditor:Insert(index)
		if cb.OnInsert then
			Library:SafeCallback(cb.OnInsert, index)
		end
		self:Refresh()
		scrollToIndex(index + 1)
	end
	-- a new point lands under whichever one is picked, so building the front of a path is not a drag up from the bottom
	local function appendUnder(self, callback)
		if not callback then
			return
		end
		local picked = self:SelectedIndices()
		local ok, first, count = pcall(callback, picked[#picked])
		self:Refresh()
		if ok and type(first) == "number" and type(count) == "number" and count > 0 then
			local fresh = {}
			for k = 0, count - 1 do
				table.insert(fresh, first + k)
			end
			self:SetSelection(fresh)
			scrollToIndex(first)
			return
		end
		scrollToIndex(nil)
	end
	function PathEditor:Append()
		appendUnder(self, cb.OnAppend)
	end
	function PathEditor:AppendAction()
		appendUnder(self, cb.OnAppendAction)
	end
	function PathEditor:AppendBranch()
		appendUnder(self, cb.OnAppendBranch)
	end
	function PathEditor:AppendLoop()
		appendUnder(self, cb.OnAppendLoop)
	end
	function PathEditor:Save()
		if not cb.OnSave then
			return
		end
		local ok, res = pcall(cb.OnSave)
		return ok and res
	end
	-- the Refresh button reloads from the consumer's source of truth (discarding unsaved edits); plain :Refresh() only re-renders
	function PathEditor:Reload()
		if cb.OnRefresh then
			Library:SafeCallback(cb.OnRefresh)
		end
		self:Refresh()
	end

	function PathEditor:SetVisible(v)
		shell.Outline.Visible = v and true or false
	end
	function PathEditor:Show()
		self:SetVisible(true)
	end
	function PathEditor:Hide()
		self:SetVisible(false)
	end
	function PathEditor:Toggle()
		self:SetVisible(not shell.Outline.Visible)
	end
	function PathEditor:Resize(dx, dy)
		return setSize(shell.Outline.Size.X.Offset + (dx or 0), shell.Outline.Size.Y.Offset + (dy or 0))
	end

	CloseBtn.MouseButton1Click:Connect(function()
		PathEditor:Hide()
		if cb.OnClose then
			Library:SafeCallback(cb.OnClose)
		end
	end)
	AddBtn.MouseButton1Click:Connect(function()
		PathEditor:Append()
	end)
	if ActionBtn then
		ActionBtn.MouseButton1Click:Connect(function()
			PathEditor:AppendAction()
		end)
	end
	if BranchBtn then
		BranchBtn.MouseButton1Click:Connect(function()
			PathEditor:AppendBranch()
		end)
	end
	if LoopBtn then
		LoopBtn.MouseButton1Click:Connect(function()
			PathEditor:AppendLoop()
		end)
	end
	if CopyBtn then
		CopyBtn.MouseButton1Click:Connect(function()
			PathEditor:Copy()
		end)
	end
	if PasteBtn then
		PasteBtn.MouseButton1Click:Connect(function()
			PathEditor:Paste()
		end)
	end
	if TestBtn then
		TestBtn.MouseButton1Click:Connect(function()
			PathEditor:Test()
		end)
	end
	RefreshBtn.MouseButton1Click:Connect(function()
		PathEditor:Reload()
	end)
	SaveBtn.MouseButton1Click:Connect(function()
		PathEditor:Save()
	end)
	if not cb.OnSave then
		SaveBtn.Visible = false
	end

	Library:GiveSignal(UserInputService.InputEnded:Connect(function(input)
		if drag.index and input.UserInputType == Enum.UserInputType.MouseButton1 then
			PathEditor:EndDrag(true)
		end
	end))

	local focused = true
	Library:GiveSignal(UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 then
			focused = shell.Outline.Visible and Library:PointerInside(shell.Outline)
			return
		end
		if Library.Unloaded or not (focused and shell.Outline.Visible) or UserInputService:GetFocusedTextBox() then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape then
			PathEditor:ClearSelection()
			return
		end
		if input.KeyCode == Enum.KeyCode.Delete then
			PathEditor:DeleteSelected()
			return
		end
		if not (UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)) then
			return
		end
		if input.KeyCode == Enum.KeyCode.A then
			PathEditor:SelectAll()
		elseif input.KeyCode == Enum.KeyCode.C then
			PathEditor:Copy()
		elseif input.KeyCode == Enum.KeyCode.V then
			PathEditor:Paste()
		elseif input.KeyCode == Enum.KeyCode.X then
			PathEditor:Cut()
		elseif input.KeyCode == Enum.KeyCode.Y then
			PathEditor:Redo()
		elseif input.KeyCode == Enum.KeyCode.Z then
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift) then
				PathEditor:Redo()
			else
				PathEditor:Undo()
			end
		end
	end))

	PathEditor:Refresh()
	Library.PathEditor = PathEditor
	return PathEditor
end

function Library:CreateAutoBlockBuilder(info)
	info = info or {}
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local LocalPlayer = Players.LocalPlayer

	local onSave, onDelete, onToggleLog, onClearLogs, onSelect, onVisibleChanged =
		info.OnSave, info.OnDelete, info.OnToggleLog, info.OnClearLogs, info.OnSelect, info.OnVisibleChanged
	info = Library:Validate(info, {
		Title = "auto block builder",
		Width = 720,
		Height = 380,
		Visible = false,
	})

	local shell = MakeWindowShell(ScreenGui, UDim2.fromOffset(info.Width, info.Height), UDim2.fromOffset(300, 120), info.Title, true)
	shell.Outline.Visible = info.Visible and true or false
	shell.Outline.ZIndex = 0

	local Header = New("Frame", { Parent = shell.Body, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 16), ZIndex = 5 })
	Library:MakeDraggable(shell.Outline, Header)

	local CloseBtn = New("TextButton", {
		Parent = shell.Body, Text = "X", TextColor3 = "FontColor", TextStrokeTransparency = 0.5,
		TextSize = 16, BackgroundTransparency = 1, AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(16, 16), ZIndex = 8,
	})

	local content = New("Frame", { Parent = shell.Body, BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 1, -22), ZIndex = 4 })

	local function panelColumn(sizeXScale, posXScale, gapL, gapR)
		local _, _, body = MakePanel(content, UDim2.new(sizeXScale, gapR, 1, 0), UDim2.new(posXScale, gapL, 0, 0))
		New("UIPadding", { Parent = body, PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) })
		return body
	end
	local leftBody = panelColumn(0.27, 0, 0, -3)
	local midBody = panelColumn(0.44, 0.27, 3, -6)
	local rightBody = panelColumn(0.29, 0.71, 3, -3)

	local function label(parent, text, pos, size, colorKey, align)
		return New("TextLabel", {
			Parent = parent, Text = text, TextColor3 = colorKey or "FontColor", BackgroundTransparency = 1,
			TextStrokeTransparency = 0.5, Position = pos, Size = size, TextSize = 12,
			TextXAlignment = align or Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6,
		})
	end
	local function button(parent, text, pos, size)
		local b = New("TextButton", {
			Parent = parent, Text = text, TextColor3 = "FontColor", TextStrokeTransparency = 0.5,
			BackgroundColor3 = "Element", BorderColor3 = "ElementBorder", BorderSizePixel = 1, AutoButtonColor = false,
			Position = pos, Size = size, TextSize = 12, ZIndex = 7,
		})
		b.MouseEnter:Connect(function() b.BackgroundColor3 = Library.Scheme.Pop end)
		b.MouseLeave:Connect(function() b.BackgroundColor3 = Library.Scheme.Element end)
		return b
	end
	local function input(parent, placeholder, pos, size)
		local box = New("TextBox", {
			Parent = parent, Text = "", PlaceholderText = placeholder, PlaceholderColor3 = Color3.fromRGB(90, 90, 90),
			TextColor3 = "FontColor", TextStrokeTransparency = 0.5, BackgroundColor3 = "Element", BorderColor3 = "ElementBorder",
			BorderSizePixel = 1, ClearTextOnFocus = false, Position = pos, Size = size, TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6,
		})
		New("UIPadding", { Parent = box, PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 4) })
		return box
	end
	local function checkbox(parent, text, pos, default, onChanged, size)
		local holder = New("Frame", { Parent = parent, BackgroundTransparency = 1, Position = pos, Size = size or UDim2.new(1, 0, 0, 14), ZIndex = 6 })
		local box = New("Frame", { Parent = holder, BackgroundColor3 = "Dark", BorderColor3 = "DarkBorder", BorderSizePixel = 1, Size = UDim2.fromOffset(12, 12), Position = UDim2.fromOffset(0, 1), ZIndex = 7 })
		local inner = New("Frame", { Parent = box, BackgroundColor3 = "ElementFill", BorderSizePixel = 0, Size = UDim2.new(1, -2, 1, -2), Position = UDim2.fromOffset(1, 1), ZIndex = 7 })
		local fill = New("Frame", { Parent = inner, BackgroundColor3 = "Accent", BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Visible = default and true or false, ZIndex = 8 })
		label(holder, text, UDim2.fromOffset(18, 0), UDim2.new(1, -18, 1, 0))
		local st = { value = default and true or false, holder = holder }
		local click = New("TextButton", { Parent = holder, Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 9 })
		click.MouseButton1Click:Connect(function()
			st.value = not st.value
			fill.Visible = st.value
			if onChanged then onChanged(st.value) end
		end)
		function st.set(v)
			st.value = v and true or false
			fill.Visible = st.value
		end
		return st
	end
	local function slider(parent, labelText, pos, min, max, default, rounding, suffix, onChanged)
		local st = { value = default }
		local holder = New("Frame", { Parent = parent, BackgroundTransparency = 1, Position = pos, Size = UDim2.new(1, 0, 0, 14), ZIndex = 6 })
		local lbl = label(holder, "", UDim2.fromOffset(0, 0), UDim2.fromOffset(72, 14))
		local barOutline = New("Frame", { Parent = holder, BackgroundColor3 = "Dark", BorderColor3 = "DarkBorder", BorderSizePixel = 1, Position = UDim2.new(0, 76, 0, 2), Size = UDim2.new(1, -76, 0, 10), ZIndex = 7 })
		local fill = New("Frame", { Parent = barOutline, BackgroundColor3 = "Accent", BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), ZIndex = 8 })
		local function roundv(v)
			if rounding and rounding > 0 then
				local m = 10 ^ rounding
				return math.floor(v * m + 0.5) / m
			end
			return math.floor(v + 0.5)
		end
		local function display()
			local frac = (max - min) == 0 and 0 or (st.value - min) / (max - min)
			frac = math.clamp(frac, 0, 1)
			fill.Size = UDim2.new(frac, 0, 1, 0)
			lbl.Text = string.format("%s: %s%s", labelText, tostring(st.value), suffix or "")
		end
		local function setValue(v, fire)
			v = math.clamp(roundv(v), min, max)
			local changed = v ~= st.value
			st.value = v
			display()
			if changed and fire and onChanged then onChanged(v) end
		end
		local dragging = false
		local function moveTo(x)
			local rel = (x - barOutline.AbsolutePosition.X) / barOutline.AbsoluteSize.X
			setValue(min + math.clamp(rel, 0, 1) * (max - min), true)
		end
		barOutline.InputBegan:Connect(function(i) if IsClickInput(i) then dragging = true moveTo(i.Position.X) end end)
		barOutline.InputEnded:Connect(function(i) if IsMouseInput(i) then dragging = false end end)
		Library:GiveSignal(UserInputService.InputChanged:Connect(function(i)
			if dragging and IsHoverInput(i) then moveTo(i.Position.X) end
		end))
		display()
		function st.set(v) setValue(v, false) end
		function st.get() return st.value end
		return st
	end

	local ResizeHandle = New("Frame", {
		Parent = shell.Outline, BackgroundColor3 = "Accent", BorderColor3 = "Border",
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -1, 1, -1), Size = UDim2.fromOffset(10, 10), ZIndex = 50, Active = true,
	})
	local setSize = Library:MakeResizable(shell.Outline, ResizeHandle, Vector2.new(560, 300), Vector2.new(960, 620))

	local ABB = {
		Holder = shell.Outline, Header = Header, ResizeHandle = ResizeHandle,
		OnSave = onSave, OnDelete = onDelete, OnToggleLog = onToggleLog, OnClearLogs = onClearLogs, OnSelect = onSelect,
		OnVisibleChanged = onVisibleChanged,
	}

	local mode = "detected"
	local detected = {}
	local savedBlocks = {}
	local function tabButton(text, pos, size)
		return New("TextButton", {
			Parent = leftBody, Text = text, TextColor3 = "FontColor", TextStrokeTransparency = 0.5,
			BackgroundColor3 = "Element", BorderColor3 = "ElementBorder", BorderSizePixel = 1, AutoButtonColor = false,
			Position = pos, Size = size, TextSize = 12, ZIndex = 7,
		})
	end
	local filterBox = input(leftBody, "filter player (all)", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0, 15))
	function ABB:GetFilter()
		return filterBox.Text
	end
	local suggestFrame = New("Frame", {
		Parent = leftBody, BackgroundColor3 = "Dark", BorderColor3 = "DarkBorder", BorderSizePixel = 1,
		Position = UDim2.fromOffset(0, 15), Size = UDim2.new(1, 0, 0, 0), Visible = false, ZIndex = 40,
	})
	New("UIListLayout", { Parent = suggestFrame, SortOrder = Enum.SortOrder.LayoutOrder })
	local function hide_suggest()
		suggestFrame.Visible = false
		for _, c in suggestFrame:GetChildren() do
			if c:IsA("TextButton") then c:Destroy() end
		end
	end
	local function refresh_suggest()
		hide_suggest()
		local q = filterBox.Text:lower()
		if q == "" then return end
		local shown = 0
		for _, p in Players:GetPlayers() do
			if shown >= 5 then break end
			if p.Name:lower():find(q, 1, true) or p.DisplayName:lower():find(q, 1, true) then
				shown += 1
				local pname = p.Name
				local b = New("TextButton", {
					Parent = suggestFrame, Text = " " .. p.DisplayName .. " [" .. p.Name .. "]", TextColor3 = "FontColor",
					TextStrokeTransparency = 0.5, BackgroundColor3 = "Element", BorderColor3 = "ElementBorder", BorderSizePixel = 1,
					AutoButtonColor = false, Size = UDim2.new(1, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 11, ZIndex = 41,
				})
				b.MouseButton1Click:Connect(function()
					filterBox.Text = pname
					hide_suggest()
				end)
			end
		end
		if shown > 0 then
			suggestFrame.Size = UDim2.new(1, 0, 0, shown * 16)
			suggestFrame.Visible = true
		end
	end
	filterBox:GetPropertyChangedSignal("Text"):Connect(refresh_suggest)
	filterBox.FocusLost:Connect(function()
		task.wait(0.15)
		hide_suggest()
	end)
	local detTab = tabButton("Detected", UDim2.new(0, 0, 0, 18), UDim2.new(0.5, -1, 0, 15))
	local savTab = tabButton("Saved", UDim2.new(0.5, 1, 0, 18), UDim2.new(0.5, -1, 0, 15))
	local logLocalOn = false
	local logBtn = button(leftBody, "Log LocalPlayer: OFF", UDim2.new(0, 0, 0, 36), UDim2.new(1, 0, 0, 15))
	local _, _, listBody = MakePanel(leftBody, UDim2.new(1, 0, 1, -72), UDim2.fromOffset(0, 54))
	local scroll = New("ScrollingFrame", {
		Parent = listBody, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.fromOffset(0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 3, ScrollBarImageColor3 = "Accent", ZIndex = 6,
	})
	New("UIListLayout", { Parent = scroll, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) })
	local clearBtn = button(leftBody, "Clear Logs", UDim2.new(0, 0, 1, -15), UDim2.new(1, 0, 0, 15))
	clearBtn.TextColor3 = Library.Scheme.Red

	local nameLabel = label(midBody, "-", UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 14), "FontColor", Enum.TextXAlignment.Center)
	local idLabel = label(midBody, "", UDim2.fromOffset(0, 15), UDim2.new(1, 0, 0, 12), "DimColor", Enum.TextXAlignment.Center)
	local viewport = New("ViewportFrame", {
		Parent = midBody, BackgroundColor3 = "Dark", BorderColor3 = "DarkBorder", BorderSizePixel = 1,
		Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 1, -96), ZIndex = 6,
		Ambient = Color3.fromRGB(210, 210, 210), LightColor = Color3.fromRGB(255, 255, 255), LightDirection = Vector3.new(-0.5, -1, -0.5),
	})
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local vpCam = Instance.new("Camera")
	vpCam.Parent = viewport
	viewport.CurrentCamera = vpCam
	local orbitPad = New("TextButton", {
		Parent = midBody, Text = "", BackgroundTransparency = 1, AutoButtonColor = false,
		Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 1, -96), ZIndex = 7,
	})
	local orbitYaw, orbitPitch, orbitDist = 0, 0, 8
	local dragging, lastMouse = false, nil
	local durLabel = label(midBody, "", UDim2.new(0, 0, 1, -64), UDim2.new(1, -2, 0, 12), "FontColor", Enum.TextXAlignment.Right)
	local paused = false
	local speedPct = 100
	local currentRig, currentTrack, currentAnimator, currentSound, rigSource
	local lastPreview
	local rigLook, pendingLook, lookCheckedAt = nil, nil, 0

	local function ensureRig(force)
		local src = LocalPlayer.Character
		if not src then
			return currentAnimator
		end
		if currentRig and currentRig.Parent and rigSource == src and not force then
			return currentAnimator
		end
		if currentRig then
			pcall(function() currentRig:Destroy() end)
		end
		currentRig, currentTrack, currentAnimator = nil, nil, nil
		rigSource = src
		rigLook, pendingLook = nil, nil
		pcall(function()
			src.Archivable = true
			for _, d in src:GetDescendants() do
				d.Archivable = true
			end
		end)
		local ok, rig = pcall(function() return src:Clone() end)
		if not ok or not rig then
			return nil
		end
		local hum = rig:FindFirstChildOfClass("Humanoid")
		local hrp = rig:FindFirstChild("HumanoidRootPart")
		for _, d in rig:GetDescendants() do
			if d:IsA("LuaSourceContainer") or d:IsA("Tool") or d:IsA("ForceField") or d:IsA("BodyMover")
				or d:IsA("LinearVelocity") or d:IsA("AngularVelocity") or d:IsA("AlignPosition") or d:IsA("AlignOrientation") or d:IsA("VectorForce") then
				pcall(function() d:Destroy() end)
			elseif d:IsA("BasePart") then
				d.CanCollide = false
				d.Anchored = d == hrp
				d.LocalTransparencyModifier = 0
			end
		end
		if hrp then
			rig.PrimaryPart = hrp
		end
		rig.Parent = world
		currentRig = rig
		currentAnimator = hum and (hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)) or nil
		pcall(function()
			local _, size = rig:GetBoundingBox()
			orbitDist = math.max(size.X, size.Y, size.Z) * 1.4 + 3
			local base = hrp or rig.PrimaryPart
			if base then
				local look = base.CFrame.LookVector
				orbitYaw = math.atan2(look.X, look.Z)
				orbitPitch = 0
			end
		end)
		return currentAnimator
	end

	local speedSlider = slider(midBody, "Speed %", UDim2.new(0, 0, 1, -50), 0, 300, 100, 0, "", function(v)
		speedPct = v
		if currentTrack then pcall(function() currentTrack:AdjustSpeed(paused and 0 or v / 100) end) end
	end)
	local frameSlider = slider(midBody, "Frame", UDim2.new(0, 0, 1, -34), 0, 100, 0, 0, "", function(v)
		if currentTrack and currentTrack.Length and currentTrack.Length > 0 then
			pcall(function()
				currentTrack.TimePosition = (v / 100) * currentTrack.Length
				if currentAnimator then currentAnimator:StepAnimations(0) end
			end)
		end
	end)
	checkbox(midBody, "Pause", UDim2.new(0, 0, 1, -16), false, function(on)
		paused = on
		if currentTrack then pcall(function() currentTrack:AdjustSpeed(on and 0 or speedPct / 100) end) end
	end, UDim2.new(0.5, -2, 0, 14))
	local resetBtn = button(midBody, "Reset", UDim2.new(0.5, 2, 1, -16), UDim2.new(0.5, -2, 0, 14))
	resetBtn.MouseButton1Click:Connect(function()
		speedPct = 100
		speedSlider.set(100)
		frameSlider.set(0)
		pcall(ensureRig, true)
	end)

	local function updateCamera()
		local base = currentRig and (currentRig.PrimaryPart or currentRig:FindFirstChild("HumanoidRootPart"))
		if not base then
			return
		end
		local center = base.Position + Vector3.new(0, 0.5, 0)
		local dir = CFrame.fromEulerAnglesYXZ(orbitPitch, orbitYaw, 0) * Vector3.new(0, 0, orbitDist)
		vpCam.CFrame = CFrame.new(center + dir, center)
	end

	local function lookSignature(src)
		local parts = {}
		for _, d in src:GetDescendants() do
			if d:IsA("BasePart") then
				parts[#parts + 1] = d.Name .. tostring(d.Transparency) .. tostring(d.Color) .. tostring(d.Size)
			elseif d:IsA("Decal") or d:IsA("Texture") then
				parts[#parts + 1] = tostring(d.Texture) .. tostring(d.Transparency) .. tostring(d.Color3)
			elseif d:IsA("Shirt") then
				parts[#parts + 1] = tostring(d.ShirtTemplate) .. tostring(d.Color3)
			elseif d:IsA("Pants") then
				parts[#parts + 1] = tostring(d.PantsTemplate) .. tostring(d.Color3)
			elseif d:IsA("ShirtGraphic") then
				parts[#parts + 1] = tostring(d.Graphic)
			elseif d:IsA("BodyColors") then
				parts[#parts + 1] = tostring(d.HeadColor3) .. tostring(d.TorsoColor3) .. tostring(d.LeftArmColor3)
					.. tostring(d.RightArmColor3) .. tostring(d.LeftLegColor3) .. tostring(d.RightLegColor3)
			elseif d:IsA("SpecialMesh") then
				parts[#parts + 1] = tostring(d.MeshId) .. tostring(d.TextureId) .. tostring(d.Scale)
			elseif d:IsA("CharacterMesh") then
				parts[#parts + 1] = tostring(d.MeshId) .. tostring(d.BodyPart)
			elseif d:IsA("SurfaceAppearance") then
				parts[#parts + 1] = tostring(d.ColorMap)
			end
		end
		return table.concat(parts, "|")
	end
	-- a hit flash or a half-applied outfit is a look for one sample only, so a change has to hold for two before the preview is rebuilt
	local function watchLook()
		local src = LocalPlayer.Character
		if not (src and currentRig and rigSource == src) then
			rigLook, pendingLook = nil, nil
			return
		end
		local now = os.clock()
		if now - lookCheckedAt < 0.5 then
			return
		end
		lookCheckedAt = now
		local ok, look = pcall(lookSignature, src)
		if not ok then
			return
		end
		if rigLook == nil then
			rigLook = look
			return
		end
		if look == rigLook then
			pendingLook = nil
			return
		end
		if look ~= pendingLook then
			pendingLook = look
			return
		end
		local yaw, pitch, dist = orbitYaw, orbitPitch, orbitDist
		local replay = lastPreview
		local at = currentTrack and currentTrack.TimePosition
		pcall(ensureRig, true)
		rigLook = look
		orbitYaw, orbitPitch, orbitDist = yaw, pitch, dist
		if replay and replay.kind ~= "sound" then
			ABB:PreviewAnimation(replay.id, replay.name, replay.kind)
			if currentTrack and at then
				pcall(function()
					currentTrack.TimePosition = at
					if currentAnimator then
						currentAnimator:StepAnimations(0)
					end
				end)
			end
		end
	end
	Library:GiveSignal(RunService.RenderStepped:Connect(function(dt)
		if not shell.Outline.Visible then
			return
		end
		ensureRig()
		watchLook()
		if currentAnimator and currentTrack then
			pcall(function() currentAnimator:StepAnimations(paused and 0 or dt * (speedPct / 100)) end)
		end
		updateCamera()
	end))
	local hovering = false
	orbitPad.MouseEnter:Connect(function() hovering = true end)
	orbitPad.MouseLeave:Connect(function() hovering = false end)
	orbitPad.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			lastMouse = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	Library:GiveSignal(UserInputService.InputChanged:Connect(function(input)
		if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
			local pos = Vector2.new(input.Position.X, input.Position.Y)
			if lastMouse then
				orbitYaw -= (pos.X - lastMouse.X) * 0.01
				orbitPitch = math.clamp(orbitPitch - (pos.Y - lastMouse.Y) * 0.01, -1.4, 1.4)
			end
			lastMouse = pos
		elseif hovering and input.UserInputType == Enum.UserInputType.MouseWheel then
			orbitDist = math.clamp(orbitDist - input.Position.Z * (orbitDist * 0.12), 2, 300)
		end
	end))
	Library:GiveSignal(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
		end
	end))

	-- a game without tools, block modes or mana shields hides those rows and the rest close up under each other
	local hidden = type(info.Hide) == "table" and info.Hide or {}
	local formY = 0
	local function nextRow(height, skip)
		if skip then
			return UDim2.fromOffset(0, 0)
		end
		local y = formY
		formY += height
		return UDim2.fromOffset(0, y)
	end
	local nameBox = input(rightBody, "Name", nextRow(20), UDim2.new(1, 0, 0, 15))
	local delaySlider = slider(rightBody, "Delay", nextRow(18), 0, tonumber(info.DelayMax) or 200, 15, 0, "", nil)
	local holdSlider = slider(rightBody, "Hold", nextRow(18), 0, tonumber(info.HoldMax) or 500, 50, 0, "", nil)
	local rangeSlider = slider(rightBody, "Range", nextRow(20), 0, tonumber(info.RangeMax) or 150, 30, 0, "", nil)
	local toolBox = input(rightBody, "Tool (equip on block)", nextRow(20, hidden.Tool), UDim2.new(1, 0, 0, 15))
	toolBox.Visible = not hidden.Tool
	local BLOCK_MODES = { "normal", "vim", "semiblatant", "off" }
	local BLOCK_MODE_LABEL = { normal = "Normal", vim = "VIM", semiblatant = "Semi-Blatant", off = "Off" }
	local currentMode = "normal"
	local modeBtn = button(rightBody, "Block: Normal", nextRow(20, hidden.Mode), UDim2.new(1, 0, 0, 15))
	modeBtn.Visible = not hidden.Mode
	modeBtn.MouseButton1Click:Connect(function()
		local i = table.find(BLOCK_MODES, currentMode) or 1
		currentMode = BLOCK_MODES[(i % #BLOCK_MODES) + 1]
		modeBtn.Text = "Block: " .. BLOCK_MODE_LABEL[currentMode]
	end)
	local manaShieldChk = checkbox(rightBody, "Mana Shield", nextRow(20, hidden.ManaShield), false, nil)
	manaShieldChk.holder.Visible = not hidden.ManaShield
	local enabledChk = checkbox(rightBody, "Enabled", nextRow(20), true, nil)
	local saveBtn = button(rightBody, "Save Block", nextRow(18), UDim2.new(1, 0, 0, 15))
	local deleteBtn = button(rightBody, "Delete Block", nextRow(18), UDim2.new(1, 0, 0, 15))

	local currentId, currentKind

	function ABB:PreviewAnimation(id, name, kind)
		lastPreview = { id = id, name = name, kind = kind }
		nameLabel.Text = name or "-"
		idLabel.Text = id or ""
		durLabel.Text = ""
		if currentTrack then
			pcall(function() currentTrack:Stop() end)
			currentTrack = nil
		end
		local animator = ensureRig()
		if kind == "sound" then
			pcall(function()
				if currentSound then currentSound:Destroy() end
				local s = Instance.new("Sound")
				s.SoundId = id
				s.Parent = viewport
				currentSound = s
				s:Play()
			end)
			return
		end
		if not animator or not id or id == "" then
			return
		end
		local anim = Instance.new("Animation")
		anim.AnimationId = id
		local ok, track = pcall(function() return animator:LoadAnimation(anim) end)
		if not ok or not track then
			return
		end
		currentTrack = track
		track.Looped = true
		pcall(function() track:Play() end)
		pcall(function() track:AdjustSpeed(paused and 0 or speedPct / 100) end)
		task.spawn(function()
			for _ = 1, 30 do
				if track.Length and track.Length > 0 then break end
				task.wait(0.1)
			end
			durLabel.Text = string.format("%.2fs", track.Length or 0)
		end)
	end

	function ABB:LivePlay(id, name, kind)
		if paused or kind ~= "anim" or mode == "saved" then
			return
		end
		ABB:PreviewAnimation(id, name, kind)
	end

	local editingName
	local function selectSignal(name, id, kind)
		currentId = id
		currentKind = kind or "anim"
		editingName = nil
		if nameBox.Text == "" then nameBox.Text = name or "" end
		frameSlider.set(0)
		ABB:PreviewAnimation(id, name, currentKind)
		Library:SafeCallback(ABB.OnSelect, id, name, currentKind)
	end

	local function makeRow(title, subtitle, kind, onClick)
		local isSound = kind == "sound"
		local accent = isSound and Color3.fromRGB(120, 225, 140) or Color3.fromRGB(120, 170, 255)
		local row = New("TextButton", {
			Parent = scroll, Text = "", AutoButtonColor = false,
			BackgroundColor3 = "Element", BorderColor3 = "ElementBorder", BorderSizePixel = 1,
			Size = UDim2.new(1, 0, 0, 28), ZIndex = 7,
		})
		New("Frame", { Parent = row, BackgroundColor3 = accent, BorderSizePixel = 0, Size = UDim2.new(0, 3, 1, 0), ZIndex = 8 })
		New("TextLabel", {
			Parent = row, Text = title, TextColor3 = "FontColor", TextStrokeTransparency = 0.5,
			BackgroundTransparency = 1, Position = UDim2.fromOffset(9, 2), Size = UDim2.new(1, -44, 0, 13),
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextSize = 12, ZIndex = 8,
		})
		New("TextLabel", {
			Parent = row, Text = subtitle, TextColor3 = "DimColor",
			BackgroundTransparency = 1, Position = UDim2.fromOffset(9, 15), Size = UDim2.new(1, -13, 0, 11),
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextSize = 11, ZIndex = 8,
		})
		New("TextLabel", {
			Parent = row, Text = isSound and "SND" or "ANM", TextColor3 = accent, BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -5, 0, 2), Size = UDim2.fromOffset(30, 12),
			TextXAlignment = Enum.TextXAlignment.Right, TextSize = 11, ZIndex = 8,
		})
		row.MouseEnter:Connect(function() row.BackgroundColor3 = Library.Scheme.Pop end)
		row.MouseLeave:Connect(function() row.BackgroundColor3 = Library.Scheme.Element end)
		row.MouseButton1Click:Connect(onClick)
	end
	local function clearRows()
		for _, c in scroll:GetChildren() do
			if c:IsA("TextButton") then c:Destroy() end
		end
	end
	local function rebuild()
		clearRows()
		if mode == "saved" then
			for _, b in savedBlocks do
				local num = tostring(b.id):match("%d+") or tostring(b.id)
				makeRow(b.name or "block", (b.kind == "sound" and "SND " or "ANM ") .. num, b.kind, function()
					ABB:SetForm(b)
				end)
			end
		else
			for _, e in detected do
				makeRow(e.name, tostring(e.id):match("%d+") or tostring(e.id), e.kind, function()
					selectSignal(e.name, e.id, e.kind)
				end)
			end
		end
	end
	local function setMode(m)
		mode = m
		detTab.BackgroundColor3 = m == "detected" and Library.Scheme.Pop or Library.Scheme.Element
		savTab.BackgroundColor3 = m == "saved" and Library.Scheme.Pop or Library.Scheme.Element
		logBtn.Visible = m == "detected"
		clearBtn.Visible = m == "detected"
		rebuild()
	end
	detTab.MouseButton1Click:Connect(function() setMode("detected") end)
	savTab.MouseButton1Click:Connect(function() setMode("saved") end)

	local seen = {}
	function ABB:AddLog(name, id, kind)
		kind = kind or "anim"
		local num = tostring(id):match("%d+") or tostring(id)
		local key = kind .. ":" .. num
		if seen[key] then return end
		seen[key] = true
		name = name or (kind == "sound" and "Sound" or "Animation")
		table.insert(detected, { name = name, id = id, kind = kind })
		if mode == "detected" then
			local atBottom = (scroll.CanvasPosition.Y + scroll.AbsoluteWindowSize.Y) >= (scroll.AbsoluteCanvasSize.Y - 8)
			makeRow(name, num, kind, function() selectSignal(name, id, kind) end)
			if atBottom then
				task.defer(function()
					scroll.CanvasPosition = Vector2.new(0, scroll.AbsoluteCanvasSize.Y)
				end)
			end
		end
	end
	function ABB:ClearLogs()
		table.clear(seen)
		table.clear(detected)
		if mode == "detected" then clearRows() end
		Library:SafeCallback(ABB.OnClearLogs)
	end
	function ABB:SetSavedBlocks(list)
		savedBlocks = list or {}
		if mode == "saved" then rebuild() end
	end
	setMode("detected")

	local function getForm()
		return {
			name = nameBox.Text,
			id = currentId or "",
			kind = currentKind or "anim",
			delay = delaySlider.get(),
			hold = holdSlider.get(),
			range = rangeSlider.get(),
			tool = toolBox.Text,
			mode = currentMode,
			manaShield = manaShieldChk.value,
			frame = frameSlider.get(),
			enabled = enabledChk.value,
			editing = editingName,
		}
	end
	function ABB:SetForm(b)
		b = b or {}
		nameBox.Text = b.name or ""
		editingName = b.name
		currentId = b.id
		currentKind = b.kind or "anim"
		delaySlider.set(b.delay or 15)
		holdSlider.set(b.hold or 50)
		rangeSlider.set(b.range or 30)
		toolBox.Text = b.tool or ""
		currentMode = b.mode or "normal"
		modeBtn.Text = "Block: " .. (BLOCK_MODE_LABEL[currentMode] or "Normal")
		manaShieldChk.set(b.manaShield == true)
		frameSlider.set(tonumber(b.frame) or 0)
		enabledChk.set(b.enabled ~= false)
		if b.id then ABB:PreviewAnimation(b.id, b.name, currentKind) end
	end

	logBtn.MouseButton1Click:Connect(function()
		logLocalOn = not logLocalOn
		logBtn.Text = "Log LocalPlayer: " .. (logLocalOn and "ON" or "OFF")
		logBtn.TextColor3 = logLocalOn and Color3.fromRGB(120, 255, 120) or Library.Scheme.FontColor
		Library:SafeCallback(ABB.OnToggleLog, logLocalOn)
	end)
	clearBtn.MouseButton1Click:Connect(function() ABB:ClearLogs() end)
	saveBtn.MouseButton1Click:Connect(function() Library:SafeCallback(ABB.OnSave, getForm()) end)
	deleteBtn.MouseButton1Click:Connect(function() Library:SafeCallback(ABB.OnDelete, nameBox.Text) end)
	CloseBtn.MouseButton1Click:Connect(function() ABB:Hide() end)

	function ABB:SetVisible(v)
		shell.Outline.Visible = v and true or false
		if v then pcall(ensureRig, true) end
		Library:SafeCallback(ABB.OnVisibleChanged, shell.Outline.Visible)
	end
	function ABB:IsVisible() return shell.Outline.Visible end
	function ABB:Show() self:SetVisible(true) end
	function ABB:Hide() self:SetVisible(false) end
	function ABB:Toggle() self:SetVisible(not shell.Outline.Visible) end
	function ABB:Resize(dx, dy) return setSize(shell.Outline.Size.X.Offset + (dx or 0), shell.Outline.Size.Y.Offset + (dy or 0)) end

	Library.AutoBlockBuilder = ABB
	return ABB
end

-- standalone auto-sizing draggable status panel; the consumer feeds it text rows
function Library:CreateStatusList(info)
	info = Library:Validate(info or {}, {
		Title = "status",
		Visible = true,
		HideInactive = false,
	})

	-- layered border chrome, all AutomaticSize so the box grows to fit its content
	local Outline = New("Frame", {
		Parent = ScreenGui,
		BackgroundColor3 = "Outline",
		BorderColor3 = "Border",
		Position = UDim2.fromOffset(16, 440),
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
	})
	ScaleRoot(Outline)
	New("UIPadding", {
		Parent = Outline,
		PaddingTop = UDim.new(0, 1),
		PaddingBottom = UDim.new(0, 1),
		PaddingLeft = UDim.new(0, 1),
		PaddingRight = UDim.new(0, 1),
	})
	local Accent = New("Frame", {
		Parent = Outline,
		BackgroundColor3 = "Accent",
		BorderColor3 = "Border",
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
	})
	New("UIPadding", {
		Parent = Accent,
		PaddingTop = UDim.new(0, 1),
		PaddingBottom = UDim.new(0, 1),
		PaddingLeft = UDim.new(0, 1),
		PaddingRight = UDim.new(0, 1),
	})
	local Body = New("Frame", {
		Parent = Accent,
		BackgroundColor3 = "Body",
		BorderColor3 = "Border",
		BackgroundTransparency = 0.76,
		Size = UDim2.fromOffset(0, 0),
	})
	New("UIPadding", {
		Parent = Body,
		-- thinner border on the right/bottom/left (match the top); the title bar stays as-is
		PaddingTop = UDim.new(0, 2),
		PaddingBottom = UDim.new(0, 2),
		PaddingLeft = UDim.new(0, 2),
		PaddingRight = UDim.new(0, 2),
	})
	New("UIListLayout", { Parent = Body, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) })

	-- width is set in _relayout (= widest of title/rows) so the title and rows share one width (even border)
	local Title = New("TextLabel", {
		Parent = Body,
		Name = "Title",
		Text = info.Title,
		TextColor3 = "FontColor",
		TextStrokeTransparency = 0,
		BackgroundTransparency = 1,
		TextSize = 12,
		Size = UDim2.fromOffset(0, 12),
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = -1,
	})

	-- solid filled surface the rows sit on (MainColor, theme-tracked); width matches the title's
	local Content = New("Frame", {
		Parent = Body,
		BackgroundColor3 = "MainColor",
		BorderColor3 = "Border",
		Size = UDim2.fromOffset(0, 0),
		LayoutOrder = 0,
	})
	New("UIListLayout", { Parent = Content, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) })
	New("UIPadding", {
		Parent = Content,
		PaddingTop = UDim.new(0, 2),
		PaddingBottom = UDim.new(0, 2),
		PaddingLeft = UDim.new(0, 3),
		PaddingRight = UDim.new(0, 3),
	})

	Library:MakeDraggable(Outline, Body)

	-- invisible drag hitbox pinned to the bottom-right; scale-anchored so it never inflates the AutomaticSize chain
	local Handle = New("TextButton", {
		Parent = Outline,
		Name = "ResizeGrip",
		Text = "",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -1, 1, -1),
		Size = UDim2.fromOffset(12, 12),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		ZIndex = 6,
	})

	local BASE_TITLE_TEXT, BASE_ROW_TEXT = 12, 13
	local BASE_TITLE_H, BASE_ROW_H = 14, 16
	local CONTENT_PAD = 3
	local MIN_SCALE, MAX_SCALE = 0.6, 3
	local MAX_BOX_W = 700 -- safety ceiling: a bad text measurement can never blow the box to full width

	local StatusList = {
		Holder = Outline,
		Body = Body,
		Content = Content,
		Title = Title,
		Items = {},
		HideInactive = info.HideInactive and true or false,
		_wantVisible = info.Visible and true or false,
		_counter = 0,
		Scale = 1,
	}

	local function textWidth(label)
		local ok, w = pcall(function()
			return label.TextBounds.X
		end)
		return (ok and w) or 0
	end

	-- Title + Content both get innerW (widest of title/rows, base-measured then scaled) for an even border
	function StatusList:_relayout()
		local scale = self.Scale
		Title.TextSize = BASE_TITLE_TEXT
		local titleBaseW = math.ceil(textWidth(Title))
		local rowsBaseW = 0
		for _, item in self.Items do
			item.Label.TextSize = BASE_ROW_TEXT
			rowsBaseW = math.max(rowsBaseW, math.ceil(textWidth(item.Label)))
		end
		local titleText = math.floor(BASE_TITLE_TEXT * scale + 0.5)
		local rowText = math.floor(BASE_ROW_TEXT * scale + 0.5)
		local titleH = math.ceil(BASE_TITLE_H * scale)
		local rowH = math.ceil(BASE_ROW_H * scale)
		local n = #self.Items
		local contentW = n > 0 and (math.ceil(rowsBaseW * scale) + CONTENT_PAD * 2) or 0
		local innerW = math.clamp(math.max(math.ceil(titleBaseW * scale), contentW), 0, MAX_BOX_W)
		Title.TextSize = titleText
		Title.Size = UDim2.new(0, innerW, 0, titleH)
		for _, item in self.Items do
			item.Label.TextSize = rowText
			item.Label.Size = UDim2.new(1, 0, 0, rowH)
		end
		local contentH = n > 0 and (4 + n * rowH + (n - 1) * 2) or 0
		Content.Size = UDim2.new(0, innerW, 0, contentH)
		Body.Size = UDim2.new(0, innerW + 4, 0, titleH + contentH + 6)
	end

	function StatusList:SetScale(s)
		self.Scale = math.clamp(tonumber(s) or self.Scale, MIN_SCALE, MAX_SCALE)
		self:_relayout()
		if self.OnScaleChanged then
			Library:SafeCallback(self.OnScaleChanged, self.Scale)
		end
	end
	function StatusList:GetScale()
		return self.Scale
	end

	-- continuous corner resize: scale tracks the cursor proportionally to the live box span
	do
		local startPos, startScale, startSpan
		local resizing = false
		local changed
		Handle.InputBegan:Connect(function(input)
			if not IsClickInput(input) then
				return
			end
			startPos = input.Position
			startScale = StatusList.Scale
			local size = Outline.AbsoluteSize
			startSpan = math.max(1, size.X + size.Y)
			resizing = true
			changed = input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					resizing = false
					if changed then
						changed:Disconnect()
						changed = nil
					end
				end
			end)
		end)
		Library:GiveSignal(UserInputService.InputChanged:Connect(function(input)
			if not (ScreenGui and ScreenGui.Parent) then
				resizing = false
				return
			end
			if resizing and IsHoverInput(input) then
				local delta = input.Position - startPos
				StatusList:SetScale(startScale * (1 + (delta.X + delta.Y) / startSpan))
			end
		end))
	end

	function StatusList:_refreshVisibility()
		if self.HideInactive and #self.Items == 0 then
			Outline.Visible = false
		else
			Outline.Visible = self._wantVisible
		end
	end

	function StatusList:AddItem(text, color)
		local order = self._counter
		self._counter = order + 1
		local label = New("TextLabel", {
			Parent = Content,
			Name = "Item",
			Text = tostring(text),
			TextColor3 = color or "FontColor", -- explicit Color3 = literal override; nil = theme-tracked
			TextStrokeTransparency = 0,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 14),
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = order,
		})
		local item = { Label = label }
		function item:SetText(t)
			label.Text = tostring(t)
		end
		function item:SetColor(c)
			label.TextColor3 = c
		end
		function item:Remove()
			pcall(function()
				label:Destroy()
			end)
			for i, it in StatusList.Items do
				if it == item then
					table.remove(StatusList.Items, i)
					break
				end
			end
			StatusList:_relayout()
			StatusList:_refreshVisibility()
		end
		table.insert(self.Items, item)
		self:_relayout()
		self:_refreshVisibility()
		return item
	end

	function StatusList:Clear()
		for _, item in self.Items do
			if item.Label then
				pcall(function()
					item.Label:Destroy()
				end)
			end
		end
		table.clear(self.Items)
		self._counter = 0
		self:_relayout()
		self:_refreshVisibility()
	end

	function StatusList:SetVisible(v)
		self._wantVisible = v and true or false
		self:_refreshVisibility()
	end
	function StatusList:SetHideInactive(v)
		self.HideInactive = v and true or false
		self:_refreshVisibility()
	end

	StatusList:_relayout()
	StatusList:_refreshVisibility()
	Library.StatusList = StatusList
	return StatusList
end

local KeybindShell, KeybindScroll
local function ensureKeybindList()
	if KeybindShell then
		return
	end
	KeybindShell = MakeWindowShell(ScreenGui, UDim2.fromOffset(240, 200), UDim2.fromOffset(16, 200), "binds")
	Library:MakeDraggable(KeybindShell.Outline, KeybindShell.Body)
	local _, _, body = MakePanel(KeybindShell.Body, UDim2.new(1, 0, 1, -18), UDim2.fromOffset(0, 18))
	KeybindScroll = New("ScrollingFrame", {
		Parent = body,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = "Accent",
	})
	New("UIListLayout", { Parent = KeybindScroll, Padding = UDim.new(0, 4) })
	New("UIPadding", {
		Parent = KeybindScroll,
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 10),
		PaddingLeft = UDim.new(0, 4),
		PaddingRight = UDim.new(0, 4),
	})
end

function Library:AddKeybindRow(keyPicker)
	ensureKeybindList()
	local Row = New("Frame", {
		Parent = KeybindScroll,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 14),
	})
	New("UIListLayout", { Parent = Row, FillDirection = Enum.FillDirection.Horizontal })
	New("UIPadding", { Parent = Row, PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 2) })
	local function col(text, divider)
		local lbl = New("TextLabel", {
			Parent = Row,
			Text = text,
			TextColor3 = Color3.fromRGB(180, 180, 180),
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(0, 1),
			AutomaticSize = Enum.AutomaticSize.X,
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		New("UIStroke", { Parent = lbl })
		if divider then
			New("Frame", {
				Parent = lbl,
				BackgroundColor3 = "Divider",
				BorderColor3 = "Border",
				Position = UDim2.fromOffset(-10, 0),
				Size = UDim2.fromOffset(1, 12),
			})
		end
		New("UIFlexItem", { Parent = lbl, FlexMode = Enum.UIFlexMode.Fill })
		return lbl
	end
	local nameCol = col(keyPicker.Text, false)
	local keyCol = col("", true)
	local modeCol = col("", true)
	local stateCol = col("", true)
	Library.KeybindRows[keyPicker] = { Name = nameCol, Key = keyCol, Mode = modeCol, State = stateCol }
	Library:UpdateKeybindRow(keyPicker)
end

function Library:UpdateKeybindRow(keyPicker)
	local row = Library.KeybindRows[keyPicker]
	if not row then
		return
	end
	row.Name.Text = keyPicker.Text
	row.Key.Text = keyPicker.Value == "None" and "none" or Library:GetKeyString(keyPicker.Bind or keyPicker.Value)
	row.Mode.Text = keyPicker.Mode:lower()
	row.State.Text = tostring(keyPicker:GetState())
end

function Library:SetKeybindFrameVisible(visible)
	if KeybindShell and KeybindShell.Outline then
		KeybindShell.Outline.Visible = visible
	end
end

function Library:OnUnload(callback)
	table.insert(Library.UnloadSignals, callback)
end

function Library:Unload()
	if Library.Unloaded then
		return
	end

	for _, callback in Library.UnloadSignals do
		Library:SafeCallback(callback)
	end

	for index = #Library.Signals, 1, -1 do
		local connection = table.remove(Library.Signals, index)
		if connection and connection.Connected then
			connection:Disconnect()
		end
	end

	pcall(function()
		RunService:UnbindFromRenderStep(Library.ShowCursorBinding)
	end)

	UserInputService.MouseIconEnabled = OriginalMouseIconEnabled

	-- Drawing objects aren't GUI, so ScreenGui:Destroy() won't clean them
	pcall(function()
		if Cursor then
			Cursor:Remove()
		end
		if CursorOutline then
			CursorOutline:Remove()
		end
	end)

	if ScreenGui then
		ScreenGui:Destroy()
	end

	Library.Unloaded = true
	table.clear(Library.Toggles)
	table.clear(Library.Options)
	table.clear(Library.Registry)
	table.clear(Library.Tabs)
	table.clear(Library.KeybindRows)
	table.clear(Library.SearchIndex)
	table.clear(Library.SearchBoxes)
	table.clear(DimState)
	Library.Searching = false
	getgenv().Library = nil
end

Library:GiveSignal(UserInputService.WindowFocused:Connect(function()
	Library.IsRobloxFocused = true
end))
Library:GiveSignal(UserInputService.WindowFocusReleased:Connect(function()
	Library.IsRobloxFocused = false
end))

Library:GiveSignal(UserInputService.InputBegan:Connect(function(input)
	if Library.Unloaded or UserInputService:GetFocusedTextBox() then
		return
	end
	if input.KeyCode == Library.ToggleKeybind and Library.Window then
		Library.Window:Toggle()
	end
end))

getgenv().Library = Library
return Library
