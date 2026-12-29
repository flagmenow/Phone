local HttpService = game:GetService("HttpService")

local ThemeManager = { Folder = "PhoneUI", Library = nil, Applying = false, Memory = {}, Controls = {} }

local Keys = { "accent", "bg", "card", "field", "text", "sub", "line", "green", "red" }
local Names = { accent = "Accent", bg = "Background", card = "Cards", field = "Fields", text = "Text", sub = "Secondary text", line = "Dividers", green = "Switch on", red = "Danger" }

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local function dark(accent, wall)
	return { accent = accent, bg = rgb(0, 0, 0), card = rgb(28, 28, 30), field = rgb(44, 44, 46), text = rgb(255, 255, 255),
		sub = rgb(142, 142, 147), line = rgb(56, 56, 58), green = rgb(48, 209, 88), red = rgb(255, 69, 58), wall = wall }
end
local function light(accent, wall)
	return { accent = accent, bg = rgb(242, 242, 247), card = rgb(255, 255, 255), field = rgb(229, 229, 234), text = rgb(0, 0, 0),
		sub = rgb(110, 110, 115), line = rgb(209, 209, 214), green = rgb(52, 199, 89), red = rgb(255, 59, 48), wall = wall }
end

ThemeManager.Order = { "iOS Dark", "iOS Light", "Titanium", "Pink", "Deep Purple", "Ocean", "Forest", "Sunset", "Cotton Candy" }
ThemeManager.Presets = {
	["iOS Dark"] = dark(rgb(10, 132, 255), "Aurora"),
	["iOS Light"] = light(rgb(0, 122, 255), "Candy"),
	["Titanium"] = dark(rgb(175, 170, 160), "Graphite"),
	["Pink"] = light(rgb(255, 45, 110), "Candy"),
	["Deep Purple"] = dark(rgb(175, 82, 222), "Midnight"),
	["Ocean"] = dark(rgb(100, 210, 255), "Ocean"),
	["Forest"] = dark(rgb(48, 209, 88), "Forest"),
	["Sunset"] = dark(rgb(255, 159, 10), "Sunset"),
	["Cotton Candy"] = light(rgb(175, 82, 222), "Candy"),
}

function ThemeManager:SetLibrary(library) self.Library = library end
function ThemeManager:SetFolder(folder) self.Folder = folder end

local function clean(name)
	return (tostring(name or ""):gsub("[^%w _%-]", ""):match("^%s*(.-)%s*$"))
end

function ThemeManager:_path(file)
	local path = self.Folder
	pcall(function()
		if not isfolder(path) then makefolder(path) end
		if not isfolder(path .. "/themes") then makefolder(path .. "/themes") end
	end)
	return path .. "/themes/" .. (file or "")
end

function ThemeManager:_write(file, content)
	if writefile then return (pcall(writefile, self:_path(file), content)) end
	self.Memory[file] = content
	return true
end

function ThemeManager:_read(file)
	if readfile then
		local ok, content = pcall(readfile, self:_path(file))
		return ok and content or nil
	end
	return self.Memory[file]
end

function ThemeManager:List()
	local out = {}
	if listfiles then
		local ok, files = pcall(listfiles, self:_path())
		for _, file in ipairs(ok and files or {}) do
			local name = file:match("([^/\\]+)%.json$")
			if name then table.insert(out, name) end
		end
	else
		for file in pairs(self.Memory) do
			local name = file:match("^(.+)%.json$")
			if name then table.insert(out, name) end
		end
	end
	table.sort(out)
	return out
end

function ThemeManager:Apply(data)
	if type(data) ~= "table" then return false end
	self.Applying = true
	for _, key in ipairs(Keys) do
		if data[key] then
			self.Library:SetColor(key, data[key])
			if self.Controls[key] then self.Controls[key]:SetValue(data[key]) end
		end
	end
	if data.wall then
		local wall = type(data.wall) == "string" and self.Library.Walls[data.wall] or data.wall
		self.Library:SetWallpaper(wall)
		for i = 1, 3 do
			if self.Controls["wall" .. i] then self.Controls["wall" .. i]:SetValue(wall[i]) end
		end
	end
	self.Applying = false
	return true
end

function ThemeManager:Encode()
	local data = { colors = {}, wall = {} }
	for _, key in ipairs(Keys) do data.colors[key] = self.Library:GetColor(key):ToHex() end
	for i, color in ipairs(self.Library.Wallpaper) do data.wall[i] = color:ToHex() end
	return HttpService:JSONEncode(data)
end

function ThemeManager:Decode(json)
	local ok, result = pcall(function()
		local raw = HttpService:JSONDecode(json)
		local data = { wall = {} }
		for key, value in pairs(raw.colors) do data[key] = Color3.fromHex(value) end
		for i = 1, 3 do data.wall[i] = Color3.fromHex(raw.wall[i]) end
		return data
	end)
	return ok and result or nil
end

function ThemeManager:Save(name)
	name = clean(name)
	if name == "" or self.Presets[name] then return false end
	return self:_write(name .. ".json", self:Encode())
end

function ThemeManager:Load(name)
	if not name then return false end
	if self.Presets[name] then return self:Apply(self.Presets[name]) end
	local content = self:_read(clean(name) .. ".json")
	return content ~= nil and self:Apply(self:Decode(content))
end

function ThemeManager:Delete(name)
	name = clean(name)
	self.Memory[name .. ".json"] = nil
	if delfile then pcall(delfile, self:_path(name .. ".json")) end
end

function ThemeManager:SetDefault(name) return self:_write("default.txt", name) end

function ThemeManager:LoadDefault()
	local name = self:_read("default.txt")
	if name then self:Load(name) end
end

function ThemeManager:ApplyToPhone(phone)
	local library = self.Library
	local app = phone:AddApp("Themes", { Icon = "◐", Color = Color3.fromRGB(175, 82, 222), Dock = true })

	local presets = app:AddTab("Presets")
	local list = presets:AddSection("Built in")
	list:AddDropdown("_ThemePreset", { Text = "Preset", Values = self.Order, Default = "iOS Dark", Callback = function(v) self:Load(v) end })
	list:AddDropdown("_ThemeWall", { Text = "Wallpaper", Values = { "Aurora", "Ocean", "Forest", "Midnight", "Sunset", "Candy", "Graphite" }, Default = "Aurora",
		Callback = function(v) self:Apply({ wall = v }) end })

	local editor = app:AddTab("Colours")
	local colours = editor:AddSection("Interface")
	for _, key in ipairs(Keys) do
		self.Controls[key] = colours:AddColorPicker("_Theme_" .. key, { Text = Names[key], Default = library:GetColor(key),
			Callback = function(c) if not self.Applying then library:SetColor(key, c) end end })
	end
	local walls = editor:AddSection("Custom wallpaper")
	for i, name in ipairs({ "Top", "Middle", "Bottom" }) do
		self.Controls["wall" .. i] = walls:AddColorPicker("_ThemeWall" .. i, { Text = name, Default = library.Wallpaper[i], Callback = function(c)
			if self.Applying then return end
			local copy = table.clone(library.Wallpaper)
			copy[i] = c
			library:SetWallpaper(copy)
		end })
	end

	local mine = app:AddTab("Saved")
	local saved = mine:AddSection("Your themes")
	local name = saved:AddInput("_ThemeName", { Text = "Name", Placeholder = "my theme" })
	local pick = saved:AddDropdown("_ThemeCustom", { Text = "Saved", Values = self:List() })
	saved:AddButton({ Text = "Save theme", Func = function()
		library:Notify("Themes", self:Save(name.Value) and "Saved" or "Pick another name")
		pick:SetValues(self:List())
	end })
	saved:AddButton({ Text = "Load theme", Func = function() library:Notify("Themes", self:Load(pick.Value) and "Loaded" or "Pick a theme") end })
	saved:AddButton({ Text = "Set as default", Func = function()
		if pick.Value then self:SetDefault(pick.Value) library:Notify("Themes", "Default set") end
	end })
	saved:AddButton({ Text = "Delete theme", Danger = true, Confirm = "Delete this theme?", Func = function()
		if not pick.Value then return end
		self:Delete(pick.Value)
		pick:SetValues(self:List())
		pick:SetValue(nil)
	end })
	local share = mine:AddSection("Share")
	local paste = share:AddInput("_ThemeImport", { Text = "Paste code" })
	share:AddButton({ Text = "Copy theme", Func = function()
		if setclipboard then setclipboard(self:Encode()) library:Notify("Themes", "Copied") end
	end })
	share:AddButton({ Text = "Import theme", Func = function()
		library:Notify("Themes", self:Apply(self:Decode(paste.Value)) and "Imported" or "Invalid code")
	end })
end

return ThemeManager
