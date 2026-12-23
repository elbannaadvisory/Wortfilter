-- Same production Show hooks, same verified output, no timer or mock
-- clock injection. Compare only warmed known UI, not native frame timing.
local file=assert(io.open("tests/regression.lua","r"))
local source=file:read("*a"); file:close()
local boundary=assert(source:find('\ncase("',1,true))
local setup=assert((loadstring or load)(source:sub(1,boundary-1).."\nreturn setup"))()
local mode=assert(arg[1]); assert(mode=="font" or mode=="mixed")
local c=setup({ui=false})
local roots,fonts={},{}
for i=1,32 do
    local root=c.create("Frame",nil,UIParent); roots[i]=root
    local labels={}
    for j=1,4 do
        local font=root:CreateFontString(); font.value="Gott"; labels[j]=font
    end
    fonts[i]=labels
    c.wf.FilterVisibleNow(root)
end
local reads,parents,gsubs=0,0,0
local get,parent,gsub=c.fsMethods.GetText,c.fsMethods.GetParent,string.gsub
c.fsMethods.GetText=function(self) reads=reads+1; return get(self) end
c.fsMethods.GetParent=function(self) parents=parents+1; return parent(self) end
local input,expected={"Gott","Seele","Gebet"},{"ott","Meele","Debet"}
collectgarbage("collect"); local before=collectgarbage("count")
local total,peak,events=0,0,12000
string.gsub=function(...) gsubs=gsubs+1; return gsub(...) end
for batch=1,12 do
    local start=os.clock()
    for i=1,1000 do
        local index=(batch*1000+i)%32+1
        local j=i%4+1; local font=fonts[index][j]
        local value=(batch+i)%3+1
        font.value=input[value]
        if mode=="mixed" and i%2==0 then roots[index]:Show() else font:Show() end
        assert(font.value==expected[value],"native update missed")
    end
    local elapsed=(os.clock()-start)*1000
    total=total+elapsed; peak=math.max(peak,elapsed)
end
string.gsub=gsub
local heap=collectgarbage("count")-before
collectgarbage("collect"); local retained=collectgarbage("count")-before
print(table.concat({"SHOW",mode,events,reads,parents,gsubs,string.format("%.6f",total),
    string.format("%.6f",peak),string.format("%.3f",heap),string.format("%.3f",retained)},"\t"))
