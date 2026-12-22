-- Independent display-only title reconstruction. No native renderer hooks,
-- forbidden nameplates, memory access, client patches, or copied addon code.
local WF = Wortfilter
local overlays = setmetatable({}, {__mode="k"})
local units = {}
local retired = {}
local queued = false
local displayConfigured = false
local configuring = false
local lastStats = {plates=0, titles=0, shown=0}

local function ordinary(value)
    if type(issecretvalue) == "function" and issecretvalue(value) then return false end
    if type(canaccessvalue) == "function" and not canaccessvalue(value) then return false end
    return true
end

local function readable(value)
    return ordinary(value) and type(value) == "string" and value ~= ""
end

local function token(value)
    return readable(value) and value:match("^nameplate%d+$") ~= nil
end

local function allowed(frame)
    local node = frame
    for _ = 1, 32 do
        if not ordinary(node) then return false end
        if node == nil then return true end
        if type(node) ~= "table" and type(node) ~= "userdata" then return false end
        if type(node.IsForbidden) == "function" and node:IsForbidden() then return false end
        if type(InCombatLockdown) == "function" and InCombatLockdown()
            and type(node.IsProtected) == "function" and node:IsProtected() then return false end
        if type(node.GetParent) ~= "function" then return true end
        node = node:GetParent()
    end
    return false
end

local function getCVar(name)
    local getter = C_CVar and C_CVar.GetCVar or GetCVar
    if type(getter) ~= "function" then return nil end
    local ok, value = pcall(getter, name)
    if not ok then return nil end
    local safe, valid = pcall(readable, value)
    if safe and valid then return value end
end

local function enabled()
    return type(WortfilterDB) == "table" and WortfilterDB.titleOverlays ~= false and WF.IsEnabled()
end

-- Only documented display options, outside combat. Attempt once per
-- loaded session; do not fight manual CVar changes or other addons.
local function configureDisplay()
    if displayConfigured or configuring or not enabled() then return end
    if type(InCombatLockdown) == "function" then
        local ok, locked = pcall(InCombatLockdown)
        if not ok or locked then return end
    end
    configuring = true
    displayConfigured = true
    local setter = C_CVar and C_CVar.SetCVar or SetCVar
    if type(setter) == "function" then
        for _, option in ipairs({
            {"nameplateShowEnemies","1"}, {"nameplateShowFriends","1"},
            {"nameplateShowOnlyNames","0"},
        }) do
            local current = getCVar(option[1])
            if current ~= nil and current ~= option[2] then
                pcall(setter,option[1],option[2])
            end
        end
    end
    configuring = false
end

local function cleanTitle(value)
    if not readable(value) then return nil end
    -- Do not propagate links, control sequences, multline labels or unknown markup.
    if value:find("|",1,true) or value:find("[%c]") then return nil end
    value = value:match("^%s*(.-)%s*$")
    if value:sub(1,1) == "<" and value:sub(-1) == ">" then
        value = value:sub(2,-2):match("^%s*(.-)%s*$")
    end
    if value == "" or #value > 320 or value:find("[<>]") then return nil end
    return "<" .. value .. ">"
end

local function lineText(line)
    if not ordinary(line) or type(line) ~= "table" then return nil end
    local text = line.leftText
    if readable(text) then return text end
end

local function readTitle(unit)
    if not token(unit) then return nil end
    if type(UnitIsPlayer) == "function" then
        local player = UnitIsPlayer(unit)
        if not ordinary(player) then return nil end
        if player then
            if type(GetGuildInfo) ~= "function" then return nil end
            return cleanTitle(GetGuildInfo(unit))
        end
    end
    if type(C_TooltipInfo) ~= "table" or type(C_TooltipInfo.GetUnit) ~= "function" then return nil end
    local data = C_TooltipInfo.GetUnit(unit)
    if not ordinary(data) or type(data) ~= "table" then return nil end
    local lines = data.lines
    if not ordinary(lines) or type(lines) ~= "table" then return nil end
    -- Explicitly bracketed data is unambiguous. Only inspect the leading
    -- title section, not quest objectives or later status lines.
    for i = 2, 3 do
        local text = lineText(lines[i])
        if text and text:match("^%s*<[^<>]+>%s*$") then return cleanTitle(text) end
    end
    -- Some localized NPC tooltips expose a plain second line before level/type.
    -- Accept it only with evidence of a name followed by a level line.
    local first, second, third = lines[1], lines[2], lines[3]
    local firstText, title, levelText = lineText(first), lineText(second), lineText(third)
    if not firstText or not title or not levelText then return nil end
    local types = Enum and Enum.TooltipDataLineType
    local nameType = types and types.UnitName
    local firstType, secondType, thirdType = first.type, second.type, third.type
    if not ordinary(firstType) or not ordinary(secondType) or not ordinary(thirdType) then return nil end
    local knownName = type(nameType) == "number" and firstType == nameType
    if not knownName and type(UnitName) == "function" then
        local name = UnitName(unit)
        knownName = readable(name) and firstText == name
    end
    local levelType = types and types.UnitLevel
    local knownLevel = type(levelType) == "number" and thirdType == levelType
    if not knownLevel and type(UnitLevel) == "function" and type(UnitCreatureType) == "function" then
        local level, creature = UnitLevel(unit), UnitCreatureType(unit)
        knownLevel = ordinary(level) and type(level) == "number" and level > 0
            and readable(creature) and levelText:find(creature,1,true) ~= nil
            and levelText:match("%f[%d]" .. tostring(level) .. "%f[%D]") ~= nil
    end
    if knownName and knownLevel and (secondType == nil or secondType == 0)
        and not title:find("%d") and not title:find("[<>]") then
        return cleanTitle(title)
    end
end

function WF.ReadUnitTitle(unit)
    local ok, title = pcall(readTitle, unit)
    if ok then return title end
end

local function hide(plate)
    local state = overlays[plate]
    if state then
        pcall(function() state.label:Hide() end)
        state.unit = nil
    end
end

local function hideAll()
    for plate in pairs(overlays) do hide(plate) end
end

local function getUnit(plate)
    local unit = plate.unitToken
    if token(unit) then return unit end
    if type(plate.GetUnit) == "function" then
        unit = plate:GetUnit()
        if token(unit) then return unit end
    end
    unit = plate.namePlateUnitToken
    if token(unit) then return unit end
    local frame = plate.UnitFrame
    if frame and allowed(frame) and token(frame.unit) then return frame.unit end
    for key, candidate in pairs(units) do
        if candidate == plate then return key end
    end
end

local function isCasting(unit)
    for _, fn in ipairs({UnitCastingInfo or false, UnitChannelInfo or false}) do
        if type(fn) == "function" then
            local value = fn(unit)
            if not ordinary(value) or value ~= nil then return true end
        end
    end
    return false
end

local function draw(plate, unit, text)
    if not allowed(plate) then return false end
    if type(plate.IsShown) == "function" and not plate:IsShown() then return false end
    local frame = plate.UnitFrame
    if frame and not allowed(frame) then return false end
    local state = overlays[plate]
    if not state then
        if type(plate.CreateFontString) ~= "function" then return false end
        local label = plate:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
        if not allowed(label) then return false end
        label:Hide()
        WF.IgnoreFontString(label)
        state = {label=label}
        overlays[plate] = state
    end
    local anchor = frame and (frame.HealthBarsContainer or frame.healthBar or frame.HealthBar) or plate
    if not anchor or not allowed(anchor) then return false end
    state.label:ClearAllPoints()
    state.label:SetPoint("TOP",anchor,"BOTTOM",0,-2)
    state.label:SetTextColor(0.9,0.9,0.9)
    state.label:SetText(text)
    state.label:Show()
    state.unit = unit
    return true
end

local function render(plate)
    if not allowed(plate) then return 0,0 end
    local unit = getUnit(plate)
    if not token(unit) or retired[unit] then return 0,0 end
    local title = WF.ReadUnitTitle(unit)
    if not title then return 0,0 end
    if isCasting(unit) then return 1,0 end
    local filtered = WF.Replace(title)
    if not readable(filtered) then return 1,0 end
    if draw(plate,unit,filtered) then return 1,1 end
    return 1,0
end

function WF.RefreshTitleOverlays()
    if configuring then return 0 end
    configureDisplay()
    hideAll()
    lastStats = {plates=0,titles=0,shown=0}
    -- If the client rejects the normal bar mode, do not draw a duplicate
    -- over a potentially native name-only subtitle.
    if not enabled() or getCVar("nameplateShowOnlyNames") ~= "0" then return 0 end
    if type(C_NamePlate) ~= "table" or type(C_NamePlate.GetNamePlates) ~= "function" then return 0 end
    local ok, plates = pcall(C_NamePlate.GetNamePlates)
    if not ok then return 0 end
    local safe, count = pcall(function()
        if not ordinary(plates) or type(plates) ~= "table" then return 0 end
        for _, plate in ipairs(plates) do
            local passed, titles, shown = pcall(render,plate)
            if passed then
                lastStats.plates = lastStats.plates + 1
                lastStats.titles = lastStats.titles + titles
                lastStats.shown = lastStats.shown + shown
            end
        end
        return lastStats.shown
    end)
    if safe then return count end
    hideAll()
    lastStats = {plates=0,titles=0,shown=0}
    return 0
end

local function lookup(unit)
    if not token(unit) or type(C_NamePlate) ~= "table"
        or type(C_NamePlate.GetNamePlateForUnit) ~= "function" then return end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit,unit)
    if ok and allowed(plate) and plate ~= nil then units[unit] = plate end
end

local function schedule()
    if queued then return end
    queued = true
    local function run()
        queued = false
        WF.RefreshTitleOverlays()
    end
    if C_Timer and type(C_Timer.After) == "function" and pcall(C_Timer.After,0,run) then return end
    run()
end

function WF.TitleCommand(arg)
    arg = (arg or ""):lower()
    if type(WortfilterDB) ~= "table" then return end
    if arg == "on" or arg == "off" then
        WortfilterDB.titleOverlays = arg == "on"
        if arg == "on" then displayConfigured = false end
    elseif arg == "bars" then
        -- Optional explicit retry of the same supported display settings.
        if getCVar("nameplateShowOnlyNames") == nil then
            WF.Echo("Namensplaketten-Modus ist in diesem Client nicht verfügbar.")
            return
        end
        if type(InCombatLockdown) == "function" and InCombatLockdown() then
            WF.Echo("Namensplaketten können erst außerhalb des Kampfes eingerichtet werden.")
            WortfilterDB.titleOverlays = true
            displayConfigured = false
            return
        end
        local setter = C_CVar and C_CVar.SetCVar or SetCVar
        if type(setter) ~= "function" or not pcall(setter,"nameplateShowOnlyNames","0")
            or getCVar("nameplateShowOnlyNames") ~= "0" then
            WF.Echo("Lebensbalken konnten nicht aktiviert werden.")
            return
        end
        WortfilterDB.titleOverlays = true
        displayConfigured = false
    elseif arg ~= "" and arg ~= "status" then
        WF.Echo("/wf titles on | off | bars | status")
        return
    end
    WF.RefreshTitleOverlays()
    WF.Echo("Titel: " .. (enabled() and "an" or "aus")
        .. "; Nur-Namen-Modus: " .. (getCVar("nameplateShowOnlyNames") or "unbekannt")
        .. "; Plaketten: " .. lastStats.plates .. "; Titel gefunden: " .. lastStats.titles
        .. "; dargestellt: " .. lastStats.shown)
end

if type(CreateFrame) == "function" then
    local watcher = CreateFrame("Frame")
    local events = {
        "NAME_PLATE_UNIT_ADDED","NAME_PLATE_UNIT_REMOVED","UNIT_NAME_UPDATE",
        "PLAYER_ENTERING_WORLD","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED",
        "CVAR_UPDATE","UNIT_SPELLCAST_START","UNIT_SPELLCAST_STOP",
        "UNIT_SPELLCAST_CHANNEL_START","UNIT_SPELLCAST_CHANNEL_STOP",
        "UNIT_SPELLCAST_INTERRUPTED","UNIT_SPELLCAST_FAILED","PLAYER_TARGET_CHANGED",
        "UPDATE_MOUSEOVER_UNIT","GUILD_ROSTER_UPDATE",
    }
    for _, event in ipairs(events) do pcall(watcher.RegisterEvent,watcher,event) end
    watcher:SetScript("OnEvent",function(_,event,unit)
        if event == "NAME_PLATE_UNIT_ADDED" or event == "NAME_PLATE_UNIT_REMOVED" then
            local ok, valid = pcall(token,unit)
            if not ok or not valid then return end
            if event == "NAME_PLATE_UNIT_REMOVED" then
                retired[unit] = true
                units[unit] = nil
                for plate,state in pairs(overlays) do
                    if state.unit == unit then hide(plate) end
                end
            else
                retired[unit] = nil
                pcall(lookup,unit)
            end
        elseif event == "PLAYER_ENTERING_WORLD" then
            units, retired = {}, {}
        end
        schedule()
    end)
end
