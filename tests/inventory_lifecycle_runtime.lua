-- Actual production full traversal, from cold start through dynamic lifecycle.
-- Identical external harness runs in both checkouts. No prototype injection.
local file=assert(io.open("tests/regression.lua","r"))
local source=file:read("*a"); file:close()
local boundary=assert(source:find('\ncase("',1,true))
local setup=assert((loadstring or load)(source:sub(1,boundary-1).."\nreturn setup"))()
local n,fonts,changed=assert(tonumber(arg[1])),assert(tonumber(arg[2])),assert(tonumber(arg[3]))
assert(n>fonts and fonts>changed+4)
local c=setup({ui=false})
local root=c.create("Frame",nil,UIParent); root.visible=true; UIParent.visible=true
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
    label.visible=true; label.value="Gott initial "..i; labels[i]=label
end
local counts={types=0,parents=0,reads=0,children=0,regions=0,visibility=0}
local function wrap(methods,method,key)
    local orig=assert(methods[method])
    methods[method]=function(...)
        counts[key]=counts[key]+1
        return orig(...)
    end
end
for _,methods in ipairs({fm,c.fsMethods}) do
    wrap(methods,"GetObjectType","types"); wrap(methods,"GetParent","parents"); wrap(methods,"IsVisible","visibility")
end
wrap(fm,"GetChildren","children"); wrap(fm,"GetRegions","regions"); wrap(c.fsMethods,"GetText","reads")
collectgarbage("collect")
local before=collectgarbage("count")
local start=os.clock()
assert(c.wf.FilterVisibleNow(root)==n)
local coldMs=(os.clock()-start)*1000
for i,l in ipairs(labels) do assert(l.value=="ott initial "..i) end
local coldTypes=counts.types
collectgarbage("collect")
local coldHeap=collectgarbage("count")-before
local rounds=5
local totalMs,peakMs,visits,observed,native,newFonts=0,0,0,0,0,0
local unknown=math.min(changed,fonts-changed-4)
local detached=c.create("Frame",nil,nil); detached.visible=true
local hidden=labels[fonts-2]
local denied=labels[fonts-1]
local recycled=labels[fonts]
local expected={}
for i,l in ipairs(labels) do expected[i]=l.value end
local function move(l,target)
    local old=l.parent
    for i,v in ipairs(old.regions) do
        if v==l then table.remove(old.regions,i); break end
    end
    l.parent=target; target.regions[#target.regions+1]=l
end
for round=1,rounds do
    local begin=os.clock()
    for i=1,changed do
        local text="Gott observed "..round.." "..i
        labels[i]:SetText(text); expected[i]="ott observed "..round.." "..i
        assert(labels[i].value==expected[i]); observed=observed+1
    end
    for i=changed+1,changed+unknown do
        labels[i].value="Gott native "..round.." "..i
        expected[i]="ott native "..round.." "..i; native=native+1
    end
    -- Stable object, changing position, parent and native source.
    move(recycled,nodes[#nodes-round]); recycled.position={round,round}
    recycled.value="Gott recycled "..round
    expected[fonts]="ott recycled "..round
    -- An explicitly scanned detached root is a different scope.
    local moved=labels[fonts-3]; move(moved,detached)
    moved.value="Gott detached "..round; expected[fonts-3]="ott detached "..round
    -- Denied and hidden text must remain untouched until access returns.
    hidden.visible=false; hidden.value="Gott hidden "..round
    denied.IsForbidden=function() return true end; denied.value="Gott denied "..round
    local late=nodes[#nodes-round]:CreateFontString()
    late.visible=true; late.value="Gott new "..round
    labels[#labels+1]=late; expected[#expected+1]="ott new "..round; newFonts=newFonts+1
    visits=visits+c.wf.FilterVisibleRootsNow({root,detached})
    assert(hidden.value=="Gott hidden "..round and denied.value=="Gott denied "..round)
    assert(moved.value==expected[fonts-3]); assert(late.value==expected[#expected])
    hidden.visible=true; denied.IsForbidden=nil
    visits=visits+c.wf.FilterVisibleRootsNow({hidden,denied})
    expected[fonts-2]="ott hidden "..round; expected[fonts-1]="ott denied "..round
    move(moved,nodes[#nodes-round])
    local elapsed=(os.clock()-begin)*1000
    totalMs=totalMs+elapsed; peakMs=math.max(peakMs,elapsed)
    for i,l in ipairs(labels) do assert(l.value==expected[i],"output mismatch "..i) end
end
collectgarbage("collect")
local retained=collectgarbage("count")-before
print(table.concat({"LIFECYCLE",n,fonts,changed,rounds,observed,native,newFonts,visits,coldTypes,counts.types,
    counts.parents,counts.reads,counts.children,counts.regions,counts.visibility,
    string.format("%.6f",coldMs),string.format("%.6f",totalMs),string.format("%.6f",peakMs),
    string.format("%.3f",coldHeap),string.format("%.3f",retained)},"\t"))
