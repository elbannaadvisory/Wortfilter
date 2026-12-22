-- Additional local text surfaces. Only scan actual, accessible display widgets.
-- No global UnitName/GetUnitName overrides, CVar changes, secure attributes or polling.
local WF = Wortfilter
local hookedFrames = setmetatable({}, { __mode = "k" })
local hookedMethods = setmetatable({}, { __mode = "k" })
local pending = {}
local scheduled = false

local GROUPS = {
    units = {
        "PlayerFrame", "TargetFrame", "TargetFrameToT", "FocusFrame", "FocusFrameToT",
        "PetFrame", "PartyFrame", "PartyMemberFrame1", "PartyMemberFrame2",
        "PartyMemberFrame3", "PartyMemberFrame4", "CompactPartyFrame",
        "CompactRaidFrameContainer", "CompactRaidFrameManager", "BossTargetFrameContainer",
        "Boss1TargetFrame", "Boss2TargetFrame", "Boss3TargetFrame", "Boss4TargetFrame",
        "Boss5TargetFrame", "ArenaEnemyFrames", "ArenaEnemyMatchFrames",
        "GameTooltip", "ItemRefTooltip",
    },
    quests = {
        "QuestFrame", "GossipFrame", "QuestLogFrame", "QuestMapFrame", "QuestLogPopupDetailFrame",
        "QuestInfoFrame", "QuestScrollFrame", "WorldMapFrame", "ObjectiveTrackerFrame",
        "WatchFrame", "QuestWatchFrame", "QuestChoiceFrame", "PlayerChoiceFrame",
        "AdventureMapQuestChoiceDialog", "TalkingHeadFrame", "InteractionFrame",
    },
    items = {
        "ContainerFrameCombinedBags", "ContainerFrame1", "ContainerFrame2", "ContainerFrame3",
        "ContainerFrame4", "ContainerFrame5", "BankFrame", "MerchantFrame", "LootFrame",
        "GroupLootContainer", "TradeFrame", "MailFrame", "OpenMailFrame", "SendMailFrame",
        "AuctionHouseFrame", "AuctionFrame", "ClassTrainerFrame", "TrainerFrame",
        "ProfessionsFrame", "TradeSkillFrame", "CraftFrame", "CharacterFrame",
        "PaperDollFrame", "InspectFrame", "ItemTextFrame", "GameTooltip", "ItemRefTooltip",
        "ShoppingTooltip1", "ShoppingTooltip2",
    },
    social = {
        "FriendsFrame", "WhoFrame", "GuildFrame", "CommunitiesFrame", "GuildRosterFrame",
        "PVEFrame", "LFGListFrame", "LFDParentFrame", "RaidFinderFrame", "PVPMatchScoreboard",
        "PVPUIFrame", "WorldStateScoreFrame", "AchievementFrame", "EncounterJournal",
        "CollectionsJournal", "MountJournal", "PetJournal", "WorldMapFrame", "MinimapCluster",
        "ZoneTextFrame", "SubZoneTextFrame", "RaidWarningFrame", "AlertFrame",
        "StaticPopup1", "StaticPopup2", "StaticPopup3", "StaticPopup4",
        "GameMenuFrame", "SettingsPanel", "InterfaceOptionsFrame",
    },
}

local EVENTS = {
    PLAYER_TARGET_CHANGED="units", PLAYER_FOCUS_CHANGED="units", UNIT_NAME_UPDATE="units",
    UNIT_PET="units", GROUP_ROSTER_UPDATE="units", INSTANCE_ENCOUNTER_ENGAGE_UNIT="units",
    NAME_PLATE_UNIT_ADDED="plates", NAME_PLATE_UNIT_REMOVED="plates", NAME_PLATE_CREATED="plates",
    QUEST_DETAIL="quests", QUEST_PROGRESS="quests", QUEST_COMPLETE="quests",
    QUEST_GREETING="quests", QUEST_LOG_UPDATE="quests", GOSSIP_SHOW="quests",
    QUEST_ACCEPTED="quests", QUEST_TURNED_IN="quests", TRACKED_QUEST_UPDATE="quests",
    MERCHANT_SHOW="items", MERCHANT_UPDATE="items", LOOT_OPENED="items", LOOT_READY="items",
    BAG_UPDATE_DELAYED="items", BANKFRAME_OPENED="items", TRADE_SHOW="items",
    MAIL_SHOW="items", MAIL_INBOX_UPDATE="items", AUCTION_HOUSE_SHOW="items",
    TRAINER_SHOW="items", TRAINER_UPDATE="items", TRADE_SKILL_SHOW="items",
    TRADE_SKILL_LIST_UPDATE="items", PLAYER_EQUIPMENT_CHANGED="items", INSPECT_READY="items",
    ITEM_TEXT_READY="items", FRIENDLIST_UPDATE="social", WHO_LIST_UPDATE="social",
    GUILD_ROSTER_UPDATE="social", UPDATE_BATTLEFIELD_SCORE="social",
    ACHIEVEMENT_EARNED="social", ZONE_CHANGED="social", ZONE_CHANGED_NEW_AREA="all",
    ZONE_CHANGED_INDOORS="social", PLAYER_ENTERING_WORLD="all",
    PLAYER_REGEN_ENABLED="all", ADDON_LOADED="all",
}
local NAME_FIELDS = {
    "name", "Name", "NameText", "nameText", "Title", "TitleText", "titleText",
    "title", "subtitle", "Subtitle", "SubTitle", "SubtitleText", "subtitleText",
    "subText", "SubText", "subText1", "subText2", "GuildName", "guildName",
    "GuildText", "guildText", "NpcTitle", "npcTitle", "NPCName", "npcName",
}

local function safeObject(object)
    local ok, allowed = pcall(function()
        if type(issecretvalue) == "function" and issecretvalue(object) then return false end
        if type(object) ~= "table" and type(object) ~= "userdata" then return false end
        if type(object.IsForbidden) == "function" and object:IsForbidden() then return false end
        return true
    end)
    return ok and allowed == true
end

local function scan(object)
    if not safeObject(object) then return 0 end
    local ok, count = pcall(WF.ScanFrame, object)
    return ok and type(count) == "number" and count or 0
end

local function scanNames(frame)
    if not safeObject(frame) then return 0 end
    local count = scan(frame)
    for _, key in ipairs(NAME_FIELDS) do
        local ok, region = pcall(function() return frame[key] end)
        if ok then count = count + scan(region) end
    end
    return count
end

-- C_NamePlate only returns ordinary accessible plates; never ask for forbidden ones.
local function scanPlates()
    if type(C_NamePlate) ~= "table" or type(C_NamePlate.GetNamePlates) ~= "function" then return 0 end
    local ok, plates = pcall(C_NamePlate.GetNamePlates)
    if not ok or type(plates) ~= "table" then return 0 end
    local count = 0
    for _, plate in ipairs(plates) do
        if safeObject(plate) then
            local okUnit, unitFrame = pcall(function() return plate.UnitFrame end)
            -- A subtitle can be attached directly to the outer nameplate
            -- rather than to UnitFrame, or be a separate sibling/overlay.
            count = count + scanNames(plate)
            if okUnit and safeObject(unitFrame) and unitFrame ~= plate then
                count = count + scanNames(unitFrame)
            end
        end
    end
    return count
end

-- Also used by /wf scan and live rule changes, including frames outside UIParent.
function WF.RefreshDisplaySurfaces(group)
    local count, seen = 0, {}
    if group == nil or group == "all" or group == "plates" then
        count = count + scanPlates()
    end
    for category, names in pairs(GROUPS) do
        if group == nil or group == "all" or group == category then
            for _, name in ipairs(names) do
                local frame = _G[name]
                if safeObject(frame) and not seen[frame] then
                    seen[frame] = true
                    if category == "units" then count = count + scanNames(frame)
                    else count = count + scan(frame) end
                end
            end
        end
    end
    return count
end

local function hookMethod(owner, key)
    if type(owner) ~= "table" or type(owner[key]) ~= "function" or type(hooksecurefunc) ~= "function" then return end
    local installed = hookedMethods[owner]
    if not installed then installed = {}; hookedMethods[owner] = installed end
    if installed[key] == owner[key] then return end
    local ok = pcall(hooksecurefunc, owner, key, function(frame)
        scanNames(frame)
    end)
    if ok then installed[key] = owner[key] end
end

function WF.RegisterDisplayHooks()
    -- Post-hooks only: the original Blizzard name update runs first.
    hookMethod(_G, "UnitFrame_UpdateName")
    hookMethod(_G, "CompactUnitFrame_UpdateName")
    hookMethod(NamePlateUnitFrameMixin, "UpdateName")
    -- Optional methods are only hooked if the client exposes them.
    for _, method in ipairs({"UpdateNameText", "UpdateTitle", "UpdateSubtitle", "UpdateGuildName"}) do
        hookMethod(NamePlateUnitFrameMixin, method)
    end
    for _, names in pairs(GROUPS) do
        for _, name in ipairs(names) do
            local frame = _G[name]
            if safeObject(frame) and not hookedFrames[frame] then
                local ok = pcall(function()
                    if type(frame.HookScript) ~= "function" then return false end
                    frame:HookScript("OnShow", function(shown) scanNames(shown) end)
                    return true
                end)
                if ok and type(frame.HookScript) == "function" then hookedFrames[frame] = true end
            end
        end
    end
end

local function flush()
    scheduled = false
    local groups = pending
    pending = {}
    if groups.all then WF.RefreshDisplaySurfaces("all"); return end
    for group in pairs(groups) do WF.RefreshDisplaySurfaces(group) end
end

local function request(group)
    pending[group] = true
    if scheduled then return end
    scheduled = true
    if C_Timer and type(C_Timer.After) == "function" then
        if pcall(C_Timer.After, 0, flush) then return end
    end
    flush()
end

if type(CreateFrame) == "function" then
    local watcher = CreateFrame("Frame")
    for event in pairs(EVENTS) do pcall(watcher.RegisterEvent, watcher, event) end
    watcher:SetScript("OnEvent", function(_, event)
        local group = EVENTS[event]
        if not group then return end
        if event == "ADDON_LOADED" or event == "PLAYER_ENTERING_WORLD" then
            WF.RegisterDisplayHooks()
        end
        request(group)
        -- UNIT_NAME_UPDATE also fires for nameplate unit tokens. Target,
        -- focus and roster changes can refresh the secondary name line.
        if group == "units" then request("plates") end
    end)
end
WF.RegisterDisplayHooks()
