-- Simulated reachable UI tree; use production inspector and access
-- checks, never a new matcher. Run outside the addon, under both Lua versions.
local file=assert(io.open("tests/regression.lua","r"))
local source=file:read("*a"); file:close()
local boundary=assert(source:find('\ncase("',1,true))
local setup=assert((loadstring or load)(source:sub(1,boundary-1).."\nreturn setup"))()
local I=dofile("tests/inventory_candidates.lua")
local mode,n,fonts,changed=assert(arg[1]),assert(tonumber(arg[2])),assert(tonumber(arg[3])),assert(tonumber(arg[4]))
assert(mode=="traversal" or mode=="compact" or mode=="graph")
assert(n>fonts and fonts>=changed and changed>0)
local c=setup({ui=false})
local function up(fn,name)
    local i=1
    while true do
        local key,value=debug.getupvalue(fn,i)
        assert(key,"missing upvalue "..name)
        if key==name then return value end
        i=i+1
    end
end
local step=up(c.wf.FilterVisibleRootsNow,"scanStep")
local accessible=up(step,"accessible")
local visible=up(step,"visible")
local inspect=up(step,"inspectFontString")
local root=c.create("Frame",nil,UIParent)
root.visible=true; UIParent.visible=true
local fm=getmetatable(root).__index
function fm:GetObjectType() return self.kind end
local function isVisible(self)
    while self do
        if self.visible==false then return false end
        self=self.parent
    end
    return true
end
fm.IsVisible=isVisible; c.fsMethods.IsVisible=isVisible
local nodes={root}
for i=2,n-fonts do
    local p=c.create("Frame",nil,nodes[math.floor((i-2)/64)+1])
    p.visible=true; nodes[i]=p
end
local labels={}
for i=1,fonts do
    local label=nodes[(i*97)%#nodes+1]:CreateFontString()
    label.visible=true; label.value="Gott title "..i; labels[i]=label
end
local metrics={}
local function reset()
    metrics={children=0,regions=0,types=0,parents=0,reads=0,visibility=0}
end
reset()
local function wrap(methods,method,key)
    local original=methods[method]
    methods[method]=function(...)
        metrics[key]=metrics[key]+1
        return original(...)
    end
end
for _,methods in ipairs({fm,c.fsMethods}) do
    wrap(methods,"GetObjectType","types"); wrap(methods,"GetParent","parents"); wrap(methods,"IsVisible","visibility")
end
wrap(fm,"GetChildren","children"); wrap(fm,"GetRegions","regions"); wrap(c.fsMethods,"GetText","reads")
-- All modes have the same normal production initial pass and warm cache.
assert(c.wf.FilterVisibleNow(root)==n)
for i,l in ipairs(labels) do assert(l.value=="ott title "..i) end
collectgarbage("collect")
local before=collectgarbage("count")
reset()
local inv,buildStats
local start=os.clock()
if mode~="traversal" then
    inv=I.new(root,mode,{accessible=accessible,visible=visible,
        inspect=function(font) inspect(font,true) end})
    buildStats=inv:discover()
    assert(buildStats.visited==n and buildStats.fonts==fonts and buildStats.errors==0 and buildStats.inaccessible==0)
end
local buildMs=(os.clock()-start)*1000
collectgarbage("collect")
local indexHeap=collectgarbage("count")-before
local rounds=5
reset()
local totalMs,peakMs,visits=0,0,0
for round=1,rounds do
    -- Native-like writes not seen by Lua setters: known text index must
    -- still read every known visible font. No dirty-event assumption.
    for i=1,changed do labels[i].value="Gott changed "..round.." "..i end
    local begin=os.clock()
    if inv then
        local s=inv:scanKnown(); assert(s.inspected==fonts and s.errors==0 and s.skipped==0)
        visits=visits+s.visited
    else
        local count=c.wf.FilterVisibleNow(root); assert(count==n); visits=visits+count
    end
    local elapsed=(os.clock()-begin)*1000
    totalMs=totalMs+elapsed; peakMs=math.max(peakMs,elapsed)
    for i,label in ipairs(labels) do
        local expected=i<=changed and "ott changed "..round.." "..i or "ott title "..i
        assert(label.value==expected,"output mismatch "..i)
    end
end
collectgarbage("collect")
local retained=collectgarbage("count")-before
print(table.concat({"INVENTORY",mode,n,fonts,changed,rounds,visits,metrics.children,metrics.regions,metrics.types,
    metrics.parents,metrics.reads,metrics.visibility,string.format("%.3f",buildMs),string.format("%.3f",totalMs),
    string.format("%.3f",peakMs),string.format("%.3f",indexHeap),string.format("%.3f",retained)},"\t"))
