-- CI-only inventory prototypes. No runtime TOC entry or extra game hook.
-- A full graph and a compact weak text index share the same live read path.
-- Observations are hints, never authorization. Unknown objects still need
-- discovery. Ordinary parent-linked trees only; detached roots need their
-- own scope in a future integration.
local I={}
local function weak(mode) return setmetatable({}, {__mode=mode or "k"}) end
local function reset(self)
    self.fonts=weak()
    if self.graph then
        self.types,self.parents,self.children=weak(),weak("kv"),weak()
    end
end
local function parentOf(object)
    local ok,parent=pcall(function()
        if type(object.GetParent)=="function" then return object:GetParent() end
    end)
    return ok,parent
end
local function unlink(self,object)
    local old=self.parents[object]
    local children=old and self.children[old]
    if children then children[object]=nil end
    self.parents[object]=nil
end
local function observe(self,object,kind)
    if kind=="FontString" then self.fonts[object]=true
    else self.fonts[object]=nil end
    if not self.graph then return true end
    self.types[object]=kind or "unknown"
    local ok,parent=parentOf(object)
    if not ok then unlink(self,object); return false end
    if self.parents[object]~=parent then
        unlink(self,object)
        if parent then
            self.parents[object]=parent
            local children=self.children[parent]
            if not children then children=weak(); self.children[parent]=children end
            children[object]=true
        end
    end
    return true
end
local function append(stack,ok,...)
    if not ok then return false end
    for i=1,select("#",...) do
        local child=select(i,...)
        if child~=nil then stack[#stack+1]=child end
    end
    return true
end
function I.new(root,mode,api)
    assert(mode=="graph" or mode=="compact")
    local self={root=weak("v"),graph=mode=="graph",api=api}
    self.root[1]=root
    reset(self)
    return setmetatable(self,{__index=I})
end
function I:observe(object)
    if not self.api.accessible(object) then return false end
    local ok,kind=pcall(function()
        if type(object.GetObjectType)=="function" then return object:GetObjectType() end
    end)
    if not ok then return false end
    return observe(self,object,kind)
end
function I:forget(object)
    self.fonts[object]=nil
    if self.graph then
        unlink(self,object)
        local children=self.children[object]
        if children then
            for child in pairs(children) do
                if self.parents[child]==object then self.parents[child]=nil end
            end
        end
        self.children[object],self.types[object]=nil,nil
    end
end
function I:discover()
    -- Rebuild a reachable snapshot, not an assertion that all native UI is
    -- known. No visibility pruning here: hidden frames can later be shown.
    reset(self)
    local stats={visited=0,fonts=0,errors=0,inaccessible=0}
    local root=self.root[1]
    if not root then return stats end
    local stack,seen={root},{}
    while #stack>0 do
        local object=stack[#stack]; stack[#stack]=nil
        if not seen[object] then
            seen[object]=true; stats.visited=stats.visited+1
            if self.api.accessible(object) then
                local ok,kind=pcall(function()
                    if type(object.GetObjectType)=="function" then return object:GetObjectType() end
                end)
                if not ok then stats.errors=stats.errors+1
                else
                    if not observe(self,object,kind) then stats.errors=stats.errors+1 end
                    if kind=="FontString" then stats.fonts=stats.fonts+1
                    else
                        if type(object.GetChildren)=="function" and not append(stack,pcall(object.GetChildren,object)) then stats.errors=stats.errors+1 end
                        if type(object.GetRegions)=="function" and not append(stack,pcall(object.GetRegions,object)) then stats.errors=stats.errors+1 end
                    end
                end
            else stats.inaccessible=stats.inaccessible+1 end
        end
    end
    return stats
end
local function belongs(object,root)
    -- Current ancestry is authoritative; never trust a remembered edge for
    -- membership or security. A cycle or unreadable parent vetoes access.
    -- Floyd detection avoids allocating a per-font traversal table.
    local slow,fast=object,object
    while slow do
        if slow==root then return true end
        local ok,nextParent=parentOf(slow)
        if not ok then return false end
        slow=nextParent
        for _=1,2 do
            if fast then
                local readable,p=parentOf(fast)
                if not readable then return false end
                fast=p
            end
        end
        if slow and slow==fast then
            return slow==root
        end
    end
    return false
end
function I:scanKnown()
    local stats={visited=0,inspected=0,skipped=0,errors=0}
    local root=self.root[1]
    if not root then return stats end
    for font in pairs(self.fonts) do
        stats.visited=stats.visited+1
        if self.api.accessible(font) and self.api.visible(font) and belongs(font,root) then
            local ok=pcall(self.api.inspect,font)
            if ok then stats.inspected=stats.inspected+1 else stats.errors=stats.errors+1 end
        else stats.skipped=stats.skipped+1 end
    end
    return stats
end
return I
