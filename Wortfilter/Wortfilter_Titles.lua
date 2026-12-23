-- Independent display-only title reconstruction. No native renderer hooks,
-- forbidden nameplates, memory access, client patches, or copied addon code.
local WF = Wortfilter
local overlays = setmetatable({}, {__mode="k"})
local overlayByUnit=setmetatable({}, {__mode="v"})
local retired = {}
local titleCache = setmetatable({}, {__mode="k"})
local titleQueries, titleHits = 0,0
local cvarReads, fullScans, castHides, unrelatedCVars=0,0,0,0
local modeKnown, drawMode=false,true
local displayConfigured = false
local configuring = false
-- User-authorized one-time display expansion; never reduce an existing
-- larger setting or try to bypass a client-enforced range.
local RANGE_TARGET=60
local rangeResults={}
local function newStats()
    return {plates=0, accessible=0, tokens=0, titles=0, shown=0, errors=0, state="noch nicht geprüft"}
end
local lastStats = newStats()
-- Only our own title labels participate in deferred publication.
local pendingByPlate,pendingByUnit={},{}
local normalQueue,priorityQueue={},{}
local pendingCount=0
local priorityBurst=0
local MAX_PENDING=128
local asyncQueued,asyncPublished,asyncCancelled,asyncErrors,asyncFallback,asyncPeak=0,0,0,0,0,0
local asyncSteps,asyncPriority,asyncOverflow=0,0,0
-- Fixed diagnostic categories only; no raw client error, text or unit data.
local labelFailures,renderExceptions=0,0
local lastLabelFailure="none"
local loadingRecoveries,loadingDisplays,missingSources=0,0,0
local LOADING_TEXT="text loading"
local function labelFailure(reason)
    labelFailures=labelFailures+1
    lastLabelFailure=reason
    return nil
end

local function unlink(job)
    local list=job.list
    if not list then return end
    if job.prev then job.prev.next=job.next else list.head=job.next end
    if job.next then job.next.prev=job.prev else list.tail=job.prev end
    job.prev,job.next,job.list=nil,nil,nil
end
local function enqueue(job,list)
    job.prev,job.next,job.list=list.tail,nil,list
    if list.tail then list.tail.next=job else list.head=job end
    list.tail=job
end
local function cancel(plate)
    local job=pendingByPlate[plate]
    if not job then return end
    pendingByPlate[plate]=nil
    if pendingByUnit[job.unit]==plate then pendingByUnit[job.unit]=nil end
    unlink(job)
    job.plate,job.unit,job.title,job.source=nil,nil,nil,nil
    pendingCount=pendingCount-1
    asyncCancelled=asyncCancelled+1
end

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
    cvarReads=cvarReads+1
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

-- CP-010: the mode is stable between relevant CVar events. Explicit
-- full refreshes always reread it, including on clients missing the event.
local function getDrawAllowed(refresh)
    if refresh or not modeKnown then
        drawMode=getCVar("nameplateShowOnlyNames")~="1"
        modeKnown=true
    end
    return drawMode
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

-- Explicit user settings use an allowlist; no arbitrary CVar access.
local displayKeys={
    {"enemies","nameplateShowEnemies","1"},
    {"friends","nameplateShowFriends","1"},
    {"all","nameplateShowAll","1"},
    {"friendlynpc","nameplateShowFriendlyNPCs","1"},
    {"onlynames","nameplateShowOnlyNames","0"},
    {"range","nameplateMaxDistance",nil},
    {"playerrange","nameplatePlayerMaxDistance",nil},
}
local function normalizeOption(option,value)
    if type(value)~="string" then return nil end
    if option[3] then
        if value=="on" or value=="1" then return "1" end
        if value=="off" or value=="0" then return "0" end
        return nil
    end
    -- Bounded input for the supported distance setting, not a promise
    -- that every client accepts that range. No unbounded numeric input.
    if not value:match("^%d%d?%d?$") then return nil end
    local n=tonumber(value)
    if n and n>=1 and n<=100 then return tostring(n) end
end
local function savedOption(option)
    local settings=WortfilterDB.displayOptions
    if type(settings)~="table" then return nil end
    return normalizeOption(option,settings[option[1]])
end
local function writeOption(name,value)
    local current=getCVar(name)
    if current==nil then return "unsupported",nil end
    if current==value then return "unchanged",current end
    local info=C_CVar and C_CVar.GetCVarInfo
    if type(info)=="function" then
        local ok,_,_,_,_,locked,_,readOnly=pcall(info,name)
        if not ok or not ordinary(locked) or not ordinary(readOnly) then return "unreadable",current end
        if locked or readOnly then return "locked",current end
    end
    local setter=C_CVar and C_CVar.SetCVar
    if type(setter)~="function" then setter=SetCVar end
    if type(setter)~="function" then return "unsupported",current end
    local ok=pcall(setter,name,value)
    local actual=getCVar(name)
    if not ok then return "refused",actual end
    if actual==nil then return "unreadable",nil end
    if actual==value then return "accepted",actual end
    return "limited",actual
end

local function raiseRange(name)
    local raw=getCVar(name)
    local current=tonumber(raw)
    if not current or current<=0 or current~=current then return "unsupported" end
    if current>=RANGE_TARGET then return "unchanged" end
    -- Honor explicit lock/read-only metadata when provided. A secure
    -- (combat-only restricted) CVar is not itself a permanent lock.
    local info=C_CVar and C_CVar.GetCVarInfo
    if type(info)=="function" then
        local ok,_,_,_,_,locked,_,readOnly=pcall(info,name)
        if not ok or not ordinary(locked) or not ordinary(readOnly) then return "unreadable" end
        if locked or readOnly then return "locked" end
    end
    local setter=C_CVar and C_CVar.SetCVar
    if type(setter)~="function" then setter=SetCVar end
    if type(setter)~="function" then return "unsupported" end
    -- One regular API attempt only; no alternate setter after refusal or
    -- clamping, no repeated writes to force the requested value.
    local ok=pcall(setter,name,tostring(RANGE_TARGET))
    local actualRaw=getCVar(name)
    local actual=tonumber(actualRaw)
    if not ok then return "refused" end
    if not actual then return "unreadable" end
    if actual>=RANGE_TARGET then return "accepted" end
    return "limited"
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
    modeKnown=false
    if WortfilterDB.autoDisplay~=false then
        for _,option in ipairs(displayKeys) do
            local wanted=savedOption(option)
            local name=option[2]
            if wanted then
                local ok,result=pcall(writeOption,name,wanted)
                rangeResults[name]=ok and result or "unreadable"
            elseif option[3] then
                local current=getCVar(name)
                if current~=nil and current~=option[3] then setCVar(name,option[3]) end
            else
                local ok,result=pcall(raiseRange,name)
                rangeResults[name]=ok and result or "unreadable"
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

-- Visibility belongs to the unit lifecycle, not to filter calculation.
local function hide(plate)
    cancel(plate)
    local state=overlays[plate]
    if not state then return true end
    if state.unit and overlayByUnit[state.unit]==plate then overlayByUnit[state.unit]=nil end
    if state.unit or state.hideFailed then
        local ok,hidden=pcall(function()
            local label=state.label
            if not allowed(label) then return false end
            label:Hide()
            return type(label.IsShown)=="function" and not label:IsShown()
        end)
        state.hideFailed=not (ok and hidden)
        if not state.hideFailed then state.activationFailed=nil end
        state.unit=nil
        return not state.hideFailed
    end
    return true
end

local function hideAll()
    for plate in pairs(pendingByPlate) do cancel(plate) end
    for plate in pairs(overlays) do hide(plate) end
end

local function hasCast(fn,unit)
    if type(fn)~="function" then return false end
    local value=fn(unit)
    return not ordinary(value) or value~=nil
end
local function isCasting(unit)
    return hasCast(UnitCastingInfo,unit) or hasCast(UnitChannelInfo,unit)
end

-- Only for initial setup, not the healthy hot path. The fixed loading
-- string is not a source title and is never passed through the rule engine.
-- Recheck access before each attempt; never accept unreadable readback.
local function initializeText(label,text)
    if not allowed(label) then return false end
    label:SetText(text)
    local observed=label:GetText()
    return ordinary(observed) and (observed==text or (text=="" and observed==nil))
end

local function ensureLabel(plate)
    if not allowed(plate) then return labelFailure("plate-access") end
    if type(plate.IsShown)=="function" and not plate:IsShown() then return labelFailure("plate-hidden") end
    local frame=plate.UnitFrame
    if frame and not allowed(frame) then return labelFailure("frame-access") end
    local anchor=frame and (frame.HealthBarsContainer or frame.healthBar or frame.HealthBar) or plate
    if not anchor or (anchor~=plate and anchor~=frame and not allowed(anchor)) then return labelFailure("anchor-access") end
    local state=overlays[plate]
    if not state then
        if type(plate.CreateFontString)~="function" then return labelFailure("create-unavailable") end
        local label=plate:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
        if not ordinary(label) or (type(label)~="table" and type(label)~="userdata") then return labelFailure("create-result") end
        -- Retain this owned label before fallible setup so a retry never
        -- allocates a fresh label on the same live plate. No raw text writes.
        state={label=label,hideFailed=true}
        overlays[plate]=state
        WF.IgnoreFontString(label)
    end
    if not allowed(state.label) then return labelFailure("label-access") end
    if not state.initialized then
        local ok,ready=pcall(initializeText,state.label,"")
        if ok and ready then
            state.text=""
        else
            labelFailure(ok and "initial-empty-readback" or "initial-empty-exception")
            -- User-approved neutral fallback, tried once per failed setup.
            -- It is not a validated title result and cannot release raw text.
            local fallbackOK,loaded=pcall(initializeText,state.label,LOADING_TEXT)
            if not fallbackOK or not loaded then
                return labelFailure(fallbackOK and "initial-loading-readback" or "initial-loading-exception")
            end
            state.pendingText=LOADING_TEXT
            state.text=LOADING_TEXT
            loadingRecoveries=loadingRecoveries+1
        end
        state.initialized=true
    end
    if state.anchor~=anchor then
        state.label:ClearAllPoints()
        state.label:SetPoint("TOP",anchor,"BOTTOM",0,-2)
        state.label:SetTextColor(0.9,0.9,0.9)
        state.anchor=anchor
    end
    return state
end

local function activate(state,plate,unit)
    if state.unit and state.unit~=unit and overlayByUnit[state.unit]==plate then
        overlayByUnit[state.unit]=nil
    end
    -- Initial activation / lifecycle reactivation only. No Show on every
    -- pending-to-ready transition, and no alpha mutation.
    if not state.label:IsShown() then
        -- A throwing Show may already have made the label visible. Mark
        -- containment necessary before this fallible lifecycle operation.
        state.hideFailed=true
        state.activationFailed=true
        state.label:Show()
        if not state.label:IsShown() then return labelFailure("show-readback") end
    end
    state.activationFailed=nil
    state.unit=unit
    state.hideFailed=false
    overlayByUnit[unit]=plate
    return true
end

local function draw(plate,unit,text,pending)
    local state=ensureLabel(plate)
    if not state then return false end
    -- A label that needed the initialization fallback keeps its verified
    -- neutral pending representation on later rebindings. No blank retry
    -- loop or extra write on a cache hit.
    if pending and state.pendingText then text=state.pendingText end
    local label=state.label
    local observed=label:GetText()
    if not ordinary(observed) then return labelFailure("text-inaccessible") end
    if observed~=text and not (text=="" and observed==nil) then
        label:SetText(text)
        observed=label:GetText()
        if not ordinary(observed) or (observed~=text and not (text=="" and observed==nil)) then
            return labelFailure("text-readback")
        end
    end
    state.text=text
    return activate(state,plate,unit)
end

local function prepareEmpty(plate,unit)
    -- Same controlled producer as draw, with empty content. Existing
    -- visible labels remain visible. Failure blocks new publication;
    -- a lifecycle Hide is only an exceptional containment fallback.
    return draw(plate,unit,"",true)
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
    if not title then missingSources=missingSources+1 end
    titleCache[plate]={unit=unit,guid=guid,title=title,expires=(now or 0)+(title and 30 or 2)}
    return title
end

-- Error-only producer: never interpret missing/secret source text as a
-- title. Validate the current binding before writing a fixed literal.
-- No retry timer, synthetic filter job, or placeholder in the result cache.
local function drawLoading(plate,unit,source)
    if not source or titleCache[plate]~=source or source.unit~=unit
        or not enabled() or retired[unit] or not getDrawAllowed(false)
        or not allowed(plate) or isCasting(unit) then return false end
    if WF.NameplateUnit(plate)~=unit then return false end
    if source.guid and type(UnitGUID)=="function" then
        local guid=UnitGUID(unit)
        if not readable(guid) or guid~=source.guid then return false end
    end
    if titleCache[plate]~=source or not enabled() or retired[unit] then return false end
    local state=ensureLabel(plate)
    if not state then return false end
    local label=state.label
    local ok,same=pcall(function()
        local value=label:GetText()
        return ordinary(value) and value==LOADING_TEXT
    end)
    if not ok or not same then
        if not initializeText(label,LOADING_TEXT) then return labelFailure("loading-readback") end
    end
    state.text=LOADING_TEXT
    if titleCache[plate]~=source or not enabled() or retired[unit] then return false end
    return activate(state,plate,unit)
end

local function showLoading(plate,unit,source)
    local ok,shown=pcall(drawLoading,plate,unit,source)
    if ok and shown==true then
        loadingDisplays=loadingDisplays+1
        return true
    end
    if not ok then labelFailure("loading-exception") end
    return false
end

local function filterResult(title,calculate)
    local ok,filtered,revision,status=pcall(WF.TitleFilterResult,title,calculate)
    if not ok then return nil,nil,"error" end
    return filtered,revision,status
end

local function drawResult(plate,unit,text,source)
    local ok,shown=pcall(draw,plate,unit,text)
    if ok and shown==true then return true end
    if not ok then renderExceptions=renderExceptions+1 end
    -- If setup failed, ensureLabel already attempted loading. Do not retry
    -- both initial representations in the same event. A later event can.
    local state=overlays[plate]
    if state and state.initialized and not state.activationFailed and showLoading(plate,unit,source) then return "loading" end
    return false
end

-- Deferred jobs retain only readable title data and an exact source identity.
-- Never create or set an unfiltered label. On lifecycle changes, cancel first.
local function isTarget(unit)
    if type(UnitIsUnit)~="function" then return false end
    local ok,result=pcall(UnitIsUnit,unit,"target")
    return ok and ordinary(result) and result==true
end
local function prioritizeTarget()
    -- Only run on target change, never poll all pending objects per frame.
    for _,job in pairs(pendingByPlate) do
        if job.list then
            local wanted=isTarget(job.unit) and priorityQueue or normalQueue
            if job.list~=wanted then unlink(job); enqueue(job,wanted) end
        end
    end
end
local function canDefer()
    return WortfilterDB.asyncTitles~=false and type(C_Timer)=="table" and type(C_Timer.After)=="function"
        and type(C_NamePlate)=="table" and type(C_NamePlate.GetNamePlateForUnit)=="function"
end
-- Local preflight prevents work on known cancelled/inaccessible jobs.
-- The authoritative native unit lookup is performed once, at publication,
-- after the calculation. A stale but locally plausible job may compute
-- unnecessarily; it must never publish to a different unit.
local function validJob(job,plate)
    if pendingByPlate[plate]~=job or not enabled() or WortfilterDB.asyncTitles==false
        or not getDrawAllowed(false) or retired[job.unit]
        or not allowed(plate) or titleCache[plate]~=job.source then return false end
    if type(plate.IsShown)=="function" and not plate:IsShown() then return false end
    if isCasting(job.unit) then return false end
    return true
end
local function publishJob(job,plate)
    if not validJob(job,plate) then return false end
    local filtered,revision,status=filterResult(job.title,true)
    if not validJob(job,plate) then return false end
    local current,resolved=WF.ResolveNameplate(job.unit,true)
    if not resolved or current~=plate or pendingByPlate[plate]~=job
        or titleCache[plate]~=job.source then return false end
    if job.source.guid and type(UnitGUID)=="function" then
        local guid=UnitGUID(job.unit)
        if not readable(guid) or guid~=job.source.guid then return false end
    end
    -- Reentrant cancellation or a replacement source during native lookup
    -- is still a publication veto.
    if pendingByPlate[plate]~=job or titleCache[plate]~=job.source then return false end
    if status~="ready" or revision~=job.revision or not readable(filtered) then
        if showLoading(plate,job.unit,job.source) then return "loading" end
        return false
    end
    return drawResult(plate,job.unit,filtered,job.source)
end
local function abortPending()
    for plate in pairs(pendingByPlate) do cancel(plate) end
    priorityBurst=0
end
local function titleWorkStep()
    local job
    -- At most three target-priority jobs before serving a normal job.
    if priorityQueue.head and (priorityBurst<3 or not normalQueue.head) then
        job=priorityQueue.head
        priorityBurst=math.min(3,priorityBurst+1)
        asyncPriority=asyncPriority+1
    else
        job=normalQueue.head
        priorityBurst=0
    end
    if not job then return false end
    unlink(job)
    asyncSteps=asyncSteps+1
    local plate=job.plate
    local ok,shown=pcall(publishJob,job,plate)
    if pendingByPlate[plate]==job then
        pendingByPlate[plate]=nil
        if pendingByUnit[job.unit]==plate then pendingByUnit[job.unit]=nil end
        pendingCount=pendingCount-1
        if ok and shown==true then asyncPublished=asyncPublished+1
        elseif ok and shown=="loading" then asyncErrors=asyncErrors+1
        else
            if not ok then renderExceptions=renderExceptions+1 end
            asyncErrors=asyncErrors+1; hide(plate)
        end
    end
    return priorityQueue.head~=nil or normalQueue.head~=nil
end
WF.RegisterTitleWork(titleWorkStep,abortPending)

local function deferTitle(plate,unit,title,revision)
    local source=titleCache[plate]
    local existing=pendingByPlate[plate]
    if existing and existing.unit==unit and existing.title==title
        and existing.revision==revision and existing.source==source then return true end
    cancel(plate)
    local old=pendingByUnit[unit] or overlayByUnit[unit]
    if old and old~=plate then hide(old) end
    if pendingCount>=MAX_PENDING then asyncOverflow=asyncOverflow+1; return false end
    -- The empty state is established before enqueue. Never intentionally
    -- hide a healthy label just because its new text is being calculated.
    local ok,empty=pcall(prepareEmpty,plate,unit)
    if not ok or not empty then
        if not ok then labelFailure("prepare-exception") end
        local state=overlays[plate]
        if state and state.initialized and not state.activationFailed and showLoading(plate,unit,source) then
            -- A later blank write can fail even after successful setup.
            -- Reuse the verified pending representation for this label.
            state.pendingText=LOADING_TEXT
        else
            asyncErrors=asyncErrors+1; hide(plate); return true
        end
    end
    local job={plate=plate,unit=unit,title=title,revision=revision,source=source}
    pendingByPlate[plate],pendingByUnit[unit]=job,plate
    enqueue(job,isTarget(unit) and priorityQueue or normalQueue)
    pendingCount=pendingCount+1
    asyncQueued=asyncQueued+1
    asyncPeak=math.max(asyncPeak,pendingCount)
    if not WF.RequestTitleWork() then
        cancel(plate)
        return false
    end
    return true
end

local function render(plate, drawAllowed, unitHint)
    if not allowed(plate) then hide(plate); titleCache[plate]=nil; return end
    if type(plate.IsShown)=="function" and not plate:IsShown() then hide(plate); titleCache[plate]=nil; return end
    lastStats.accessible = lastStats.accessible + 1
    local unit = unitHint or WF.NameplateUnit(plate)
    if not token(unit) or retired[unit] then hide(plate); titleCache[plate]=nil; return end
    lastStats.tokens = lastStats.tokens + 1
    -- Targeted cast/update events need no title query while the title
    -- cannot be drawn. Full diagnostics still count discoverable titles.
    if unitHint and (not drawAllowed or isCasting(unit)) then hide(plate); return end
    local title = cachedTitle(plate,unit)
    local source=titleCache[plate]
    if not title then
        cancel(plate)
        -- Nil is ambiguous: unavailable, invalid, or genuinely no subtitle.
        -- User policy: show loading on each eligible owned plate in all
        -- these cases, without treating it as a valid or queued title.
        if not drawAllowed or not showLoading(plate,unit,source) then hide(plate) end
        return
    end
    lastStats.titles = lastStats.titles + 1
    if not unitHint and (not drawAllowed or isCasting(unit)) then hide(plate); return end
    local deferred=canDefer()
    local filtered,revision,status=filterResult(title,not deferred)
    if status=="miss" and deferred then
        if deferTitle(plate,unit,title,revision) then return end
        asyncFallback=asyncFallback+1
        filtered,revision,status=filterResult(title,true)
    end
    cancel(plate)
    if status~="ready" or not readable(filtered) then
        if not showLoading(plate,unit,source) then hide(plate) end
        return
    end
    local shown=drawResult(plate,unit,filtered,source)
    if shown==true then lastStats.shown = lastStats.shown + 1
    elseif shown~="loading" then hide(plate) end
end

function WF.RefreshTitleOverlays()
    if configuring then return 0 end
    configureDisplay()
    fullScans=fullScans+1
    lastStats = newStats()
    if not enabled() then hideAll(); lastStats.state="deaktiviert"; return 0 end
    -- Missing/removed CVar is not evidence that native names-only mode is active.
    -- Only a confirmed value of 1 blocks drawing; even then enumerate/read
    -- plates for meaningful diagnostics.
    local drawAllowed = getDrawAllowed(true)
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
                    renderExceptions=renderExceptions+1
                    hide(plate); lastStats.errors=lastStats.errors+1
                end
            end
        end
        for plate in pairs(pendingByPlate) do if not seen[plate] then hide(plate); titleCache[plate]=nil end end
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

-- CP-008/009: direct indexed unit dispatch, no pending event tables
-- or global sweep when the client reports no accessible plate.
local function updateUnit(unit, invalidate, refresh)
    if configuring or not enabled() or retired[unit] then return end
    configureDisplay()
    local plate,resolved=WF.ResolveNameplate(unit,refresh)
    local old=overlayByUnit[unit] or pendingByUnit[unit]
    if old and old~=plate then hide(old); titleCache[old]=nil end
    if not plate then
        if not resolved then
            -- A list-only client still needs a synchronous discovery pass.
            -- Invalidate the affected cached title even when it has no overlay.
            if invalidate then
                for candidate,cached in pairs(titleCache) do
                    if cached.unit==unit then titleCache[candidate]=nil end
                end
            end
            WF.RefreshTitleOverlays()
        end
        return
    end
    if invalidate then titleCache[plate]=nil end
    if not pcall(render,plate,getDrawAllowed(false),unit) then
        renderExceptions=renderExceptions+1
        hide(plate)
    end
end

local function configDisplay(arg)
    local key,value=arg:match("^(%S+)%s*(.-)$")
    if not key or key=="list" or key=="help" then
        WF.Echo("auto: "..(WortfilterDB.autoDisplay~=false and "on" or "off").."; /wf config auto on|off; /wf config apply")
        for _,option in ipairs(displayKeys) do
            local wanted=savedOption(option) or option[3] or "auto >=60"
            WF.Echo(option[1]..": Soll "..wanted.."; Ist "..(getCVar(option[2]) or "unbekannt")
                .." ("..(rangeResults[option[2]] or "nicht geprüft")..")")
        end
        return
    end
    if key=="auto" and (value=="on" or value=="off") then
        WortfilterDB.autoDisplay=value=="on"
        -- Deliberate apply or next login only, no implicit full scan.
        WF.Echo("Automatische Anzeige: "..value.."; /wf config apply oder nächster Login.")
        return
    end
    if key=="apply" and value=="" then
        if WortfilterDB.autoDisplay==false then WF.Echo("Auto ist aus. Einzelwerte direkt setzen oder auto on."); return end
        if not enabled() then WF.Echo("Titel/Filter zuerst einschalten."); return end
        local ok,locked=pcall(function() return type(InCombatLockdown)=="function" and InCombatLockdown() end)
        if not ok or locked then WF.Echo("Bitte außerhalb des Kampfes erneut ausführen."); return end
        displayConfigured=false
        WF.RefreshTitleOverlays()
        WF.Echo("Anzeigeoptionen geprüft. /wf config list zeigt Soll/Ist.")
        return
    end
    for _,option in ipairs(displayKeys) do
        if key==option[1] then
            local wanted=normalizeOption(option,value)
            if not wanted then WF.Echo("Ungültiger Wert: "..key..(option[3] and " on|off" or " 1..100")); return end
            local ok,locked=pcall(function() return type(InCombatLockdown)=="function" and InCombatLockdown() end)
            if not ok or locked then WF.Echo("Bitte außerhalb des Kampfes erneut ausführen; nichts gespeichert."); return end
            configuring=true
            local success,result,actual=pcall(writeOption,option[2],wanted)
            configuring=false
            if not success then result,actual="unreadable",nil end
            rangeResults[option[2]]=result
            -- Persist an accepted request (including client clamping).
            -- Refused, unsupported or inaccessible writes do not replace
            -- the prior saved request. Actual setting is always read back.
            if result=="accepted" or result=="unchanged" or result=="limited" then
                if type(WortfilterDB.displayOptions)~="table" then WortfilterDB.displayOptions={} end
                WortfilterDB.displayOptions[key]=wanted
                -- Explicit individual changes must not trigger unrelated
                -- automatic configuration in the same command.
                displayConfigured=true
                modeKnown=false
                if enabled() and result~="unchanged" then WF.RefreshTitleOverlays() end
            end
            WF.Echo(key..": Soll "..wanted.."; Ist "..(actual or "unbekannt").." ("..result..")")
            return
        end
    end
    WF.Echo("Unbekannte Anzeigeoption. /wf config list")
end

function WF.TitleCommand(arg)
    arg = (arg or ""):lower()
    if type(WortfilterDB) ~= "table" then return end
    if arg=="config" or arg:match("^config%s") then
        configDisplay(arg:match("^config%s*(.*)$") or "")
        return
    end
    if arg=="range" then
        -- Read-only diagnostic: no title scan or CVar writes.
        WF.Echo("Reichweite: Ziel mindestens "..RANGE_TARGET.." Yards; NPC/Allgemein: "
            ..(getCVar("nameplateMaxDistance") or "unbekannt").." ("..(rangeResults.nameplateMaxDistance or "nicht geprüft")..")"
            .."; Spieler: "..(getCVar("nameplatePlayerMaxDistance") or "unbekannt").." ("..(rangeResults.nameplatePlayerMaxDistance or "nicht geprüft")..")")
        return
    end
    if arg=="diag" then
        WF.Echo("Titel-Diagnose: Label-Fehler: "..labelFailures.."; letzte Phase: "..lastLabelFailure
            .."; Loading-Fallbacks: "..loadingRecoveries.."; Render-Ausnahmen: "..renderExceptions.."; Async-Fehler: "..asyncErrors
            .."; offen: "..pendingCount.."; eingereiht: "..asyncQueued.."; freigegeben: "..asyncPublished
            .."; fehlende Quellen: "..missingSources.."; Loading-Anzeigen: "..loadingDisplays)
        return
    end
    if arg == "on" or arg == "off" then
        WortfilterDB.titleOverlays = arg == "on"
        if arg == "on" then displayConfigured = false end
    elseif arg=="sync" or arg=="async" then
        WortfilterDB.asyncTitles=arg=="async"
        abortPending()
    elseif arg == "bars" then
        -- Optional explicit retry of the same supported display settings.
        WortfilterDB.titleOverlays = true
        displayConfigured = false
        if type(InCombatLockdown) == "function" and InCombatLockdown() then
            WF.Echo("Namensplaketten werden nach dem Kampf eingerichtet.")
            return
        end
    elseif arg ~= "" and arg ~= "status" then
        WF.Echo("/wf titles on | off | bars | status | sync | async | diag | range")
        return
    end
    WF.RefreshTitleOverlays()
    WF.Echo("Titel: " .. (enabled() and "an" or "aus")
        .. "; Nur-Namen-Modus: " .. (getCVar("nameplateShowOnlyNames") or "unbekannt")
        .. "; Plaketten: " .. lastStats.plates .. "; Titel gefunden: " .. lastStats.titles
        .. "; dargestellt: " .. lastStats.shown
        .. "; Berechnung: " .. (WortfilterDB.asyncTitles==false and "synchron" or "async"))
    WF.Echo("Status: " .. lastStats.state .. "; zugänglich: " .. lastStats.accessible
        .. "; Unit-Tokens: " .. lastStats.tokens .. "; Fehler: " .. lastStats.errors
        .. "; Gegner: " .. (getCVar("nameplateShowEnemies") or "unbekannt")
        .. "; Freunde: " .. (getCVar("nameplateShowFriends") or "unbekannt")
        .. "; immer: " .. (getCVar("nameplateShowAll") or "unbekannt")
        .. "; Tooltip-API: " .. (type(C_TooltipInfo) == "table" and type(C_TooltipInfo.GetUnit) == "function" and "ja" or "nein")
        .. "; Titelabfragen: " .. titleQueries .. "; Cachetreffer: " .. titleHits
        .. "; Vollscans: " .. fullScans .. "; CVar-Abfragen: " .. cvarReads
        .. "; Cast-Ausblendungen: " .. castHides .. "; irrelevante CVars: " .. unrelatedCVars
        .. "; Async offen: " .. pendingCount .. "; eingereiht: " .. asyncQueued
        .. "; freigegeben: " .. asyncPublished .. "; verworfen: " .. asyncCancelled
        .. "; Fehler/ungültig: " .. asyncErrors .. "; Sync-Fallback: " .. asyncFallback
        .. "; Peak: " .. asyncPeak .. "; Titel-Arbeitsschritte: " .. asyncSteps
        .. "; Ziel-Priorität: " .. asyncPriority .. "; Überlauf: " .. asyncOverflow)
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
        if configuring then return end
        if event=="PLAYER_ENTERING_WORLD" then
            hideAll()
            WF.ForgetNameplate()
            overlayByUnit=setmetatable({}, {__mode="v"})
            retired={}
            titleCache=setmetatable({}, {__mode="k"})
            modeKnown=false
            WF.RefreshTitleOverlays()
            return
        end
        if event=="NAME_PLATE_UNIT_REMOVED" then
            local ok,valid=pcall(token,unit)
            if not ok or not valid then return end
            retired[unit]=true
            local plate=WF.ForgetNameplate(unit)
            local old=overlayByUnit[unit] or pendingByUnit[unit]
            if old then hide(old); titleCache[old]=nil end
            if plate then hide(plate); titleCache[plate]=nil end
            return
        end
        if not enabled() then return end
        if event=="NAME_PLATE_UNIT_ADDED" then
            local ok,valid=pcall(token,unit)
            if not ok or not valid then return end
            retired[unit]=nil
            updateUnit(unit,true,true)
        elseif event=="UNIT_NAME_UPDATE" then
            local ok,valid=pcall(token,unit)
            if ok and valid then updateUnit(unit,true,false) end
        elseif event=="UNIT_SPELLCAST_START" or event=="UNIT_SPELLCAST_CHANNEL_START" then
            local ok,valid=pcall(token,unit)
            if ok and valid then
                -- Hide our own existing label synchronously, without any
                -- lookup, tooltip request, CVar read or rule evaluation.
                local plate=overlayByUnit[unit] or pendingByUnit[unit]
                if plate then hide(plate); castHides=castHides+1 end
            end
        elseif event:match("^UNIT_SPELLCAST_") then
            local ok,valid=pcall(token,unit)
            if ok and valid then updateUnit(unit,false,false) end
        elseif event=="CVAR_UPDATE" then
            -- Ignore unrelated, well-formed names. Unknown event arguments
            -- are conservatively handled by refreshing the real setting.
            local ok,unrelated=pcall(function()
                return readable(unit) and not unit:lower():match("^nameplate")
            end)
            if ok and unrelated then unrelatedCVars=unrelatedCVars+1; return end
            modeKnown=false
            WF.RefreshTitleOverlays()
        elseif event=="GUILD_ROSTER_UPDATE" then
            titleCache=setmetatable({}, {__mode="k"})
            WF.RefreshTitleOverlays()
        elseif event=="PLAYER_TARGET_CHANGED" then
            prioritizeTarget()
        else
            WF.RefreshTitleOverlays()
        end
    end)
end
