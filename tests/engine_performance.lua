-- Synthetic CI-only comparison: actual deployed engine versus uncached
-- reference and three candidate dispatch strategies. No production switch.
local sourceFile=assert(io.open("tests/regression.lua","r"))
local source=sourceFile:read("*a"); sourceFile:close()
local boundary=assert(source:find('\ncase("',1,true))
local setup=assert((loadstring or load)(source:sub(1,boundary-1).."\nreturn setup"))()
local E=dofile("tests/engine_candidates.lua")
local mode,n,workload=assert(arg[1]),assert(tonumber(arg[2])),assert(arg[3])
local cachedMode=mode:match("^cached_(.+)$")
local deployed=mode=="deployed" or cachedMode~=nil
local candidateMode=cachedMode or mode
assert(n==18 or n==50 or n==100)
local seed=setup({ui=false})
local rules=seed.wf.CopyRules(seed.wf.DEFAULT_RULES)
local function add(p,r,literal,enabled)
    rules[#rules+1]={pattern=p,replacement=r,usePattern=not literal,enabled=enabled~=false}
end
if n>18 then
    add("alpha","beta",true)
    add("beta","gamma",true)
    add("(%d+)","[%1]",false)
    add("%f[%a]npc%f[%A]","unit",false)
    add("[Aa][Bb]","X",false)
    add("X","Seele",true)
    add("omega","disabled",true,false)
    add("gamma","final",true)
    add("literal%%","pct",true)
    add("a+b","R",true)
    while #rules<n do
        local i=#rules+1
        add("keyword"..i,"replacement"..i,true,i%11~=0)
    end
end
assert(#rules==n)
local corpus={}
local special={"Gott","Göttin","GÖTTIN","HEILIG","heilig","Holy Holiness","GOD Divine DEITY",
    "Seele Seele Untote","Sacred blessing prayer","alpha beta gamma","npc npc2","AB ab X","omega",
    "literal%% a+b","|cffff0000God|r","[42]","12345","übermäßig","gottott","SSOUL",
    "GottGottGodGod","SeelSeel","no matching title","keyword31 keyword42 keyword79"}
for _,s in ipairs(special) do corpus[#corpus+1]=s end
for i=1,488 do
    local word=special[(i-1)%#special+1]
    corpus[#corpus+1]=word.." / unique "..i.." keyword"..(i%100+1)
end
local inputs={}
if workload=="cold" then
    for i=1,#corpus do inputs[i]=corpus[i] end
elseif workload=="mixed" then
    for i=1,1024 do
        inputs[i]=(i%2==0) and corpus[(i%32)+1] or corpus[(i%#corpus)+1]
    end
elseif workload=="hot" then
    for i=1,2048 do inputs[i]=corpus[(i%16)+1] end
else error("unknown workload") end
local oracle=E.create("reference",rules)
local expected={}
for i,text in ipairs(inputs) do expected[i]=oracle(text) end
-- Independent regression corpus for chained, reordered and duplicate rules.
-- Candidate dispatch may not apply a simultaneous replacement.
local chain={{pattern="alpha",replacement="beta",usePattern=false},{pattern="beta",replacement="Gott",usePattern=false},
    {pattern="[Gg]([Oo][Tt][Tt])",replacement="%1",usePattern=true},
    {pattern="ott",replacement="final",usePattern=false},
    {pattern="final",replacement="alpha",usePattern=false},
    {pattern="alpha",replacement="end",usePattern=false},
    {pattern="end",replacement="BAD",usePattern=false,enabled=false},
    {pattern="%f[%a]end%f[%A]",replacement="OK",usePattern=true}}
if mode~="deployed" then
    local ref=E.create("reference",chain)
    local check=E.create(candidateMode,chain)
    for _,s in ipairs({"alpha","alphaalpha","Gott beta","end","alpha end","no-match","alpha!","é alpha"}) do
        assert(check(s)==ref(s),"chain mismatch: "..mode.." "..s)
    end
end
-- Enumerate every case combination for a fixed-width table rule, with
-- overlapping occurrences, literal percent, captures, disabled and chained
-- rules. Run outside the timed workload for each experimental variant.
if mode~="deployed" then
    local cases={
        {pattern="[Aa][Aa]",replacement="Z",usePattern=true},
        {pattern="Z",replacement="aaa",usePattern=false},
        {pattern="aaa",replacement="END",usePattern=false},
        {pattern="[Hh][Oo][Ll][Ii][Nn][Ee][Ss][Ss]",replacement="OK",usePattern=true},
        {pattern="(END)",replacement="%1!",usePattern=true},
        {pattern="literal%",replacement="%%",usePattern=false},
        {pattern="END",replacement="NO",usePattern=false,enabled=false}
    }
    local ref,check=E.create("reference",cases),E.create(candidateMode,cases)
    local word="holiness"
    for mask=0,255 do
        local letters={}
        local m=mask
        for i=1,#word do
            local ch=word:sub(i,i)
            letters[i]=m%2==1 and ch:upper() or ch
            m=math.floor(m/2)
        end
        local s="aAaAA "..table.concat(letters).." literal% END"
        assert(ref(s)==check(s),"finite-table/dispatch parity "..mode.." "..mask)
    end
end
local fn,counters
collectgarbage("collect")
local before=collectgarbage("count")
local compileStart=os.clock()
if deployed then
    local catalog={}
    for _,r in ipairs(seed.wf.DEFAULT_RULES) do catalog["pattern:"..r.pattern]=true end
    local c=setup({ui=false,saved={enabled=true,rules=seed.wf.CopyRules(rules),standardCatalog=catalog}})
    assert(#c.wf.GetRules()==n)
    fn=c.wf.Replace
    -- Compile lazily on the same sentinel in all deployed samples.
    fn("")
    if cachedMode then
        -- Test-only injection into the same deployed cache/numeric/token
        -- pipeline. The TOC and runtime code never expose this switch.
        local candidate
        candidate,counters=E.create(cachedMode,rules)
        local i=1
        while true do
            local key=debug.getupvalue(fn,i)
            assert(key,"translateSequential upvalue not found")
            if key=="translateSequential" then
                debug.setupvalue(fn,i,candidate)
                break
            end
            i=i+1
        end
    end
else
    fn,counters=E.create(mode,rules)
end
local compileMs=(os.clock()-compileStart)*1000
collectgarbage("collect")
local compiledHeap=collectgarbage("count")-before
local nativeCalls=0
local gsub=string.gsub
string.gsub=function(...) nativeCalls=nativeCalls+1; return gsub(...) end
local start=os.clock()
local ok,err=pcall(function()
    for i,text in ipairs(inputs) do
        assert(fn(text)==expected[i],"parity mismatch "..mode.." index "..i)
    end
end)
local cpu=(os.clock()-start)*1000
string.gsub=gsub
assert(ok,err)
local heap=collectgarbage("count")-before
collectgarbage("collect")
local retained=collectgarbage("count")-before
print(table.concat({"ENGINE",mode,n,workload,#inputs,nativeCalls,counters and counters.scans or -1,
    string.format("%.6f",compileMs),string.format("%.6f",cpu),
    string.format("%.3f",compiledHeap),string.format("%.3f",heap),string.format("%.3f",retained)},"\t"))
