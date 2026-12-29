local HttpService = game:GetService("HttpService")

local SaveManager = { Folder = "PhoneUI", Library = nil, Ignore = {}, Memory = {}, Token = 0 }

function SaveManager:SetLibrary(library) self.Library = library end
function SaveManager:SetFolder(folder) self.Folder = folder end
function SaveManager:SetIgnoreIndexes(list)
	for _, idx in ipairs(list) do self.Ignore[idx] = true end
end

local function clean(name)
	return (tostring(name or ""):gsub("[^%w _%-]", ""):match("^%s*(.-)%s*$"))
end

function SaveManager:_path(file)
	local path = self.Folder
	pcall(function()
		if not isfolder(path) then makefolder(path) end
		if not isfolder(path .. "/configs") then makefolder(path .. "/configs") end
	end)
	return path .. "/configs/" .. (file or "")
end

function SaveManager:_write(file, content)
	if writefile then return (pcall(writefile, self:_path(file), content)) end
	self.Memory[file] = content
	return true
end

function SaveManager:_read(file)
	if readfile then
		local ok, content = pcall(readfile, self:_path(file))
		return ok and content or nil
	end
	return self.Memory[file]
end

function SaveManager:List()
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

function SaveManager:Encode()
	local data = {}
	for _, registry in ipairs({ self.Library.Toggles, self.Library.Options }) do
		for idx, object in pairs(registry) do
			if not tostring(idx):match("^_") and not self.Ignore[idx] then
				local value = object.Value
				if typeof(value) == "Color3" then
					data[idx] = { color = value:ToHex() }
				elseif object.Type == "Multi" then
					local list = {}
					for key in pairs(value) do table.insert(list, key) end
					data[idx] = { list = list }
				else
					data[idx] = { value = value }
				end
			end
		end
	end
	return HttpService:JSONEncode(data)
end

function SaveManager:Decode(json)
	local ok, data = pcall(HttpService.JSONDecode, HttpService, json)
	if not ok or type(data) ~= "table" then return false end
	for idx, entry in pairs(data) do
		local object = self.Library.Toggles[idx] or self.Library.Options[idx]
		if object and not self.Ignore[idx] then
			local good, err = pcall(function()
				if entry.color then
					object:SetValue(Color3.fromHex(entry.color))
				elseif entry.list then
					object:SetValue(entry.list)
				else
					object:SetValue(entry.value)
				end
			end)
			if not good then warn("[PhoneSaveManager] " .. tostring(idx) .. ": " .. tostring(err)) end
		end
	end
	return true
end

function SaveManager:Save(name)
	name = clean(name)
	if name == "" then return false end
	return self:_write(name .. ".json", self:Encode())
end

function SaveManager:Load(name)
	local content = self:_read(clean(name) .. ".json")
	return content ~= nil and self:Decode(content)
end

function SaveManager:Delete(name)
	name = clean(name)
	self.Memory[name .. ".json"] = nil
	if delfile then pcall(delfile, self:_path(name .. ".json")) end
end

function SaveManager:SetAutoload(name) return self:_write("autoload.txt", name or "") end

function SaveManager:GetAutoload()
	local name = self:_read("autoload.txt")
	if name and name ~= "" then return name end
end

function SaveManager:LoadAutoloadConfig()
	local name = self:GetAutoload()
	if name then self.Library:Notify("Configs", self:Load(name) and ("Loaded " .. name) or "Autoload failed") end
end

function SaveManager:ApplyToPhone(phone)
	local library = self.Library
	local app = phone:AddApp("Configs", { Icon = "▣", Color = Color3.fromRGB(48, 176, 90), Dock = true })
	local tab = app:AddTab("Configs")
	local create = tab:AddSection("New")
	local name = create:AddInput("_ConfigName", { Text = "Name", Placeholder = "my config" })
	local manage = tab:AddSection("Saved")
	local pick = manage:AddDropdown("_ConfigList", { Text = "Config", Values = self:List() })
	local status = manage:AddLabel("Autoload: " .. (self:GetAutoload() or "none"))
	local function refresh(select)
		pick:SetValues(self:List())
		pick:SetValue(select)
	end
	local function selected()
		if not pick.Value then library:Notify("Configs", "Pick a config first") end
		return pick.Value
	end
	create:AddButton({ Text = "Create config", Func = function()
		if self:Save(name.Value) then refresh(clean(name.Value)) library:Notify("Configs", "Created") else library:Notify("Configs", "Type a name") end
	end })
	manage:AddButton({ Text = "Load", Func = function()
		if selected() then library:Notify("Configs", self:Load(pick.Value) and "Loaded" or "Could not load") end
	end })
	manage:AddButton({ Text = "Overwrite", Confirm = "Replace this config?", Func = function()
		if selected() then library:Notify("Configs", self:Save(pick.Value) and "Saved" or "Could not save") end
	end })
	manage:AddButton({ Text = "Set as autoload", Func = function()
		if selected() then self:SetAutoload(pick.Value) status:SetText("Autoload: " .. pick.Value) end
	end })
	manage:AddButton({ Text = "Clear autoload", Func = function()
		self:SetAutoload("")
		status:SetText("Autoload: none")
	end })
	manage:AddButton({ Text = "Delete", Danger = true, Confirm = "Delete this config?", Func = function()
		if selected() then self:Delete(pick.Value) refresh(nil) end
	end })

	local extra = app:AddTab("Share")
	local share = extra:AddSection("Clipboard")
	local paste = share:AddInput("_ConfigImport", { Text = "Paste code" })
	share:AddButton({ Text = "Copy settings", Func = function()
		if setclipboard then setclipboard(self:Encode()) library:Notify("Configs", "Copied") end
	end })
	share:AddButton({ Text = "Import settings", Func = function()
		library:Notify("Configs", self:Decode(paste.Value) and "Imported" or "Invalid code")
	end })
	local auto = extra:AddSection("Autosave")
	auto:AddToggle("_Autosave", { Text = "Autosave every minute", Callback = function(on)
		self.Token = self.Token + 1
		local mine = self.Token
		if not on then return end
		task.spawn(function()
			while mine == self.Token and library.Screen do
				task.wait(60)
				if mine == self.Token and library.Screen and pick.Value then self:Save(pick.Value) end
			end
		end)
	end })
end

return SaveManager
