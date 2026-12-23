-- CI-only identity-based prototype. No production hooks or TOC entry.
-- Object references are the keys, not names, locations, GUID strings or
-- parent paths. Only observed bindings have an optional unit identity.
-- No stored authorization; no strong references from metadata to objects.
local Inventory={}
local function weak(mode) return setmetatable({}, {__mode=mode or "k"}) end
local function parentOf(o)
    return pcall(function() if type(o.GetParent)=="function" then return o:GetParent() end end)
end
local function inScope(self,o)
    -- Bounded live ancestry: match existing 32-level access contract.
    -- Multiple detached roots may be explicitly registered.
    for _=1,32 do
        if not o then return false end
        if self.roots[o] then return true end
        local ok,p=parentOf(o)
        if not ok or p==o then return false end
        o=p
    end
    return false
end
local function safe(self,o)
    return self.api.accessible(o) and inScope(self,o) and self.api.visible(o)
end
local function append(stack,ok,...)
    if not ok then return false end
    for i=1,select("#",...) do
        local v=select(i,...)
        if v~=nil then stack[#stack+1]=v end
    end
    return true
end
function Inventory.new(api)
    return setmetatable({api=api,roots=weak(),fonts=weak(),bindings=weak(),
        dirty=weak(),dirtyCount=0,nextGeneration=0,revision=1,needsDiscovery=true,
        maxDirty=256,discovery=nil,seen=nil},{__index=Inventory})
end
function Inventory:addRoot(root)
    self.roots[root]=true
    self.needsDiscovery=true
end
function Inventory:removeRoot(root)
    self.roots[root]=nil
    self.needsDiscovery=true
end
function Inventory:observeFont(font)
    if not self.api.accessible(font) or not inScope(self,font) then return false end
    self.fonts[font]=true
    return true
end
function Inventory:forget(font)
    self.fonts[font]=nil
    self.bindings[font]=nil
    if self.dirty[font] then self.dirty[font]=nil; self.dirtyCount=self.dirtyCount-1 end
end
function Inventory:bind(font,unitGuid)
    if not self:observeFont(font) then return nil end
    -- A lifecycle bind always starts a new logical generation even if the
    -- unit token or readable GUID is unchanged. No GUID is invented.
    if unitGuid~=nil and type(unitGuid)~="string" then return nil end
    self.nextGeneration=self.nextGeneration+1
    self.bindings[font]={generation=self.nextGeneration,guid=unitGuid}
    return self.nextGeneration
end
function Inventory:ticket(font)
    local b=self.bindings[font]
    return b and b.generation or 0,self.revision,b and b.guid or nil
end
function Inventory:valid(font,generation,revision,guid)
    local g,r,id=self:ticket(font)
    return self.fonts[font]==true and g==generation and r==revision and id==guid and safe(self,font)
end
function Inventory:invalidateRules()
    self.revision=self.revision+1
    self.needsDiscovery=true
end
function Inventory:inspectNow(font)
    if not self.fonts[font] or not safe(self,font) then return false end
    local ok=pcall(self.api.inspect,font)
    if not ok then self.needsDiscovery=true end
    return ok
end
function Inventory:markDirty(font)
    -- Coalescing is only for observed non-publication/background work.
    -- A visible text event uses inspectNow in its own callback instead.
    if not self.fonts[font] then return false end
    if self.dirty[font] then return true end
    if self.dirtyCount>=self.maxDirty then
        self.needsDiscovery=true
        return false
    end
    self.dirty[font]=true; self.dirtyCount=self.dirtyCount+1
    return true
end
function Inventory:drainDirty(limit)
    local visited,inspected=0,0
    while visited<limit do
        local font=next(self.dirty)
        if not font then self.dirtyCount=0; break end
        self.dirty[font]=nil; self.dirtyCount=self.dirtyCount-1
        visited=visited+1
        if self:inspectNow(font) then inspected=inspected+1 end
    end
    -- GC can remove weak keys without decrementing the approximate count;
    -- reset the count when empty, never treat it as exact live cardinality.
    if next(self.dirty)==nil then self.dirtyCount=0 end
    return visited,inspected
end
function Inventory:scanKnown()
    local visited,inspected=0,0
    for font in pairs(self.fonts) do
        visited=visited+1
        if self:inspectNow(font) then inspected=inspected+1 end
    end
    return visited,inspected
end
function Inventory:beginDiscovery()
    if self.discovery then return false end
    self.discovery=weak("v")
    self.seen=weak()
    self.top=0
    self.discoveryErrors=0
    self.needsDiscovery=false
    for root in pairs(self.roots) do self.top=self.top+1; self.discovery[self.top]=root end
    return true
end
function Inventory:stepDiscovery(limit)
    if not self.discovery then return 0,false end
    local visited=0
    while self.top>0 and visited<limit do
        local object=self.discovery[self.top]
        self.discovery[self.top]=nil; self.top=self.top-1
        visited=visited+1
        if object and not self.seen[object] then
            self.seen[object]=true
            if self.api.accessible(object) then
                local ok,kind=pcall(function()
                    if type(object.GetObjectType)=="function" then return object:GetObjectType() end
                end)
                if ok and kind=="FontString" then
                    if self:observeFont(object) and self.api.visible(object) then self:inspectNow(object) end
                elseif ok then
                    -- Lua API varargs are transient; only the weak queue is retained.
                    local children={}
                    if type(object.GetChildren)=="function" and not append(children,pcall(object.GetChildren,object)) then self.discoveryErrors=self.discoveryErrors+1 end
                    if type(object.GetRegions)=="function" and not append(children,pcall(object.GetRegions,object)) then self.discoveryErrors=self.discoveryErrors+1 end
                    for _,child in ipairs(children) do self.top=self.top+1; self.discovery[self.top]=child end
                else self.discoveryErrors=self.discoveryErrors+1 end
            end
        end
    end
    if self.top==0 then
        -- Never declare completeness on a failed enumeration. A new root
        -- or mutation during this pass can also request another pass.
        if self.discoveryErrors>0 then self.needsDiscovery=true end
        self.discovery,self.seen=nil,nil
        return visited,false
    end
    return visited,true
end
-- One cooperative prototype slice, suitable for a future shared scheduler
-- adapter. No independent timer or automatic runtime activation.
-- Dirty hints and authoritative discovery alternate when both are pending.
-- Caller owns cadence; a failed enumeration requests a later retry, never
-- immediately spins on the failing API in the same slice.
function Inventory:runSlice(combat,clock)
    local limit,budget=64,1
    if combat then limit,budget=16,0.5 end
    local start=clock and clock()
    local stats={work=0,dirty=0,discovery=0,finished=false}
    local mayStart=self.needsDiscovery and not self.discovery
    if mayStart then self:beginDiscovery() end
    while stats.work<limit do
        local hasDirty=next(self.dirty)~=nil
        local hasDiscovery=self.discovery~=nil
        if not hasDirty and not hasDiscovery then break end
        if hasDirty and (self.preferDirty~=false or not hasDiscovery) then
            local visited=self:drainDirty(1)
            stats.dirty=stats.dirty+visited
            self.preferDirty=false
        else
            local visited,more=self:stepDiscovery(1)
            stats.discovery=stats.discovery+visited
            self.preferDirty=true
            if not more then stats.finished=true end
        end
        stats.work=stats.work+1
        local now=clock and clock()
        if start and now and now-start>=budget then break end
    end
    stats.more=self.discovery~=nil or next(self.dirty)~=nil or self.needsDiscovery
    return stats
end
return Inventory
