-- Wortfilter 0.7.29 | World of Warcraft: Forever (Interfaces 16001, 16002)
-- All substitutions are local display changes. No client files or server data are modified.
local addonName = ...
local WF = Wortfilter
local FONTSTRING_SCAN_LIMIT = 20000
local MAX_RULES = 100
local MAX_PATTERN_BYTES = 160
local MAX_REPLACEMENT_BYTES = 320
local rawTexts = setmetatable({}, { __mode = "k" })
local renderedTexts = setmetatable({}, { __mode = "k" })
local ignoredFontStrings = setmetatable({}, { __mode = "k" })
local appliedRevision = setmetatable({}, { __mode = "k" })
local ruleRevision = 0
local originalSetText
local internalWrite = false
local initialized = false
local compiledRules, numericFastPath, complexRules, prefixIndex, tokenPlan
local tokenCache,tokenCount,tokenBytes={},0,0
local TOKEN_MAX_ENTRIES,TOKEN_MAX_BYTES=128,16384
local resultCache, cacheEntries, cacheBytes = {}, 0, 0
local cacheHead, cacheTail
local cacheKeys,cacheValues,cacheSizes,cachePrev,cacheNext,cacheFree={},{},{},{},{},{}
local cacheSlots=0
local CACHE_MAX_ENTRIES, CACHE_MAX_BYTES = 2048, 524288
-- Key-only admission history, not a result cache. Two bounded generations
-- avoid deleting individual keys under high-cardinality streaming input.
local admissionRecent,admissionPrevious={},{}
local admissionCount,admissionBytes=0,0
local admissionPreviousCount,admissionPreviousBytes=0,0
local ADMISSION_MAX_ENTRIES,ADMISSION_MAX_BYTES=128,8192
local performance = {hits=0, misses=0, patternCalls=0, evictions=0, fastSkips=0, scans=0, slices=0, objects=0, maxSliceMs=0, showEvents=0, reconciliations=0, overflow=0, immediate=0, maxImmediateMs=0, unchanged=0, duplicateRoots=0, visibilityHooks=0, plateLookups=0, plateHits=0, backgroundCombatSlices=0, backgroundWork=0, backgroundMaxWork=0, backgroundJobsCreated=0, backgroundPromoted=0, backgroundPeak=0, backgroundOverBudget=0, backgroundCancelled=0, backgroundErrors=0, guardSkips=0, patternErrors=0, foldedSkips=0, prefixRuns=0, prefixCandidates=0, tokenHits=0, tokenMisses=0, tokenRuns=0, tokenResets=0, admissionSkipped=0, admissionPromoted=0, admissionRotations=0, cacheInserts=0, immediateErrors=0, lastScanFailure="none", maxImmediateObjects=0, maxImmediateRoots=0, maxImmediateOrigin="none", directShownFonts=0, enumerationErrors=0, invalidChildren=0, visibilityHookErrors=0, visibilityUnreadable=0, maxImmediateRootName="none"}
local function invalidateRules()
    ruleRevision=ruleRevision+1
    compiledRules, numericFastPath, complexRules, prefixIndex, tokenPlan = nil, false, nil, nil, false
    tokenCache,tokenCount,tokenBytes={},0,0
    resultCache, cacheEntries, cacheBytes = {}, 0, 0
    cacheHead, cacheTail = nil, nil
    cacheKeys,cacheValues,cacheSizes,cachePrev,cacheNext,cacheFree={},{},{},{},{},{}
    cacheSlots=0
    admissionRecent,admissionPrevious={},{}
    admissionCount,admissionBytes=0,0
    admissionPreviousCount,admissionPreviousBytes=0,0
end

-- PERF-07 / CP-002: O(1) LRU operations. Keep useful hot entries when
-- new texts arrive; evict only as much as the entry/payload budget requires.
-- CP-016: compact slot arrays; no table allocation per cache miss.
local function unlinkCache(slot)
    local prev,nextSlot=cachePrev[slot],cacheNext[slot]
    if prev then cacheNext[prev]=nextSlot else cacheHead=nextSlot end
    if nextSlot then cachePrev[nextSlot]=prev else cacheTail=prev end
    cachePrev[slot],cacheNext[slot]=nil,nil
end
local function linkHead(slot)
    cacheNext[slot]=cacheHead
    if cacheHead then cachePrev[cacheHead]=slot else cacheTail=slot end
    cacheHead=slot
end
local function touchCache(slot)
    if slot==cacheHead then return end
    unlinkCache(slot)
    linkHead(slot)
end
local function rememberResult(input,output)
    local bytes=#input+#output
    if bytes>4096 then return end
    performance.cacheInserts=performance.cacheInserts+1
    local slot
    while cacheTail and (cacheEntries>=CACHE_MAX_ENTRIES or cacheBytes+bytes>CACHE_MAX_BYTES) do
        local evicted=cacheTail
        unlinkCache(evicted)
        resultCache[cacheKeys[evicted]]=nil
        cacheEntries,cacheBytes=cacheEntries-1,cacheBytes-cacheSizes[evicted]
        if slot then
            cacheKeys[evicted],cacheValues[evicted],cacheSizes[evicted]=nil,nil,nil
            cacheFree[#cacheFree+1]=evicted
        else
            slot=evicted -- overwritten directly below; no free-list round trip
        end
        performance.evictions=performance.evictions+1
    end
    if not slot then
        slot=cacheFree[#cacheFree]
        if slot then cacheFree[#cacheFree]=nil
        else cacheSlots=cacheSlots+1; slot=cacheSlots end
    end
    cacheKeys[slot],cacheValues[slot],cacheSizes[slot]=input,output,bytes
    linkHead(slot)
    resultCache[input]=slot
    cacheEntries,cacheBytes=cacheEntries+1,cacheBytes+bytes
end

local function safeString(value)
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if not ok or secret then return false end
    end
    return type(value) == "string"
end

-- Respect forbidden regions and protected frame ancestry in combat.
-- Never request forbidden nameplates or modify secure attributes.
-- Reuse the protected-call body; do not cache live security state.
local function checkAccess(object)
    local locked = type(InCombatLockdown) == "function" and InCombatLockdown()
    local node = object
    for _ = 1, 32 do
        if node == nil then return true end
        if type(issecretvalue) == "function" and issecretvalue(node) then return false end
        if type(node) ~= "table" and type(node) ~= "userdata" then return false end
        if type(node.IsForbidden) == "function" and node:IsForbidden() then return false end
        if locked and type(node.IsProtected) == "function" and node:IsProtected() then return false end
        if type(node.GetParent) ~= "function" then return true end
        node = node:GetParent()
    end
    return node == nil
end
local function accessible(object)
    local ok, allowed = pcall(checkAccess,object)
    return ok and allowed == true
end

-- CP-008: shared, weak bidirectional index of accessible client plates.
-- A successful lookup returning nil is not a request to enumerate the world.
-- Lifecycle events invalidate mappings; fresh access and token checks are
-- still required before reusing a frame. Never request forbidden plates.
local plateByUnit=setmetatable({}, {__mode="v"})
local unitByPlate=setmetatable({}, {__mode="k"})
local function nameplateToken(value)
    if not safeString(value) then return false end
    if type(canaccessvalue)=="function" then
        local ok,allowed=pcall(canaccessvalue,value)
        if not ok or not allowed then return false end
    end
    return value:match("^nameplate%d+$")~=nil
end

local function nativePlateUnit(plate)
    local ok,unit=pcall(function()
        if nameplateToken(plate.unitToken) then return plate.unitToken end
        if type(plate.GetUnit)=="function" then
            local value=plate:GetUnit()
            if nameplateToken(value) then return value end
        end
        if nameplateToken(plate.namePlateUnitToken) then return plate.namePlateUnitToken end
        local frame=plate.UnitFrame
        if frame and accessible(frame) and nameplateToken(frame.unit) then return frame.unit end
    end)
    if ok then return unit end
end

local function bindPlate(unit,plate)
    local old=plateByUnit[unit]
    if old and old~=plate and unitByPlate[old]==unit then unitByPlate[old]=nil end
    local oldUnit=unitByPlate[plate]
    if oldUnit and oldUnit~=unit and plateByUnit[oldUnit]==plate then plateByUnit[oldUnit]=nil end
    plateByUnit[unit],unitByPlate[plate]=plate,unit
end

function WF.ForgetNameplate(unit)
    if unit==nil then
        plateByUnit=setmetatable({}, {__mode="v"})
        unitByPlate=setmetatable({}, {__mode="k"})
        return
    end
    if not nameplateToken(unit) then return end
    local plate=plateByUnit[unit]
    plateByUnit[unit]=nil
    if plate and unitByPlate[plate]==unit then unitByPlate[plate]=nil end
    return plate
end

function WF.NameplateUnit(plate)
    if not plate or not accessible(plate) then return end
    local unit=nativePlateUnit(plate) or unitByPlate[plate]
    if nameplateToken(unit) then bindPlate(unit,plate); return unit end
end

function WF.ResolveNameplate(unit,refresh)
    if not nameplateToken(unit) then return nil,true end
    local cached=plateByUnit[unit]
    if not refresh and cached and accessible(cached) then
        local observed=nativePlateUnit(cached)
        if not observed or observed==unit then
            performance.plateHits=performance.plateHits+1
            return cached,true
        end
    end
    WF.ForgetNameplate(unit)
    if type(C_NamePlate)~="table" or type(C_NamePlate.GetNamePlateForUnit)~="function" then return nil,false end
    performance.plateLookups=performance.plateLookups+1
    local ok,plate=pcall(C_NamePlate.GetNamePlateForUnit,unit)
    if not ok then return nil,false end
    if plate and accessible(plate) then
        bindPlate(unit,plate)
        return plate,true
    end
    return nil,true
end

local function forgetText(region)
    rawTexts[region] = nil
    renderedTexts[region] = nil
    appliedRevision[region] = nil
end

local function echo(message)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("|cff68d9ffWortfilter:|r " .. tostring(message))
    elseif print then
        print("Wortfilter: " .. tostring(message))
    end
end
WF.Echo = echo

local function duplicateRules(source)
    local copy = {}
    for i = 1, #source do
        local r = source[i]
        if type(r) == "table" and safeString(r.pattern) and safeString(r.replacement) then
            copy[#copy + 1] = {
                pattern = r.pattern,
                replacement = r.replacement,
                usePattern = r.usePattern ~= false,
                enabled = r.enabled ~= false,
            }
        end
    end
    return copy
end
WF.CopyRules = duplicateRules

function WF.GetRules()
    return (type(WortfilterDB) == "table" and WortfilterDB.rules) or WF.DEFAULT_RULES
end

function WF.IsEnabled()
    return type(WortfilterDB) ~= "table" or WortfilterDB.enabled ~= false
end

local function escapedLiteral(pattern)
    return (pattern:gsub("(%W)", "%%%1"))
end

function WF.ValidateRule(rule)
    if type(rule) ~= "table" or not safeString(rule.pattern) or not safeString(rule.replacement) then
        return false, "Suchmuster und Ersetzung müssen Texte sein."
    end
    if rule.pattern == "" then return false, "Das Suchmuster darf nicht leer sein." end
    if #rule.pattern > MAX_PATTERN_BYTES or #rule.replacement > MAX_REPLACEMENT_BYTES then
        return false, "Suchmuster oder Ersetzung ist zu lang."
    end
    if rule.usePattern ~= false then
        local ok, errorText = pcall(string.find, "", rule.pattern)
        if not ok then return false, "Ungültiges Lua-Muster: " .. tostring(errorText) end
        -- Reject patterns capable of matching the empty string; these can rewrite all text.
        local okEmpty, start, finish = pcall(string.find, "", rule.pattern)
        if okEmpty and start ~= nil and finish < start then
            return false, "Das Lua-Muster darf keine leere Zeichenfolge treffen."
        end
    end
    -- Lua gsub interprets % escapes in replacement strings in both modes.
    for escape in rule.replacement:gmatch("%%(.)") do
        if escape ~= "%" and not escape:match("^[0-9]$") then
            return false, "In Ersetzungen sind nur %%0 bis %%9 und %%%% erlaubt."
        end
    end
    if rule.replacement:sub(-1) == "%" and not rule.replacement:sub(-2):match("%%%%$") then
        return false, "Ein einzelnes %% am Ende ist ungültig."
    end
    return true
end

-- PERF-05 / CP-003: prove that every active rule needs an ASCII letter.
-- Unknown Lua patterns are NEVER assumed irrelevant. A literal requires
-- every byte; a simple initial letter or two-letter class is mandatory
-- unless it has an optional/repeating quantifier. This proof is deliberately
-- conservative and does not change the sequential substitution semantics.
local function requiresAsciiLetter(rule)
    local pattern=rule.pattern
    if rule.usePattern==false then return pattern:find("[A-Za-z]")~=nil end
    local last
    if pattern:match("^[A-Za-z]") then last=1
    elseif pattern:match("^%[[A-Za-z][A-Za-z]%]") then last=4
    else return false end
    local suffix=pattern:sub(last+1,last+1)
    return suffix~="?" and suffix~="*" and suffix~="-" and suffix~="+"
end
-- CP-004: advisory classification, never reject existing saved rules.
-- Only a deliberately narrow grammar is used for a mandatory-byte proof:
-- ASCII letters with optional Lua quantifiers and optional end anchors.
-- Classes, captures, escapes and other syntax remain on the full engine.
local function patternProfile(rule)
    if rule.usePattern==false then return false,rule.pattern end
    local pattern=rule.pattern
    -- Detect a second repeat without allocating a substituted string.
    -- The diagnostic is advisory, so its intentionally broad classification
    -- (including escaped/class characters) remains exactly as before.
    local first=pattern:find("[*+%-]")
    local risk=(first~=nil and pattern:find("[*+%-]",first+1)~=nil)
        or pattern:find("%%b")~=nil or pattern:find("%%[1-9]")~=nil
    if not risk then return false,nil end
    local body=pattern
    if body:sub(1,1)=="^" then body=body:sub(2) end
    if body:sub(-1)=="$" then body=body:sub(1,-2) end
    if body=="" or body:find("[^A-Za-z?*+%-]") then return true,nil end
    local i,required=1,nil
    while i<=#body do
        local ch=body:sub(i,i)
        if not ch:match("^[A-Za-z]$") then return true,nil end
        local suffix=body:sub(i+1,i+1)
        if suffix=="+" then required=ch; i=i+2
        elseif suffix=="*" or suffix=="-" or suffix=="?" then i=i+2
        else required=ch; i=i+1 end
    end
    return true,required
end

-- Exact known pattern -> a necessary ASCII substring after lowercasing.
-- No inference from user replacement, rule identity or mutable defaults.
-- Non-ASCII German variants use only their mandatory ASCII "tt" suffix.
-- Disable this optional optimization if the Lua locale does not fold ASCII
-- predictably. The original gsub always decides actual match and replacement.
local foldedGuards={
    ["[Gg]([Oo][Tt][Tt])"]="gott",
    ["[Gg](ö[Tt][Tt])"]="tt", ["[Gg](Ö[Tt][Tt])"]="tt",
    ["[Hh]eilig"]="heilig", ["[Ss]egen"]="segen", ["[Gg]ebet"]="gebet",
    ["[Uu][Nn][Tt][Oo][Tt]"]="untot", ["[Ss][Ee][Ee][Ll]"]="seel",
    ["[Gg]([Oo][Dd])"]="god", ["[Dd]([Ii][Vv][Ii][Nn])"]="divin",
    ["[Dd]([Ee][Ii][Tt])"]="deit", ["[Hh][Oo][Ll][Yy]"]="holy",
    ["[Hh][Oo][Ll][Ii][Nn][Ee][Ss][Ss]"]="holiness",
    ["[Ss][Aa][Cc][Rr][Ee][Dd]"]="sacred", ["[Bb][Ll][Ee][Ss][Ss]"]="bless",
    ["[Pp][Rr][Aa][Yy]"]="pray", ["[Uu][Nn][Dd][Ee][Aa][Dd]"]="undead",
    ["[Ss][Oo][Uu][Ll]"]="soul",
}
-- CP-016: token partition is enabled only for these exact standard
-- pattern/replacement pairs (not mutable DEFAULT_RULES). Their matches
-- consume letters or the UTF-8 umlaut bytes, never ASCII separators.
-- On ASCII input, original non-letter bytes cannot be consumed by any
-- rule. Replacements cannot change that boundary; sequence/order/duplicate
-- behavior within each word is still computed by the original engine.
local tokenReplacements={
    ["[Gg]([Oo][Tt][Tt])"]="%1",
    ["[Gg](ö[Tt][Tt])"]="%1", ["[Gg](Ö[Tt][Tt])"]="%1",
    ["[Hh]eilig"]="Teilig", ["[Ss]egen"]="Wegen", ["[Gg]ebet"]="Debet",
    ["[Uu][Nn][Tt][Oo][Tt]"]="Untüt", ["[Ss][Ee][Ee][Ll]"]="Meel",
    ["[Gg]([Oo][Dd])"]="%1", ["[Dd]([Ii][Vv][Ii][Nn])"]="%1",
    ["[Dd]([Ee][Ii][Tt])"]="%1", ["[Hh][Oo][Ll][Yy]"]="Toly",
    ["[Hh][Oo][Ll][Ii][Nn][Ee][Ss][Ss]"]="Toliness",
    ["[Ss][Aa][Cc][Rr][Ee][Dd]"]="Tacred", ["[Bb][Ll][Ee][Ss][Ss]"]="Wless",
    ["[Pp][Rr][Aa][Yy]"]="Dray", ["[Uu][Nn][Dd][Ee][Aa][Dd]"]="Undeed",
    ["[Ss][Oo][Uu][Ll]"]="Moul",
}
local function compileRules()
    compiledRules={}
    local asciiFold=string.lower("ABCDEFGHIJKLMNOPQRSTUVWXYZ")=="abcdefghijklmnopqrstuvwxyz"
    prefixIndex=asciiFold and {} or nil
    tokenPlan=asciiFold
    complexRules={}
    numericFastPath=true
    for index,rule in ipairs(WF.GetRules()) do
        if rule.enabled~=false and safeString(rule.pattern) and rule.pattern~="" and safeString(rule.replacement) then
            local risk,guard=patternProfile(rule)
            if risk then complexRules[#complexRules+1]=index end
            compiledRules[#compiledRules+1]={
                pattern=rule.usePattern==false and escapedLiteral(rule.pattern) or rule.pattern,
                replacement=rule.replacement,
                guard=guard,
                folded=asciiFold and rule.usePattern~=false and foldedGuards[rule.pattern] or nil,
            }
            local entry=compiledRules[#compiledRules]
            if not entry.folded or tokenReplacements[rule.pattern]~=rule.replacement then
                tokenPlan=false
            end
            if prefixIndex then
                if not entry.folded then
                    -- Mixed/custom plans retain the general sequential engine.
                    prefixIndex=nil
                elseif entry.folded~="tt" then
                    local prefix=entry.folded:sub(1,2)
                    local candidates=prefixIndex[prefix]
                    if not candidates then candidates={}; prefixIndex[prefix]=candidates end
                    candidates[#candidates+1]=#compiledRules
                end
                -- The two umlaut patterns cannot match an ASCII-only input.
            end
            if not requiresAsciiLetter(rule) then numericFastPath=false end
        end
    end
end

-- CP-016: on ASCII text with a fully recognized plan, find the earliest
-- potentially matching rule by two-byte prefix, rather than iterating the
-- entire rule list. Prefixes and guards come only from the fixed map above.
-- Check overlapping prefixes (advance one byte). After every substitution
-- restart discovery at the NEXT rule, never the beginning of the plan.
-- If any output contains non-ASCII bytes, resume the general engine at
-- precisely that next rule. Custom replacements, ordering and duplicates
-- retain normal gsub semantics; unknown patterns disable this path.
local function nextAsciiCandidate(text,from)
    local folded=string.lower(text)
    local pos,best=1,nil
    while true do
        local start=folded:find("[ghsudbp][a-z]",pos)
        if not start then break end
        local candidates=prefixIndex[folded:sub(start,start+1)]
        if candidates then
            for _,index in ipairs(candidates) do
                if index>=from and (not best or index<best) then
                    local guard=compiledRules[index].folded
                    if folded:sub(start,start+#guard-1)==guard then best=index end
                end
            end
            if best==from then return best end
        end
        pos=start+1
    end
    return best
end

local function applyRule(text,rule)
    performance.patternCalls=performance.patternCalls+1
    local ok,replaced=pcall(string.gsub,text,rule.pattern,rule.replacement)
    if ok then return replaced end
    performance.patternErrors=performance.patternErrors+1
    return text
end

local function translateSequential(text)
    local from=1
    if prefixIndex and not text:find("[\128-\255]") then
        performance.prefixRuns=performance.prefixRuns+1
        while from<=#compiledRules do
            local index=nextAsciiCandidate(text,from)
            if not index then
                performance.foldedSkips=performance.foldedSkips+#compiledRules-from+1
                from=#compiledRules+1
                break
            end
            performance.foldedSkips=performance.foldedSkips+index-from
            performance.prefixCandidates=performance.prefixCandidates+1
            text=applyRule(text,compiledRules[index])
            from=index+1
            if text:find("[\128-\255]") then break end
        end
    end
    local foldedText,foldedSource
    for index=from,#compiledRules do
        local rule=compiledRules[index]
        -- Evaluate against the current intermediate output, never the
        -- original input: an earlier rule may introduce this required text.
        local skip=false
        if rule.folded then
            if foldedSource~=text then foldedText=string.lower(text); foldedSource=text end
            if not foldedText:find(rule.folded,1,true) then
                performance.foldedSkips=performance.foldedSkips+1
                skip=true
            end
        end
        if not skip and rule.guard and not text:find(rule.guard,1,true) then
            performance.guardSkips=performance.guardSkips+1
            skip=true
        end
        if not skip then text=applyRule(text,rule) end
    end
    return text
end

local function translateWord(word)
    local cached=tokenCache[word]
    if cached~=nil then
        performance.tokenHits=performance.tokenHits+1
        return cached
    end
    performance.tokenMisses=performance.tokenMisses+1
    local errors=performance.patternErrors
    local output=translateSequential(word)
    if performance.patternErrors~=errors then return output end
    local bytes=#word+#output
    -- Long unique words cannot consume this independent bounded cache.
    if bytes<=256 then
        if tokenCount>=TOKEN_MAX_ENTRIES or tokenBytes+bytes>TOKEN_MAX_BYTES then
            tokenCache,tokenCount,tokenBytes={},0,0
            performance.tokenResets=performance.tokenResets+1
        end
        tokenCache[word]=output
        tokenCount,tokenBytes=tokenCount+1,tokenBytes+bytes
    end
    return output
end

local function translateTokens(text)
    performance.tokenRuns=performance.tokenRuns+1
    -- Native gsub traverses immutable ASCII word boundaries once.
    -- This callback performs the full sequential translation of each word.
    -- It is not a rule substitution; global gsub benchmarks count it.
    if not text:find("[^A-Za-z]") then return translateWord(text) end
    return (string.gsub(text,"[A-Za-z]+",translateWord))
end

-- CP-016: protect an already full result cache from one-off, cheaply
-- recomputable ASCII texts. Expensive/custom rules, non-ASCII inputs and
-- long keys retain the original LRU admission policy. Only keys are kept
-- in history; a second encounter is translated before normal admission.
-- Cache contents are never used as evidence for filter relevance.
local function admitCheapResult(input,output)
    if #input>256 or (#input+#output)>4096 then return true end
    if cacheEntries<CACHE_MAX_ENTRIES and cacheBytes+#input+#output<=CACHE_MAX_BYTES then
        return true
    end
    if admissionRecent[input] or admissionPrevious[input] then
        performance.admissionPromoted=performance.admissionPromoted+1
        return true
    end
    if admissionCount>=ADMISSION_MAX_ENTRIES or admissionBytes+#input>ADMISSION_MAX_BYTES then
        admissionPrevious,admissionRecent=admissionRecent,{}
        admissionPreviousCount,admissionPreviousBytes=admissionCount,admissionBytes
        admissionCount,admissionBytes=0,0
        performance.admissionRotations=performance.admissionRotations+1
    end
    admissionRecent[input]=true
    admissionCount,admissionBytes=admissionCount+1,admissionBytes+#input
    performance.admissionSkipped=performance.admissionSkipped+1
    return false
end

-- Returns the translated output; rules are applied sequentially in list order.
function WF.Replace(text, ignoreMasterSwitch)
    if not safeString(text) or (not ignoreMasterSwitch and not WF.IsEnabled()) then return text end
    if not compiledRules then compileRules() end
    local cached=resultCache[text]
    if cached then
        performance.hits=performance.hits+1
        touchCache(cached)
        return cacheValues[cached]
    end
    -- Restrict the fast path to plain numeric/punctuation strings. In
    -- particular, do not bypass rich text, non-ASCII text or custom rules
    -- that might match digits, spaces, anchors, wildcards or empty positions.
    if numericFastPath and not text:find("[^0-9%s%.,:%+%-%/%%]") then
        performance.fastSkips=performance.fastSkips+1
        return text
    end
    performance.misses=performance.misses+1
    local input=text
    local errors=performance.patternErrors
    if tokenPlan and not text:find("[\128-\255]") then
        text=translateTokens(text)
        if performance.patternErrors==errors and admitCheapResult(input,text) then rememberResult(input,text) end
    else
        text=translateSequential(text)
        if performance.patternErrors==errors then rememberResult(input,text) end
    end
    return text
end

-- Owned-display gate: distinguish a cache miss from failed computation.
-- A failed rule evaluation must not create a reusable "validated" result.
-- Existing synchronous external surfaces retain WF.Replace semantics.
function WF.TitleFilterResult(text,calculate)
    if not safeString(text) or not WF.IsEnabled() then return nil,ruleRevision,"error" end
    if not calculate then
        local slot=resultCache[text]
        if slot then
            performance.hits=performance.hits+1
            touchCache(slot)
            return cacheValues[slot],ruleRevision,"ready"
        end
        return nil,ruleRevision,"miss"
    end
    local errors,revision=performance.patternErrors,ruleRevision
    local ok,result=pcall(WF.Replace,text)
    if not ok or not safeString(result) or performance.patternErrors~=errors
        or ruleRevision~=revision or not WF.IsEnabled() then
        return nil,ruleRevision,"error"
    end
    return result,revision,"ready"
end

function WF.IgnoreFontString(fontString)
    if fontString then ignoredFontStrings[fontString] = true end
end

-- CP-006: reuse a region's own successful result, independently of LRU
-- eviction. An actual native write can change the value at any time.
local function applyText(fontString, original, current)
    local translated
    if appliedRevision[fontString]==ruleRevision and rawTexts[fontString]==original then
        translated=renderedTexts[fontString]
        if translated~=nil then performance.unchanged=performance.unchanged+1 end
    end
    if translated==nil then translated=WF.Replace(original) end
    rawTexts[fontString]=original
    -- Do not mark an unsuccessful or disallowed write as filtered.
    renderedTexts[fontString],appliedRevision[fontString]=current,nil
    if translated==current then
        renderedTexts[fontString],appliedRevision[fontString]=translated,ruleRevision
        return
    end
    if not originalSetText or not accessible(fontString) then return end
    internalWrite=true
    local ok=pcall(originalSetText,fontString,translated)
    internalWrite=false
    if ok then renderedTexts[fontString],appliedRevision[fontString]=translated,ruleRevision end
end

local function catchSetText(fontString, original)
    if internalWrite or ignoredFontStrings[fontString] then return end
    if not safeString(original) then forgetText(fontString); return end
    if not WF.IsEnabled() then
        rawTexts[fontString],renderedTexts[fontString]=original,original
        appliedRevision[fontString]=ruleRevision
        return
    end
    applyText(fontString,original,original)
end

local function inspectFontString(fontString, checked)
    if ignoredFontStrings[fontString] or (not checked and not accessible(fontString)) then return end
    local ok,current=pcall(fontString.GetText,fontString)
    if not ok or not safeString(current) then forgetText(fontString); return end
    local previous=rawTexts[fontString]
    if appliedRevision[fontString]==ruleRevision and current==renderedTexts[fontString] then
        performance.unchanged=performance.unchanged+1
        return
    end
    if previous==nil or (current~=previous and current~=renderedTexts[fontString]) then previous=current end
    applyText(fontString,previous,current)
end

-- Visible-only traversal is used automatically. Explicit manual scans can
-- still inspect hidden regions. Each queued work item is a frame or region.
-- Reuse the protected-call body; do not cache live security state.
local function checkVisibility(object)
    if type(object.IsVisible) ~= "function" then return true end
    local result=object:IsVisible()
    -- Secret boolean comparison can itself throw. Validate and compare
    -- inside the protected call; return only our own ordinary boolean/nil.
    if type(issecretvalue)=="function" and issecretvalue(result) then return nil end
    if type(canaccessvalue)=="function" and not canaccessvalue(result) then return nil end
    return result==true
end
local function visible(object)
    local ok, result = pcall(checkVisibility,object)
    if not ok or result==nil then
        performance.visibilityUnreadable=performance.visibilityUnreadable+1
        return false
    end
    return result
end

-- Show/SetShown post-hooks discover previously hidden windows and regions,
-- including those not listed in the named Blizzard frame groups. One hook
-- per shared method table; never modify a protected frame's script/attributes.
local visibilityMethods=setmetatable({}, {__mode="k"})
local visibilitySeen=setmetatable({}, {__mode="k"})
local visibilityScript=setmetatable({}, {__mode="k"})
local visibilityExtras=setmetatable({}, {__mode="k"})
local filterShownFont
local function onShown(shown)
    if not WF.IsEnabled() or ignoredFontStrings[shown] or not visible(shown) then return end
    performance.showEvents=performance.showEvents+1
    local extras=visibilityExtras[shown]
    -- A positively classified FontString is a leaf. Keep the final
    -- post-hook check, but skip allocating a traversal job for this leaf.
    if not extras and visibilitySeen[shown]=="FontString" then
        filterShownFont(shown)
        return
    end
    local roots={shown}
    if extras then pcall(extras,shown,roots) end
    WF.FilterVisibleRootsNow(roots,"show")
end
local function onSetShown(shown,isShown)
    if type(issecretvalue)=="function" then
        local readable,secret=pcall(issecretvalue,isShown)
        if not readable or secret then return end
    end
    if isShown==true then onShown(shown) end
end

-- CP-005: one OnShow handler per frame across all modules. Shared
-- Show/SetShown posthooks remain a final check because native/third-party
-- code can write after OnShow but before returning to the caller.
local function registerVisibilityHooks(object, checked, retry)
    if type(hooksecurefunc)~="function" then return end
    if not checked and not accessible(object) then return end
    if not visibilityScript[object] and type(object.HookScript)=="function" then
        local ok,installed=pcall(function()
            if type(object.HasScript)=="function" and not object:HasScript("OnShow") then return false end
            object:HookScript("OnShow",onShown)
            return true
        end)
        if ok and installed then
            visibilityScript[object]=true
            performance.visibilityHooks=performance.visibilityHooks+1
        end
    end
    if visibilitySeen[object] and not retry then return end
    visibilitySeen[object]=visibilitySeen[object] or true
    local ok,methods=pcall(function()
        local meta=getmetatable(object)
        if type(meta)=="table" and type(meta.__index)=="table" then return meta.__index end
    end)
    if not ok or not methods then return end
    local installed=visibilityMethods[methods]
    -- Retry only on explicit registration (e.g. ADDON_LOADED), not on
    -- every scan of thousands of objects sharing an unavailable method.
    if installed and not retry then return end
    if not installed then installed={}; visibilityMethods[methods]=installed end
    if not installed.show and type(methods.Show)=="function" then
        installed.show=pcall(hooksecurefunc,methods,"Show",onShown)
        if not installed.show then performance.visibilityHookErrors=performance.visibilityHookErrors+1 end
    end
    if not installed.setShown and type(methods.SetShown)=="function" then
        installed.setShown=pcall(hooksecurefunc,methods,"SetShown",onSetShown)
        if not installed.setShown then performance.visibilityHookErrors=performance.visibilityHookErrors+1 end
    end
end

function WF.RegisterVisibilityRoot(object, extras)
    if not object or not accessible(object) then return end
    if type(extras)=="function" then visibilityExtras[object]=extras end
    registerVisibilityHooks(object,true,true)
end

local function newScan(root, visibleOnly)
    return {root=root, stack={root}, seen={}, processed=0, visibleOnly=visibleOnly}
end

local function appendChildren(stack,...)
    local secretCheck=type(issecretvalue)=="function" and issecretvalue or nil
    for i=1,select("#",...) do
        local child=select(i,...)
        local kind=type(child)
        if kind=="table" or kind=="userdata" then
            -- Do not use an opaque child as a table key later. The full
            -- current access/ancestry check still runs when it is visited.
            if not secretCheck or not secretCheck(child) then
                stack[#stack+1]=child
            else performance.invalidChildren=performance.invalidChildren+1 end
        elseif kind~="nil" then
            performance.invalidChildren=performance.invalidChildren+1
        end
    end
end
local function enumerateChildren(stack,object,key)
    local method=object[key]
    if type(method)=="function" then appendChildren(stack,method(object)) end
end
local function enumerateRegions(stack,object)
    -- Separate protected operations: a failing property getter or API
    -- must not drop the other enumeration or the rest of the scan.
    if not pcall(enumerateChildren,stack,object,"GetChildren") then
        performance.enumerationErrors=performance.enumerationErrors+1
    end
    if not pcall(enumerateChildren,stack,object,"GetRegions") then
        performance.enumerationErrors=performance.enumerationErrors+1
    end
end

-- Cache only readable, confirmed stable object types, never access.
local function classifyObject(object)
    if type(object.GetObjectType) ~= "function" then return nil end
    local kind=object:GetObjectType()
    if not safeString(kind) or kind=="" then return nil end
    return kind=="FontString" and "FontString" or "Other"
end

local function scanStep(job)
    -- Only explicit synchronous scans retain the total-object safety cap.
    -- Deferred scans have a per-slice budget and finish the whole reachable
    -- visible tree rather than dropping the tail at 20,000 objects.
    if #job.stack == 0 or (not job.visibleOnly and job.processed >= FONTSTRING_SCAN_LIMIT) then return false end
    local frame = job.stack[#job.stack]
    job.stack[#job.stack] = nil
    if job.seen[frame] then
        performance.duplicateRoots=performance.duplicateRoots+1
        return #job.stack>0 and (job.visibleOnly or job.processed<FONTSTRING_SCAN_LIMIT)
    end
    job.seen[frame]=true
    job.processed=job.processed+1
    performance.objects=performance.objects+1
    if accessible(frame) then
        registerVisibilityHooks(frame,true)
        if job.visibleOnly and not visible(frame) then
            return #job.stack>0
        end
        -- CP-036: confirmed types use the existing weak object registry.
        -- Even known containers are enumerated again for new children.
        local kind=visibilitySeen[frame]
        if kind~="FontString" and kind~="Other" then
            local ok,classified=pcall(classifyObject,frame)
            if ok and classified then
                kind=classified
                visibilitySeen[frame]=kind
            end
        end
        if kind=="FontString" then
            pcall(inspectFontString,frame,true)
        else
            enumerateRegions(job.stack,frame)
        end
    end
    return #job.stack > 0 and (job.visibleOnly or job.processed < FONTSTRING_SCAN_LIMIT)
end

function WF.ScanFrame(root)
    if not originalSetText or not root then return 0 end
    if not accessible(root) then return 0 end
    performance.scans=performance.scans+1
    local job=newScan(root,false)
    while scanStep(job) do end
    return job.processed
end

local immediateRoots=setmetatable({}, {__mode="k"})
-- CP-007: multiple explicit roots share one visited set, including detached
-- name/subtitle regions and overlapping trees. Only this call is deduplicated.
-- Failure-only classification: do not log raw client text or store objects.
local function scanFailureKind(err)
    local ok,kind=pcall(function()
        if not safeString(err) then return "unreadable" end
        if type(canaccessvalue)=="function" and not canaccessvalue(err) then return "unreadable" end
        local lower=string.lower(err)
        if lower:find("secret",1,true) then return "secret" end
        if lower:find("forbidden",1,true) or lower:find("protected",1,true) or lower:find("access",1,true) then return "access" end
        if lower:find("nil",1,true) then return "nil" end
        return "other"
    end)
    return ok and kind or "unreadable"
end

-- Clock failures must not leave the reentrancy guard pinned. Keep timing
-- outside the protected traversal, and only update metadata at a new peak.
local function immediateClock()
    if type(debugprofilestop)=="function" then
        local ok,value=pcall(debugprofilestop)
        if ok and type(value)=="number" then
            if type(issecretvalue)=="function" then
                local readable,secret=pcall(issecretvalue,value)
                if not readable or secret then return end
            end
            return value
        end
    end
end
-- Local diagnostic only, evaluated at a new peak, never on every visit.
-- No stored object reference, arbitrary text, unit name or raw error.
local function peakRootName(root)
    if not root then return "unavailable" end
    if type(root.GetName)~="function" then return "anonymous" end
    if not accessible(root) then return "unavailable" end
    local name=root:GetName()
    if not safeString(name) then return "anonymous" end
    if type(canaccessvalue)=="function" and not canaccessvalue(name) then return "unavailable" end
    if #name==0 or #name>96 or not name:match("^[%w_]+$") then return "anonymous" end
    return name
end
local function recordImmediate(start,processed,roots,origin,ok,err,root)
    if start then
        local finish=immediateClock()
        if finish and finish>=start then
            local elapsed=finish-start
            if elapsed>performance.maxImmediateMs then
                performance.maxImmediateMs=elapsed
                performance.maxImmediateObjects=processed
                performance.maxImmediateRoots=roots
                performance.maxImmediateOrigin=origin=="show" and "show" or "explicit"
                if roots==1 then
                    local nameOK,name=pcall(peakRootName,root)
                    performance.maxImmediateRootName=nameOK and name or "unavailable"
                else
                    performance.maxImmediateRootName="multiple"
                end
            end
        end
    end
    if not ok then
        performance.immediateErrors=performance.immediateErrors+1
        performance.lastScanFailure=scanFailureKind(err)
    end
end
local function inspectShownFont(font)
    -- Mirror scanStep's live checks and hook registration. No cached
    -- visibility/access decision and no suppression of a later native write.
    if accessible(font) then
        registerVisibilityHooks(font,true)
        if visible(font) then pcall(inspectFontString,font,true) end
    end
end
filterShownFont=function(font)
    if not originalSetText or not WF.IsEnabled() then return end
    if immediateRoots[font] or not accessible(font) or not visible(font) then
        performance.duplicateRoots=performance.duplicateRoots+1
        return
    end
    local start=immediateClock()
    immediateRoots[font]=true
    performance.immediate=performance.immediate+1
    performance.objects=performance.objects+1
    performance.directShownFonts=performance.directShownFonts+1
    local ok,err=pcall(inspectShownFont,font)
    immediateRoots[font]=nil
    recordImmediate(start,1,1,"show",ok,err,font)
end

function WF.FilterVisibleRootsNow(roots,origin)
    if not originalSetText or not WF.IsEnabled() or type(roots)~="table" then return 0 end
    local job={stack={},seen={},processed=0,visibleOnly=true}
    local active={}
    for i=#roots,1,-1 do
        local root=roots[i]
        if root and not immediateRoots[root] and accessible(root) and visible(root) then
            immediateRoots[root]=true
            active[#active+1]=root
            job.stack[#job.stack+1]=root
        else
            performance.duplicateRoots=performance.duplicateRoots+1
        end
    end
    if #job.stack==0 then return 0 end
    performance.immediate=performance.immediate+1
    local start=immediateClock()
    local ok,err=pcall(function() while scanStep(job) do end end)
    for _,root in ipairs(active) do immediateRoots[root]=nil end
    recordImmediate(start,job.processed,#active,origin,ok,err,active[1])
    return ok and job.processed or 0
end

function WF.FilterVisibleNow(root)
    return WF.FilterVisibleRootsNow({root})
end

-- CP-012/013: only fallback work is queued. Use O(1) FIFO operations and
-- round-robin traversal so a large UI tree cannot starve independent roots.
-- Pending overflow uses weak values and preserves arrival order. Active
-- scans allocate traversal state lazily, and visited objects are weak keys.
local QUEUE_LIMIT=256
local jobs,jobRoots={},{}
local first,last,jobCount=1,0,0
local overflow=setmetatable({}, {__mode="v"})
local overflowRoots=setmetatable({}, {__mode="k"})
local overflowFirst,overflowLast=1,0
local pumpScheduled=false
local pumpRunning=false
local titleStep,titleAbort
local titlePending=false
local sharedTitleSteps,sharedMaxTitleSteps,sharedMixedSlices,sharedScheduleErrors=0,0,0,0
local reconciliationStarted=false
local function resetQueue()
    jobs,jobRoots={},{}
    first,last,jobCount=1,0,0
    overflow=setmetatable({}, {__mode="v"})
    overflowRoots=setmetatable({}, {__mode="k"})
    overflowFirst,overflowLast=1,0
end
local function pushJob(job)
    last=last+1
    jobs[last]=job
    jobCount=jobCount+1
    if jobCount>performance.backgroundPeak then performance.backgroundPeak=jobCount end
end
local function popJob()
    local job=jobs[first]
    jobs[first]=nil
    first=first+1
    jobCount=jobCount-1
    if jobCount==0 then first,last=1,0 end
    return job
end
local function admit(root)
    jobRoots[root]=true
    pushJob({root=root})
    performance.scans=performance.scans+1
end
local function hasOverflow()
    return overflowFirst<=overflowLast
end
local function promoteOne()
    local root=overflow[overflowFirst]
    overflow[overflowFirst]=nil
    overflowFirst=overflowFirst+1
    if overflowFirst>overflowLast then overflowFirst,overflowLast=1,0 end
    if root then
        overflowRoots[root]=nil
        if not jobRoots[root] and accessible(root) and visible(root) then
            admit(root)
            performance.backgroundPromoted=performance.backgroundPromoted+1
        end
    end
end
local function reconcileVisible()
    if not WF.IsEnabled() or not originalSetText or jobCount>0 or hasOverflow() or pumpScheduled then return end
    performance.reconciliations=performance.reconciliations+1
    WF.QueueScanFrame(UIParent)
    if type(WF.RefreshDisplaySurfaces)=="function" then pcall(WF.RefreshDisplaySurfaces,"all",true) end
end
local function startReconciliation()
    if reconciliationStarted or not C_Timer or type(C_Timer.NewTicker)~="function" then return end
    reconciliationStarted=true
    local ok=pcall(C_Timer.NewTicker,5,reconcileVisible)
    if not ok then reconciliationStarted=false end
end
local function clock()
    if type(debugprofilestop)=="function" then
        local ok,value=pcall(debugprofilestop)
        if ok and type(value)=="number" then return value end
    end
end
local function inCombat()
    if type(InCombatLockdown)~="function" then return false end
    local ok,value=pcall(InCombatLockdown)
    return not ok or value==true
end
local function advanceJob(job)
    -- Root visibility is checked once per slice, while scanStep and writes
    -- still independently check the actual object's current protection.
    if job.checkedSlice~=performance.slices then
        job.checkedSlice=performance.slices
        if not accessible(job.root) or not visible(job.root) then
            performance.backgroundCancelled=performance.backgroundCancelled+1
            return false
        end
    end
    if not job.stack then
        job.stack={job.root}
        job.seen=setmetatable({}, {__mode="k"})
        job.processed=0
        job.visibleOnly=true
        performance.backgroundJobsCreated=performance.backgroundJobsCreated+1
    end
    return scanStep(job)
end
local preferPromotion=false
local preferTitle=true
local pump
local function schedulePump()
    if pumpScheduled or pumpRunning then return true end
    pumpScheduled=true
    local ok=pcall(C_Timer.After,0,pump)
    if not ok then
        pumpScheduled=false
        sharedScheduleErrors=sharedScheduleErrors+1
        resetQueue()
        titlePending=false
        if titleAbort then pcall(titleAbort) end
    end
    return ok
end

-- Internal owned-title integration. Registration is once at module load;
-- one callback and one time budget are shared with the fallback scanner.
function WF.RegisterTitleWork(step,abort)
    titleStep,titleAbort=step,abort
end

function WF.RequestTitleWork()
    if type(titleStep)~="function" or not C_Timer or type(C_Timer.After)~="function" then return false end
    titlePending=true
    return schedulePump()
end

local function scanWork()
    if hasOverflow() and jobCount<QUEUE_LIMIT and (preferPromotion or jobCount==0) then
        promoteOne()
        preferPromotion=false
    elseif jobCount>0 then
        local job=popJob()
        local ok,more=pcall(advanceJob,job)
        if ok and more then pushJob(job)
        else
            jobRoots[job.root]=nil
            if not ok then
                performance.backgroundErrors=performance.backgroundErrors+1
                performance.lastScanFailure=scanFailureKind(more)
            end
        end
        preferPromotion=true
    else
        promoteOne()
        preferPromotion=false
    end
end

pump=function()
    pumpScheduled=false
    if not WF.IsEnabled() then
        resetQueue()
        titlePending=false
        if titleAbort then pcall(titleAbort) end
        return
    end
    pumpRunning=true
    local start=clock()
    local combat=inCombat()
    local limit,budget,titleLimit=64,1,8
    if combat then
        limit,budget,titleLimit=16,0.5,2
        performance.backgroundCombatSlices=performance.backgroundCombatSlices+1
    end
    local work,titles,scans=0,0,0
    performance.slices=performance.slices+1
    while work<limit do
        local scanPending=jobCount>0 or hasOverflow()
        local canTitle=titlePending and titles<titleLimit
        if not scanPending and not canTitle then break end
        if canTitle and (preferTitle or not scanPending) then
            -- Clear before calling; a reentrant request may set it again.
            titlePending=false
            local ok,more=pcall(titleStep)
            if ok then titlePending=titlePending or more==true
            else
                if titleAbort then pcall(titleAbort) end
                titlePending=false
            end
            titles=titles+1
            preferTitle=false
        else
            scanWork()
            scans=scans+1
            preferTitle=true
        end
        work=work+1
        local now=clock()
        if start and now and now-start>=budget then break end
    end
    sharedTitleSteps=sharedTitleSteps+titles
    sharedMaxTitleSteps=math.max(sharedMaxTitleSteps,titles)
    if titles>0 and scans>0 then sharedMixedSlices=sharedMixedSlices+1 end
    performance.backgroundWork=performance.backgroundWork+work
    performance.backgroundMaxWork=math.max(performance.backgroundMaxWork,work)
    local finish=clock()
    if start and finish then
        local elapsed=finish-start
        performance.maxSliceMs=math.max(performance.maxSliceMs,elapsed)
        if elapsed>budget then performance.backgroundOverBudget=performance.backgroundOverBudget+1 end
    end
    pumpRunning=false
    if titlePending or jobCount>0 or hasOverflow() then schedulePump() end
end

function WF.QueueScanFrame(root,priority)
    if not originalSetText or not WF.IsEnabled() or not root or not accessible(root) or not visible(root) then return 0 end
    if not C_Timer or type(C_Timer.After)~="function" then
        performance.scans=performance.scans+1
        local job=newScan(root,true)
        while scanStep(job) do end
        return job.processed
    end
    if jobRoots[root] or overflowRoots[root] then return 0 end
    if jobCount>=QUEUE_LIMIT or hasOverflow() then
        performance.overflow=performance.overflow+1
        overflowLast=overflowLast+1
        overflow[overflowLast]=root
        overflowRoots[root]=true
    else
        admit(root)
    end
    -- The legacy priority argument remains accepted. All fallback roots
    -- share fair FIFO service; visibility-critical callers never queue.
    schedulePump()
    return 0
end

function WF.ScanFonts()
    local count = WF.ScanFrame(UIParent)
    if type(WF.RefreshDisplaySurfaces) == "function" then
        local ok, extra = pcall(WF.RefreshDisplaySurfaces)
        if ok and type(extra) == "number" then count = count + extra end
    end
    if type(WF.RefreshTitleOverlays) == "function" then
        local ok, extra = pcall(WF.RefreshTitleOverlays)
        if ok and type(extra) == "number" then count = count + extra end
    end
    return count
end

function WF.Reapply()
    invalidateRules()
    if originalSetText then
        for fontString in pairs(rawTexts) do
            pcall(inspectFontString, fontString)
        end
    end
    -- Only explicit user edits reprocess known text immediately.
    -- The discovery of other visible regions uses the bounded queue.
    if WF.IsEnabled() then
        WF.FilterVisibleNow(UIParent)
        if type(WF.RefreshDisplaySurfaces)=="function" then pcall(WF.RefreshDisplaySurfaces,"all",false,true) end
    end
    if type(WF.RefreshTitleOverlays)=="function" then pcall(WF.RefreshTitleOverlays) end
end

function WF.SetEnabled(value)
    if type(WortfilterDB) ~= "table" then return end
    WortfilterDB.enabled = (value == true)
    WF.Reapply()
end

function WF.AddRule(rule)
    local valid, reason = WF.ValidateRule(rule)
    if not valid then return false, reason end
    local rules = WF.GetRules()
    if #rules >= MAX_RULES then return false, "Maximal " .. MAX_RULES .. " Regeln möglich." end
    rules[#rules + 1] = {
        pattern = rule.pattern, replacement = rule.replacement,
        usePattern = rule.usePattern ~= false, enabled = rule.enabled ~= false,
    }
    WF.Reapply()
    return true, #rules
end

function WF.UpdateRule(index, rule)
    local rules = WF.GetRules()
    if type(index) ~= "number" or index < 1 or index > #rules then return false, "Regel nicht gefunden." end
    local valid, reason = WF.ValidateRule(rule)
    if not valid then return false, reason end
    rules[index] = {
        pattern = rule.pattern, replacement = rule.replacement,
        usePattern = rule.usePattern ~= false, enabled = rule.enabled ~= false,
    }
    WF.Reapply()
    return true
end

function WF.DeleteRule(index)
    local rules = WF.GetRules()
    if type(index) ~= "number" or index < 1 or index > #rules then return false end
    table.remove(rules, index)
    WF.Reapply()
    return true
end

function WF.MoveRule(index, direction)
    local rules = WF.GetRules()
    local to = index + direction
    if index < 1 or index > #rules or to < 1 or to > #rules then return false end
    rules[index], rules[to] = rules[to], rules[index]
    WF.Reapply()
    return true
end

-- Record which standard identities have been offered. A later update
-- adds only new identities, so deleting a rule is not undone on reload.
local function standardKey(rule)
    return (rule.usePattern == false and "literal:" or "pattern:") .. rule.pattern
end

local function markCurrentDefaults()
    if type(WortfilterDB.standardCatalog) ~= "table" then WortfilterDB.standardCatalog = {} end
    for _, rule in ipairs(WF.DEFAULT_RULES) do
        WortfilterDB.standardCatalog[standardKey(rule)] = true
    end
end

local function mergeDefaults(explicit)
    local rules = WF.GetRules()
    if type(WortfilterDB.standardCatalog) ~= "table" then WortfilterDB.standardCatalog = {} end
    local catalog = WortfilterDB.standardCatalog
    local present, additions = {}, {}
    for _, rule in ipairs(rules) do present[standardKey(rule)] = true end
    for _, standard in ipairs(WF.DEFAULT_RULES) do
        local key = standardKey(standard)
        if present[key] then
            catalog[key] = true
        elseif explicit or not catalog[key] then
            additions[#additions + 1] = standard
            present[key] = true
        end
    end
    -- Atomic at capacity. Unadded identities remain eligible for a later update.
    if #rules + #additions > MAX_RULES then return nil end
    for _, rule in ipairs(duplicateRules(additions)) do
        rules[#rules + 1] = rule
        catalog[standardKey(rule)] = true
    end
    return #additions
end

function WF.RestoreDefaults()
    WortfilterDB.rules = duplicateRules(WF.DEFAULT_RULES)
    markCurrentDefaults()
    WF.Reapply()
end

local function installFontHooks()
    if not UIParent or not UIParent.CreateFontString or type(hooksecurefunc) ~= "function" then
        echo("Die benötigten FontString-Hooks sind nicht verfügbar.")
        return
    end
    local sample = UIParent:CreateFontString(nil, "OVERLAY")
    local meta = getmetatable(sample)
    local methods = type(meta) == "table" and meta.__index
    if type(methods) ~= "table" or type(methods.SetText) ~= "function" then
        echo("FontString:SetText ist nicht hookbar; Chatfilter bleiben aktiv.")
        return
    end
    originalSetText = methods.SetText
    local ok = pcall(hooksecurefunc, methods, "SetText", catchSetText)
    if not ok then
        originalSetText = nil
        echo("Globaler FontString-Hook konnte nicht installiert werden.")
        return
    end
    registerVisibilityHooks(UIParent)
    registerVisibilityHooks(sample)
    if type(methods.SetFormattedText) == "function" then
        pcall(hooksecurefunc, methods, "SetFormattedText", function(self)
            if not internalWrite and not ignoredFontStrings[self] then
                local okRead, current = pcall(self.GetText, self)
                if okRead then catchSetText(self,current) else forgetText(self) end
            end
        end)
    end
    if type(methods.SetTextToFit) == "function" then
        pcall(hooksecurefunc, methods, "SetTextToFit", function(self)
            if not internalWrite and not ignoredFontStrings[self] then
                local okRead, current = pcall(self.GetText, self)
                if okRead then catchSetText(self,current) else forgetText(self) end
            end
        end)
    end
end

local CHAT_EVENTS = {
    "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE",
    "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_PARTY",
    "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
    "CHAT_MSG_RAID_WARNING", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER",
    "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_CHANNEL",
    "CHAT_MSG_SYSTEM", "CHAT_MSG_LOOT", "CHAT_MSG_MONEY", "CHAT_MSG_CURRENCY",
    "CHAT_MSG_MONSTER_SAY", "CHAT_MSG_MONSTER_YELL", "CHAT_MSG_MONSTER_EMOTE",
    "CHAT_MSG_MONSTER_WHISPER", "CHAT_MSG_ACHIEVEMENT", "CHAT_MSG_GUILD_ACHIEVEMENT",
}

local function chatFilter(_, _, message, sender, ...)
    if not safeString(message) or not WF.IsEnabled() then return false end
    local translated = WF.Replace(message)
    if translated == message then return false end
    return false, translated, sender, ...
end

local function installChatFilters()
    local register = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    if type(register) ~= "function" then return end
    for _, eventName in ipairs(CHAT_EVENTS) do pcall(register, eventName, chatFilter) end
end

local function initialize()
    if initialized then return end
    initialized = true
    if type(WortfilterDB) ~= "table" then WortfilterDB = {} end
    -- Preserve existing objects, ordering, replacements and switches.
    -- A legacy nonempty list receives missing defaults once. An intentionally
    -- empty legacy list remains empty; future new identities may be added.
    if type(WortfilterDB.rules) ~= "table" then
        WortfilterDB.rules = duplicateRules(WF.DEFAULT_RULES)
        markCurrentDefaults()
    else
        -- Preserve the existing list and rule records without rebuilding them.
        -- Retain the legacy recovery behavior for structurally malformed entries.
        local rules = WortfilterDB.rules
        for i = #rules, 1, -1 do
            local rule = rules[i]
            if type(rule) ~= "table" or type(rule.pattern) ~= "string"
                or type(rule.replacement) ~= "string" then
                table.remove(rules, i)
            end
        end
    end
    if type(WortfilterDB.enabled) ~= "boolean" then WortfilterDB.enabled = true end
    if #WortfilterDB.rules == 0 then
        markCurrentDefaults()
    else
        local count = mergeDefaults(false)
        if count == nil then
            echo("Standardregeln konnten wegen der Regelgrenze nicht vollständig ergänzt werden. Eigene Regeln unverändert.")
        end
    end
    invalidateRules()
    installFontHooks()
    installChatFilters()
end

local function addMissingDefaults()
    local count = mergeDefaults(true)
    if count == nil then
        echo("Nicht genug freie Plätze für alle fehlenden Standardregeln. Keine Änderungen.")
        return
    end
    WF.Reapply()
    if WF.RefreshUI then WF.RefreshUI() end
    echo(tostring(count) .. " fehlende Standardregeln ergänzt. Eigene Regeln unverändert.")
end

-- Chat configuration lives off the hot path. Rule strings remain in
-- the existing rule editor; no literal unfiltered rule dump to chat.
local function configCommand(arg)
    if type(WortfilterDB)~="table" then echo("Wortfilter noch nicht initialisiert."); return end
    local key,value=arg:lower():match("^(%S+)%s*(.-)$")
    if not key or key=="list" or key=="help" then
        echo("WF "..WF.VERSION..": enabled "..(WF.IsEnabled() and "on" or "off")
            .."; titles "..(WortfilterDB.titleOverlays~=false and "on" or "off")
            .."; async "..(WortfilterDB.asyncTitles~=false and "on" or "off"))
        echo("/wf config enabled|titles|async on|off; /wf config rules; /wf config rule NUMMER on|off|up|down")
        echo("/wf config range|playerrange 1..100; enemies|friends|all|friendlynpc|onlynames on|off")
        echo("Regeltexte bearbeiten: /wf ui; Diagnostik: /wf perf, /wf perf detail, /wf titles diag")
        if type(WF.TitleCommand)=="function" then WF.TitleCommand("config list") end
        return
    end
    if key=="enabled" or key=="titles" or key=="async" then
        if value~="on" and value~="off" then echo("Erwartet: on oder off."); return end
        local wanted=value=="on"
        if key=="enabled" then
            if WF.IsEnabled()~=wanted then WF.SetEnabled(wanted) end
        elseif type(WF.TitleCommand)=="function" then
            local current=key=="titles" and WortfilterDB.titleOverlays~=false or key=="async" and WortfilterDB.asyncTitles~=false
            if current~=wanted then
                WF.TitleCommand(key=="titles" and value or (wanted and "async" or "sync"))
            end
        else echo("Titelmodul fehlt."); return end
        echo(key..": "..value)
        return
    end
    if key=="rules" and value=="" then
        local rules=WF.GetRules()
        local summary={}
        for i,rule in ipairs(rules) do
            summary[#summary+1]=i..":"..(rule.enabled~=false and "on" or "off")
            if #summary==15 then echo(table.concat(summary," ")); summary={} end
        end
        if #summary>0 then echo(table.concat(summary," ")) end
        echo("Regeln: "..#rules.."; /wf ui für Muster und Ersetzung.")
        return
    end
    if key=="rule" then
        local index,action=value:match("^(%d+)%s+(%a+)$")
        index=tonumber(index)
        local rule=index and WF.GetRules()[index]
        if not rule then echo("Regel nicht gefunden."); return end
        if action=="on" or action=="off" then
            local wanted=action=="on"
            if (rule.enabled~=false)~=wanted then
                local ok,reason=WF.UpdateRule(index,{pattern=rule.pattern,replacement=rule.replacement,
                    usePattern=rule.usePattern,enabled=wanted})
                if not ok then echo(reason or "Regeländerung fehlgeschlagen."); return end
            end
        elseif action=="up" or action=="down" then
            if not WF.MoveRule(index,action=="up" and -1 or 1) then echo("Regel kann nicht verschoben werden."); return end
        else echo("/wf config rule NUMMER on|off|up|down"); return end
        if WF.RefreshUI then WF.RefreshUI() end
        echo("Regel "..index..": "..action)
        return
    end
    if type(WF.TitleCommand)=="function" then WF.TitleCommand("config "..arg)
    else echo("Anzeigeoptionen nicht verfügbar.") end
end

local function slash(message)
    message = (message or ""):match("^%s*(.-)%s*$")
    local command, arg = message:match("^(%S+)%s*(.-)$")
    command = command and command:lower() or ""
    if command == "on" then
        WF.SetEnabled(true)
        echo("Aktiviert.")
    elseif command == "off" then
        WF.SetEnabled(false)
        echo("Deaktiviert; vorhandene Texte werden nach Möglichkeit zurückgesetzt.")
    elseif command == "test" then
        arg = arg ~= "" and arg or "Gott Gottes Göttin Götter gottgleich GÖTTLICH"
        echo(WF.Replace(arg, true))
    elseif command == "reset" then
        WF.RestoreDefaults()
        echo("Standardregeln wiederhergestellt.")
        if WF.RefreshUI then WF.RefreshUI() end
    elseif command == "defaults" and arg:lower() == "add" then
        addMissingDefaults()
    elseif command == "config" then
        configCommand(arg)
    elseif command == "titles" and type(WF.TitleCommand) == "function" then
        WF.TitleCommand(arg)
    elseif command == "perf" and arg:lower()=="detail" then
        echo("WF "..WF.VERSION.."; Sofort-Peak: "..string.format("%.2f",performance.maxImmediateMs)
            .." ms; Quelle: "..performance.maxImmediateOrigin.."; Objekte: "..performance.maxImmediateObjects
            .."; Wurzeln: "..performance.maxImmediateRoots.."; Sofortfehler: "..performance.immediateErrors
            .."; Scanfehler: "..performance.backgroundErrors.."; letzte Fehlerklasse: "..performance.lastScanFailure)
        echo("Direkte FontShows: "..performance.directShownFonts.."; Enumerationsfehler: "..performance.enumerationErrors
            .."; ungültige Kinder: "..performance.invalidChildren.."; Hookfehler: "..performance.visibilityHookErrors
            .."; Sichtbarkeit nicht lesbar: "..performance.visibilityUnreadable
            .."; Peak-Wurzel: "..performance.maxImmediateRootName)
    elseif command == "perf" and arg:lower()=="patterns" then
        if not compiledRules then compileRules() end
        echo("Potentiell aufwendige aktive Lua-Muster (Regelnummern): "
            .. (#complexRules>0 and table.concat(complexRules,", ") or "keine erkannt"))
        echo("Heuristik, keine Laufzeitgarantie. Regeln bleiben aktiv; Lua-Muster sind nicht unterbrechbar.")
    elseif command == "perf" then
        echo("Cache: " .. cacheEntries .. "/2048; Treffer: " .. performance.hits
            .. "; Berechnungen: " .. performance.misses .. "; Musteraufrufe: " .. performance.patternCalls
            .. "; LRU-Verdrängungen: " .. performance.evictions .. "; Schnellpfad: " .. performance.fastSkips
            .. "; Textbytes: " .. cacheBytes .. "; Muster-Vorprüfungen: " .. performance.guardSkips
            .. "; Musterfehler: " .. performance.patternErrors
            .. "; Standard-Vorprüfungen: " .. performance.foldedSkips .. "; Cache-Slots: " .. cacheSlots
            .. "; Präfix-Durchläufe: " .. performance.prefixRuns .. "; Präfix-Kandidaten: " .. performance.prefixCandidates
            .. "; Wort-Durchläufe: " .. performance.tokenRuns .. "; Wort-Treffer: " .. performance.tokenHits
            .. "; Wort-Berechnungen: " .. performance.tokenMisses .. "; Wortcache: " .. tokenCount
            .. "; Wortbytes: " .. tokenBytes .. "; Wortcache-Resets: " .. performance.tokenResets
            .. "; Cache-Aufnahmen: " .. performance.cacheInserts .. "; Einmaltexte: " .. performance.admissionSkipped
            .. "; Wiederholungsaufnahmen: " .. performance.admissionPromoted
            .. "; Verlauf-Rotationen: " .. performance.admissionRotations
            .. "; Verlauf-Einträge: " .. (admissionCount+admissionPreviousCount)
            .. "; Verlauf-Bytes: " .. (admissionBytes+admissionPreviousBytes))
        echo("Scans: " .. performance.scans .. "; Objekte: " .. performance.objects
            .. "; Warteschlange: " .. jobCount .. "; Abschnitte: " .. performance.slices
            .. "; max. Abschnitt (ms): " .. string.format("%.2f",performance.maxSliceMs)
            .. "; Kampfabschnitte: " .. performance.backgroundCombatSlices
            .. "; Arbeitsschritte: " .. performance.backgroundWork
            .. "; max. Schritte: " .. performance.backgroundMaxWork
            .. "; Scan-Starts: " .. performance.backgroundJobsCreated
            .. "; Nachgezogen: " .. performance.backgroundPromoted
            .. "; Queue-Peak: " .. performance.backgroundPeak
            .. "; Budgetüberschreitungen: " .. performance.backgroundOverBudget
            .. "; Abgebrochen: " .. performance.backgroundCancelled
            .. "; Scanfehler: " .. performance.backgroundErrors
            .. "; Titel-Schritte: " .. sharedTitleSteps .. "; max. Titel-Schritte: " .. sharedMaxTitleSteps
            .. "; Gemischte Abschnitte: " .. sharedMixedSlices .. "; Timerfehler: " .. sharedScheduleErrors)
        echo("Einblendungen: " .. performance.showEvents .. "; Nachprüfungen: " .. performance.reconciliations
            .. "; Queue-Überlauf: " .. performance.overflow .. "; Sofortprüfungen: " .. performance.immediate
            .. "; max. Sofortprüfung (ms): " .. string.format("%.2f",performance.maxImmediateMs)
            .. "; Unverändert: " .. performance.unchanged .. "; Duplikate: " .. performance.duplicateRoots
            .. "; OnShow-Hooks: " .. performance.visibilityHooks
            .. "; Plate-Lookups: " .. performance.plateLookups .. "; Plate-Indextreffer: " .. performance.plateHits)
    elseif command == "scan" then
        echo("UI-Textobjekte überprüft: " .. tostring(WF.ScanFonts()))
    elseif command == "" or command == "ui" then
        if WF.ToggleUI then WF.ToggleUI() else echo("Oberfläche ist nicht verfügbar.") end
    else
        echo("/wf (Fenster) | /wf on | /wf off | /wf test [Text] | /wf scan | /wf reset | /wf defaults add | /wf titles | /wf perf | /wf config")
    end
end
SLASH_WORTFILTER1 = "/wortfilter"
SLASH_WORTFILTER2 = "/wort"
SLASH_WORTFILTER3 = "/wf"
SlashCmdList.WORTFILTER = slash

local initialScan = false
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and (name == addonName or name == "Wortfilter") then
        initialize()
    elseif event == "PLAYER_ENTERING_WORLD" then
        if not initialized then initialize() end
        if not initialScan then
            initialScan=true
            WF.FilterVisibleNow(UIParent)
        end
        startReconciliation()
    end
end)
