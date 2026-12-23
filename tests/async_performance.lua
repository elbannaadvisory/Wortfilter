-- Same candidate code/settings/workload, only owned-title mode differs.
-- No actual GPU frames or real client latency are represented.
local handle=assert(io.open("tests/regression.lua","r"))
local source=handle:read("*a"); handle:close()
local boundary=assert(source:find('\ncase("',1,true))
local setup=assert((loadstring or load)(source:sub(1,boundary-1).."\nreturn setup"))()
local mode,scenario=assert(arg[1]),assert(arg[2])
assert(mode=="sync" or mode=="async")
assert(scenario=="normal" or scenario=="combat")
local c=setup({ui=false})
WortfilterDB.asyncTitles=mode=="async"
local count=96
local callbacks,plates,byUnit={}, {}, {}
local options={nameplateShowOnlyNames="0",nameplateShowEnemies="1",nameplateShowFriends="1"}
local lookups,queries=0,0
_G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
_G.InCombatLockdown=function() return scenario=="combat" end
_G.debugprofilestop=function() return os.clock()*1000 end
_G.C_CVar={GetCVar=function(name) return options[name] end,SetCVar=function(name,value) options[name]=value end}
_G.C_NamePlate={GetNamePlates=function() return plates end,GetNamePlateForUnit=function(unit) lookups=lookups+1; return byUnit[unit] end}
_G.C_TooltipInfo={GetUnit=function(unit) queries=queries+1; return {lines={{leftText="NPC"},{leftText="<Gott "..unit..">"}}} end}
for i=1,count do
    local p=c.create("Frame",nil,UIParent); p.unitToken="nameplate"..i; p:Show()
    plates[i]=p; byUnit[p.unitToken]=p
end
dofile("Wortfilter/Wortfilter_Titles.lua")
local watcher
for _,frame in ipairs(c.frames) do
    if frame.registered and frame.registered.NAME_PLATE_UNIT_ADDED then watcher=frame end
end
assert(watcher)
-- Check visible text on every publication operation as well as snapshots.
local originalShow=c.fsMethods.Show
local rawPublications=0
c.fsMethods.Show=function(self)
    local unit=self.parent and self.parent.unitToken
    if unit and self:GetText()~="<ott "..unit..">" then rawPublications=rawPublications+1 end
    return originalShow(self)
end
collectgarbage("collect")
local before=collectgarbage("count")
local publishedAt={}
local function snapshot(tick)
    local shown=0
    for i,p in ipairs(plates) do
        local label=p.regions[1]
        if label and label:IsShown() then
            assert(label:GetText()=="<ott "..p.unitToken..">","unexpected visible content")
            publishedAt[i]=publishedAt[i] or tick
            shown=shown+1
        end
    end
    return shown
end
local cpuStart=os.clock()
for _,p in ipairs(plates) do watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED",p.unitToken) end
local eventMs=(os.clock()-cpuStart)*1000
local shownInitially=snapshot(0)
local tick,callbackMs,peakCallback=0,0,0
while #callbacks>0 do
    tick=tick+1; assert(tick<=count+1,"starvation")
    local cb=table.remove(callbacks,1)
    local start=os.clock(); cb()
    local elapsed=(os.clock()-start)*1000
    callbackMs=callbackMs+elapsed
    peakCallback=math.max(peakCallback,elapsed)
    snapshot(tick)
end
assert(snapshot(tick)==count and rawPublications==0)
local totalTicks,maxTicks=0,0
for i=1,count do totalTicks=totalTicks+publishedAt[i]; maxTicks=math.max(maxTicks,publishedAt[i]) end
collectgarbage("collect")
local retained=collectgarbage("count")-before
print(table.concat({"ASYNC",mode,scenario,count,shownInitially,rawPublications,tick,lookups,queries,
    string.format("%.3f",eventMs),string.format("%.3f",callbackMs),string.format("%.3f",math.max(eventMs,peakCallback)),
    string.format("%.3f",eventMs+callbackMs),string.format("%.3f",totalTicks/count),maxTicks,string.format("%.3f",retained)},"\t"))
