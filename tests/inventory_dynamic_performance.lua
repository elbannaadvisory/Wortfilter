-- Paired dynamic workload: observed events plus unobservable writes,
-- relocation, unknown creation and one complete reconciliation. Both paths
-- use the existing production inspector and live protection checks.
local file=assert(io.open("tests/regression.lua","r")); local source=file:read("*a"); file:close()
local boundary=assert(source:find('\ncase("',1,true))
local setup=assert((loadstring or load)(source:sub(1,boundary-1).."\nreturn setup"))()
local I=dofile("tests/inventory_identity.lua")
local mode,n,fonts,changed=assert(arg[1]),assert(tonumber(arg[2])),assert(tonumber(arg[3])),assert(tonumber(arg[4]))
assert(mode=="traversal" or mode=="identity")
local c=setup({ui=false})
local function up(fn,name)
    local i=1
    while true do
        local key,value=debug.getupvalue(fn,i); assert(key,"missing "..name)
        if key==name then return value end; i=i+1
    end
end
local step=up(c.wf.FilterVisibleRootsNow,"scanStep")
local accessible,visible,inspect=up(step,"accessible"),up(step,"visible"),up(step,"inspectFontString")
local root=c.create("Frame",nil,UIParent); root.visible=true; UIParent.visible=true
local fm=getmetatable(root).__index
function fm:GetObjectType() return self.kind end
local function isVisible(self)
    while self do if self.visible==false then return false end; self=self.parent end
    return true
end
fm.IsVisible=isVisible; c.fsMethods.IsVisible=isVisible
local nodes={root}
for i=2,n-fonts do
    local p=c.create("Frame",nil,nodes[math.floor((i-2)/64)+1]); p.visible=true; nodes[i]=p
end
local labels={}
for i=1,fonts do
    local l=nodes[(i*97)%#nodes+1]:CreateFontString(); l.visible=true; l.value="Gott title "..i; labels[i]=l
end
assert(c.wf.FilterVisibleNow(root)==n)
collectgarbage("collect"); local before=collectgarbage("count")
local inv,buildMs,buildSteps=nil,0,0
local function reconcile()
    local visits,peak=0,0
    assert(inv:beginDiscovery())
    repeat
        local begin=os.clock()
        local count,more=inv:stepDiscovery(64)
        peak=math.max(peak,(os.clock()-begin)*1000)
        assert(count<=64); visits=visits+count
        if not more then break end
    until false
    return visits,peak
end
if mode=="identity" then
    local start=os.clock()
    inv=I.new({accessible=accessible,visible=visible,inspect=function(font) inspect(font,true) end})
    inv:addRoot(root); buildSteps=reconcile(); buildMs=(os.clock()-start)*1000
    assert(buildSteps==n)
end
collectgarbage("collect"); local indexHeap=collectgarbage("count")-before
local rounds=5
local totalMs,peakMs,observedCount,unknownCount,reconcileVisits,knownVisits=0,0,0,0,0,0
local expected={}
for i,l in ipairs(labels) do expected[i]=l.value end
for round=1,rounds do
    local start=os.clock()
    -- The same observed setter path exists in both variants. Identity
    -- observation is separately charged; not an invented dirty-only win.
    for i=1,changed do
        local l=labels[i]; local text="Gott observed "..round.." "..i
        l:SetText(text); expected[i]="ott observed "..round.." "..i
        if inv then assert(inv:observeFont(l)) end
        assert(l.value==expected[i]); observedCount=observedCount+1
    end
    -- Unobservable writes to different labels must still be found.
    local unknown=math.min(changed,fonts-changed)
    for i=changed+1,changed+unknown do
        labels[i].value="Gott native "..round.." "..i; expected[i]="ott native "..round.." "..i
        unknownCount=unknownCount+1
    end
    -- One stable object is reparented and moved without changing identity.
    local l=labels[1]; local old=l.parent
    for i,v in ipairs(old.regions) do if v==l then table.remove(old.regions,i); break end end
    local target=nodes[#nodes-round]; l.parent=target; target.regions[#target.regions+1]=l
    l.position={round,round}
    if inv then assert(inv.fonts[l]); assert(inv:observeFont(l)) end
    if round==rounds then
        -- Unknown native creation: only authoritative discovery sees it.
        local late=target:CreateFontString(); late.visible=true; late.value="Gott late"
        labels[#labels+1]=late; expected[#expected+1]="ott late"
    end
    if inv then
        if round==rounds then local visits,peak=reconcile(); reconcileVisits=reconcileVisits+visits; peakMs=math.max(peakMs,peak)
        else local visits,done=inv:scanKnown(); assert(visits==fonts and done==fonts); knownVisits=knownVisits+visits end
    else
        local visits=c.wf.FilterVisibleNow(root); assert(visits==n+(round==rounds and 1 or 0))
        reconcileVisits=reconcileVisits+visits
    end
    local elapsed=(os.clock()-start)*1000
    totalMs=totalMs+elapsed; peakMs=math.max(peakMs,elapsed)
    for i,v in ipairs(labels) do assert(v.value==expected[i],"output mismatch "..i) end
end
collectgarbage("collect"); local retained=collectgarbage("count")-before
print(table.concat({"DYNAMIC",mode,n,fonts,changed,rounds,observedCount,unknownCount,buildSteps,knownVisits,reconcileVisits,
    string.format("%.3f",buildMs),string.format("%.3f",totalMs),string.format("%.3f",peakMs),string.format("%.3f",indexHeap),
    string.format("%.3f",retained)},"\t"))
