-- Wortfilter: attack/spell/ability display surfaces (client-only).
-- Never override C_Spell, spell IDs, action buttons' secure attributes or casting APIs.
local WF = Wortfilter
local registeredTooltipTypes = {}
local hookedFrames = setmetatable({}, { __mode = "k" })

local TOOLTIP_TYPES = {
    "Spell", "UnitAura", "Aura", "Item", "Action", "Unit", "Object",
    "Quest", "Achievement", "Currency", "Mount", "BattlePet", "PetAction",
    "Macro", "Recipe", "Toy", "EquipmentSet", "Talent", "InstanceLock", "Companion",
}
local TOOLTIP_NAMES = {
    "GameTooltip", "ItemRefTooltip",
    "ShoppingTooltip1", "ShoppingTooltip2",
    "GameSmallHeaderTooltip", "GameTooltipTooltip", "WorldMapTooltip",
    "EmbeddedItemTooltip", "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2",
}
local ABILITY_FRAME_NAMES = {
    "PlayerSpellsFrame", "SpellBookFrame",
    "SpellBookFrameTabButton1", "PetSpellBookFrame",
    "SpellFlyout", "SpellFlyoutPopup",
    "CastingBarFrame", "PetCastingBarFrame",
    "TargetFrameSpellBar", "FocusFrameSpellBar",
    "ActionBarFrame", "MainMenuBar", "MultiBarBottomLeft",
    "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft",
    "PetActionBarFrame", "StanceBarFrame",
}

local function scan(frame)
    if not frame or type(WF.ScanFrame) ~= "function" then return 0 end
    local ok, count = pcall(WF.ScanFrame, frame)
    if ok and type(count) == "number" then return count end
    return 0
end

-- A public entry point for ability screens and post-processed tooltips.
-- A nil frame means rescan known spellbook, action bar and cast bar surfaces.
function WF.RefreshAbilityText(frame)
    if frame ~= nil then return scan(frame) end
    local count = 0
    for _, name in ipairs(TOOLTIP_NAMES) do
        count = count + scan(_G[name])
    end
    for _, name in ipairs(ABILITY_FRAME_NAMES) do
        count = count + scan(_G[name])
    end
    return count
end

local function attachOnShow(frame)
    if not frame or hookedFrames[frame] then return end
    if type(frame.HookScript) ~= "function" then return end
    local ok = pcall(frame.HookScript, frame, "OnShow", function(shown)
        if WF.IsEnabled() then WF.FilterVisibleNow(shown) end
    end)
    if ok then hookedFrames[frame] = true end
end

local function hookKnownFrames()
    for _, name in ipairs(TOOLTIP_NAMES) do attachOnShow(_G[name]) end
    for _, name in ipairs(ABILITY_FRAME_NAMES) do attachOnShow(_G[name]) end
end

local function registerTooltipProcessor()
    local processor = TooltipDataProcessor
    local dataTypes = Enum and Enum.TooltipDataType
    if type(processor) ~= "table"
        or type(processor.AddTooltipPostCall) ~= "function"
        or type(dataTypes) ~= "table" then
        return false
    end
    local count = 0
    for _, kind in ipairs(TOOLTIP_TYPES) do
        local id = dataTypes[kind]
        if type(id) == "number" and not registeredTooltipTypes[id] then
            local ok = pcall(processor.AddTooltipPostCall, id, function(tooltip)
                if WF.IsEnabled() then WF.RefreshAbilityText(tooltip) end
            end)
            if ok then
                registeredTooltipTypes[id] = true
                count = count + 1
            end
        end
    end
    return count > 0
end

-- Called once at module initialization; safe to re-enter from later events.
function WF.RegisterAbilityHooks()
    -- Retry when the processor or individual tooltip types become available later.
    registerTooltipProcessor()
    -- Frame lookups repeated for spellbook frames created by load-on-demand UI.
    hookKnownFrames()
end

local function filterAbilityNow(frame)
    if not WF.IsEnabled() then return end
    if frame then WF.FilterVisibleNow(frame); return end
    local seen={}
    for _,names in ipairs({TOOLTIP_NAMES,ABILITY_FRAME_NAMES}) do
        for _,name in ipairs(names) do
            local root=_G[name]
            if root and not seen[root] then seen[root]=true; WF.FilterVisibleNow(root) end
        end
    end
end

if type(CreateFrame) == "function" then
    local watcher = CreateFrame("Frame")
    local events = {
        "PLAYER_ENTERING_WORLD", "ADDON_LOADED", "SPELLS_CHANGED",
        "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED",
        "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START",
    }
    for _, event in ipairs(events) do
        -- Optional events can differ between clients.
        pcall(watcher.RegisterEvent, watcher, event)
    end
    watcher:SetScript("OnEvent", function(_, event, unit)
        if event == "PLAYER_ENTERING_WORLD" or event == "ADDON_LOADED" then
            WF.RegisterAbilityHooks()
        end
        if event=="UNIT_SPELLCAST_START" or event=="UNIT_SPELLCAST_CHANNEL_START" then
            if unit=="player" or unit==nil then
                if CastingBarFrame then filterAbilityNow(CastingBarFrame) end
                if PlayerCastingBarFrame then filterAbilityNow(PlayerCastingBarFrame) end
            elseif unit=="pet" then
                if PetCastingBarFrame then filterAbilityNow(PetCastingBarFrame) end
            elseif unit=="target" then
                if TargetFrameSpellBar then filterAbilityNow(TargetFrameSpellBar) end
            elseif unit=="focus" then
                if FocusFrameSpellBar then filterAbilityNow(FocusFrameSpellBar) end
            end
            -- Nearby casts are handled by their text hooks; no global rescan.
        elseif event~="ADDON_LOADED" then filterAbilityNow() end
    end)
end
WF.RegisterAbilityHooks()
