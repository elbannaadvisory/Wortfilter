-- Experimental, test-only engines. Never loaded by the addon TOC.
-- All substitutions use native Lua gsub in original rule order.
-- A guard is a necessary substring, NOT a replacement or a match decision.
local E={}
local function escaped(s) return (s:gsub("(%W)","%%%1")) end
local function mandatory(rule)
    if string.lower("ABCDEFGHIJKLMNOPQRSTUVWXYZ")~="abcdefghijklmnopqrstuvwxyz" then return nil end
    if rule.usePattern==false then
        if rule.pattern~="" and not rule.pattern:find("[^A-Za-z0-9 ]") then
            return rule.pattern:lower()
        end
        return nil
    end
    local p=rule.pattern
    local i,depth,parts=1,0,{}
    while i<=#p do
        local c=p:sub(i,i)
        if c:match("^[A-Za-z0-9 ]$") then
            parts[#parts+1]=c:lower(); i=i+1
        elseif c=="[" then
            local a,b,close=p:sub(i+1,i+1),p:sub(i+2,i+2),p:sub(i+3,i+3)
            if close~="]" or not a:match("^[A-Za-z]$") or not b:match("^[A-Za-z]$")
                or a:lower()~=b:lower() or a==b then return nil end
            parts[#parts+1]=a:lower(); i=i+4
        elseif c=="(" then depth=depth+1; i=i+1
        elseif c==")" then depth=depth-1; if depth<0 then return nil end; i=i+1
        else return nil end
    end
    if depth~=0 or #parts==0 then return nil end
    return table.concat(parts)
end
-- A finite lookup table is equivalent only for a fixed-width, capture-free
-- pattern with literal replacement. Enumerate at most 256 exact matches;
-- unsupported syntax or replacement expansion stays on native string gsub.
local function replacementTable(rule)
    if rule.replacement:find("%",1,true) then return nil end
    local variants={""}
    local p=rule.pattern
    local i=1
    while i<=#p do
        local c=p:sub(i,i)
        local alternatives
        if rule.usePattern==false or c:match("^[A-Za-z0-9 ]$") then
            alternatives={c}; i=i+1
        elseif c=="[" then
            local a,b,close=p:sub(i+1,i+1),p:sub(i+2,i+2),p:sub(i+3,i+3)
            if close~="]" or not a:match("^[A-Za-z]$") or not b:match("^[A-Za-z]$")
                or a:lower()~=b:lower() or a==b then return nil end
            alternatives={a,b}; i=i+4
        else return nil end
        if #variants*#alternatives>256 then return nil end
        local expanded={}
        for _,prefix in ipairs(variants) do
            for _,suffix in ipairs(alternatives) do expanded[#expanded+1]=prefix..suffix end
        end
        variants=expanded
    end
    local result={}
    for _,v in ipairs(variants) do result[v]=rule.replacement end
    return result
end
local function compile(rules,tableMode)
    local result={}
    for _,r in ipairs(rules) do
        if r.enabled~=false and type(r.pattern)=="string" and r.pattern~="" and type(r.replacement)=="string" then
            result[#result+1]={pattern=r.usePattern==false and escaped(r.pattern) or r.pattern,
                replacement=r.replacement,guard=mandatory(r),
                lookup=tableMode and replacementTable(r) or nil}
        end
    end
    return result
end
local function apply(text,r,counters)
    counters.calls=counters.calls+1
    local ok,out=pcall(string.gsub,text,r.pattern,r.lookup or r.replacement)
    if ok then return out end
    counters.errors=counters.errors+1
    return text
end
local function node() return {edges={},out={}} end
local function build(rules,ac)
    local root=node()
    for i,r in ipairs(rules) do
        if r.guard then
            local n=root
            for j=1,#r.guard do
                local b=r.guard:byte(j)
                if not n.edges[b] then n.edges[b]=node() end
                n=n.edges[b]
            end
            n.out[#n.out+1]=i
        end
    end
    if ac then
        root.fail=root
        local q={}
        for _,n in pairs(root.edges) do n.fail=root; q[#q+1]=n end
        local i=1
        while i<=#q do
            local n=q[i]; i=i+1
            for b,child in pairs(n.edges) do
                local fail=n.fail
                while fail~=root and not fail.edges[b] do fail=fail.fail end
                child.fail=fail.edges[b] or root
                for _,id in ipairs(child.fail.out) do child.out[#child.out+1]=id end
                q[#q+1]=child
            end
        end
    end
    return root
end
local function mark(found,n)
    for _,i in ipairs(n.out) do found[i]=true end
end
local function trieMatches(root,text)
    local found={}
    for i=1,#text do
        local n=root
        for j=i,#text do
            n=n.edges[text:byte(j)]
            if not n then break end
            mark(found,n)
        end
    end
    return found
end
local function acMatches(root,text)
    local found,n={},root
    for i=1,#text do
        local b=text:byte(i)
        while n~=root and not n.edges[b] do n=n.fail end
        n=n.edges[b] or root
        mark(found,n)
    end
    return found
end
-- Materialize failure transitions for the finite guard alphabet. This is
-- a DFA for mandatory-substring dispatch, not a general Lua/PCRE engine.
-- Bound the table; fall back to ordinary Aho if the plan exceeds the cap.
local function buildDfa(root)
    local nodes,alphabet,bytes={root},{},{}
    local i=1
    while i<=#nodes do
        local n=nodes[i]; i=i+1
        for b,child in pairs(n.edges) do
            nodes[#nodes+1]=child
            if not alphabet[b] then alphabet[b]=true; bytes[#bytes+1]=b end
        end
    end
    if #nodes*#bytes>32768 then return false end
    for _,n in ipairs(nodes) do
        n.transitions={}
        for _,b in ipairs(bytes) do
            local fail=n
            while fail~=root and not fail.edges[b] do fail=fail.fail end
            n.transitions[b]=fail.edges[b] or root
        end
    end
    return true
end
local function dfaMatches(root,text)
    local found,n={},root
    for i=1,#text do
        n=n.transitions[text:byte(i)] or root
        mark(found,n)
    end
    return found
end
function E.create(mode,rules)
    assert(mode=="reference" or mode=="native_guard" or mode=="trie" or mode=="aho" or mode=="dfa" or mode=="native_table")
    local plan=compile(rules,mode=="native_table")
    local root=(mode=="trie" or mode=="aho" or mode=="dfa") and build(plan,mode~="trie") or nil
    local matcher=mode=="trie" and trieMatches or acMatches
    if mode=="dfa" and buildDfa(root) then matcher=dfaMatches end
    local counters={calls=0,errors=0,scans=0}
    local function replace(text)
        local folded,found,observed
        for i,r in ipairs(plan) do
            local skip=false
            if mode~="reference" and r.guard then
                -- Earlier substitutions can create or remove future matches.
                -- Rebuild candidates for each changed intermediate text.
                if observed~=text then
                    folded=text:lower(); observed=text
                    if root then
                        counters.scans=counters.scans+1
                        found=matcher(root,folded)
                    end
                end
                if root then skip=not found[i]
                else
                    counters.scans=counters.scans+1
                    skip=not folded:find(r.guard,1,true)
                end
            end
            if not skip then text=apply(text,r,counters) end
        end
        return text
    end
    return replace,counters
end
return E
