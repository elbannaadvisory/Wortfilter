-- Independent display-only title reconstruction. No native renderer hooks,
-- forbidden nameplates, memory access, client patches, or copied addon code.
local WF = Wortfilter
local overlays = setmetatable({}, {__mode="k"})
local units = {}
local retired = {}
local titleCache = setmetatable({}, {__mode="k"})
local pendingUnits = {}
local fullPending = false
local titleQueries, titleHits = 0,0
local queued = false
local displayConfigured = false
local configuring = false
local function newStats()
    return {plates=0, accessible=0, tokens=0, titles=0, shown=0, errors=0, state="noch nicht geprüft"}
end
local lastStats = newStats()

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
    -- Modern and legacy accessors may expose different supported options.
    for _, getter in ipairs({C_CVar and C_CVar.GetCVar or false, GetCVar or false}) do
        if type(getter) == "function" then
            local ok, value = pcall(getter, name)
            if ok then
                local safe, normalized = pcall(function()
                    if not ordinary(value) then return nil end
                    if type(value) == "boolean" then return value and "1" or "0" end
                    if type(value) == "number" then return tostring(value) end
                    if readable(value) then return value end
                end)
                if safe and normalized ~= nil then return normalized end
            end
        end
    end
end

local function setCVar(name, value)
    if getCVar(name) == nil then return false end
    for _, setter in ipairs({C_CVar and C_CVar.SetCVar or false, SetCVar or false}) do
        if type(setter) == "function" then
            local ok = pcall(setter,name,value)
            if ok and getCVar(name) == value then return true end
        end
    end
    return false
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
    for _, option in ipairs({
        {"nameplateShowEnemies","1"}, {"nameplateShowFriends","1"},
        {"nameplateShowAll","1"}, {"nameplateShowFriendlyNPCs","1"},
        {"nameplateShowOnlyNames","0"},
    }) do
        local current = getCVar(option[1])
        if current ~= nil and current ~= option[2] then
            setCVar(option[1],option[2])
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
    if state.anchor~=anchor then
        state.label:ClearAllPoints()
        state.label:SetPoint("TOP",anchor,"BOTTOM",0,-2)
        state.label:SetTextColor(0.9,0.9,0.9)
        state.anchor=anchor
    end
    if state.text~=text then state.label:SetText(text); state.text=text end
    if not state.unit or state.unit~=unit then state.label:Show() end
    state.unit = unit
    return true
end

local function cachedTitle(plate,unit)
    local guid
    if type(UnitGUID)=="function" then
        local ok,value=pcall(UnitGUID,unit)
        if ok and readable(value) then guid=value end
    end
    local now=type(GetTime)=="function" and GetTime() or nil
    local cached=titleCache[plate]
    if cached and cached.unit==unit and cached.guid==guid
        and (not now or now<cached.expires) then
        titleHits=titleHits+1
        return cached.title
    end
    titleQueries=titleQueries+1
    local title=WF.ReadUnitTitle(unit)
    titleCache[plate]={unit=unit,guid=guid,title=title,expires=(now or 0)+(title and 30 or 2)}
    return title
end

local function render(plate, drawAllowed)
    if not allowed(plate) then hide(plate); titleCache[plate]=nil; return end
    if type(plate.IsShown)=="function" and not plate:IsShown() then hide(plate); titleCache[plate]=nil; return end
    lastStats.accessible = lastStats.accessible + 1
    local unit = getUnit(plate)
    if not token(unit) or retired[unit] then hide(plate); titleCache[plate]=nil; return end
    lastStats.tokens = lastStats.tokens + 1
    local title = cachedTitle(plate,unit)
    if not title then hide(plate); return end
    lastStats.titles = lastStats.titles + 1
    if not drawAllowed or isCasting(unit) then hide(plate); return end
    local filtered = WF.Replace(title)
    if not readable(filtered) then hide(plate); return end
    if draw(plate,unit,filtered) then lastStats.shown = lastStats.shown + 1 else hide(plate) end
end

function WF.RefreshTitleOverlays()
    if configuring then return 0 end
    configureDisplay()
    lastStats = newStats()
    if not enabled() then hideAll(); lastStats.state="deaktiviert"; return 0 end
    -- Missing/removed CVar is not evidence that native names-only mode is active.
    -- Only a confirmed value of 1 blocks drawing; even then enumerate/read
    -- plates for meaningful diagnostics.
    local drawAllowed = getCVar("nameplateShowOnlyNames") ~= "1"
    if type(C_NamePlate) ~= "table" or type(C_NamePlate.GetNamePlates) ~= "function" then
        hideAll(); lastStats.state="Nameplate-API fehlt"; return 0
    end
    local ok, plates = pcall(C_NamePlate.GetNamePlates)
    if not ok then hideAll(); lastStats.state="Nameplate-Abfrage fehlgeschlagen"; return 0 end
    local safe, count = pcall(function()
        if not ordinary(plates) or type(plates) ~= "table" then
            hideAll(); lastStats.state="Nameplate-Daten nicht zugänglich"; return 0
        end
        lastStats.state = drawAllowed and "geprüft" or "Nur-Namen-Modus aktiv"
        local seen={}
        for _, plate in ipairs(plates) do
            if ordinary(plate) and (type(plate)=="table" or type(plate)=="userdata") and not seen[plate] then
                seen[plate]=true
                lastStats.plates=lastStats.plates+1
                if not pcall(render,plate,drawAllowed) then
                    hide(plate); lastStats.errors=lastStats.errors+1
                end
            end
        end
        for plate in pairs(overlays) do if not seen[plate] then hide(plate); titleCache[plate]=nil end end
        for plate in pairs(titleCache) do if not seen[plate] then titleCache[plate]=nil end end
        return lastStats.shown
    end)
    if safe then return count end
    hideAll()
    lastStats.state="Nameplate-Verarbeitung fehlgeschlagen"
    lastStats.shown=0
    return 0
end

local function lookup(unit)
    if not token(unit) or type(C_NamePlate) ~= "table"
        or type(C_NamePlate.GetNamePlateForUnit) ~= "function" then return end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit,unit)
    if ok and allowed(plate) and plate ~= nil then units[unit] = plate end
end

local function schedule(unit, invalidate)
    if configuring or not enabled() then return end
    if unit then
        pendingUnits[unit]=pendingUnits[unit] or invalidate or false
    else
        fullPending=true
    end
    if queued then return end
    queued=true
    local function run()
        queued=false
        local work, full=pendingUnits,fullPending
        pendingUnits,fullPending={},false
        if not enabled() then hideAll(); return end
        configureDisplay()
        local drawAllowed=getCVar("nameplateShowOnlyNames")~="1"
        for key,dirty in pairs(work) do
            if not retired[key] then
                pcall(lookup,key)
                local plate=units[key]
                if plate then
                    if dirty then titleCache[plate]=nil end
                    if not full and not pcall(render,plate,drawAllowed) then hide(plate) end
                else
                    -- Older clients may expose only the list API.
                    full=true
                end
            end
        end
        if full then WF.RefreshTitleOverlays() end
    end
    -- Render the affected reachable title in this event, not on a later
    -- timer. The native renderer is still outside this addon's control.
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
        WortfilterDB.titleOverlays = true
        displayConfigured = false
        if type(InCombatLockdown) == "function" and InCombatLockdown() then
            WF.Echo("Namensplaketten werden nach dem Kampf eingerichtet.")
            return
        end
    elseif arg ~= "" and arg ~= "status" then
        WF.Echo("/wf titles on | off | bars | status")
        return
    end
    WF.RefreshTitleOverlays()
    WF.Echo("Titel: " .. (enabled() and "an" or "aus")
        .. "; Nur-Namen-Modus: " .. (getCVar("nameplateShowOnlyNames") or "unbekannt")
        .. "; Plaketten: " .. lastStats.plates .. "; Titel gefunden: " .. lastStats.titles
        .. "; dargestellt: " .. lastStats.shown)
    WF.Echo("Status: " .. lastStats.state .. "; zugänglich: " .. lastStats.accessible
        .. "; Unit-Tokens: " .. lastStats.tokens .. "; Fehler: " .. lastStats.errors
        .. "; Gegner: " .. (getCVar("nameplateShowEnemies") or "unbekannt")
        .. "; Freunde: " .. (getCVar("nameplateShowFriends") or "unbekannt")
        .. "; immer: " .. (getCVar("nameplateShowAll") or "unbekannt")
        .. "; Tooltip-API: " .. (type(C_TooltipInfo) == "table" and type(C_TooltipInfo.GetUnit) == "function" and "ja" or "nein")
        .. "; Titelabfragen: " .. titleQueries .. "; Cachetreffer: " .. titleHits)
end

if type(CreateFrame) == "function" then
    local watcher = CreateFrame("Frame")
    local events = {
        "NAME_PLATE_UNIT_ADDED","NAME_PLATE_UNIT_REMOVED","UNIT_NAME_UPDATE",
        "PLAYER_ENTERING_WORLD","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED",
        "CVAR_UPDATE","UNIT_SPELLCAST_START","UNIT_SPELLCAST_STOP",
        "UNIT_SPELLCAST_CHANNEL_START","UNIT_SPELLCAST_CHANNEL_STOP",
        "UNIT_SPELLCAST_INTERRUPTED","UNIT_SPELLCAST_FAILED","PLAYER_TARGET_CHANGED",
        "GUILD_ROSTER_UPDATE",
    }
    for _, event in ipairs(events) do pcall(watcher.RegisterEvent,watcher,event) end
    watcher:SetScript("OnEvent",function(_,event,unit)
        if event=="PLAYER_ENTERING_WORLD" then
            hideAll()
            units,retired,pendingUnits={}, {}, {}
            titleCache=setmetatable({}, {__mode="k"})
            schedule()
            return
        end
        if event=="NAME_PLATE_UNIT_REMOVED" then
            local ok,valid=pcall(token,unit)
            if not ok or not valid then return end
            retired[unit]=true
            local plate=units[unit]
            if plate then hide(plate); titleCache[plate]=nil end
            units[unit],pendingUnits[unit]=nil,nil
            for p,state in pairs(overlays) do
                if state.unit==unit then hide(p); titleCache[p]=nil end
            end
            return
        end
        if not enabled() then return end
        if event=="NAME_PLATE_UNIT_ADDED" then
            local ok,valid=pcall(token,unit)
            if not ok or not valid then return end
            retired[unit]=nil
            schedule(unit,true)
        elseif event=="UNIT_NAME_UPDATE" then
            local ok,valid=pcall(token,unit)
            if ok and valid then schedule(unit,true) end
        elseif event:match("^UNIT_SPELLCAST_") then
            local ok,valid=pcall(token,unit)
            if ok and valid then schedule(unit,false) end
        elseif event=="GUILD_ROSTER_UPDATE" then
            titleCache=setmetatable({}, {__mode="k"})
            schedule()
        elseif event=="PLAYER_TARGET_CHANGED" then
            -- Target selection uses native target hooks, not an all-plate scan.
            return
        else
            schedule()
        end
    end)
end
