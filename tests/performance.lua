-- Reproducible, simulated workload; never interpret CPU timings as game FPS.
-- Execute in the candidate or baseline checkout with the same mock harness.
local handle=assert(io.open(assert(arg[1]),"r"))
local source=handle:read("*a"); handle:close()
local boundary=assert(source:find('\ncase("',1,true))
local loader=loadstring or load
local setup=assert(loader(source:sub(1,boundary-1).."\nreturn setup"))()
-- Optional separate diagnostic pass: time direct WF.Replace upvalues.
-- Inclusive timings overlap, are affected by wrappers, and are not gates.
local function stageProfile(fn)
    local stages={}
    local wanted={safeString=true,compileRules=true,touchCache=true,rememberResult=true,
        translateTokens=true,translateSequential=true,nextAsciiCandidate=true,applyRule=true,admitCheapResult=true}
    local i=1
    while true do
        local key,value=debug.getupvalue(fn,i)
        if not key then break end
        if wanted[key] and type(value)=="function" then
            local stats={calls=0,seconds=0}
            stages[key]=stats
            local original=value
            debug.setupvalue(fn,i,function(...)
                local start=os.clock()
                local result=original(...)
                stats.seconds=stats.seconds+os.clock()-start
                stats.calls=stats.calls+1
                return result
            end)
        end
        i=i+1
    end
    return stages
end
local function measure(name,run)
    local c=setup({ui=false})
    local stages=arg[2]=="profile" and stageProfile(c.wf.Replace) or nil
    local metrics={gsub=0,lookups=0,tooltips=0,cvars=0,lists=0,reads=0,callbacks=0}
    local gsub=string.gsub
    collectgarbage("collect")
    local before=collectgarbage("count")
    local start=os.clock()
    string.gsub=function(...) metrics.gsub=metrics.gsub+1; return gsub(...) end
    local ok,err=pcall(run,c,metrics)
    string.gsub=gsub
    local elapsed=(os.clock()-start)*1000
    local after=collectgarbage("count")
    collectgarbage("collect")
    local retained=collectgarbage("count")
    assert(ok,err)
    print(table.concat({"METRIC",name,c.wf.VERSION,metrics.gsub,metrics.lookups,metrics.tooltips,metrics.cvars,metrics.lists,metrics.reads,metrics.callbacks,
        string.format("%.3f",elapsed),string.format("%.3f",after-before),string.format("%.3f",retained-before)},"\t"))
    if stages then
        for key,stats in pairs(stages) do
            print(table.concat({"STAGE",name,key,stats.calls,string.format("%.3f",stats.seconds*1000)},"\t"))
        end
    end
end
measure("numeric",function(c,m)
    for i=1,3000 do
        local text=tostring(i)..":01 / 50%"
        assert(c.wf.Replace(text)==text)
    end
end)
measure("cache_hits",function(c,m)
    for i=1,64 do assert(c.wf.Replace("Gott hot "..i)=="ott hot "..i) end
    for i=1,20000 do
        local k=(i-1)%64+1
        assert(c.wf.Replace("Gott hot "..k)=="ott hot "..k)
    end
end)
measure("cache_churn",function(c,m)
    assert(c.wf.Replace("Gott HOT")=="ott HOT")
    for i=1,4000 do
        assert(c.wf.Replace("Gott cold "..i)=="ott cold "..i)
        assert(c.wf.Replace("Gott HOT")=="ott HOT")
    end
end)
-- Keep the original single-hot workload and add a recurring working set.
-- The old reset-on-capacity policy loses the whole set at each rollover;
-- LRU should retain all 64 entries because each is revisited every 64 inputs.
measure("cache_working_set",function(c,m)
    for i=1,64 do assert(c.wf.Replace("Gott hot "..i)=="ott hot "..i) end
    for i=1,6000 do
        assert(c.wf.Replace("Gott cold "..i)=="ott cold "..i)
        local k=(i-1)%64+1
        assert(c.wf.Replace("Gott hot "..k)=="ott hot "..k)
    end
end)
-- After filling the result cache, replay an entirely new recurring set.
-- Admission must recognize recurrence rather than permanently bypassing
-- cold-but-repeated texts. Assert results for both historical and current engines.
measure("cache_phase_change",function(c,m)
    for i=1,2048 do assert(c.wf.Replace("Gott base "..i)=="ott base "..i) end
    for repeatIndex=1,5 do
        for i=1,64 do assert(c.wf.Replace("Gott new "..i)=="ott new "..i) end
    end
end)
measure("text_reuse",function(c,m)
    local label=UIParent:CreateFontString()
    local getter=label.GetText
    label.GetText=function(self) m.reads=m.reads+1; return getter(self) end
    label:SetText("Gott HOT")
    for i=1,3000 do c.wf.Replace("Gott cold "..i) end
    for i=1,1000 do
        label:SetText("Gott HOT")
        c.wf.FilterVisibleNow(label)
        assert(label.value=="ott HOT")
    end
    label.value="Seele"; c.wf.FilterVisibleNow(label)
    assert(label.value=="Meele")
end)
measure("casts_and_cvars",function(c,m)
    local plate=c.create("Frame",nil,UIParent)
    plate.unitToken="nameplate1"; plate:Show()
    local options={nameplateShowOnlyNames="0",nameplateShowEnemies="1",nameplateShowFriends="1"}
    _G.C_CVar={GetCVar=function(name) m.cvars=m.cvars+1; return options[name] end,
        SetCVar=function(name,value) options[name]=value end}
    _G.C_NamePlate={GetNamePlates=function() m.lists=m.lists+1; return {plate} end,
        GetNamePlateForUnit=function(unit) m.lookups=m.lookups+1; if unit=="nameplate1" then return plate end end}
    _G.C_TooltipInfo={GetUnit=function() m.tooltips=m.tooltips+1; return {lines={{leftText="Guard"},{leftText="<Untote Seele>"}}} end}
    dofile("Wortfilter/Wortfilter_Titles.lua")
    local watcher
    for _,frame in ipairs(c.frames) do
        if frame.registered and frame.registered.NAME_PLATE_UNIT_ADDED then watcher=frame end
    end
    assert(c.wf.RefreshTitleOverlays()==1)
    local label=plate.regions[1]
    for i=1,1000 do
        _G.UnitCastingInfo=function() return "cast" end
        watcher.scripts.OnEvent(watcher,"UNIT_SPELLCAST_START","nameplate1")
        assert(not label:IsShown())
        _G.UnitCastingInfo=nil
        watcher.scripts.OnEvent(watcher,"UNIT_SPELLCAST_STOP","nameplate1")
        assert(label:IsShown() and label.value=="<Untüte Meele>")
        watcher.scripts.OnEvent(watcher,"CVAR_UPDATE","Sound_MasterVolume")
    end
end)
measure("fallback_queue",function(c,m)
    local roots,callbacks={},{}
    _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
    for i=1,300 do
        local root=c.create("Frame",nil,nil)
        local label=root:CreateFontString(); label.value="Gott"
        roots[i]=label
        c.wf.QueueScanFrame(root)
    end
    while #callbacks>0 do
        local callback=table.remove(callbacks,1)
        m.callbacks=m.callbacks+1
        assert(m.callbacks<2000,"queue starvation")
        callback()
    end
    for _,label in ipairs(roots) do assert(label.value=="ott") end
end)
