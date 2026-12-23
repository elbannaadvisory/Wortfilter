-- Focused unit/integration tests, each case names the API or WoW integration under test.
-- Executed under both Lua 5.1 (legacy WoW) and Lua 5.4.
local failures, results = 0, {}
local function assertEqual(actual, expected)
  if actual ~= expected then error("expected ["..tostring(expected).."] but got ["..tostring(actual).."]", 2) end
end
local function assertContains(value, needle)
  assert(type(value)=="string" and value:find(needle, 1, true), "expected message to contain "..needle)
end
local function case(name, fn)
  local ok, err = xpcall(fn, debug.traceback)
  results[#results+1] = {name=name, passed=ok, error=err}
  if ok then print("PASS "..name) else failures=failures+1; io.stderr:write("FAIL "..name.."\n"..tostring(err).."\n") end
end

local function setup(opts)
  opts = opts or {}
  _G.Wortfilter = nil
  _G.WortfilterDB = opts.saved
  _G.C_Timer = nil
  _G.ChatFrameUtil = nil
  _G.TooltipDataProcessor = nil
  _G.Enum = nil
  _G.GameTooltip = nil
  _G.PlayerSpellsFrame = nil
  _G.CastingBarFrame = nil
  _G.ActionBarFrame = nil
  _G.issecretvalue = nil
  _G.InCombatLockdown = nil
  _G.C_NamePlate = nil
  _G.C_TooltipInfo = nil
  _G.C_CVar = nil
  _G.GetCVar = nil
  _G.SetCVar = nil
  _G.canaccessvalue = nil
  _G.GetTime = nil
  _G.UnitGUID = nil
  _G.UnitIsUnit = nil
  _G.debugprofilestop = nil
  _G.UnitIsPlayer = nil
  _G.GetGuildInfo = nil
  _G.UnitName = nil
  _G.UnitLevel = nil
  _G.UnitCreatureType = nil
  _G.UnitCastingInfo = nil
  _G.UnitChannelInfo = nil
  _G.NamePlateUnitFrameMixin = nil
  _G.UnitFrame_UpdateName = nil
  _G.CompactUnitFrame_UpdateName = nil
  for _, name in ipairs({"TargetFrame", "GossipFrame", "MerchantFrame", "WorldMapFrame", "EncounterJournal", "PartyFrame"}) do _G[name]=nil end
  _G.SlashCmdList = {}
  _G.UISpecialFrames = {}
  local frames, filters, messages, eventFrames, calls = {}, {}, {}, {}, {}
  local fsMethods = {}
  local fsMeta = {__index=fsMethods}
  function fsMethods:SetText(value) self.value = value end
  function fsMethods:GetText() return self.value end
  function fsMethods:GetParent() return self.parent end
  function fsMethods:GetObjectType() return "FontString" end
  function fsMethods:SetFormattedText(format, ...) self.value = string.format(format, ...) end
  function fsMethods:SetTextToFit(text) self.value = text end
  function fsMethods:SetPoint() end
  function fsMethods:ClearAllPoints() end
  function fsMethods:Show() self.visible=true end
  function fsMethods:Hide() self.visible=false end
  function fsMethods:IsShown() return self.visible end
  function fsMethods:SetWidth() end
  function fsMethods:SetJustifyH() end
  function fsMethods:SetTextColor(red,green,blue) self.color={red,green,blue} end
  local frameMethods={}
  local noop={"SetSize","SetFrameStrata","SetMovable","EnableMouse","RegisterForDrag","SetAutoFocus","SetMaxLetters","SetHeight","SetWidth","SetJustifyH","ClearFocus","StartMoving","StopMovingOrSizing","SetScrollChild"}
  for _,n in ipairs(noop) do frameMethods[n]=function() end end
  function frameMethods:SetPoint(point, parent, relative, x, y) self.position={x,y} end
  function frameMethods:GetParent() return self.parent end
  function frameMethods:GetRegions() return (table.unpack or unpack)(self.regions) end
  function frameMethods:GetChildren() return (table.unpack or unpack)(self.children) end
  function frameMethods:CreateFontString()
    local fs=setmetatable({parent=self},fsMeta)
    self.regions[#self.regions+1]=fs
    return fs
  end
  function frameMethods:SetScript(event, callback) self.scripts[event]=callback end
  function frameMethods:GetFontString() return self.font end
  function frameMethods:SetText(text)
    self.value = text
    if self.font then self.font:SetText(text) end
    if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end
  end
  function frameMethods:GetText() return self.value or "" end
  function frameMethods:SetChecked(value) self.checked = value end
  function frameMethods:GetChecked() return self.checked end
  function frameMethods:Show() self.visible=true end
  function frameMethods:Hide() self.visible=false end
  function frameMethods:IsShown() return self.visible end
  local function makeFrame(typeName,name,parent,template)
    local frame=setmetatable({kind=typeName, name=name,template=template,parent=parent,children={},regions={},scripts={},visible=false}, {__index=frameMethods})
    frames[#frames+1]=frame
    if parent then parent.children[#parent.children+1]=frame end
    if name then _G[name]=frame end
    if template=="UIPanelButtonTemplate" then frame.font=frame:CreateFontString() end
    if template=="UICheckButtonTemplate" then frame.Text=frame:CreateFontString() end
    if template=="BasicFrameTemplateWithInset" then
      frame.TitleText=frame:CreateFontString()
      frame.CloseButton=makeFrame("Button",nil,frame,nil)
    end
    if typeName=="Frame" and parent==nil then eventFrames[#eventFrames+1]=frame end
    function frame:RegisterEvent(event) self.registered=self.registered or {}; self.registered[event]=true end
    return frame
  end
  _G.UIParent=makeFrame("Frame","UIParent",nil)
  _G.CreateFrame=makeFrame
  _G.ChatFrame_AddMessageEventFilter=function(event, cb) filters[event]=cb end
  _G.DEFAULT_CHAT_FRAME={AddMessage=function(_, message) messages[#messages+1]=message end}
  _G.hooksecurefunc=function(target,method, cb)
    calls[method]=(calls[method] or 0)+1
    if opts.hookFails then error("mock hook refused") end
    local orig=target[method]
    target[method]=function(...)
      local result=orig(...)
      cb(...)
      return result
    end
  end
  if opts.noUI then _G.UIParent=nil end
  if opts.noHook then _G.hooksecurefunc=nil end
  if opts.useChatFrameUtil then
    _G.ChatFrameUtil={AddMessageEventFilter=function(event,cb) filters[event]=cb end}
  end
  if opts.noChatAPI then _G.ChatFrame_AddMessageEventFilter=nil end
  if opts.delayedScan then
    _G.C_Timer={After=function(delay,cb) calls.timer=delay; cb() end}
  end
  dofile("Wortfilter/Wortfilter_Defaults.lua")
  assert(loadfile("Wortfilter/Wortfilter_Core.lua"))("Wortfilter")
  local eventFrame=eventFrames[#eventFrames]
  assert(eventFrame.scripts.OnEvent)
  local function emit(event,addon) eventFrame.scripts.OnEvent(eventFrame,event,addon) end
  if opts.beforeLoad then opts.beforeLoad() end
  if not opts.skipLoad then emit("ADDON_LOADED",opts.wrongAddon and "other-addon" or "Wortfilter") end
  local wf=_G.Wortfilter
  if opts.ui ~= false then dofile("Wortfilter/Wortfilter_UI.lua") end
  local function findButton(text)
    for _,f in ipairs(frames) do
      if f.kind=="Button" and f.value==text then return f end
    end
  end
  local function click(text)
    local btn=findButton(text)
    assert(btn and btn.scripts.OnClick, "Missing or unclickable button "..text)
    btn.scripts.OnClick(btn)
  end
  local function inputs()
    local all={}
    for _,f in ipairs(frames) do if f.kind=="EditBox" then all[#all+1]=f end end
    return all
  end
  return {wf=wf,frames=frames,filters=filters,messages=messages,calls=calls,emit=emit,
      create=makeFrame,fsMethods=fsMethods, click=click,inputs=inputs,
      slash=function(s) SlashCmdList.WORTFILTER(s) end}
end

case("WF.CopyRules copies tables, excludes invalid entries",function()
  local c=setup(); local src={{pattern="x",replacement="y",enabled=false,usePattern=false},{pattern=15,replacement="y"}}
  local clone=c.wf.CopyRules(src)
  assertEqual(#clone,1); assert(clone~=src and clone[1]~=src[1]); assertEqual(clone[1].enabled,false)
  src[1].replacement="changed"; assertEqual(clone[1].replacement,"y")
end)
case("WF.GetRules returns initialized defaults",function()
  local c=setup(); assertEqual(#c.wf.GetRules(),18); assert(c.wf.GetRules()==WortfilterDB.rules)
end)
case("WF.GetRules fallback before initialization",function()
  local c=setup({skipLoad=true}); assert(c.wf.GetRules()==c.wf.DEFAULT_RULES)
end)
case("WF.IsEnabled default and persisted disabled setting",function()
  local c=setup(); assert(c.wf.IsEnabled()); c.wf.SetEnabled(false); assert(not c.wf.IsEnabled())
end)
case("WF.Echo uses chat output",function()
  local c=setup(); c.wf.Echo("Hallo"); assertContains(c.messages[#c.messages],"Hallo")
end)
case("WF.ValidateRule accepts literal, pattern and captures",function()
  local c=setup(); for _,r in ipairs({
    {pattern="(Gott)",replacement="%1",usePattern=true},
    {pattern="a.b",replacement="x",usePattern=false},
    {pattern="g",replacement="",usePattern=false},
  }) do local ok,msg=c.wf.ValidateRule(r); assert(ok,msg) end
end)
case("WF.ValidateRule rejects malformed and empty search",function()
  local c=setup(); local invalid={nil,{}, {pattern="",replacement="x"},
    {pattern="[",replacement="z",usePattern=true},
    {pattern="%s*",replacement="z",usePattern=true},
    {pattern="x",replacement="%z",usePattern=false},
    {pattern="x",replacement="%",usePattern=false},
    {pattern=string.rep("a",161),replacement=""},
    {pattern="x",replacement=string.rep("a",321)},
    {pattern=1,replacement="x"}}
  for i,r in ipairs(invalid) do local ok=c.wf.ValidateRule(r); assert(not ok,"accepted invalid rule #"..i) end
end)
case("WF.Replace basic Gott/Gött substitution and case",function()
  local c=setup(); assertEqual(c.wf.Replace("Gott Gottes Göttin Götter gottgleich GÖTTLICH"),"ott ottes öttin ötter ottgleich ÖTTLICH")
end)
case("WF.Replace literal metacharacter and capture patterns",function()
  local c=setup(); assert(c.wf.AddRule({pattern="a.b",replacement="X",usePattern=false}))
  assertEqual(c.wf.Replace("a.b a-b"),"X a-b")
  assert(c.wf.AddRule({pattern="(%d+) Wölfe",replacement="%1 Füchse",usePattern=true}))
  assertEqual(c.wf.Replace("10 Wölfe"),"10 Füchse")
end)
case("WF.Replace disabled rule, disabled filter, nonstring",function()
  local c=setup(); assert(c.wf.AddRule({pattern="x",replacement="y",usePattern=false,enabled=false}))
  assertEqual(c.wf.Replace("x"),"x"); assertEqual(c.wf.Replace(nil),nil); assertEqual(c.wf.Replace(42),42)
  c.wf.SetEnabled(false); assertEqual(c.wf.Replace("Gott"),"Gott")
  assertEqual(c.wf.Replace("Gott",true),"ott")
end)
case("WF.Replace executes multiple rules in specified order",function()
  local c=setup(); assert(c.wf.AddRule({pattern="a",replacement="b",usePattern=false}))
  assert(c.wf.AddRule({pattern="b",replacement="c",usePattern=false}))
  assertEqual(c.wf.Replace("a"),"c")
end)
case("WF.AddRule persists and re-filters existing FontStrings",function()
  local c=setup(); local font=UIParent:CreateFontString(); font:SetText("König")
  local ok,index=c.wf.AddRule({pattern="König",replacement="Kaiser",usePattern=false})
  assert(ok); assertEqual(index,19); assertEqual(font:GetText(),"Kaiser")
end)
case("WF.AddRule rejects invalid and max 100 entries",function()
  local c=setup(); assert(not c.wf.AddRule({pattern="[",replacement="y"}))
  while #c.wf.GetRules()<100 do assert(c.wf.AddRule({pattern="unused-"..#c.wf.GetRules(),replacement="r",usePattern=false})) end
  local ok,message=c.wf.AddRule({pattern="another",replacement="z",usePattern=false}); assert(not ok); assertContains(message,"100")
end)
case("WF.UpdateRule replaces selected rule and rejects index/errors",function()
  local c=setup(); assert(c.wf.UpdateRule(1,{pattern="abc",replacement="def",usePattern=false}))
  assertEqual(c.wf.Replace("abc"),"def")
  assert(not c.wf.UpdateRule(0,{pattern="x",replacement="y"}))
  assert(not c.wf.UpdateRule(1,{pattern="[",replacement="x"}))
end)
case("WF.DeleteRule removes rule and rejects invalid index",function()
  local c=setup(); assert(c.wf.DeleteRule(1)); assertEqual(#c.wf.GetRules(),17)
  assert(not c.wf.DeleteRule(101)); assert(not c.wf.DeleteRule(0))
end)
case("WF.MoveRule reorders sequential replacements",function()
  local c=setup(); assert(c.wf.AddRule({pattern="a",replacement="b",usePattern=false}))
  assert(c.wf.AddRule({pattern="b",replacement="c",usePattern=false}))
  assert(c.wf.MoveRule(20,-1)); assertEqual(c.wf.Replace("a"),"b")
  assert(not c.wf.MoveRule(1,-1)); assert(not c.wf.MoveRule(20,1))
end)
case("WF.RestoreDefaults deletes custom rules and retains enabled switch",function()
  local c=setup(); assert(c.wf.AddRule({pattern="foo",replacement="bar",usePattern=false}))
  c.wf.SetEnabled(false); c.wf.RestoreDefaults(); assertEqual(#c.wf.GetRules(),18)
  assertEqual(c.wf.Replace("foo",true),"foo"); assert(not c.wf.IsEnabled())
end)
case("WF.IgnoreFontString bypasses filter and reapply",function()
  local c=setup(); local fs=UIParent:CreateFontString(); c.wf.IgnoreFontString(fs)
  fs:SetText("Gott"); assertEqual(fs:GetText(),"Gott"); c.wf.Reapply(); assertEqual(fs:GetText(),"Gott")
end)
case("WF.ScanFonts transforms preexisting or nested UI text",function()
  local c=setup(); local parent=c.create("Frame",nil,UIParent); local fs=parent:CreateFontString()
  c.fsMethods.SetText(fs,"Gott")
  c.wf.ScanFonts(); assertEqual(fs:GetText(),"ott")
end)
case("WF.Reapply reprocesses raw text without compounding",function()
  local c=setup(); local fs=UIParent:CreateFontString(); fs:SetText("Gott")
  assertEqual(fs:GetText(),"ott"); c.wf.Reapply(); assertEqual(fs:GetText(),"ott")
  c.wf.SetEnabled(false); assertEqual(fs:GetText(),"Gott")
end)
case("WF.SetEnabled toggles global setting and live text",function()
  local c=setup(); local fs=UIParent:CreateFontString(); fs:SetText("Gott")
  c.wf.SetEnabled(false); assertEqual(fs:GetText(),"Gott")
  c.wf.SetEnabled(true); assertEqual(fs:GetText(),"ott")
end)
case("FontString SetText/FormattedText/SetTextToFit hooks",function()
  local c=setup(); local fs=UIParent:CreateFontString()
  fs:SetText("Gott"); assertEqual(fs:GetText(),"ott")
  fs:SetFormattedText("Gott %d",4); assertEqual(fs:GetText(),"ott 4")
  fs:SetTextToFit("Göttin"); assertEqual(fs:GetText(),"öttin")
  assert(c.calls.SetText and c.calls.SetFormattedText and c.calls.SetTextToFit)
end)
case("FontString nil text clears raw value",function()
  local c=setup(); local fs=UIParent:CreateFontString()
  fs:SetText("Gott"); fs:SetText(nil); c.wf.Reapply(); assertEqual(fs:GetText(),nil)
end)
case("Chat filters replace text and preserve sender",function()
  local c=setup(); local f=c.filters.CHAT_MSG_SAY; assert(type(f)=="function")
  local rejected, msg, sender, extra=f(nil,nil,"Gott","Player",17)
  assert(not rejected); assertEqual(msg,"ott"); assertEqual(sender,"Player"); assertEqual(extra,17)
  local r=f(nil,nil,"und","Player"); assertEqual(r,false)
  c.wf.SetEnabled(false); assertEqual(f(nil,nil,"Gott","Player"),false)
end)
case("ChatFrameUtil preference and no chat API graceful fallback",function()
  local c=setup({useChatFrameUtil=true}); assert(type(c.filters.CHAT_MSG_GUILD)=="function")
  local d=setup({noChatAPI=true}); assertEqual(next(d.filters),nil)
end)
case("SavedVariables persist custom rules and disabled state",function()
  local db={enabled=false,rules={{pattern="Welt",replacement="Mars",usePattern=false,enabled=true}},standardCatalog={}}
  for _,rule in ipairs(setup().wf.DEFAULT_RULES) do db.standardCatalog[(rule.usePattern == false and "literal:" or "pattern:")..rule.pattern]=true end
  local c=setup({saved=db}); assert(not c.wf.IsEnabled()); assertEqual(c.wf.Replace("Welt",true),"Mars")
  assertEqual(#c.wf.GetRules(),1)
end)
case("SavedVariables initialize missing/malformed data",function()
  local c=setup({saved={rules="bad", enabled="yes"}}); assertEqual(#c.wf.GetRules(),18); assert(c.wf.IsEnabled())
  local d=setup({saved={rules={{pattern="ok",replacement="done"},{pattern=9,replacement="bad"}},standardCatalog=WortfilterDB.standardCatalog}})
  assertEqual(#d.wf.GetRules(),1)
end)
case("ADDON_LOADED + PLAYER_ENTERING_WORLD initialize exactly once",function()
  local c=setup({skipLoad=true, delayedScan=true}); assertEqual(WortfilterDB,nil)
  c.emit("ADDON_LOADED","unrelated"); assertEqual(WortfilterDB,nil)
  c.emit("PLAYER_ENTERING_WORLD"); assert(type(WortfilterDB)=="table"); assertEqual(c.calls.timer,nil)
  local orig=WortfilterDB; c.emit("ADDON_LOADED","Wortfilter"); assertEqual(WortfilterDB,orig)
end)
case("Missing FontString hook leaves chat filter usable",function()
  local c=setup({noHook=true}); assert(type(c.filters.CHAT_MSG_SAY)=="function")
  assertContains(c.messages[#c.messages],"nicht verfügbar")
  assertEqual(c.wf.ScanFonts(),0)
end)
case("Hook errors disable FontString handling gracefully",function()
  local c=setup({hookFails=true}); assertContains(c.messages[#c.messages],"nicht installiert")
  assertEqual(c.wf.ScanFonts(),0)
end)
case("Slash /wf on/off/test/scan/reset command paths",function()
  local c=setup(); c.slash("off"); assert(not c.wf.IsEnabled())
  c.slash("on"); assert(c.wf.IsEnabled())
  c.slash("test Gott"); assertContains(c.messages[#c.messages],"ott")
  c.slash("scan"); assertContains(c.messages[#c.messages],"überprüft")
  c.slash("reset"); assertEqual(#c.wf.GetRules(),18)
  c.slash("nonsense"); assertContains(c.messages[#c.messages],"/wf")
end)
case("WF.ToggleUI opens/closes panel and retains state",function()
  local c=setup(); c.wf.ToggleUI(); assert(WortfilterOptions:IsShown())
  c.wf.ToggleUI(); assert(not WortfilterOptions:IsShown())
  c.wf.ToggleUI(); assert(WortfilterOptions:IsShown())
end)
case("WF.RefreshUI reports rules, enables checkbox, renders rows",function()
  local c=setup(); c.wf.ToggleUI(); c.wf.RefreshUI()
  assertEqual(WortfilterOptions.TitleText:GetText(),"Jemand könnte sagen ")
  assert(#UISpecialFrames==1)
  assert(c.wf.IsEnabled())
end)
case("UI heading is first and shows Jemand könnte sagen",function()
  local c=setup()
  c.wf.ToggleUI()
  assertEqual(WortfilterOptions.TitleText:GetText(),"Jemand könnte sagen ")
  assert(WortfilterOptions.TitleText.parent == WortfilterOptions)
  -- The word filter must never rewrite its own title.
  assert(c.wf.AddRule({pattern="Jemand",replacement="Niemand",usePattern=false}))
  c.wf.Reapply()
  assertEqual(WortfilterOptions.TitleText:GetText(),"Jemand könnte sagen ")
end)
case("Editor Neu/Speichern updates pattern and live preview",function()
  local c=setup(); c.wf.ToggleUI(); c.click("Neu")
  local fields=c.inputs(); assert(#fields==3)
  fields[1]:SetText("Stormwind"); fields[2]:SetText("Sun City")
  c.click("Speichern"); assertEqual(c.wf.Replace("Stormwind"),"Sun City")
  fields[3]:SetText("Stormwind Gott")
  local seen=false
  for _,f in ipairs(c.frames) do if f.kind=="Frame" then
    for _,r in ipairs(f.regions) do if (r.value or ""):find("Sun City ott",1,true) then seen=true end end
  end end
  assert(seen,"Preview did not show replacement")
end)
case("Editor toggle, delete, order and restore defaults",function()
  local c=setup(); c.wf.ToggleUI(); c.click("Neu")
  local fields=c.inputs(); fields[1]:SetText("König"); fields[2]:SetText("Kaiser")
  c.click("Speichern"); assertEqual(#c.wf.GetRules(),19)
  c.click("Nach oben"); assertEqual(c.wf.GetRules()[18].pattern,"König")
  c.click("Nach unten"); assertEqual(c.wf.GetRules()[19].pattern,"König")
  c.click("Löschen"); assertEqual(#c.wf.GetRules(),18)
  c.click("Neu"); c.click("Löschen"); assertEqual(#c.wf.GetRules(),18)
  c.click("Standard"); assertEqual(#c.wf.GetRules(),18)
end)
case("Editor invalid pattern shows validation feedback",function()
  local c=setup(); c.wf.ToggleUI(); c.click("Neu")
  local fields=c.inputs(); fields[1]:SetText("["); fields[2]:SetText("test")
  for _,f in ipairs(c.frames) do if f.kind=="CheckButton" and f.Text and (f.Text:GetText() or ""):find("Lua-Pattern",1,true) then f:SetChecked(true) end end
  c.click("Speichern"); assertEqual(#c.wf.GetRules(),18)
end)


case("WF.ScanFrame handles tooltip regions outside UIParent",function()
  local c=setup()
  local popup=c.create("Frame",nil,nil)
  local fs=popup:CreateFontString()
  fs.value="Gottesurteil und Göttlicher Schlag" -- Text written by an opaque tooltip renderer
  assert(c.wf.ScanFrame(popup)>0)
  assertEqual(fs:GetText(),"ottesurteil und öttlicher Schlag")
  assertEqual(c.wf.ScanFrame(nil),0)
end)
case("WF.ScanFrame detects recycled tooltip text after rewrite",function()
  local c=setup()
  local popup=c.create("Frame",nil,nil)
  local fs=popup:CreateFontString()
  fs:SetText("Gottesurteil")
  assertEqual(fs:GetText(),"ottesurteil")
  fs.value="Göttlicher Zorn" -- recycled without SetText
  c.wf.ScanFrame(popup)
  assertEqual(fs:GetText(),"öttlicher Zorn")
  c.wf.SetEnabled(false)
  assertEqual(fs:GetText(),"Göttlicher Zorn")
end)
case("WF.RefreshAbilityText processes spellbook and castbar text",function()
  local c=setup()
  local book=c.create("Frame","PlayerSpellsFrame",UIParent)
  local bar=c.create("Frame","CastingBarFrame",UIParent)
  local spell=book:CreateFontString()
  local cast=bar:CreateFontString()
  spell.value="Göttlicher Schutz"
  cast.value="Gottesstrahl"
  dofile("Wortfilter/Wortfilter_Abilities.lua")
  assert(c.wf.RefreshAbilityText()>0)
  assertEqual(spell:GetText(),"öttlicher Schutz")
  assertEqual(cast:GetText(),"ottesstrahl")
  spell.value="Gott"
  assert(c.wf.RefreshAbilityText(book)>0)
  assertEqual(spell:GetText(),"ott")
end)
case("WF.RefreshAbilityText guards missing or unsupported frames",function()
  local c=setup({noHook=true})
  dofile("Wortfilter/Wortfilter_Abilities.lua")
  assertEqual(c.wf.RefreshAbilityText(),0)
  assertEqual(c.wf.RefreshAbilityText({}),0)
end)
case("WF.RegisterAbilityHooks installs spell and aura postprocessors once",function()
  local c=setup()
  local installed = {}
  _G.Enum={TooltipDataType={Spell=1,UnitAura=7,Item=2}}
  _G.TooltipDataProcessor={AddTooltipPostCall=function(id, callback)
    assert(not installed[id],"duplicate tooltip postprocessor")
    installed[id]=callback
  end}
  local tooltip=c.create("Frame","GameTooltip",nil)
  local line=tooltip:CreateFontString()
  dofile("Wortfilter/Wortfilter_Abilities.lua")
  assert(type(installed[1])=="function" and type(installed[7])=="function" and type(installed[2])=="function")
  assertEqual(installed[999],nil)
  line.value="Göttlicher Zorn"
  installed[1](tooltip,{id=1234})
  assertEqual(line:GetText(),"öttlicher Zorn")
  c.wf.RegisterAbilityHooks() -- must not add duplicate callbacks
  line.value="Gottesurteil"
  installed[7](tooltip,{id=4321})
  assertEqual(line:GetText(),"ottesurteil")
  _G.TooltipDataProcessor=nil; _G.Enum=nil
end)
case("WF.RegisterAbilityHooks installs OnShow fallback for late spellbook",function()
  local c=setup()
  _G.Enum=nil; _G.TooltipDataProcessor=nil
  dofile("Wortfilter/Wortfilter_Abilities.lua")
  local book=c.create("Frame","PlayerSpellsFrame",UIParent)
  book.HookScript=function(self,event,callback) self.scripts[event]=callback end
  local name=book:CreateFontString()
  name.value="Göttlicher Angriff"
  local watcher
  for _,f in ipairs(c.frames) do
    if f.registered and f.registered.SPELLS_CHANGED then watcher=f end
  end
  assert(watcher and watcher.scripts.OnEvent)
  watcher.scripts.OnEvent(watcher,"ADDON_LOADED","Blizzard_PlayerSpells")
  assert(type(book.scripts.OnShow)=="function")
  book.scripts.OnShow(book)
  assertEqual(name:GetText(),"öttlicher Angriff")
end)
case("Ability events rescan actionbar and active casts",function()
  local c=setup()
  _G.Enum=nil; _G.TooltipDataProcessor=nil
  local bar=c.create("Frame","ActionBarFrame",UIParent)
  local cast=c.create("Frame","CastingBarFrame",UIParent)
  local ability=bar:CreateFontString()
  local currentCast=cast:CreateFontString()
  dofile("Wortfilter/Wortfilter_Abilities.lua")
  local watcher
  for _,f in ipairs(c.frames) do
    if f.registered and f.registered.ACTIONBAR_SLOT_CHANGED then watcher=f end
  end
  assert(watcher and watcher.registered.UNIT_SPELLCAST_START)
  ability.value="Gottes Wut"
  watcher.scripts.OnEvent(watcher,"ACTIONBAR_SLOT_CHANGED")
  assertEqual(ability:GetText(),"ottes Wut")
  currentCast.value="Göttlicher Schlag"
  watcher.scripts.OnEvent(watcher,"UNIT_SPELLCAST_START")
  assertEqual(currentCast:GetText(),"öttlicher Schlag")
end)
case("Ability rules are editable and reversible with global filter",function()
  local c=setup()
  local spellbook=c.create("Frame","PlayerSpellsFrame",UIParent)
  local name=spellbook:CreateFontString()
  dofile("Wortfilter/Wortfilter_Abilities.lua")
  name:SetText("Feuerball")
  assert(c.wf.AddRule({pattern="Feuerball",replacement="Sternenball",usePattern=false,enabled=true}))
  assertEqual(name:GetText(),"Sternenball")
  c.wf.SetEnabled(false); assertEqual(name:GetText(),"Feuerball")
  c.wf.SetEnabled(true); assertEqual(name:GetText(),"Sternenball")
end)

case("Protected FontString values are not overwritten on rule changes",function()
  local c=setup()
  local fs=UIParent:CreateFontString()
  fs:SetText("Gott")
  assertEqual(fs:GetText(),"ott")
  _G.issecretvalue=function(value) return value=="opaque" end
  fs:SetText("opaque")
  c.wf.SetEnabled(false)
  assertEqual(fs:GetText(),"opaque")
  c.wf.SetEnabled(true)
  fs:SetText("Gott")
  fs.value="opaque"
  c.wf.SetEnabled(false)
  assertEqual(fs:GetText(),"opaque")
end)
case("Protected value check failure leaves text untouched",function()
  local c=setup()
  _G.issecretvalue=function() error("unavailable") end
  assertEqual(c.wf.Replace("Gott"),"Gott")
  local fs=UIParent:CreateFontString()
  fs:SetText("Gott")
  assertEqual(fs:GetText(),"Gott")
end)
case("WF.RegisterAbilityHooks retries late and partially unavailable tooltip APIs",function()
  local c=setup()
  dofile("Wortfilter/Wortfilter_Abilities.lua")
  local installed={}
  local rejectAura=true
  _G.Enum={TooltipDataType={Spell=1,UnitAura=7}}
  _G.TooltipDataProcessor={AddTooltipPostCall=function(id,callback)
    if id==7 and rejectAura then error("not ready") end
    assert(not installed[id],"duplicate callback")
    installed[id]=callback
  end}
  c.wf.RegisterAbilityHooks()
  assert(type(installed[1])=="function")
  assertEqual(installed[7],nil)
  rejectAura=false
  c.wf.RegisterAbilityHooks()
  assert(type(installed[7])=="function")
  local spell=installed[1]
  c.wf.RegisterAbilityHooks()
  assertEqual(installed[1],spell)
end)
case("Ability module tolerates unavailable optional events",function()
  local c=setup()
  local create=_G.CreateFrame
  _G.CreateFrame=function(...)
    local frame=create(...)
    local register=frame.RegisterEvent
    frame.RegisterEvent=function(self,event)
      if event=="UNIT_SPELLCAST_CHANNEL_START" then error("unknown event") end
      return register(self,event)
    end
    return frame
  end
  dofile("Wortfilter/Wortfilter_Abilities.lua")
  local watcher
  for _,f in ipairs(c.frames) do
    if f.registered and f.registered.SPELLS_CHANGED then watcher=f end
  end
  assert(watcher and watcher.scripts.OnEvent)
  assertEqual(watcher.registered.UNIT_SPELLCAST_CHANNEL_START,nil)
end)

case("Upgrade preserves legacy rules, order, modes, switches and custom metadata",function()
  -- Fixture uses the SavedVariables layout shipped with 0.2.0 and 0.3.0.
  local first={pattern="Gott",replacement="eigen",usePattern=false,enabled=false}
  local second={pattern="(%d+) Wölfe",replacement="%1 Füchse",usePattern=true,enabled=true}
  local third={pattern="eigen",replacement="",usePattern=false,enabled=true}
  local rules={first,second,third}
  local saved={rules=rules,enabled=false,customMetadata="keep"}
  local c=setup({saved=saved,beforeLoad=function()
    Wortfilter.DEFAULT_RULES={{pattern="NEUER STANDARD",replacement="neu",usePattern=false,enabled=true}}
  end})
  assertEqual(c.wf.VERSION,"0.7.29")
  assertEqual(WortfilterDB,saved)
  assertEqual(c.wf.GetRules(),rules)
  assertEqual(#rules,4)
  assertEqual(rules[1],first); assertEqual(rules[2],second); assertEqual(rules[3],third)
  assertEqual(first.pattern,"Gott"); assertEqual(first.replacement,"eigen")
  assertEqual(first.enabled,false); assertEqual(first.usePattern,false)
  assertEqual(second.usePattern,true); assertEqual(second.enabled,true)
  assertEqual(third.replacement,"")
  assertEqual(saved.customMetadata,"keep")
  assertEqual(c.wf.IsEnabled(),false)
  assertEqual(c.wf.Replace("10 Wölfe",true),"10 Füchse")
  assertEqual(c.wf.Replace("NEUER STANDARD",true),"neu")
end)
case("Upgrade preserves an intentionally empty rule list and does not restore defaults",function()
  local rules={}
  local c=setup({saved={rules=rules,enabled=true}})
  assertEqual(c.wf.GetRules(),rules)
  assertEqual(#rules,0)
  assertEqual(c.wf.Replace("Gott"),"Gott")
  local saved=WortfilterDB
  local d=setup({saved=saved})
  assertEqual(d.wf.GetRules(),rules)
  assertEqual(#d.wf.GetRules(),0)
end)
case("Editor rules persist after simulated addon reload with changed defaults",function()
  local c=setup()
  c.wf.ToggleUI(); c.click("Neu")
  local fields=c.inputs()
  fields[1]:SetText("Paladin"); fields[2]:SetText("Krieger")
  c.click("Speichern")
  c.click("Nach oben")
  assertEqual(c.wf.GetRules()[18].pattern,"Paladin")
  c.wf.SetEnabled(false)
  local saved=WortfilterDB
  local d=setup({saved=saved,beforeLoad=function()
    Wortfilter.DEFAULT_RULES={{pattern="Paladin",replacement="Nicht übernehmen",usePattern=false}}
  end})
  assertEqual(#d.wf.GetRules(),19)
  assertEqual(d.wf.GetRules()[18].pattern,"Paladin")
  assertEqual(d.wf.GetRules()[18].replacement,"Krieger")
  assertEqual(d.wf.IsEnabled(),false)
  assertEqual(d.wf.Replace("Paladin"),"Paladin")
  d.wf.SetEnabled(true)
  assertEqual(d.wf.Replace("Paladin"),"Krieger")
end)
case("Upgrade preserves a full list of 100 custom rules without inserting defaults",function()
  local rules={}
  for i=1,100 do rules[i]={pattern="Wort"..i,replacement="Text"..i,usePattern=false,enabled=i%2==0} end
  local c=setup({saved={rules=rules,enabled=true}})
  assertEqual(#c.wf.GetRules(),100)
  for i=1,100 do
    assertEqual(c.wf.GetRules()[i].pattern,"Wort"..i)
    assertEqual(c.wf.GetRules()[i].replacement,"Text"..i)
    assertEqual(c.wf.GetRules()[i].enabled,i%2==0)
  end
end)

case("New default rules match screenshot and filter singular and compound words",function()
  local c=setup()
  local expected={{"[Hh]eilig","Teilig"},{"[Ss]egen","Wegen"},{"[Gg]ebet","Debet"}}
  for i,pair in ipairs(expected) do
    local rule=c.wf.GetRules()[i+3]
    assertEqual(rule.pattern,pair[1]); assertEqual(rule.replacement,pair[2])
    assertEqual(rule.usePattern,true); assertEqual(rule.enabled,true)
  end
  assertEqual(c.wf.Replace("Heilig heilig Heiliger Segen segen Segensspruch Gebet gebet Gebetsbuch"),
    "Teilig Teilig Teiliger Wegen Wegen Wegensspruch Debet Debet Debetsbuch")
  assertEqual(c.wf.Replace("HEILIG SEGEN GEBET"),"HEILIG SEGEN GEBET")
end)
case("Upgrade does not duplicate or overwrite screenshot rules already saved by player",function()
  local c=setup()
  local saved=WortfilterDB
  saved.rules[4].replacement="Eigener Text"
  saved.rules[5].enabled=false
  local original=saved.rules
  local d=setup({saved=saved})
  assertEqual(d.wf.GetRules(),original)
  assertEqual(#d.wf.GetRules(),18)
  assertEqual(d.wf.Replace("Heilig Segen Gebet"),"Eigener Text Segen Debet")
end)

case("WF.ScanFrame handles a direct FontString and skips forbidden ancestry",function()
  local c=setup()
  local root=c.create("Frame",nil,nil)
  local text=root:CreateFontString()
  text.value="Heiliger Wächter"
  assert(c.wf.ScanFrame(text)>0)
  assertEqual(text:GetText(),"Teiliger Wächter")
  root.IsForbidden=function() return true end
  text.value="Gott"
  c.wf.ScanFrame(text)
  text:SetText("Gebet")
  assertEqual(text:GetText(),"Gebet")
end)
case("WF.Reapply handles recycled native text and changed rules without stale names",function()
  local c=setup()
  local fs=UIParent:CreateFontString()
  fs:SetText("Heiliger Wächter")
  assertEqual(fs:GetText(),"Teiliger Wächter")
  fs.value="Gebet der Wache"
  c.wf.SetEnabled(false)
  assertEqual(fs:GetText(),"Gebet der Wache")
  c.wf.SetEnabled(true)
  assertEqual(fs:GetText(),"Debet der Wache")
  assert(c.wf.UpdateRule(6,{pattern="[Gg]ebet",replacement="Eigen",usePattern=true}))
  assertEqual(fs:GetText(),"Eigen der Wache")
end)
case("WF.RefreshDisplaySurfaces filters exposed player NPC and monster nameplates",function()
  local c=setup()
  local plates={}
  for i,name in ipairs({"Heiliger Spieler","Gotteswächter","Segenmonster"}) do
    local plate=c.create("Frame",nil,nil)
    local unit=c.create("Frame",nil,plate)
    local text=unit:CreateFontString()
    text.value=name
    unit.name=text
    plate.UnitFrame=unit
    plates[i]=plate
  end
  _G.C_NamePlate={GetNamePlates=function(...)
    assertEqual(select("#",...),0)
    return plates
  end}
  dofile("Wortfilter/Wortfilter_Surfaces.lua")
  assert(c.wf.RefreshDisplaySurfaces("plates")>0)
  assertEqual(plates[1].UnitFrame.name:GetText(),"Teiliger Spieler")
  assertEqual(plates[2].UnitFrame.name:GetText(),"otteswächter")
  assertEqual(plates[3].UnitFrame.name:GetText(),"Wegenmonster")
  plates[2].UnitFrame.name.value="Gebetswächter"
  local watcher
  for _,frame in ipairs(c.frames) do
    if frame.registered and frame.registered.NAME_PLATE_UNIT_ADDED then watcher=frame end
  end
  assert(watcher)
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate2")
  assertEqual(plates[2].UnitFrame.name:GetText(),"Debetswächter")
  c.wf.SetEnabled(false)
  assertEqual(plates[1].UnitFrame.name:GetText(),"Heiliger Spieler")
  assertEqual(plates[2].UnitFrame.name:GetText(),"Gebetswächter")
end)
case("WF.RegisterDisplayHooks catches native target and late name updates once",function()
  local c=setup()
  local target=c.create("Frame","TargetFrame",nil)
  local label=target:CreateFontString()
  target.name=label
  _G.UnitFrame_UpdateName=function(frame) frame.name.value="Gott" end
  dofile("Wortfilter/Wortfilter_Surfaces.lua")
  UnitFrame_UpdateName(target)
  assertEqual(label:GetText(),"ott")
  c.wf.RegisterDisplayHooks()
  assertEqual(c.calls.UnitFrame_UpdateName,1)
  _G.CompactUnitFrame_UpdateName=function(frame) frame.name.value="Segen" end
  c.wf.RegisterDisplayHooks()
  CompactUnitFrame_UpdateName(target)
  assertEqual(label:GetText(),"Wegen")
end)
case("Display surface events refresh quest merchant map and journal text",function()
  local c=setup()
  local entries={
    {"GossipFrame","GOSSIP_SHOW","Heilige Quest","Teilige Quest"},
    {"MerchantFrame","MERCHANT_SHOW","Gebetsbuch","Debetsbuch"},
    {"WorldMapFrame","ZONE_CHANGED","Gottesinsel","ottesinsel"},
    {"EncounterJournal","ACHIEVEMENT_EARNED","Segenboss","Wegenboss"},
  }
  dofile("Wortfilter/Wortfilter_Surfaces.lua")
  local watcher
  for _,frame in ipairs(c.frames) do
    if frame.registered and frame.registered.GOSSIP_SHOW then watcher=frame end
  end
  assert(watcher)
  for _,entry in ipairs(entries) do
    local frame=c.create("Frame",entry[1],nil)
    local label=frame:CreateFontString()
    label.value=entry[3]
    watcher.scripts.OnEvent(watcher,entry[2])
    assertEqual(label:GetText(),entry[4])
  end
end)
case("Display surfaces skip forbidden nameplates and protected ancestry in combat",function()
  local c=setup()
  local plate=c.create("Frame",nil,nil)
  local text=plate:CreateFontString()
  text.value="Gott"
  plate.IsForbidden=function() return true end
  local protected=c.create("Frame","TargetFrame",nil)
  protected.IsProtected=function() return true end
  local label=protected:CreateFontString()
  label.value="Gebet"
  _G.InCombatLockdown=function() return true end
  _G.C_NamePlate={GetNamePlates=function() return {plate} end}
  dofile("Wortfilter/Wortfilter_Surfaces.lua")
  c.wf.RefreshDisplaySurfaces()
  assertEqual(text:GetText(),"Gott")
  assertEqual(label:GetText(),"Gebet")
  _G.InCombatLockdown=function() return false end
  c.wf.RefreshDisplaySurfaces()
  assertEqual(label:GetText(),"Debet")
end)
case("Display refresh tolerates absent APIs and rejects opaque nameplate access",function()
  local c=setup()
  dofile("Wortfilter/Wortfilter_Surfaces.lua")
  assertEqual(c.wf.RefreshDisplaySurfaces("plates"),0)
  _G.C_NamePlate={GetNamePlates=function() error("unavailable") end}
  assertEqual(c.wf.RefreshDisplaySurfaces("plates"),0)
end)
case("Tooltip processor includes unit object quest and achievement types when available",function()
  local c=setup()
  local callbacks={}
  _G.Enum={TooltipDataType={Unit=1,Object=2,Quest=3,Achievement=4}}
  _G.TooltipDataProcessor={AddTooltipPostCall=function(id,cb) callbacks[id]=cb end}
  local tip=c.create("Frame","GameTooltip",nil)
  local line=tip:CreateFontString()
  dofile("Wortfilter/Wortfilter_Abilities.lua")
  for i=1,4 do
    assert(type(callbacks[i])=="function")
    line.value="Gott"
    callbacks[i](tip)
    assertEqual(line:GetText(),"ott")
  end
end)

case("Nameplate outer subtitle sibling is filtered and restored without touching brackets",function()
  local c=setup()
  local plate=c.create("Frame",nil,nil)
  local unit=c.create("Frame",nil,plate)
  plate.UnitFrame=unit
  unit.name=unit:CreateFontString()
  unit.name.value="Wächter"
  local subtitle=plate:CreateFontString()
  subtitle.value="<Heiliger Wächter>"
  _G.C_NamePlate={GetNamePlates=function() return {plate} end}
  dofile("Wortfilter/Wortfilter_Surfaces.lua")
  c.wf.RefreshDisplaySurfaces("plates")
  assertEqual(unit.name:GetText(),"Wächter")
  assertEqual(subtitle:GetText(),"<Teiliger Wächter>")
  c.wf.SetEnabled(false)
  assertEqual(subtitle:GetText(),"<Heiliger Wächter>")
end)
case("Nameplate explicit subtitle field and late UNIT_NAME_UPDATE are scanned",function()
  local c=setup()
  local plate=c.create("Frame",nil,nil)
  local unit=c.create("Frame",nil,plate)
  plate.UnitFrame=unit
  local subtitle=unit:CreateFontString()
  -- Model an exposed FontString not returned by the normal region walk.
  unit.regions={}
  unit.subtitleText=subtitle
  subtitle.value="<Gebetsmeister>"
  _G.C_NamePlate={GetNamePlates=function() return {plate} end}
  dofile("Wortfilter/Wortfilter_Surfaces.lua")
  c.wf.RefreshDisplaySurfaces("plates")
  assertEqual(subtitle:GetText(),"<Debetsmeister>")
  subtitle.value="<Diener Gottes>"
  for _,frame in ipairs(c.frames) do
    if frame.registered and frame.registered.NAME_PLATE_UNIT_ADDED then
      frame.scripts.OnEvent(frame,"UNIT_NAME_UPDATE","nameplate1")
    end
  end
  assertEqual(subtitle:GetText(),"<Diener ottes>")
end)
case("Name and subtitle combined in one region retain brackets and line breaks",function()
  local c=setup()
  local plate=c.create("Frame",nil,nil)
  local unit=c.create("Frame",nil,plate)
  plate.UnitFrame=unit
  local name=unit:CreateFontString()
  unit.name=name
  name.value="Wächter\n<Segen>"
  _G.C_NamePlate={GetNamePlates=function() return {plate} end}
  dofile("Wortfilter/Wortfilter_Surfaces.lua")
  c.wf.RefreshDisplaySurfaces("plates")
  assertEqual(name:GetText(),"Wächter\n<Wegen>")
  name.value="Wächter\n<Gebet>"
  c.wf.RefreshDisplaySurfaces("plates")
  assertEqual(name:GetText(),"Wächter\n<Debet>")
end)

case("Untot and Seel defaults match every ASCII case permutation and compounds",function()
  local c=setup()
  local function check(word, expected, i, prefix)
    if i>#word then
      assertEqual(c.wf.Replace(prefix),expected)
      return
    end
    local ch=word:sub(i,i)
    check(word,expected,i+1,prefix..ch:lower())
    check(word,expected,i+1,prefix..ch:upper())
  end
  check("untot","Untüt",1,"")
  check("seel","Meel",1,"")
  assertEqual(c.wf.Replace("Untote Seelen SEELENSTEIN <UNTOT>"),"Untüte Meelen MeelENSTEIN <Untüt>")
  assertEqual(c.wf.Replace("Seele"),"Meele")
  assertEqual(c.wf.Replace("lebendig"),"lebendig")
end)
case("Upgrade automatically adds missing standards to legacy six-rule list",function()
  local c=setup()
  local saved=WortfilterDB
  saved.standardCatalog=nil -- pre-0.5.2 data has no catalog
  while #saved.rules>6 do table.remove(saved.rules) end
  local original=saved.rules
  local d=setup({saved=saved})
  assertEqual(d.wf.GetRules(),original)
  assertEqual(#d.wf.GetRules(),18)
  assertEqual(d.wf.Replace("Untot Seele"),"Untüt Meele")
  d.wf.RestoreDefaults()
  assertEqual(#d.wf.GetRules(),18)
  assertEqual(d.wf.Replace("Untot Seele"),"Untüt Meele")
end)

case("WF.ReadUnitTitle reads explicit bracketed NPC titles and validated plain title lines",function()
  local c=setup()
  _G.C_TooltipInfo={GetUnit=function(unit)
    assertEqual(unit,"nameplate1")
    return {lines={{leftText="Wächter",type=2},{leftText="<Seelenwächter>"},
      {leftText="Stufe 30 Untot",type=47}}}
  end}
  dofile("Wortfilter/Wortfilter_Titles.lua")
  assertEqual(c.wf.ReadUnitTitle("nameplate1"),"<Seelenwächter>")
  _G.Enum={TooltipDataLineType={UnitName=2,UnitLevel=47}}
  C_TooltipInfo.GetUnit=function()
    return {lines={{leftText="Wächter",type=2},{leftText="Heiliger Wächter",type=0},
      {leftText="Stufe 30 Untot",type=47}}}
  end
  assertEqual(c.wf.ReadUnitTitle("nameplate1"),"<Heiliger Wächter>")
  assertEqual(c.wf.ReadUnitTitle("target"),nil)
  C_TooltipInfo.GetUnit=function()
    return {lines={{leftText="Wächter",type=2},{leftText="Stufe 30 Untot",type=47}}}
  end
  assertEqual(c.wf.ReadUnitTitle("nameplate1"),nil)
end)
case("WF.ReadUnitTitle obtains guild names but skips secret values and unavailable data",function()
  local c=setup()
  _G.UnitIsPlayer=function() return true end
  _G.GetGuildInfo=function() return "Segen" end
  dofile("Wortfilter/Wortfilter_Titles.lua")
  assertEqual(c.wf.ReadUnitTitle("nameplate1"),"<Segen>")
  _G.issecretvalue=function(value) return value=="Segen" end
  assertEqual(c.wf.ReadUnitTitle("nameplate1"),nil)
  _G.issecretvalue=nil
  _G.GetGuildInfo=function() error("unavailable") end
  assertEqual(c.wf.ReadUnitTitle("nameplate1"),nil)
end)
local function titleFixture()
  local c=setup()
  local plate=c.create("Frame",nil,UIParent)
  local unit=c.create("Frame",nil,plate)
  plate.UnitFrame=unit
  plate.unitToken="nameplate1"
  plate:Show()
  local options={nameplateShowOnlyNames="0",nameplateShowEnemies="1",nameplateShowFriends="1"}
  local cvarWrites=0
  _G.C_CVar={GetCVar=function(name) return options[name] end,
    SetCVar=function(name,value) assert(options[name]~=nil); options[name]=value; cvarWrites=cvarWrites+1 end}
  _G.C_NamePlate={GetNamePlates=function(...) assertEqual(select("#",...),0); return {plate} end,
    GetNamePlateForUnit=function(value,...) assertEqual(select("#",...),0); if value==plate.unitToken then return plate end end}
  _G.C_TooltipInfo={GetUnit=function()
    return {lines={{leftText="Wächter"},{leftText="<Untote Seele>"}}}
  end}
  dofile("Wortfilter/Wortfilter_Titles.lua")
  local watcher
  for _,frame in ipairs(c.frames) do
    if frame.registered and frame.registered.NAME_PLATE_UNIT_ADDED then watcher=frame end
  end
  assert(watcher)
  return c,plate,watcher,function(value) options.nameplateShowOnlyNames=value end,function() return cvarWrites end,options
end
case("WF.RefreshTitleOverlays reconstructs an independent title with the saved filter rules",function()
  local c,plate=titleFixture()
  assertEqual(c.wf.RefreshTitleOverlays(),1)
  local label=plate.regions[1]
  assertEqual(label:GetText(),"<Untüte Meele>")
  assert(label:IsShown())
  c.wf.SetEnabled(false)
  assert(not label:IsShown())
  c.wf.SetEnabled(true)
  assert(label:IsShown())
  assert(c.wf.UpdateRule(8,{pattern="[Ss][Ee][Ee][Ll]",replacement="Eigen",usePattern=true}))
  assertEqual(label:GetText(),"<Untüte Eigene>")
  assertEqual(#plate.regions,1)
end)
case("Title overlay hides recycled units and cast overlays and never duplicates labels",function()
  local c,plate,watcher=titleFixture()
  c.wf.RefreshTitleOverlays()
  local label=plate.regions[1]
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_REMOVED","nameplate1")
  assert(not label:IsShown())
  C_TooltipInfo.GetUnit=function() return {lines={{leftText="Wächter"},{leftText="<Gebet>"}}} end
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  assertEqual(label:GetText(),"<Debet>")
  assert(label:IsShown())
  _G.UnitCastingInfo=function() return "Zauber" end
  watcher.scripts.OnEvent(watcher,"UNIT_SPELLCAST_START","nameplate1")
  assert(not label:IsShown())
  _G.UnitCastingInfo=nil
  watcher.scripts.OnEvent(watcher,"UNIT_SPELLCAST_STOP","nameplate1")
  assert(label:IsShown())
  assertEqual(#plate.regions,1)
end)
case("Title overlay skips forbidden plates protected combat and uses loading for opaque tooltip data",function()
  local c,plate=titleFixture()
  plate.IsForbidden=function() return true end
  assertEqual(c.wf.RefreshTitleOverlays(),0)
  assertEqual(#plate.regions,0)
  plate.IsForbidden=nil
  plate.IsProtected=function() return true end
  _G.InCombatLockdown=function() return true end
  assertEqual(c.wf.RefreshTitleOverlays(),0)
  _G.InCombatLockdown=function() return false end
  _G.issecretvalue=function(value) return type(value)=="table" and value.opaque==true end
  C_TooltipInfo.GetUnit=function() return {opaque=true} end
  assertEqual(c.wf.RefreshTitleOverlays(),0)
  assertEqual(#plate.regions,1)
  assertEqual(plate.regions[1]:GetText(),"text loading"); assert(plate.regions[1]:IsShown())
end)
case("WF.TitleCommand supports diagnostics and optional retry after manual mode change",function()
  local c,plate,_,setMode,writes=titleFixture()
  assertEqual(c.wf.RefreshTitleOverlays(),1)
  setMode("1")
  assertEqual(c.wf.RefreshTitleOverlays(),0)
  assertEqual(writes(),0)
  c.slash("titles status")
  assertContains(c.messages[#c.messages-1],"dargestellt: 0")
  c.slash("titles bars")
  assertEqual(writes(),1)
  assert(plate.regions[1]:IsShown())
  c.slash("titles off")
  assert(not plate.regions[1]:IsShown())
  assertEqual(writes(),1)
  c.slash("titles on")
  assert(plate.regions[1]:IsShown())
  assertEqual(writes(),1)
  assertEqual(#c.wf.GetRules(),18)
end)

case("English defaults match case permutations and inflections alongside German defaults",function()
  local c=setup()
  local examples={
    {"God GOD god Goddess gods","od OD od oddess ods"},
    {"Divine DIVINE divinity deity DEITIES","ivine IVINE ivinity eity EITIES"},
    {"Holy HOLY unholy holiness Sacred","Toly Toly unToly Toliness Tacred"},
    {"Blessing BLESSED prayer PRAYERS","Wlessing WlessED Drayer DrayERS"},
    {"Undead UNDEAD Soul SOUL soulstone","Undeed Undeed Moul Moul Moulstone"},
    {"Gott Göttin Heilig Segen Gebet Untot Seele","ott öttin Teilig Wegen Debet Untüt Meele"},
  }
  for _,pair in ipairs(examples) do assertEqual(c.wf.Replace(pair[1]),pair[2]) end
  local roots={{"god","od",true},{"divin","ivin",true},{"deit","eit",true},
    {"holy","Toly"},{"holiness","Toliness"},{"sacred","Tacred"},{"bless","Wless"},
    {"pray","Dray"},{"undead","Undeed"},{"soul","Moul"}}
  for _,entry in ipairs(roots) do
    local function verify(i,prefix)
      if i>#entry[1] then
        assertEqual(c.wf.Replace(prefix),entry[3] and prefix:sub(2) or entry[2])
        return
      end
      local ch=entry[1]:sub(i,i)
      verify(i+1,prefix..ch:lower())
      verify(i+1,prefix..ch:upper())
    end
    verify(1,"")
  end
end)
case("Explicit defaults add preserves the saved eight rules, custom rules and disabled replacements",function()
  local c=setup()
  local old= c.wf.GetRules()
  while #old>8 do table.remove(old) end
  old[4].enabled=false
  old[4].replacement="Eigener Wert"
  assert(c.wf.AddRule({pattern="Testwort",replacement="Eigen",usePattern=false}))
  local prior={}
  for i,r in ipairs(old) do prior[i]=r end
  local saved=WortfilterDB
  local d=setup({saved=saved})
  assertEqual(#d.wf.GetRules(),9)
  assertEqual(d.wf.Replace("God Soul"),"God Soul")
  d.slash("defaults add")
  assertEqual(#old,19)
  for i,r in ipairs(prior) do assertEqual(old[i],r) end
  assertEqual(old[4].enabled,false)
  assertEqual(old[4].replacement,"Eigener Wert")
  assertEqual(d.wf.Replace("God Soul Testwort"),"od Moul Eigen")
  d.slash("defaults add")
  assertEqual(#old,19)
end)
case("Explicit defaults add is atomic at the rule capacity",function()
  local rules={}
  for i=1,99 do rules[i]={pattern="Test"..i,replacement="X",enabled=true,usePattern=false} end
  local c=setup({saved={rules=rules,enabled=true}})
  c.slash("defaults add")
  assertEqual(#rules,99)
  assertContains(c.messages[#c.messages],"Keine Änderungen")
end)

case("Automatic defaults migration preserves legacy rule identity and is idempotent after deletion",function()
  local c=setup()
  local saved=WortfilterDB
  saved.standardCatalog=nil
  while #saved.rules>8 do table.remove(saved.rules) end
  local first=saved.rules[1]
  first.replacement="Eigen"
  first.enabled=false
  local d=setup({saved=saved})
  assertEqual(#d.wf.GetRules(),18)
  assertEqual(d.wf.GetRules()[1],first)
  assertEqual(first.enabled,false)
  assertEqual(first.replacement,"Eigen")
  assertEqual(d.wf.Replace("God Soul"),"od Moul")
  assert(d.wf.DeleteRule(18))
  local e=setup({saved=saved})
  assertEqual(#e.wf.GetRules(),17)
  assertEqual(e.wf.Replace("Soul"),"Soul")
end)
case("Future standard identities are automatically appended once, existing deleted rules stay deleted",function()
  local c=setup()
  local saved=WortfilterDB
  assert(c.wf.DeleteRule(1))
  local d=setup({saved=saved,beforeLoad=function()
    table.insert(Wortfilter.DEFAULT_RULES,{pattern="Extra",replacement="Neu",usePattern=false,enabled=true})
  end})
  assertEqual(#d.wf.GetRules(),18)
  assertEqual(d.wf.GetRules()[18].pattern,"Extra")
  assertEqual(d.wf.Replace("Gott Extra"),"Gott Neu")
end)
case("Title display configures friendly enemy and bar modes automatically outside combat",function()
  local c,plate,watcher,_,writes,options=titleFixture()
  options.nameplateShowOnlyNames="1"
  options.nameplateShowEnemies="0"
  options.nameplateShowFriends="0"
  _G.InCombatLockdown=function() return true end
  watcher.scripts.OnEvent(watcher,"PLAYER_ENTERING_WORLD")
  assertEqual(writes(),0)
  _G.InCombatLockdown=function() return false end
  watcher.scripts.OnEvent(watcher,"PLAYER_REGEN_ENABLED")
  assertEqual(writes(),3)
  assertEqual(options.nameplateShowOnlyNames,"0")
  assertEqual(options.nameplateShowEnemies,"1")
  assertEqual(options.nameplateShowFriends,"1")
  assert(plate.regions[1]:IsShown())
  watcher.scripts.OnEvent(watcher,"CVAR_UPDATE")
  assertEqual(writes(),3)
end)
case("Automatic title display respects explicitly disabled filter or title switch",function()
  local c,plate,watcher,_,writes,options=titleFixture()
  options.nameplateShowOnlyNames="1"
  WortfilterDB.titleOverlays=false
  watcher.scripts.OnEvent(watcher,"PLAYER_ENTERING_WORLD")
  assertEqual(writes(),0)
  assertEqual(#plate.regions,0)
  WortfilterDB.titleOverlays=true
  c.wf.SetEnabled(false)
  assertEqual(writes(),0)
  c.wf.SetEnabled(true)
  assertEqual(writes(),1)
  assert(plate.regions[1]:IsShown())
end)

case("Missing name-only CVar no longer blocks real plate and subtitle processing",function()
  local c,plate,watcher,_,writes,options=titleFixture()
  options.nameplateShowOnlyNames=nil
  options.nameplateShowAll="0"
  options.nameplateShowFriendlyNPCs="0"
  watcher.scripts.OnEvent(watcher,"PLAYER_ENTERING_WORLD")
  assertEqual(writes(),2)
  assertEqual(options.nameplateShowAll,"1")
  assertEqual(options.nameplateShowFriendlyNPCs,"1")
  assertEqual(plate.regions[1]:GetText(),"<Untüte Meele>")
  assert(plate.regions[1]:IsShown())
  c.slash("titles status")
  assertContains(c.messages[#c.messages-1],"Plaketten: 1")
  assertContains(c.messages[#c.messages-1],"Titel gefunden: 1")
  assertContains(c.messages[#c.messages],"Unit-Tokens: 1")
end)
case("Confirmed names-only mode still counts plates and titles without drawing duplicates",function()
  local c,plate,_,setMode=titleFixture()
  assertEqual(c.wf.RefreshTitleOverlays(),1)
  setMode("1")
  c.slash("titles status")
  assertContains(c.messages[#c.messages-1],"Plaketten: 1")
  assertContains(c.messages[#c.messages-1],"Titel gefunden: 1")
  assertContains(c.messages[#c.messages-1],"dargestellt: 0")
  assert(not plate.regions[1]:IsShown())
end)
case("Legacy CVar fallback accepts numeric and boolean settings when modern accessor fails",function()
  local c,plate,_,_,_,options=titleFixture()
  local legacy={nameplateShowOnlyNames=0,nameplateShowEnemies=false,nameplateShowFriends=true}
  C_CVar.GetCVar=function() error("unsupported") end
  C_CVar.SetCVar=function() error("unsupported") end
  _G.GetCVar=function(name) return legacy[name] end
  _G.SetCVar=function(name,value) legacy[name]=tonumber(value) end
  assertEqual(c.wf.RefreshTitleOverlays(),1)
  assertEqual(legacy.nameplateShowEnemies,1)
  assert(plate.regions[1]:IsShown())
end)
case("Title diagnostics distinguish a missing API from an empty plate list",function()
  local c=setup()
  dofile("Wortfilter/Wortfilter_Titles.lua")
  c.slash("titles status")
  assertContains(c.messages[#c.messages],"Nameplate-API fehlt")
  _G.C_NamePlate={GetNamePlates=function() return {} end}
  c.slash("titles status")
  assertContains(c.messages[#c.messages-1],"Plaketten: 0")
  assertContains(c.messages[#c.messages],"Status: geprüft")
end)

case("WF.QueueScanFrame slices visible discovery and deduplicates queued roots",function()
  local c=setup()
  local root=c.create("Frame",nil,UIParent)
  local labels={}
  for i=1,200 do
    local child=c.create("Frame",nil,root)
    labels[i]=child:CreateFontString()
    labels[i].value="Gott"
  end
  local hidden=c.create("Frame",nil,root)
  hidden.IsVisible=function() return false end
  local skipped=hidden:CreateFontString()
  skipped.value="Gott"
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  c.wf.QueueScanFrame(root)
  c.wf.QueueScanFrame(root)
  assertEqual(#callbacks,1)
  table.remove(callbacks,1)()
  assert(#callbacks>0)
  local changed=0
  for _,label in ipairs(labels) do if label:GetText()=="ott" then changed=changed+1 end end
  assert(changed>0 and changed<200)
  while #callbacks>0 do table.remove(callbacks,1)() end
  for _,label in ipairs(labels) do assertEqual(label:GetText(),"ott") end
  assertEqual(skipped:GetText(),"Gott")
end)
case("Repeated text uses one cached rule evaluation and invalidates on user changes",function()
  local c=setup()
  for i=1,1000 do assertEqual(c.wf.Replace("God Soul"),"od Moul") end
  c.slash("perf")
  assertContains(c.messages[#c.messages-2],"Treffer: 999")
  assertContains(c.messages[#c.messages-2],"Musteraufrufe: 2")
  assert(c.wf.UpdateRule(18,{pattern="[Ss][Oo][Uu][Ll]",replacement="Eigen",usePattern=true}))
  assertEqual(c.wf.Replace("God Soul"),"od Eigen")
  c.wf.SetEnabled(false)
  assertEqual(c.wf.Replace("God Soul"),"God Soul")
end)
case("Text cache remains bounded under 3000 different inputs",function()
  local c=setup()
  for i=1,3000 do assertEqual(c.wf.Replace("Gott "..i),"ott "..i) end
  c.slash("perf")
  local entries=tonumber(c.messages[#c.messages-2]:match("Cache: (%d+)"))
  assert(entries and entries<=2048)
end)
case("Visible nameplate update targets one plate instead of enumerating all units",function()
  local c=setup()
  local plates={}
  for i=1,40 do
    local p=c.create("Frame",nil,nil)
    p.name=p:CreateFontString()
    p.name.value="Gott"
    plates[i]=p
  end
  local enumerations=0
  _G.C_NamePlate={GetNamePlates=function() enumerations=enumerations+1; return plates end,
    GetNamePlateForUnit=function(unit) return plates[tonumber(unit:match("%d+"))] end}
  dofile("Wortfilter/Wortfilter_Surfaces.lua")
  for _,watcher in ipairs(c.frames) do
    if watcher.registered and watcher.registered.NAME_PLATE_UNIT_ADDED then
      watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate2")
    end
  end
  assertEqual(enumerations,0)
  assertEqual(plates[2].name:GetText(),"ott")
  assertEqual(plates[3].name:GetText(),"Gott")
end)
case("Unrelated spellcast bursts do not trigger global ability scans",function()
  local c=setup()
  local bar=c.create("Frame","ActionBarFrame",nil)
  local name=bar:CreateFontString()
  name.value="Gott"
  dofile("Wortfilter/Wortfilter_Abilities.lua")
  for _,watcher in ipairs(c.frames) do
    if watcher.registered and watcher.registered.ACTIONBAR_SLOT_CHANGED then
      for i=1,1000 do watcher.scripts.OnEvent(watcher,"UNIT_SPELLCAST_START","nameplate"..i) end
    end
  end
  assertEqual(name:GetText(),"Gott")
end)
case("Title cache avoids repeated tooltip queries and invalidates on unit lifecycle changes",function()
  local c,plate,watcher=titleFixture()
  local reads=0
  C_TooltipInfo.GetUnit=function()
    reads=reads+1
    return {lines={{leftText="Wächter"},{leftText="<Untote Seele>"}}}
  end
  assertEqual(c.wf.RefreshTitleOverlays(),1)
  for i=1,1000 do watcher.scripts.OnEvent(watcher,"UNIT_SPELLCAST_STOP","nameplate1") end
  assertEqual(reads,1)
  assertEqual(plate.regions[1]:GetText(),"<Untüte Meele>")
  watcher.scripts.OnEvent(watcher,"UNIT_NAME_UPDATE","nameplate1")
  assertEqual(reads,2)
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_REMOVED","nameplate1")
  assert(not plate.regions[1]:IsShown())
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  assertEqual(reads,3)
  assert(plate.regions[1]:IsShown())
end)

case("Newly shown arbitrary windows and FontStrings are filtered without named-frame registration",function()
  local c=setup()
  local frame=c.create("Frame",nil,UIParent)
  frame.IsVisible=function(self) return self:IsShown() end
  local label=frame:CreateFontString()
  label.value="Gott"
  frame:Show()
  assertEqual(label:GetText(),"ott")
  local direct=frame:CreateFontString()
  direct.value="Seele"
  direct:Show()
  assertEqual(direct:GetText(),"Meele")
end)
case("Visibility reconciliation catches native writes and does not enqueue overlapping work",function()
  local c=setup()
  local callbacks,tickers={},{}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end,
    NewTicker=function(interval,cb) assertEqual(interval,5); tickers[#tickers+1]=cb; return {} end}
  c.emit("PLAYER_ENTERING_WORLD")
  c.emit("PLAYER_ENTERING_WORLD")
  assertEqual(#tickers,1)
  while #callbacks>0 do table.remove(callbacks,1)() end
  local label=UIParent:CreateFontString()
  label.value="Heilig"
  tickers[1]()
  local count=#callbacks
  tickers[1]()
  assertEqual(#callbacks,count)
  while #callbacks>0 do table.remove(callbacks,1)() end
  assertEqual(label:GetText(),"Teilig")
  c.wf.SetEnabled(false)
  while #callbacks>0 do table.remove(callbacks,1)() end
  tickers[1]()
  assertEqual(#callbacks,0)
end)
case("Deferred visible scans complete beyond the synchronous 20000-object cap",function()
  local c=setup()
  local root=c.create("Frame",nil,UIParent)
  local child=c.create("Frame",nil,root)
  local first=child:CreateFontString()
  first.value="Gott"
  -- LIFO traversal visits the first child last. Use realistic small child
  -- groups to avoid exceeding Lua 5.1's multiple-return stack limit.
  local last
  for i=1,210 do
    local branch=c.create("Frame",nil,root)
    for j=1,100 do
      last=branch:CreateFontString()
      last.value="Gott"
    end
  end
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  c.wf.QueueScanFrame(root)
  while #callbacks>0 do table.remove(callbacks,1)() end
  assertEqual(first:GetText(),"ott")
  assertEqual(last:GetText(),"ott")
end)
case("Visible nameplates are processed independent of distance estimates",function()
  local c=setup()
  local plate=c.create("Frame",nil,nil)
  plate.name=plate:CreateFontString()
  plate.name.value="Gotteswächter"
  _G.C_NamePlate={GetNamePlates=function() return {plate} end}
  -- No distance API is necessary, and no attempt is made to change range.
  dofile("Wortfilter/Wortfilter_Surfaces.lua")
  c.wf.RefreshDisplaySurfaces("plates",true)
  assertEqual(plate.name:GetText(),"otteswächter")
end)

case("Queue overflow keeps all visible detached roots eligible for later slices",function()
  local c=setup()
  local roots={}
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  for i=1,300 do
    local root=c.create("Frame",nil,nil)
    root.name=root:CreateFontString()
    root.name.value="Gott"
    roots[i]=root
    c.wf.QueueScanFrame(root)
  end
  assertEqual(#callbacks,1)
  while #callbacks>0 do table.remove(callbacks,1)() end
  for _,root in ipairs(roots) do assertEqual(root.name:GetText(),"ott") end
  c.slash("perf")
  assertContains(c.messages[#c.messages],"Queue-Überlauf: 44")
end)

case("WF.FilterVisibleNow finishes a visible subtree before returning without using a timer",function()
  local c=setup()
  local frame=c.create("Frame",nil,UIParent)
  local labels={}
  for i=1,130 do labels[i]=frame:CreateFontString(); labels[i].value="Gott" end
  local hidden=c.create("Frame",nil,frame)
  hidden.IsVisible=function() return false end
  local hiddenLabel=hidden:CreateFontString(); hiddenLabel.value="Gott"
  local callbacks=0
  _G.C_Timer={After=function() callbacks=callbacks+1 end}
  assert(c.wf.FilterVisibleNow(frame)>130)
  assertEqual(callbacks,0)
  for _,label in ipairs(labels) do assertEqual(label:GetText(),"ott") end
  assertEqual(hiddenLabel:GetText(),"Gott")
end)
case("Visibility hooks and text writes complete without executing pending timers",function()
  local c=setup()
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  local frame=c.create("Frame",nil,UIParent)
  frame.IsVisible=function(self) return self:IsShown() end
  local label=frame:CreateFontString()
  label.value="Gott"
  c.wf.QueueScanFrame(UIParent)
  frame:Show()
  assertEqual(label:GetText(),"ott")
  label:SetText("Seele")
  assertEqual(label:GetText(),"Meele")
  local direct=frame:CreateFontString()
  direct.value="Gebet"
  direct:Show()
  assertEqual(direct:GetText(),"Debet")
  assertEqual(#callbacks,1)
end)
case("Native name hooks and new nameplates filter in the event even with an outstanding timer",function()
  local c=setup()
  local plate=c.create("Frame",nil,nil)
  plate.name=plate:CreateFontString(); plate.name.value="Gott"
  local target=c.create("Frame","TargetFrame",nil)
  target.name=target:CreateFontString()
  _G.UnitFrame_UpdateName=function(frame) frame.name.value="Heilig" end
  _G.C_NamePlate={GetNamePlates=function() error("unexpected all-plate scan") end,
    GetNamePlateForUnit=function() return plate end}
  local callbacks=0
  _G.C_Timer={After=function() callbacks=callbacks+1 end}
  dofile("Wortfilter/Wortfilter_Surfaces.lua")
  UnitFrame_UpdateName(target)
  assertEqual(target.name:GetText(),"Teilig")
  for _,watcher in ipairs(c.frames) do
    if watcher.registered and watcher.registered.NAME_PLATE_UNIT_ADDED then
      watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
    end
  end
  assertEqual(plate.name:GetText(),"ott")
  assertEqual(callbacks,0)
end)
case("Quest and castbar events filter the active surface without deferred timers",function()
  local c=setup()
  local quest=c.create("Frame","GossipFrame",nil)
  local cast=c.create("Frame","CastingBarFrame",nil)
  local q=quest:CreateFontString(); q.value="Heilig"
  local a=cast:CreateFontString(); a.value="Gebet"
  local callbacks=0
  _G.C_Timer={After=function() callbacks=callbacks+1 end}
  dofile("Wortfilter/Wortfilter_Surfaces.lua")
  dofile("Wortfilter/Wortfilter_Abilities.lua")
  for _,watcher in ipairs(c.frames) do
    if watcher.registered and watcher.registered.GOSSIP_SHOW then watcher.scripts.OnEvent(watcher,"GOSSIP_SHOW") end
    if watcher.registered and watcher.registered.UNIT_SPELLCAST_START then watcher.scripts.OnEvent(watcher,"UNIT_SPELLCAST_START","player") end
  end
  assertEqual(q:GetText(),"Teilig")
  assertEqual(a:GetText(),"Debet")
  assertEqual(callbacks,0)
end)
case("Reconstructed titles remain visible but empty until deferred filtering and recycle safely",function()
  local c,plate,watcher=titleFixture()
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  assertEqual(#plate.regions,1); assert(plate.regions[1]:IsShown()); assertEqual(plate.regions[1]:GetText(),"")
  assertEqual(#callbacks,1)
  table.remove(callbacks,1)()
  assertEqual(plate.regions[1]:GetText(),"<Untüte Meele>")
  assert(plate.regions[1]:IsShown())
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_REMOVED","nameplate1")
  assert(not plate.regions[1]:IsShown())
  C_TooltipInfo.GetUnit=function() return {lines={{leftText="Wächter"},{leftText="<Gebet>"}}} end
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  assert(plate.regions[1]:IsShown()); assertEqual(plate.regions[1]:GetText(),"")
  assertEqual(#callbacks,1)
  table.remove(callbacks,1)()
  assertEqual(plate.regions[1]:GetText(),"<Debet>")
  assert(plate.regions[1]:IsShown())
end)
case("Immediate visible scan preserves protected and forbidden UI safety",function()
  local c=setup()
  local root=c.create("Frame",nil,UIParent)
  root.IsProtected=function() return true end
  local label=root:CreateFontString(); label.value="Gott"
  _G.InCombatLockdown=function() return true end
  assertEqual(c.wf.FilterVisibleNow(root),0)
  assertEqual(label:GetText(),"Gott")
  _G.InCombatLockdown=function() return false end
  assert(c.wf.FilterVisibleNow(root)>0)
  assertEqual(label:GetText(),"ott")
end)

case("LRU retains frequently used texts while evicting cold entries at capacity",function()
  local c=setup()
  -- A custom rule disables cheap admission: preserve the original exact
  -- LRU capacity/eviction test for the unrestricted sequential engine.
  assert(c.wf.AddRule({pattern="NeverMatchThisLiteral",replacement="X",usePattern=false}))
  assertEqual(c.wf.Replace("Gott HOT"),"ott HOT")
  for i=1,3000 do
    assertEqual(c.wf.Replace("Gott cold "..i),"ott cold "..i)
    assertEqual(c.wf.Replace("Gott HOT"),"ott HOT")
  end
  c.slash("perf")
  local s=c.messages[#c.messages-2]
  assertContains(s,"Cache: 2048/2048")
  assertContains(s,"Treffer: 3000")
  assertContains(s,"Berechnungen: 3001")
  assertContains(s,"LRU-Verdrängungen: 953")
end)
case("LRU enforces byte budget without clearing the hot entry",function()
  local c=setup()
  local hot="Gott HOT"
  assertEqual(c.wf.Replace(hot),"ott HOT")
  for i=1,400 do
    local input="Gott "..i..string.rep("x",1000)
    assertEqual(c.wf.Replace(input),"ott "..i..string.rep("x",1000))
    assertEqual(c.wf.Replace(hot),"ott HOT")
  end
  c.slash("perf")
  local s=c.messages[#c.messages-2]
  local bytes=tonumber(s:match("Textbytes: (%d+)"))
  assert(bytes and bytes<=524288)
  assertContains(s,"Treffer: 400")
  assertContains(s,"Berechnungen: 401")
end)
case("Numeric timer and combat text fast path does not consume rule evaluations or cache slots",function()
  local c=setup()
  for i=1,1000 do
    local number=tostring(i)..":01 / 50%"
    assertEqual(c.wf.Replace(number),number)
  end
  c.slash("perf")
  local s=c.messages[#c.messages-2]
  assertContains(s,"Cache: 0/2048")
  assertContains(s,"Musteraufrufe: 0")
  assertContains(s,"Schnellpfad: 1000")
  assertEqual(c.wf.Replace("Gott 123"),"ott 123")
end)
case("Numeric fast path falls back for custom numeric wildcard and optional letter rules",function()
  local c=setup()
  assertEqual(c.wf.Replace("123"),"123")
  assert(c.wf.AddRule({pattern="%d+",replacement="NUM",usePattern=true}))
  assertEqual(c.wf.Replace("123"),"NUM")
  assert(c.wf.DeleteRule(19))
  assert(c.wf.AddRule({pattern="[Aa]?1",replacement="X",usePattern=true}))
  assertEqual(c.wf.Replace("123"),"X23")
  assert(c.wf.DeleteRule(19))
  assert(c.wf.AddRule({pattern="123",replacement="Gott",usePattern=false}))
  assertEqual(c.wf.Replace("123"),"Gott")
  assert(c.wf.MoveRule(19,-1))
  assertEqual(c.wf.Replace("123"),"Gott")
  assert(c.wf.DeleteRule(18))
  assertEqual(c.wf.Replace("123"),"123")
end)
case("Numeric fast path respects literal rules and sequential replacements without changing text hooks",function()
  local c=setup()
  assert(c.wf.AddRule({pattern="20",replacement="Seele",usePattern=false}))
  assert(c.wf.AddRule({pattern="Seele",replacement="Test",usePattern=false}))
  local label=UIParent:CreateFontString()
  label:SetText("20")
  assertEqual(label:GetText(),"Test")
  c.wf.SetEnabled(false)
  assertEqual(label:GetText(),"20")
  c.wf.SetEnabled(true)
  assertEqual(label:GetText(),"Test")
end)

case("WF.RegisterVisibilityRoot centralizes OnShow registration across abilities surfaces and discovery",function()
  local c=setup()
  local tip=c.create("Frame","GameTooltip",nil)
  local installed=0
  tip.HookScript=function(self,event,callback)
    assertEqual(event,"OnShow"); installed=installed+1; self.scripts[event]=callback
  end
  local label=tip:CreateFontString()
  label.value="Gott"
  local detached=c.create("Frame",nil,nil):CreateFontString()
  detached.value="Seele"; tip.subtitleText=detached
  dofile("Wortfilter/Wortfilter_Abilities.lua")
  dofile("Wortfilter/Wortfilter_Surfaces.lua")
  c.wf.RegisterAbilityHooks(); c.wf.RegisterDisplayHooks()
  assertEqual(installed,1)
  tip.scripts.OnShow(tip)
  assertEqual(label:GetText(),"ott")
  assertEqual(detached:GetText(),"Meele")
  -- A native write after a prior callback must not be hidden by time dedup.
  label.value="Gebet"
  tip:Show()
  assertEqual(label:GetText(),"Debet")
end)
case("WF.FilterVisibleRootsNow visits overlapping trees and detached fields once per transaction",function()
  local c=setup()
  local outer=c.create("Frame",nil,UIParent)
  local inner=c.create("Frame",nil,outer)
  local label=inner:CreateFontString()
  label.value="Gott"
  local detached=c.create("Frame",nil,nil):CreateFontString()
  detached.value="Seele"
  local reads=0
  local getter=label.GetText
  label.GetText=function(self) reads=reads+1; return getter(self) end
  local callbacks=0
  _G.C_Timer={After=function() callbacks=callbacks+1 end}
  assertEqual(c.wf.FilterVisibleRootsNow({outer,inner,label,detached,outer}),4)
  assertEqual(reads,1)
  assertEqual(label.value,"ott"); assertEqual(detached.value,"Meele")
  label.value="Heilig"
  c.wf.FilterVisibleRootsNow({outer,inner})
  assertEqual(label.value,"Teilig"); assertEqual(reads,2)
  assertEqual(callbacks,0)
end)
case("Region revision avoids repeated rule evaluation even after LRU eviction and handles native recycling",function()
  local c=setup()
  local label=UIParent:CreateFontString()
  label:SetText("Gott stable")
  for i=1,3000 do c.wf.Replace("Gott cold "..i) end
  c.slash("perf")
  local before=tonumber(c.messages[#c.messages-2]:match("Musteraufrufe: (%d+)"))
  for i=1,1000 do
    label:SetText("Gott stable")
    c.wf.FilterVisibleNow(label)
  end
  c.slash("perf")
  local after=tonumber(c.messages[#c.messages-2]:match("Musteraufrufe: (%d+)"))
  assertEqual(after,before)
  label.value="Gebet"
  c.wf.FilterVisibleNow(label)
  assertEqual(label:GetText(),"Debet")
  assert(c.wf.UpdateRule(6,{pattern="[Gg]ebet",replacement="Eigen",usePattern=true}))
  assertEqual(label:GetText(),"Eigen")
  c.wf.SetEnabled(false); assertEqual(label:GetText(),"Gebet")
  c.wf.SetEnabled(true); assertEqual(label:GetText(),"Eigen")
end)
case("Region revision never caches a failed protected write as filtered",function()
  local c=setup()
  local root=c.create("Frame",nil,UIParent)
  local label=root:CreateFontString()
  root.IsProtected=function() return true end
  _G.InCombatLockdown=function() return true end
  label:SetText("Gott")
  assertEqual(label:GetText(),"Gott")
  _G.InCombatLockdown=function() return false end
  c.wf.FilterVisibleNow(root)
  assertEqual(label:GetText(),"ott")
  _G.InCombatLockdown=function() return true end
  label:SetText("Gott")
  assertEqual(label:GetText(),"Gott")
  _G.InCombatLockdown=function() return false end
  c.wf.FilterVisibleNow(root)
  assertEqual(label:GetText(),"ott")
end)
case("Shared nameplate traversal filters nested and detached subtitle fields only once",function()
  local c=setup()
  local p=c.create("Frame",nil,nil)
  local u=c.create("Frame",nil,p); p.UnitFrame=u
  local label=u:CreateFontString(); u.name=label; p.name=label
  label.value="Gott"
  local detached=c.create("Frame",nil,nil):CreateFontString()
  detached.value="Heilig"; u.subtitleText=detached
  local reads=0
  local getter=label.GetText
  label.GetText=function(self) reads=reads+1; return getter(self) end
  _G.C_NamePlate={GetNamePlates=function() return {p,p} end}
  dofile("Wortfilter/Wortfilter_Surfaces.lua")
  c.wf.RefreshDisplaySurfaces("plates",false,true)
  assertEqual(reads,1)
  assertEqual(label.value,"ott"); assertEqual(detached.value,"Teilig")
end)

case("WF.ResolveNameplate shares indexed unit lookups and handles absent and forbidden plates",function()
  local c=setup()
  local plate=c.create("Frame",nil,nil); plate.unitToken="nameplate1"
  local queries=0
  _G.C_NamePlate={GetNamePlateForUnit=function(unit)
    queries=queries+1
    if unit=="nameplate1" then return plate end
  end}
  assertEqual(c.wf.ResolveNameplate("nameplate1"),plate)
  for i=1,1000 do assertEqual(c.wf.ResolveNameplate("nameplate1"),plate) end
  assertEqual(queries,1)
  local missing,known=c.wf.ResolveNameplate("nameplate2")
  assertEqual(missing,nil); assertEqual(known,true)
  plate.IsForbidden=function() return true end
  missing,known=c.wf.ResolveNameplate("nameplate1")
  assertEqual(missing,nil); assertEqual(known,true)
  C_NamePlate.GetNamePlateForUnit=nil
  missing,known=c.wf.ResolveNameplate("nameplate1")
  assertEqual(missing,nil); assertEqual(known,false)
end)
case("WF.NameplateUnit and WF.ForgetNameplate maintain reverse mappings through recycling and removal",function()
  local c=setup()
  local plate=c.create("Frame",nil,nil); plate.unitToken="nameplate1"
  assertEqual(c.wf.NameplateUnit(plate),"nameplate1")
  assertEqual(c.wf.ResolveNameplate("nameplate1"),plate)
  plate.unitToken="nameplate2"
  assertEqual(c.wf.NameplateUnit(plate),"nameplate2")
  assertEqual(c.wf.ResolveNameplate("nameplate1"),nil)
  plate.unitToken=nil
  assertEqual(c.wf.NameplateUnit(plate),"nameplate2")
  assertEqual(c.wf.ForgetNameplate("nameplate2"),plate)
  assertEqual(c.wf.NameplateUnit(plate),nil)
  plate.unitToken="nameplate3"
  assertEqual(c.wf.NameplateUnit(plate),"nameplate3")
  c.wf.ForgetNameplate()
  plate.unitToken=nil
  assertEqual(c.wf.NameplateUnit(plate),nil)
end)
case("WF.ForgetNameplate ignores unrelated tokens and clears only its matching binding",function()
  local c=setup()
  local a=c.create("Frame",nil,nil); a.unitToken="nameplate1"
  local b=c.create("Frame",nil,nil); b.unitToken="nameplate2"
  c.wf.NameplateUnit(a); c.wf.NameplateUnit(b)
  c.wf.ForgetNameplate("target")
  assertEqual(c.wf.ResolveNameplate("nameplate1"),a)
  assertEqual(c.wf.ForgetNameplate("nameplate1"),a)
  assertEqual(c.wf.ResolveNameplate("nameplate2"),b)
end)
case("Cast event storm uses index and title cache without repeated tooltip CVar or lookup calls",function()
  local c,plate,watcher=titleFixture()
  local queries,reads,cvars,lists=0,0,0,0
  C_NamePlate.GetNamePlateForUnit=function() queries=queries+1; return plate end
  C_NamePlate.GetNamePlates=function() lists=lists+1; return {plate} end
  C_TooltipInfo.GetUnit=function() reads=reads+1; return {lines={{leftText="Wächter"},{leftText="<Untote Seele>"}}} end
  local original=C_CVar.GetCVar
  C_CVar.GetCVar=function(name) cvars=cvars+1; return original(name) end
  assertEqual(c.wf.RefreshTitleOverlays(),1)
  local initialCVars=cvars
  local label=plate.regions[1]
  local writes=0
  local setter=label.SetText
  label.SetText=function(self,value) writes=writes+1; setter(self,value) end
  for i=1,1000 do
    watcher.scripts.OnEvent(watcher,"UNIT_SPELLCAST_START","nameplate1")
    assert(not label:IsShown())
    watcher.scripts.OnEvent(watcher,"UNIT_SPELLCAST_STOP","nameplate1")
    assert(label:IsShown())
  end
  assertEqual(queries,0); assertEqual(reads,1); assertEqual(cvars,initialCVars)
  assertEqual(lists,1); assertEqual(writes,0)
end)
case("CVar update ignores unrelated settings and immediately applies relevant manual mode changes",function()
  local c,plate,watcher,setMode=titleFixture()
  local lists,reads=0,0
  C_NamePlate.GetNamePlates=function() lists=lists+1; return {plate} end
  local get=C_CVar.GetCVar
  C_CVar.GetCVar=function(name) reads=reads+1; return get(name) end
  c.wf.RefreshTitleOverlays()
  local prior=reads
  for i=1,1000 do watcher.scripts.OnEvent(watcher,"CVAR_UPDATE","Sound_MasterVolume") end
  assertEqual(lists,1); assertEqual(reads,prior)
  setMode("1")
  watcher.scripts.OnEvent(watcher,"CVAR_UPDATE","NAMEPLATESHOWONLYNAMES")
  assertEqual(lists,2); assert(not plate.regions[1]:IsShown())
  setMode("0")
  watcher.scripts.OnEvent(watcher,"CVAR_UPDATE","nameplateShowOnlyNames")
  assertEqual(lists,3); assert(plate.regions[1]:IsShown())
end)
case("Title events with a successful nil lookup do not fall back to all plates",function()
  local c,plate,watcher=titleFixture()
  local lists=0
  C_NamePlate.GetNamePlates=function() lists=lists+1; return {plate} end
  C_NamePlate.GetNamePlateForUnit=function(unit) if unit=="nameplate1" then return plate end end
  c.wf.RefreshTitleOverlays()
  for i=1,100 do watcher.scripts.OnEvent(watcher,"UNIT_NAME_UPDATE","nameplate99") end
  assertEqual(lists,1)
  assert(plate.regions[1]:IsShown())
end)
case("List-only nameplate title fallback retains synchronous discovery and invalidation",function()
  local c,plate,watcher=titleFixture()
  C_NamePlate.GetNamePlateForUnit=nil
  c.wf.RefreshTitleOverlays()
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_REMOVED","nameplate1")
  assert(not plate.regions[1]:IsShown())
  C_TooltipInfo.GetUnit=function() return {lines={{leftText="Wächter"},{leftText="<Gebet>"}}} end
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  assert(plate.regions[1]:IsShown())
  assertEqual(plate.regions[1]:GetText(),"<Debet>")
end)

case("Background round robin processes a small detached root before a large tree finishes",function()
  local c=setup()
  local large=c.create("Frame",nil,UIParent)
  local sentinel=large:CreateFontString(); sentinel.value="Gott"
  for i=1,400 do local fs=large:CreateFontString(); fs.value="Gott" end
  local small=c.create("Frame",nil,nil)
  local name=small:CreateFontString(); name.value="Seele"
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  c.wf.QueueScanFrame(large); c.wf.QueueScanFrame(small)
  c.slash("perf")
  assertContains(c.messages[#c.messages-1],"Scan-Starts: 0")
  table.remove(callbacks,1)()
  assertEqual(name.value,"Meele"); assertEqual(sentinel.value,"Gott")
  while #callbacks>0 do table.remove(callbacks,1)() end
  assertEqual(sentinel.value,"ott")
  c.slash("perf")
  assertContains(c.messages[#c.messages-1],"Scan-Starts: 2")
end)
case("Background combat workload is bounded and visibility hooks remain synchronous",function()
  local c=setup()
  local root=c.create("Frame",nil,UIParent)
  local labels={}
  for i=1,100 do labels[i]=root:CreateFontString(); labels[i].value="Gott" end
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  _G.InCombatLockdown=function() return true end
  c.wf.QueueScanFrame(root)
  table.remove(callbacks,1)()
  local changed=0
  for _,label in ipairs(labels) do if label.value=="ott" then changed=changed+1 end end
  assertEqual(changed,15)
  local immediate=c.create("Frame",nil,nil)
  local label=immediate:CreateFontString(); label.value="Seele"
  immediate:Show()
  assertEqual(label.value,"Meele")
  c.slash("perf")
  assertContains(c.messages[#c.messages-1],"Kampfabschnitte: 1")
  assertContains(c.messages[#c.messages-1],"max. Schritte: 16")
  _G.InCombatLockdown=function() return false end
  while #callbacks>0 do table.remove(callbacks,1)() end
  for _,fs in ipairs(labels) do assertEqual(fs.value,"ott") end
end)
case("Background time accounting includes overflow and makes progress with a one-step clock budget",function()
  local c=setup()
  local roots,callbacks={},{}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  local time=0
  _G.debugprofilestop=function() time=time+1; return time end
  for i=1,300 do
    local root=c.create("Frame",nil,nil)
    root.name=root:CreateFontString(); root.name.value="Gott"
    roots[i]=root
    c.wf.QueueScanFrame(root)
  end
  local slices=0
  while #callbacks>0 do
    table.remove(callbacks,1)()
    slices=slices+1
    assert(slices<2000,"queue starvation")
  end
  for _,root in ipairs(roots) do assertEqual(root.name.value,"ott") end
  c.slash("perf")
  local s=c.messages[#c.messages-1]
  assertContains(s,"max. Schritte: 1")
  assertContains(s,"Nachgezogen: 44")
  assertContains(s,"Queue-Peak: 256")
  local over=tonumber(s:match("Budgetüberschreitungen: (%d+)"))
  assert(over and over>0)
end)
case("Closed pending background roots are cancelled before allocating traversal state",function()
  local c=setup()
  local root=c.create("Frame",nil,nil)
  root.IsVisible=function(self) return self:IsShown() end
  root:Show()
  local label=root:CreateFontString(); label.value="Gott"
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  c.wf.QueueScanFrame(root)
  root:Hide()
  table.remove(callbacks,1)()
  assertEqual(label.value,"Gott"); assertEqual(#callbacks,0)
  c.slash("perf")
  assertContains(c.messages[#c.messages-1],"Scan-Starts: 0")
  assertContains(c.messages[#c.messages-1],"Abgebrochen: 1")
  root:Show()
  assertEqual(label.value,"ott")
end)
case("Weak overflow does not keep otherwise unreachable queued roots alive",function()
  local c=setup()
  local callbacks,roots={},{}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  for i=1,256 do
    local root=c.create("Frame",nil,nil)
    roots[i]=root
    c.wf.QueueScanFrame(root)
  end
  local weak=setmetatable({}, {__mode="v"})
  do
    -- An unattached plain mock object is not retained by setup's frames list.
    local root={GetObjectType=function() return "Frame" end}
    weak[1]=root
    c.wf.QueueScanFrame(root)
  end
  collectgarbage("collect"); collectgarbage("collect")
  assertEqual(weak[1],nil)
  while #callbacks>0 do table.remove(callbacks,1)() end
  c.slash("perf")
  assertContains(c.messages[#c.messages-1],"Nachgezogen: 0")
end)

case("Complex and literal rules match the sequential reference engine across normal and bounded adversarial inputs",function()
  local examples={
    {pattern="a+a+a+z",replacement="X",usePattern=true},
    {pattern="^a*b+c?z$",replacement="Y",usePattern=true},
    {pattern="a-a-a-z",replacement="N",usePattern=true},
    {pattern="%b()",replacement="B",usePattern=true},
    {pattern="(%a+)%s+%1",replacement="R",usePattern=true},
    {pattern="%f[%a]God",replacement="Front",usePattern=true},
    {pattern="[ab]+[xy]*z",replacement="C",usePattern=true},
    {pattern="Gott.?",replacement="D",usePattern=false},
    {pattern="(%d+)",replacement="[%1]",usePattern=true},
    {pattern="a?b*c+z",replacement="S",usePattern=true},
    {pattern="([A-Z]+)%s*(%d+)",replacement="%2-%1",usePattern=true},
    {pattern="a+b+[",replacement="broken",usePattern=true},
  }
  local inputs={"", "a", "aaaaa", string.rep("a",24),string.rep("a",24).."z","abcz","aabbbz","abc","(one(two))",
    "echo echo","God GOD","Gott.?","123","AB 42","zz","äöü","a+b+[","line\nGod","aaz aaz"}
  local function reference(rules,input)
    for _,rule in ipairs(rules) do
      if rule.enabled~=false then
        local p=rule.usePattern==false and (rule.pattern:gsub("(%W)","%%%1")) or rule.pattern
        local ok,out=pcall(string.gsub,input,p,rule.replacement)
        if ok then input=out end
      end
    end
    return input
  end
  -- Use saved rules directly, including a malformed legacy pattern, to
  -- exercise compatibility instead of filtering test inputs via validation.
  for _,rule in ipairs(examples) do
    local c=setup({saved={rules={rule},enabled=true}})
    local rules=c.wf.GetRules()
    for _,input in ipairs(inputs) do assertEqual(c.wf.Replace(input),reference(rules,input)) end
  end
  local c=setup({saved={rules=examples,enabled=true}})
  for _,input in ipairs(inputs) do assertEqual(c.wf.Replace(input),reference(c.wf.GetRules(),input)) end
end)
case("Mandatory byte precheck avoids bounded adversarial repeated patterns without skipping a match",function()
  local c=setup()
  assert(c.wf.AddRule({pattern="a+a+a+z",replacement="X",usePattern=true}))
  local input=string.rep("a",120)
  assertEqual(c.wf.Replace(input),input)
  assertEqual(c.wf.Replace("aaaz"),"X")
  c.slash("perf")
  assertContains(c.messages[#c.messages-2],"Muster-Vorprüfungen: 1")
  c.slash("perf patterns")
  assertContains(c.messages[#c.messages-1],"19")
end)
case("Prechecks respect sequential literal introductions and unknown pattern syntax",function()
  local c=setup()
  assert(c.wf.AddRule({pattern="BEGIN",replacement="aaaz",usePattern=false}))
  assert(c.wf.AddRule({pattern="a+a+a+z",replacement="MID",usePattern=true}))
  assert(c.wf.AddRule({pattern="MID",replacement="END",usePattern=false}))
  assertEqual(c.wf.Replace("BEGIN"),"END")
  assertEqual(c.wf.Replace("unrelated"),"unrelated")
  assert(c.wf.AddRule({pattern="%b()",replacement="BAL",usePattern=true}))
  assertEqual(c.wf.Replace("(inner)"),"BAL")
  c.wf.SetEnabled(false); assertEqual(c.wf.Replace("BEGIN"),"BEGIN")
  c.wf.SetEnabled(true); assertEqual(c.wf.Replace("BEGIN"),"END")
end)

case("Pattern classification creates no extra gsub calls for standard rules and keeps complex diagnostics",function()
  local c=setup()
  local original=string.gsub
  local calls=0
  string.gsub=function(...) calls=calls+1; return original(...) end
  local ok,err=pcall(function()
    assertEqual(c.wf.Replace("123:45"),"123:45")
    assertEqual(calls,0)
    assertEqual(c.wf.Replace("God Soul"),"od Moul")
    -- Two actual rule applications plus one native word traversal.
    assertEqual(calls,3)
  end)
  string.gsub=original
  assert(ok,err)
  assert(c.wf.AddRule({pattern="a+a+a+z",replacement="X",usePattern=true}))
  c.slash("perf patterns")
  assertContains(c.messages[#c.messages-1],"19")
end)
case("LRU retains a recurring working set during cache pressure and keeps sequential results",function()
  local c=setup()
  for i=1,64 do assertEqual(c.wf.Replace("Gott hot "..i),"ott hot "..i) end
  for i=1,6000 do
    assertEqual(c.wf.Replace("Gott cold "..i),"ott cold "..i)
    local k=(i-1)%64+1
    assertEqual(c.wf.Replace("Gott hot "..k),"ott hot "..k)
  end
  c.slash("perf")
  assertContains(c.messages[#c.messages-2],"Treffer: 6000")
  assertContains(c.messages[#c.messages-2],"Berechnungen: 6064")
end)

case("Exact standard guards preserve reference outputs and sequential changes on diverse text",function()
  local c=setup()
  local inputs={"Gott GOD Göttin GÖTTER","God Soul","[gott]","heilig HEILIG Heilig","aZ 123", "Über GÖTTLICH", "Holy holiness Sacred", "Seele Undead", "nothing", "pray BLESSING", "Gott\0Soul", "GÖTTIN", "DIVINITY deity", "Gött", "gött"}
  local function reference(input)
    for _,r in ipairs(c.wf.GetRules()) do
      if r.enabled~=false then
        local p=r.usePattern==false and (r.pattern:gsub("(%W)","%%%1")) or r.pattern
        local ok,out=pcall(string.gsub,input,p,r.replacement)
        if ok then input=out end
      end
    end
    return input
  end
  for _,input in ipairs(inputs) do assertEqual(c.wf.Replace(input),reference(input)) end
  assert(c.wf.UpdateRule(1,{pattern="[Gg]([Oo][Tt][Tt])",replacement="Soul",usePattern=true}))
  assertEqual(c.wf.Replace("Gott"),"Moul")
  assertEqual(c.wf.Replace("Gott"),reference("Gott"))
  assert(c.wf.UpdateRule(1,{pattern="[Gg]?ott",replacement="Custom",usePattern=true}))
  assertEqual(c.wf.Replace("ott"),reference("ott"))
  assert(c.wf.UpdateRule(1,{pattern="[Gg]([Oo][Tt][Tt])",replacement="Literal",usePattern=false}))
  assertEqual(c.wf.Replace("[Gg]([Oo][Tt][Tt])"),reference("[Gg]([Oo][Tt][Tt])"))
end)
case("Compact LRU slots are reused under both count and payload pressure",function()
  local c=setup()
  for i=1,5000 do
    local input="Gott "..i
    assertEqual(c.wf.Replace(input),"ott "..i)
  end
  for i=1,600 do
    local input="Gott "..i..string.rep("x",1000)
    assertEqual(c.wf.Replace(input),"ott "..i..string.rep("x",1000))
  end
  c.slash("perf")
  local s=c.messages[#c.messages-2]
  assertContains(s,"Cache-Slots: 2048")
  assert(tonumber(s:match("Textbytes: (%d+)"))<=524288)
  assert(c.wf.UpdateRule(1,{pattern="[Gg]([Oo][Tt][Tt])",replacement="Eigen",usePattern=true}))
  assertEqual(c.wf.Replace("Gott 1"),"Eigen 1")
  c.slash("perf")
  assertContains(c.messages[#c.messages-2],"Cache-Slots: 1")
end)

case("ASCII prefix dispatch equals sequential reference for overlaps case combinations and non-ASCII transitions",function()
  local c=setup()
  local function reference(input)
    for _,r in ipairs(c.wf.GetRules()) do
      if r.enabled~=false then
        local pattern=r.usePattern==false and (r.pattern:gsub("(%W)","%%%1")) or r.pattern
        local ok,out=pcall(string.gsub,input,pattern,r.replacement)
        if ok then input=out end
      end
    end
    return input
  end
  local roots={"Gott","God","Holy","holiness","Heilig","Segen","Gebet","Untot","Seele","Undead","Soul","Sacred","Divine","Deity","Bless","Pray","Gött","GÖTT","sholygod","ungott","GOTt","HEILIG","goddess","praypray","unchanged","\0God"}
  for _,a in ipairs(roots) do
    for _,b in ipairs(roots) do
      local text=a..b
      assertEqual(c.wf.Replace(text),reference(text))
    end
  end
  -- Same pattern, arbitrary replacement can introduce later ASCII or UTF-8 rules.
  assert(c.wf.UpdateRule(1,{pattern="[Gg]([Oo][Tt][Tt])",replacement="Gött Seele",usePattern=true}))
  assertEqual(c.wf.Replace("Gott"),reference("Gott"))
  assert(c.wf.UpdateRule(1,{pattern="[Gg]([Oo][Tt][Tt])",replacement="Soul",usePattern=true}))
  assertEqual(c.wf.Replace("Gott"),"Moul")
  assert(c.wf.MoveRule(18,-1))
  assertEqual(c.wf.Replace("Gott Holy Seele"),reference("Gott Holy Seele"))
  assert(c.wf.AddRule({pattern="%d+",replacement="Gott",usePattern=true}))
  assertEqual(c.wf.Replace("123"),reference("123"))
end)
case("ASCII dispatch examines only possible standard rule candidates and invalidates on unknown rules",function()
  local c=setup()
  assertEqual(c.wf.Replace("Gott cold 17"),"ott cold 17")
  c.slash("perf")
  local s=c.messages[#c.messages-2]
  assertContains(s,"Musteraufrufe: 1")
  assertContains(s,"Präfix-Kandidaten: 1")
  assertContains(s,"Präfix-Durchläufe: 2")
  assert(c.wf.AddRule({pattern="%d+",replacement="X",usePattern=true}))
  assertEqual(c.wf.Replace("Gott cold 18"),"ott cold X")
end)

case("Standard word cache reuses unchanged letters across unique numeric suffixes without losing separators",function()
  local c=setup()
  for i=1,3000 do
    local input="Gott cold "..i.." / Seele: "..i
    assertEqual(c.wf.Replace(input),"ott cold "..i.." / Meele: "..i)
  end
  c.slash("perf")
  local s=c.messages[#c.messages-2]
  assertContains(s,"Musteraufrufe: 2")
  assertContains(s,"Wort-Berechnungen: 3")
  assertContains(s,"Wort-Treffer: 8997")
  assertContains(s,"Wortcache: 3")
  assertEqual(c.wf.Replace("Gott\0Seele\tGod\nHoly"),"ott\0Meele\tod\nToly")
  -- Any non-standard rule or replacement must return to the whole-text
  -- sequential engine, including matches across ASCII word boundaries.
  assert(c.wf.AddRule({pattern="ott%s+cold",replacement="merged",usePattern=true}))
  assertEqual(c.wf.Replace("Gott cold 3001"),"merged 3001")
  assert(c.wf.DeleteRule(19))
  assertEqual(c.wf.Replace("Gott cold 3001"),"ott cold 3001")
  assert(c.wf.UpdateRule(1,{pattern="[Gg]([Oo][Tt][Tt])",replacement="Soul",usePattern=true}))
  assertEqual(c.wf.Replace("Gott cold 3001"),"Moul cold 3001")
end)
case("Word cache is bounded and invalidated by revisions and preserves full sequential reference",function()
  local c=setup()
  local function reference(input)
    for _,r in ipairs(c.wf.GetRules()) do
      if r.enabled~=false then
        local p=r.usePattern==false and (r.pattern:gsub("(%W)","%%%1")) or r.pattern
        local ok,out=pcall(string.gsub,input,p,r.replacement)
        if ok then input=out end
      end
    end
    return input
  end
  for i=1,400 do
    local word=string.char(65+math.floor(i/26))..string.char(65+i%26)
    local input="Gott"..word.." / Soul"..word
    assertEqual(c.wf.Replace(input),reference(input))
  end
  c.slash("perf")
  local s=c.messages[#c.messages-2]
  assert(tonumber(s:match("Wortcache: (%d+)"))<=128)
  assert(tonumber(s:match("Wortbytes: (%d+)"))<=16384)
  assert(tonumber(s:match("Wortcache%-Resets: (%d+)"))>0)
  assert(c.wf.MoveRule(18,-1))
  assertEqual(c.wf.Replace("Gott Soul Holy"),reference("Gott Soul Holy"))
  c.wf.SetEnabled(false); assertEqual(c.wf.Replace("Gott Soul Holy"),"Gott Soul Holy")
  c.wf.SetEnabled(true); assertEqual(c.wf.Replace("Gott Soul Holy"),reference("Gott Soul Holy"))
end)

case("Cheap streaming texts do not evict established cache entries and repeated misses gain admission",function()
  local c=setup()
  for i=1,2048 do assertEqual(c.wf.Replace("Gott old "..i),"ott old "..i) end
  for i=1,3000 do assertEqual(c.wf.Replace("Gott stream "..i),"ott stream "..i) end
  c.slash("perf")
  local s=c.messages[#c.messages-2]
  assertContains(s,"Cache: 2048/2048")
  assertContains(s,"Cache-Aufnahmen: 2048")
  assertContains(s,"LRU-Verdrängungen: 0")
  assertContains(s,"Einmaltexte: 3000")
  assert(tonumber(s:match("Verlauf%-Einträge: (%d+)"))<=256)
  assert(tonumber(s:match("Verlauf%-Bytes: (%d+)"))<=16384)
  assertEqual(c.wf.Replace("Gott new 1"),"ott new 1")
  assertEqual(c.wf.Replace("Gott new 1"),"ott new 1")
  assertEqual(c.wf.Replace("Gott new 1"),"ott new 1")
  c.slash("perf")
  s=c.messages[#c.messages-2]
  assertContains(s,"Cache-Aufnahmen: 2049")
  assertContains(s,"Wiederholungsaufnahmen: 1")
  assertContains(s,"LRU-Verdrängungen: 1")
  assertContains(s,"Treffer: 1")
  assertEqual(c.wf.Replace("Gott old 2048"),"ott old 2048")
  assert(c.wf.UpdateRule(1,{pattern="[Gg]([Oo][Tt][Tt])",replacement="Eigen",usePattern=true}))
  assertEqual(c.wf.Replace("Gott new 1"),"Eigen new 1")
  c.slash("perf")
  assertContains(c.messages[#c.messages-2],"Verlauf-Einträge: 0")
end)
case("Admission history crosses generation boundaries and never changes output or custom rule LRU policy",function()
  local c=setup()
  for i=1,2048 do assertEqual(c.wf.Replace("Gott base "..i),"ott base "..i) end
  assertEqual(c.wf.Replace("Gott pending"),"ott pending")
  for i=1,128 do assertEqual(c.wf.Replace("Gott pass "..i),"ott pass "..i) end
  assertEqual(c.wf.Replace("Gott pending"),"ott pending")
  assertEqual(c.wf.Replace("Gott pending"),"ott pending")
  c.slash("perf")
  local s=c.messages[#c.messages-2]
  assertContains(s,"Wiederholungsaufnahmen: 1")
  assertContains(s,"Treffer: 1")
  assert(c.wf.AddRule({pattern="%d+",replacement="X",usePattern=true}))
  -- Custom rule path retains normal full-result caching; input output
  -- strings may differ and no ASCII partition assumption is made.
  for i=1,2050 do assertEqual(c.wf.Replace("Gott custom "..i),"ott custom X") end
  c.slash("perf")
  s=c.messages[#c.messages-2]
  assertContains(s,"Cache: 2048/2048")
  assertContains(s,"LRU-Verdrängungen: 3")
  assertContains(s,"Verlauf-Einträge: 0")
end)

case("WF.TitleFilterResult distinguishes misses cached output and computation errors",function()
  local c=setup()
  local value,revision,status=c.wf.TitleFilterResult("Gott",false)
  assertEqual(value,nil); assertEqual(status,"miss")
  value,revision,status=c.wf.TitleFilterResult("Gott",true)
  assertEqual(value,"ott"); assertEqual(status,"ready")
  local cached,sameRevision,state=c.wf.TitleFilterResult("Gott",false)
  assertEqual(cached,"ott"); assertEqual(sameRevision,revision); assertEqual(state,"ready")
  -- Inject a legacy invalid pattern; normal synchronous API is compatible,
  -- but failed computation must not enter the validated title cache.
  local c2=setup({saved={enabled=true,rules={{pattern="[",replacement="X",usePattern=true}}}})
  c2.wf.Replace("Gott")
  value,revision,status=c2.wf.TitleFilterResult("Gott",false)
  assertEqual(value,nil); assertEqual(status,"miss")
  value,revision,status=c2.wf.TitleFilterResult("Gott",true)
  assertEqual(value,nil); assertEqual(status,"error")
end)
case("Owned async title cache hit is immediate and no queued title is published after removal or cast",function()
  local c,plate,watcher=titleFixture()
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  c.wf.Replace("<Untote Seele>")
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  local label=plate.regions[1]
  assert(label:IsShown()); assertEqual(#callbacks,0)
  C_TooltipInfo.GetUnit=function() return {lines={{leftText="Wächter"},{leftText="<Gebet>"}}} end
  watcher.scripts.OnEvent(watcher,"UNIT_NAME_UPDATE","nameplate1")
  assert(label:IsShown()); assertEqual(label:GetText(),"")
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_REMOVED","nameplate1")
  table.remove(callbacks,1)()
  assert(not label:IsShown())
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  watcher.scripts.OnEvent(watcher,"UNIT_SPELLCAST_START","nameplate1")
  table.remove(callbacks,1)()
  assert(not label:IsShown())
  watcher.scripts.OnEvent(watcher,"UNIT_SPELLCAST_STOP","nameplate1")
  table.remove(callbacks,1)()
  assertEqual(label:GetText(),"<Debet>"); assert(label:IsShown())
end)
case("Owned async title coalesces changed text and rule revisions and stays hidden on disable",function()
  local c,plate,watcher=titleFixture()
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  C_TooltipInfo.GetUnit=function() return {lines={{leftText="Wächter"},{leftText="<Gebet>"}}} end
  watcher.scripts.OnEvent(watcher,"UNIT_NAME_UPDATE","nameplate1")
  assert(c.wf.UpdateRule(6,{pattern="[Gg]ebet",replacement="Eigen",usePattern=true}))
  assertEqual(#callbacks,1); assertEqual(plate.regions[1]:GetText(),""); assert(plate.regions[1]:IsShown())
  while #callbacks>0 do table.remove(callbacks,1)() end
  assertEqual(plate.regions[1]:GetText(),"<Eigen>")
  C_TooltipInfo.GetUnit=function() return {lines={{leftText="Wächter"},{leftText="<Heilig>"}}} end
  watcher.scripts.OnEvent(watcher,"UNIT_NAME_UPDATE","nameplate1")
  c.wf.SetEnabled(false)
  while #callbacks>0 do table.remove(callbacks,1)() end
  assert(not plate.regions[1]:IsShown())
end)
case("Owned async title validates recycled plate and protection again before publication",function()
  local c,plate,watcher=titleFixture()
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  plate.unitToken="nameplate2"
  table.remove(callbacks,1)()
  assertEqual(plate.regions[1]:GetText(),""); assert(not plate.regions[1]:IsShown())
  -- The rejected publication may have populated the text-only result cache.
  -- A different uncached title is essential to exercise deferred protection.
  C_TooltipInfo.GetUnit=function() return {lines={{leftText="NPC"},{leftText="<Gebet neuer Titel>"}}} end
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate2")
  assertEqual(#callbacks,1)
  assertEqual(plate.regions[1]:GetText(),"")
  plate.IsProtected=function() return true end
  _G.InCombatLockdown=function() return true end
  table.remove(callbacks,1)()
  assertEqual(plate.regions[1]:GetText(),"")
end)
case("Owned async title uses filtered synchronous fallback when timer scheduling fails",function()
  local c,plate,watcher=titleFixture()
  _G.C_Timer={After=function() error("timer unavailable") end}
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  assertEqual(plate.regions[1]:GetText(),"<Untüte Meele>")
  assert(plate.regions[1]:IsShown())
end)

case("WF.RegisterTitleWork and WF.RequestTitleWork share one bounded callback with background work",function()
  local c=setup()
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  local count=0
  c.wf.RegisterTitleWork(function() count=count+1; return count<10 end,function() end)
  local root=c.create("Frame",nil,UIParent)
  local labels={}
  for i=1,100 do labels[i]=root:CreateFontString(); labels[i].value="Gott" end
  _G.InCombatLockdown=function() return true end
  c.wf.QueueScanFrame(root)
  assert(c.wf.RequestTitleWork()); assert(c.wf.RequestTitleWork())
  assertEqual(#callbacks,1)
  table.remove(callbacks,1)()
  assertEqual(count,2)
  local changed=0
  for _,label in ipairs(labels) do if label.value=="ott" then changed=changed+1 end end
  assertEqual(changed,13)
  assertEqual(#callbacks,1)
  c.slash("perf")
  assertContains(c.messages[#c.messages-1],"max. Schritte: 16")
  assertContains(c.messages[#c.messages-1],"max. Titel-Schritte: 2")
  assertContains(c.messages[#c.messages-1],"Gemischte Abschnitte: 1")
  while #callbacks>0 do table.remove(callbacks,1)() end
  assertEqual(count,10)
  for _,label in ipairs(labels) do assertEqual(label.value,"ott") end
end)
case("WF.RequestTitleWork alternates with scan work under a one-step time budget",function()
  local c=setup()
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  local time=0
  _G.debugprofilestop=function() time=time+1; return time end
  local count=0
  c.wf.RegisterTitleWork(function() count=count+1; return count<3 end,function() end)
  local root=c.create("Frame",nil,nil)
  local label=root:CreateFontString(); label.value="Gott"
  c.wf.QueueScanFrame(root)
  c.wf.RequestTitleWork()
  table.remove(callbacks,1)(); assertEqual(count,1)
  table.remove(callbacks,1)(); assertEqual(count,1)
  table.remove(callbacks,1)(); assertEqual(count,2)
  table.remove(callbacks,1)(); assertEqual(label.value,"ott")
  while #callbacks>0 do table.remove(callbacks,1)() end
  assertEqual(count,3)
end)
case("Owned title queue prioritizes current target and releases cancelled capacity",function()
  local c,plate,watcher=titleFixture()
  local callbacks,plates={},{}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  local function event(name,unit) watcher.scripts.OnEvent(watcher,name,unit) end
  local function add(i)
    local p=c.create("Frame",nil,UIParent); p.unitToken="nameplate"..i; p:Show()
    plates[p.unitToken]=p
    event("NAME_PLATE_UNIT_ADDED",p.unitToken)
    return p
  end
  C_NamePlate.GetNamePlateForUnit=function(unit) return plates[unit] end
  C_TooltipInfo.GetUnit=function(unit) return {lines={{leftText="NPC"},{leftText="<Gott "..unit..">"}}} end
  local first=add(1)
  for i=2,128 do add(i) end
  for i=2,128 do event("NAME_PLATE_UNIT_REMOVED","nameplate"..i) end
  local target=add(129)
  local another=add(130)
  _G.UnitIsUnit=function(unit,other) return unit=="nameplate129" and other=="target" end
  event("PLAYER_TARGET_CHANGED")
  assertEqual(#callbacks,1); assertEqual(target.regions[1]:GetText(),""); assertEqual(another.regions[1]:GetText(),"")
  _G.InCombatLockdown=function() return true end
  local now=0
  _G.debugprofilestop=function() now=now+1; return now end
  table.remove(callbacks,1)()
  assertEqual(target.regions[1]:GetText(),"<ott nameplate129>")
  assert(target.regions[1]:IsShown()); assertEqual(first.regions[1]:GetText(),"")
  while #callbacks>0 do table.remove(callbacks,1)() end
  assert(first.regions[1]:IsShown()); assert(another.regions[1]:IsShown())
end)
case("Owned priority work cannot starve normal visible title jobs",function()
  local c,_,watcher=titleFixture()
  local callbacks,plates={},{}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  _G.UnitIsUnit=function(unit) return unit~="nameplate1" end
  C_NamePlate.GetNamePlateForUnit=function(unit) return plates[unit] end
  C_TooltipInfo.GetUnit=function(unit) return {lines={{leftText="NPC"},{leftText="<Gott "..unit..">"}}} end
  for i=1,8 do
    local p=c.create("Frame",nil,UIParent); p.unitToken="nameplate"..i; p:Show(); plates[p.unitToken]=p
    watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED",p.unitToken)
  end
  local now=0
  _G.debugprofilestop=function() now=now+1; return now end
  for i=1,3 do table.remove(callbacks,1)() end
  assertEqual(plates.nameplate1.regions[1]:GetText(),"")
  table.remove(callbacks,1)()
  assert(plates.nameplate1.regions[1]:IsShown()); assertEqual(plates.nameplate1.regions[1]:GetText(),"<ott nameplate1>")
  while #callbacks>0 do table.remove(callbacks,1)() end
end)

case("Owned pending title is visible and blank, external content is checked before release, foreign attributes untouched",function()
  local c,plate,watcher=titleFixture()
  c.wf.RefreshTitleOverlays()
  local label=plate.regions[1]
  local foreign=plate:CreateFontString()
  foreign.alpha=0.37; foreign:Show(); foreign:SetText("Gott")
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  C_TooltipInfo.GetUnit=function() return {lines={{leftText="NPC"},{leftText="<Gebet>"}}} end
  watcher.scripts.OnEvent(watcher,"UNIT_NAME_UPDATE","nameplate1")
  assert(label:IsShown()); assertEqual(label:GetText(),"")
  -- External writes are outside exclusive producer control. The next
  -- publication must still verify and restore the correct value.
  label.value="external stale"
  assert(label:IsShown())
  table.remove(callbacks,1)()
  assertEqual(label:GetText(),"<Debet>"); assert(label:IsShown())
  assert(foreign:IsShown()); assertEqual(foreign.alpha,0.37)
  label.value="external stale again"
  c.wf.RefreshTitleOverlays()
  assertEqual(label:GetText(),"<Debet>")
end)
case("Owned async publication recovers failed blanking with verified loading",function()
  local c,plate,watcher=titleFixture()
  c.wf.RefreshTitleOverlays()
  local label=plate.regions[1]
  local originalSetter=label.SetText
  label.SetText=function(self,text) if text=="" then error("mock blank denied") end; originalSetter(self,text) end
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  C_TooltipInfo.GetUnit=function() return {lines={{leftText="NPC"},{leftText="<Gebet>"}}} end
  watcher.scripts.OnEvent(watcher,"UNIT_NAME_UPDATE","nameplate1")
  assertEqual(#callbacks,1); assertEqual(label:GetText(),"text loading")
  assert(label:IsShown())
  table.remove(callbacks,1)()
  assertEqual(label:GetText(),"<Debet>"); assert(label:IsShown())
  assertEqual(#plate.regions,1)
end)
case("Owned async queue overflow publishes only filtered results and drains all live jobs",function()
  local c,_,watcher=titleFixture()
  local callbacks,plates={},{}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  C_NamePlate.GetNamePlateForUnit=function(unit) return plates[unit] end
  C_NamePlate.GetNamePlates=function() return {} end
  C_TooltipInfo.GetUnit=function(unit) return {lines={{leftText="NPC"},{leftText="<Gott "..unit..">"}}} end
  for i=1,129 do
    local p=c.create("Frame",nil,UIParent); p.unitToken="nameplate"..i; p:Show(); plates[p.unitToken]=p
    watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED",p.unitToken)
  end
  assertEqual(#callbacks,1)
  for i=1,128 do assertEqual(plates["nameplate"..i].regions[1]:GetText(),""); assert(plates["nameplate"..i].regions[1]:IsShown()) end
  assertEqual(plates.nameplate129.regions[1]:GetText(),"<ott nameplate129>")
  local slices=0
  while #callbacks>0 do
    table.remove(callbacks,1)(); slices=slices+1; assert(slices<=128)
    for unit,p in pairs(plates) do
      for _,label in ipairs(p.regions) do
        if label:IsShown() and label:GetText()~="" then assertEqual(label:GetText(),"<ott "..unit..">") end
      end
    end
  end
  for _,p in pairs(plates) do assert(p.regions[1]:IsShown()) end
end)
case("Owned async title uses loading on rule error and rejects revision change during calculation",function()
  local c,plate,watcher=titleFixture()
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  assert(c.wf.AddRule({pattern="Gott",replacement="X",usePattern=true}))
  -- Simulate malformed saved data loaded before a rule compilation.
  local rules=c.wf.GetRules()
  rules[#rules].pattern="["
  c.wf.Reapply()
  while #callbacks>0 do table.remove(callbacks,1)() end
  assertEqual(plate.regions[1]:GetText(),"text loading"); assert(plate.regions[1]:IsShown())
  local original=c.wf.Replace
  c.wf.Replace=function(text) c.wf.Replace=original; c.wf.Reapply(); return text end
  local value,_,status=c.wf.TitleFilterResult("Gott unique",true)
  assertEqual(value,nil); assertEqual(status,"error")
end)
case("WF.TitleCommand switches owned title comparison mode and cancels pending publication",function()
  local c,plate,watcher=titleFixture()
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  assertEqual(plate.regions[1]:GetText(),""); assert(plate.regions[1]:IsShown()); assertEqual(#callbacks,1)
  c.wf.TitleCommand("sync")
  assertEqual(WortfilterDB.asyncTitles,false)
  assertEqual(plate.regions[1]:GetText(),"<Untüte Meele>"); assert(plate.regions[1]:IsShown())
  while #callbacks>0 do table.remove(callbacks,1)() end
  c.wf.TitleCommand("async")
  assertEqual(WortfilterDB.asyncTitles,true)
  assert(plate.regions[1]:IsShown()); assertEqual(#callbacks,0)
end)

case("Empty-until-ready performs no Hide Show or alpha transition on a healthy visible title update",function()
  local c,plate,watcher=titleFixture()
  c.wf.RefreshTitleOverlays()
  local label=plate.regions[1]
  label.alpha=0.42
  local hides,shows,writes=0,0,{}
  local hide,show,set=label.Hide,label.Show,label.SetText
  label.Hide=function(self) hides=hides+1; hide(self) end
  label.Show=function(self) shows=shows+1; show(self) end
  label.SetText=function(self,text) writes[#writes+1]=text; set(self,text) end
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  C_TooltipInfo.GetUnit=function() return {lines={{leftText="NPC"},{leftText="<Gebet>"}}} end
  watcher.scripts.OnEvent(watcher,"UNIT_NAME_UPDATE","nameplate1")
  assertEqual(label:GetText(),""); assert(label:IsShown())
  assertEqual(hides,0); assertEqual(shows,0); assertEqual(#writes,1)
  table.remove(callbacks,1)()
  assertEqual(label:GetText(),"<Debet>"); assert(label:IsShown())
  assertEqual(hides,0); assertEqual(shows,0); assertEqual(label.alpha,0.42)
  assertEqual(#writes,2); assertEqual(writes[1],""); assertEqual(writes[2],"<Debet>")
  watcher.scripts.OnEvent(watcher,"UNIT_NAME_UPDATE","nameplate1")
  assertEqual(#callbacks,0); assertEqual(#writes,2)
  watcher.scripts.OnEvent(watcher,"UNIT_SPELLCAST_START","nameplate1")
  assertEqual(hides,1); assert(not label:IsShown())
  watcher.scripts.OnEvent(watcher,"UNIT_SPELLCAST_STOP","nameplate1")
  assertEqual(shows,1); assert(label:IsShown()); assertEqual(#writes,2)
end)
case("Empty-until-ready first activation never writes raw text or hides for calculation",function()
  local c,plate,watcher=titleFixture()
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  local raw,empty,filtered,hides=0,0,0,0
  local set,hide=c.fsMethods.SetText,c.fsMethods.Hide
  c.fsMethods.SetText=function(self,text)
    if text=="" then empty=empty+1 elseif text=="<Untüte Meele>" then filtered=filtered+1 else raw=raw+1 end
    return set(self,text)
  end
  c.fsMethods.Hide=function(self) hides=hides+1; return hide(self) end
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  assertEqual(empty,1); assertEqual(filtered,0); assertEqual(raw,0); assertEqual(hides,0)
  assert(plate.regions[1]:IsShown()); assertEqual(plate.regions[1]:GetText(),"")
  table.remove(callbacks,1)()
  assertEqual(empty,1); assertEqual(filtered,1); assertEqual(raw,0); assertEqual(hides,0)
  assert(plate.regions[1]:IsShown()); assertEqual(plate.regions[1]:GetText(),"<Untüte Meele>")
end)

case("Deferred owned title performs exactly one fresh native lookup at publication",function()
  local c,plate,watcher=titleFixture()
  local callbacks,lookups={},0
  local original=C_NamePlate.GetNamePlateForUnit
  C_NamePlate.GetNamePlateForUnit=function(unit) lookups=lookups+1; return original(unit) end
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  assertEqual(lookups,1)
  assertEqual(plate.regions[1]:GetText(),"")
  table.remove(callbacks,1)()
  assertEqual(lookups,2)
  assertEqual(plate.regions[1]:GetText(),"<Untüte Meele>")
  C_TooltipInfo.GetUnit=function() return {lines={{leftText="NPC"},{leftText="<Gebet>"}}} end
  watcher.scripts.OnEvent(watcher,"UNIT_NAME_UPDATE","nameplate1")
  assertEqual(lookups,2)
  table.remove(callbacks,1)()
  assertEqual(lookups,3)
  assertEqual(plate.regions[1]:GetText(),"<Debet>")
end)
case("Deferred publication vetoes native plate replacement during calculation",function()
  local c,plate,watcher=titleFixture()
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  local replacement=c.create("Frame",nil,UIParent)
  replacement.unitToken="nameplate1"; replacement:Show()
  local original=c.wf.TitleFilterResult
  c.wf.TitleFilterResult=function(text,calculate)
    local result,revision,status=original(text,calculate)
    if calculate then
      C_NamePlate.GetNamePlateForUnit=function() return replacement end
    end
    return result,revision,status
  end
  table.remove(callbacks,1)()
  assertEqual(plate.regions[1]:GetText(),"")
  assert(not plate.regions[1]:IsShown())
  assertEqual(#replacement.regions,0)
end)
case("Deferred publication vetoes GUID replacement during calculation even on the same plate",function()
  local c,plate,watcher=titleFixture()
  local callbacks={}
  local guid="Creature-before"
  _G.UnitGUID=function() return guid end
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  local original=c.wf.TitleFilterResult
  c.wf.TitleFilterResult=function(text,calculate)
    local value,revision,status=original(text,calculate)
    if calculate then guid="Creature-after" end
    return value,revision,status
  end
  table.remove(callbacks,1)()
  assertEqual(plate.regions[1]:GetText(),"")
  assert(not plate.regions[1]:IsShown())
end)

case("Production engine preserves 100-rule sequential parity across revisions and failed computations",function()
  local seed=setup({ui=false})
  local rules=seed.wf.CopyRules(seed.wf.DEFAULT_RULES)
  local catalog={}
  for _,r in ipairs(rules) do catalog["pattern:"..r.pattern]=true end
  local extra={
    {pattern="alpha",replacement="beta",usePattern=false},
    {pattern="beta",replacement="Gott",usePattern=false},
    {pattern="(Gott)",replacement="%1!",usePattern=true},
    {pattern="(%d+)",replacement="[%1]",usePattern=true},
    {pattern="%b()",replacement="B",usePattern=true},
    {pattern="%f[%a]npc%f[%A]",replacement="unit",usePattern=true},
    {pattern="a+b",replacement="L",usePattern=false},
    {pattern="Gott",replacement="disabled",usePattern=false,enabled=false}
  }
  for _,r in ipairs(extra) do rules[#rules+1]=r end
  while #rules<99 do
    local i=#rules+1
    rules[i]={pattern="keyword"..i,replacement="value"..i,usePattern=false,enabled=i%7~=0}
  end
  rules[100]={pattern="[",replacement="broken",usePattern=true}
  local c=setup({ui=false,saved={enabled=true,rules=rules,standardCatalog=catalog}})
  assertEqual(#c.wf.GetRules(),100)
  local function reference(input)
    for _,r in ipairs(c.wf.GetRules()) do
      if r.enabled~=false then
        local p=r.usePattern==false and (r.pattern:gsub("(%W)","%%%1")) or r.pattern
        local ok,out=pcall(string.gsub,input,p,r.replacement)
        if ok then input=out end
      end
    end
    return input
  end
  local inputs={"alpha beta","Gott Göttin GÖTT Soul","npc npc2 (a(b))","a+b 123",
    "keyword31 keyword42 keyword99","Gott\0Soul","Heilig HEILIG Holy HOLINESS","unchanged"}
  for i=1,128 do inputs[#inputs+1]=inputs[(i-1)%8+1].." / "..i end
  local function verify()
    for repeatIndex=1,2 do
      for _,input in ipairs(inputs) do assertEqual(c.wf.Replace(input),reference(input)) end
    end
  end
  verify()
  local value,_,status=c.wf.TitleFilterResult("alpha beta",false)
  assertEqual(value,nil); assertEqual(status,"miss")
  value,_,status=c.wf.TitleFilterResult("alpha beta",true)
  assertEqual(value,nil); assertEqual(status,"error")
  assert(c.wf.UpdateRule(100,{pattern="never-match",replacement="fixed",usePattern=false}))
  verify()
  value,_,status=c.wf.TitleFilterResult("alpha beta",false)
  assertEqual(status,"ready"); assertEqual(value,reference("alpha beta"))
  assert(c.wf.MoveRule(20,-1))
  verify()
  assert(c.wf.UpdateRule(19,{pattern="beta",replacement="Soul",usePattern=false}))
  verify()
  c.wf.SetEnabled(false); assertEqual(c.wf.Replace("alpha beta"),"alpha beta")
  c.wf.SetEnabled(true); verify()
end)

-- Inventory candidates are CI-only; production fixture prefix unchanged.
local function inventoryFixture()
  local function object(kind,parent)
    local o={kind=kind,parent=parent,children={},regions={},shown=true}
    function o:GetObjectType() return self.kind end
    function o:GetParent() return self.parent end
    function o:GetChildren() return (table.unpack or unpack)(self.children) end
    function o:GetRegions() return (table.unpack or unpack)(self.regions) end
    if parent then
      local list=kind=="FontString" and parent.regions or parent.children
      list[#list+1]=o
    end
    return o
  end
  local api={
    accessible=function(o) return not o.denied end,
    visible=function(o)
      while o do if not o.shown then return false end; o=o.parent end
      return true
    end,
    inspect=function(o) o.value=(o.value or ""):gsub("Gott","ott") end
  }
  return dofile("tests/inventory_candidates.lua"),object,api
end
case("Inventory full graph records both directions and compact index only text",function()
  local I,object,api=inventoryFixture()
  local root=object("Frame")
  local child=object("Frame",root)
  local font=object("FontString",child)
  local hidden=object("Frame",root); hidden.shown=false
  local hiddenFont=object("FontString",hidden)
  local denied=object("Frame",root); denied.denied=true
  local inaccessible=object("FontString",denied)
  for _,mode in ipairs({"graph","compact"}) do
    local inv=I.new(root,mode,api)
    local s=inv:discover()
    assertEqual(s.visited,6); assertEqual(s.fonts,2); assertEqual(s.inaccessible,1)
    assert(inv.fonts[font] and inv.fonts[hiddenFont] and not inv.fonts[inaccessible])
    if mode=="graph" then
      assertEqual(inv.types[child],"Frame")
      assertEqual(inv.parents[font],child); assert(inv.children[child][font])
      assertEqual(inv.parents[child],root); assert(inv.children[root][child])
    else assertEqual(inv.types,nil); assertEqual(inv.parents,nil) end
    font.value="Gott"; hiddenFont.value="Gott"
    local visited=inv:scanKnown()
    assertEqual(visited.inspected,1); assertEqual(font.value,"ott"); assertEqual(hiddenFont.value,"Gott")
  end
end)
case("Inventory observed reparent and reconciliation update both edges and live scope",function()
  local I,object,api=inventoryFixture()
  local root=object("Frame")
  local a,b=object("Frame",root),object("Frame",root)
  local font=object("FontString",a); font.value="Gott"
  local inv=I.new(root,"graph",api); inv:discover()
  a.regions={}; b.regions={font}; font.parent=b
  assert(inv:observe(font)); assert(not inv.children[a][font])
  assert(inv.children[b][font]); assertEqual(inv.parents[font],b)
  local outside=object("Frame"); b.regions={}; font.parent=outside
  font.value="Gott"
  assertEqual(inv:scanKnown().inspected,0); assertEqual(font.value,"Gott")
  local late=object("FontString",a); late.value="Gott"
  assertEqual(inv:scanKnown().inspected,0); assertEqual(late.value,"Gott")
  inv:discover()
  assert(not inv.fonts[font]); assert(inv.fonts[late])
  assertEqual(inv:scanKnown().inspected,1); assertEqual(late.value,"ott")
  inv:forget(late); assert(not inv.fonts[late]); assert(not inv.children[a][late])
end)
case("Inventory direct reads recheck visibility and access without cached approval",function()
  local I,object,api=inventoryFixture()
  local root=object("Frame"); local font=object("FontString",root); font.value="Gott"
  local inv=I.new(root,"compact",api); inv:discover()
  font.denied=true
  assertEqual(inv:scanKnown().inspected,0); assertEqual(font.value,"Gott")
  font.denied=false; root.shown=false
  assertEqual(inv:scanKnown().inspected,0); assertEqual(font.value,"Gott")
  root.shown=true
  assertEqual(inv:scanKnown().inspected,1); assertEqual(font.value,"ott")
end)
case("Inventory weak graph and compact index do not retain detached objects or roots",function()
  local I,object,api=inventoryFixture()
  for _,mode in ipairs({"graph","compact"}) do
    local root=object("Frame"); local child=object("Frame",root); local font=object("FontString",child)
    local watch=setmetatable({root,child,font},{__mode="v"})
    local inv=I.new(root,mode,api); inv:discover()
    root.children={}; child=nil; font=nil
    collectgarbage("collect"); collectgarbage("collect")
    assertEqual(watch[2],nil); assertEqual(watch[3],nil); assertEqual(next(inv.fonts),nil)
    root=nil; collectgarbage("collect"); collectgarbage("collect")
    assertEqual(watch[1],nil); assertEqual(inv.root[1],nil)
    assertEqual(inv:scanKnown().visited,0)
  end
end)

case("Identity inventory keys survive relocation and reparent without synthetic GUID allocation",function()
  local _,object,api=inventoryFixture()
  local I=dofile("tests/inventory_identity.lua")
  local root=object("Frame"); local a=object("Frame",root); local b=object("Frame",root)
  local font=object("FontString",a); font.value="Gott"
  local inv=I.new(api); inv:addRoot(root); assert(inv:observeFont(font))
  local generation=inv:bind(font,"Creature-A")
  local g,r,guid=inv:ticket(font); assertEqual(g,generation); assertEqual(guid,"Creature-A")
  font.position={10,20}; font.position={300,400}
  a.regions={}; b.regions={font}; font.parent=b
  assert(inv.fonts[font]); assert(inv:valid(font,g,r,guid)); assert(inv:inspectNow(font))
  assertEqual(font.value,"ott")
  local outside=object("Frame"); font.parent=outside; b.regions={}
  assert(not inv:valid(font,g,r,guid)); assert(not inv:inspectNow(font))
  inv:addRoot(outside); assert(inv:valid(font,g,r,guid))
  inv:removeRoot(outside); assert(not inv:valid(font,g,r,guid))
end)
case("Identity inventory distinguishes recycled unit and rule revision from stable object",function()
  local _,object,api=inventoryFixture()
  local I=dofile("tests/inventory_identity.lua")
  local root=object("Frame"); local font=object("FontString",root)
  local inv=I.new(api); inv:addRoot(root)
  inv:bind(font,"Creature-A"); local g,r,id=inv:ticket(font)
  assert(inv:valid(font,g,r,id))
  inv:bind(font,"Creature-B"); assert(inv.fonts[font]); assert(not inv:valid(font,g,r,id))
  local g2,r2,id2=inv:ticket(font); assert(g2>g); assert(inv:valid(font,g2,r2,id2))
  inv:bind(font,"Creature-B"); assert(not inv:valid(font,g2,r2,id2))
  local g3,r3,id3=inv:ticket(font); inv:invalidateRules(); assert(not inv:valid(font,g3,r3,id3))
  inv:forget(font); assert(not inv.fonts[font]); assert(not inv:valid(font,g3,r3,id3))
end)
case("Identity inventory coalesces observed dirty hints but live visible reads are immediate",function()
  local _,object,api=inventoryFixture()
  local I=dofile("tests/inventory_identity.lua")
  local root=object("Frame"); local font=object("FontString",root); font.value="Gott"
  local inv=I.new(api); inv:addRoot(root); assert(inv:observeFont(font))
  for i=1,1000 do assert(inv:markDirty(font)) end
  assertEqual(inv.dirtyCount,1)
  local v,done=inv:drainDirty(1); assertEqual(v,1); assertEqual(done,1); assertEqual(font.value,"ott")
  font.value="Gott"; assert(inv:inspectNow(font)); assertEqual(font.value,"ott")
  font.denied=true; font.value="Gott"; assert(inv:markDirty(font))
  v,done=inv:drainDirty(1); assertEqual(done,0); assertEqual(font.value,"Gott")
  font.denied=false
  -- Native-like update without dirty event still found on known read.
  assertEqual(inv.dirtyCount,0); inv:scanKnown(); assertEqual(font.value,"ott")
end)
case("Identity inventory budgeted reconciliation finds unknown native and detached text",function()
  local _,object,api=inventoryFixture()
  local I=dofile("tests/inventory_identity.lua")
  local root=object("Frame"); local detached=object("Frame")
  local inv=I.new(api); inv:addRoot(root); inv:addRoot(detached)
  for i=1,100 do local p=object("Frame",root); local font=object("FontString",p); font.value="Gott" end
  local label=object("FontString",detached); label.value="Gott"
  assert(inv:beginDiscovery())
  local steps=0
  repeat
    local n,more=inv:stepDiscovery(7); assert(n<=7); steps=steps+n
    if not more then break end
  until false
  assertEqual(steps,203); assert(inv.fonts[label]); assertEqual(label.value,"ott")
  local late=object("FontString",root); late.value="Gott"; inv:scanKnown(); assertEqual(late.value,"Gott")
  assert(inv:beginDiscovery()); while select(2,inv:stepDiscovery(7)) do end
  assert(inv.fonts[late]); assertEqual(late.value,"ott")
  root.GetRegions=function() error("enumeration refused") end
  assert(inv:beginDiscovery()); while select(2,inv:stepDiscovery(7)) do end
  assert(inv.needsDiscovery)
end)
case("Identity inventory dirty overflow requests reconciliation and weak tickets retain no objects",function()
  local _,object,api=inventoryFixture()
  local I=dofile("tests/inventory_identity.lua")
  local root=object("Frame"); local inv=I.new(api); inv:addRoot(root)
  inv.maxDirty=2; inv.needsDiscovery=false
  local a,b,c=object("FontString",root),object("FontString",root),object("FontString",root)
  inv:bind(a,"Creature-A"); inv:observeFont(b); inv:observeFont(c)
  assert(inv:markDirty(a)); assert(inv:markDirty(b)); assert(not inv:markDirty(c)); assert(inv.needsDiscovery)
  local watch=setmetatable({a,b,c,root},{__mode="v"}); root.regions={}; a=nil;b=nil;c=nil;root=nil
  collectgarbage("collect"); collectgarbage("collect")
  assertEqual(watch[1],nil); assertEqual(watch[2],nil); assertEqual(watch[3],nil); assertEqual(watch[4],nil)
  assertEqual(next(inv.fonts),nil); assertEqual(next(inv.bindings),nil)
  inv:drainDirty(2); assertEqual(inv.dirtyCount,0)
end)

case("Confirmed FontString identity avoids repeat type queries without skipping live text or protection",function()
  local c=setup({ui=false})
  local a=c.create("Frame",nil,UIParent); local b=c.create("Frame",nil,UIParent)
  local font=a:CreateFontString(); font.value="Gott"
  local calls=0
  local original=font.GetObjectType
  font.GetObjectType=function(self) calls=calls+1; return original(self) end
  c.wf.FilterVisibleNow(a); assertEqual(calls,1); assertEqual(font.value,"ott")
  font.value="Seele"; c.wf.FilterVisibleNow(a)
  assertEqual(calls,1); assertEqual(font.value,"Meele")
  a.regions={}; b.regions={font}; font.parent=b; font.value="Gott"
  c.wf.FilterVisibleNow(b); assertEqual(calls,1); assertEqual(font.value,"ott")
  font.value="Seele"; font.IsForbidden=function() return true end
  c.wf.FilterVisibleNow(b); assertEqual(calls,1); assertEqual(font.value,"Seele")
  font.IsForbidden=function() return false end
  c.wf.FilterVisibleNow(b); assertEqual(calls,1); assertEqual(font.value,"Meele")
  local late=b:CreateFontString(); late.value="Gott"
  c.wf.FilterVisibleNow(b); assertEqual(late.value,"ott")
end)
case("FontString identity registry does not infer a type from text or pin detached regions",function()
  local c=setup({ui=false})
  local root=c.create("Frame",nil,UIParent)
  local font=root:CreateFontString(); font.value="Gott"
  local queries=0
  font.GetObjectType=function() queries=queries+1; if queries==1 then error("not readable") end; return "FontString" end
  c.wf.FilterVisibleNow(root); assertEqual(font.value,"Gott")
  c.wf.FilterVisibleNow(root); assertEqual(font.value,"ott"); assertEqual(queries,2)
  c.wf.FilterVisibleNow(root); assertEqual(queries,2)
  local watch=setmetatable({font},{__mode="v"}); root.regions={}; font=nil
  collectgarbage("collect"); collectgarbage("collect"); assertEqual(watch[1],nil)
end)
case("Identity reconciliation slice alternates dirty and discovery within combat and clock budgets",function()
  local _,object,api=inventoryFixture()
  local I=dofile("tests/inventory_identity.lua")
  local root=object("Frame"); local inv=I.new(api); inv:addRoot(root)
  for i=1,40 do
    local font=object("FontString",root); font.value="Gott"
    assert(inv:observeFont(font)); assert(inv:markDirty(font))
  end
  local s=inv:runSlice(true)
  assertEqual(s.work,16); assertEqual(s.dirty,8); assertEqual(s.discovery,8); assert(s.more)
  local time=0
  s=inv:runSlice(false,function() time=time+0.3; return time end)
  assert(s.work<=4); assert(s.dirty>0 and s.discovery>0)
  local iterations=0
  repeat
    s=inv:runSlice(true); assert(s.work<=16); iterations=iterations+1; assert(iterations<20)
  until not s.more
  for _,font in ipairs(root.regions) do assertEqual(font.value,"ott") end
end)
case("Identity reconciliation errors defer retry to a later slice instead of spinning",function()
  local _,object,api=inventoryFixture()
  local I=dofile("tests/inventory_identity.lua")
  local root=object("Frame"); local inv=I.new(api); inv:addRoot(root)
  local attempts=0
  root.GetRegions=function() attempts=attempts+1; error("refused") end
  local s=inv:runSlice(false)
  assertEqual(attempts,1); assertEqual(s.work,1); assert(s.finished and s.more)
  s=inv:runSlice(false); assertEqual(attempts,2); assert(s.more)
  root.GetRegions=function() return nil end
  s=inv:runSlice(false); assert(s.finished and not s.more)
end)

case("Confirmed container identity avoids repeat type queries but discovers new children and regions",function()
  local c=setup({ui=false})
  local root=c.create("Frame",nil,UIParent)
  local calls=0
  root.GetObjectType=function() calls=calls+1; return "Frame" end
  c.wf.FilterVisibleNow(root); assertEqual(calls,1)
  local child=c.create("Frame",nil,root)
  local font=child:CreateFontString(); font.value="Gott"
  local direct=root:CreateFontString(); direct.value="Seele"
  c.wf.FilterVisibleNow(root)
  assertEqual(calls,1); assertEqual(font.value,"ott"); assertEqual(direct.value,"Meele")
  root.IsForbidden=function() return true end
  font.value="Gott"; direct.value="Seele"
  c.wf.FilterVisibleNow(root); assertEqual(font.value,"Gott"); assertEqual(direct.value,"Seele")
  root.IsForbidden=function() return false end
  c.wf.FilterVisibleNow(root); assertEqual(calls,1); assertEqual(font.value,"ott"); assertEqual(direct.value,"Meele")
end)
case("Unknown and secret type observations are retried rather than permanently classified",function()
  local c=setup({ui=false})
  local root=c.create("Frame",nil,UIParent)
  local label=root:CreateFontString(); label.value="Gott"
  local calls=0
  label.GetObjectType=function()
    calls=calls+1
    if calls==1 then return nil elseif calls==2 then return "" elseif calls==3 then return "secret-kind" end
    return "FontString"
  end
  _G.issecretvalue=function(value) return value=="secret-kind" end
  for i=1,3 do c.wf.FilterVisibleNow(root); assertEqual(calls,i); assertEqual(label.value,"Gott") end
  c.wf.FilterVisibleNow(root); assertEqual(calls,4); assertEqual(label.value,"ott")
  c.wf.FilterVisibleNow(root); assertEqual(calls,4)
end)
case("Reusable access and visibility checks still fail closed and recover from changing ancestry",function()
  local c=setup({ui=false})
  local root=c.create("Frame",nil,UIParent)
  local label=root:CreateFontString(); label.value="Gott"
  c.wf.FilterVisibleNow(root); assertEqual(label.value,"ott")
  label.value="Seele"; root.IsForbidden=function() error("denied") end
  c.wf.FilterVisibleNow(label); assertEqual(label.value,"Seele")
  root.IsForbidden=function() return false end
  _G.InCombatLockdown=function() return true end
  root.IsProtected=function() return true end
  c.wf.FilterVisibleNow(label); assertEqual(label.value,"Seele")
  root.IsProtected=function() return false end
  label.IsVisible=function() error("visibility unavailable") end
  c.wf.FilterVisibleNow(label); assertEqual(label.value,"Seele")
  label.IsVisible=function() return true end
  c.wf.FilterVisibleNow(label); assertEqual(label.value,"Meele")
end)

case("Owned empty title accepts ordinary nil readback and publishes only validated nonempty output",function()
  local c,plate,watcher=titleFixture()
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  local get=c.fsMethods.GetText
  c.fsMethods.GetText=function(self)
    local value=get(self)
    if value=="" then return nil end
    return value
  end
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  assertEqual(#plate.regions,1); assertEqual(#callbacks,1)
  local label=plate.regions[1]; assert(label:IsShown()); assertEqual(label:GetText(),nil)
  table.remove(callbacks,1)(); assertEqual(label:GetText(),"<Untüte Meele>")
  C_TooltipInfo.GetUnit=function() return {lines={{leftText="NPC"},{leftText="<Gebet>"}}} end
  watcher.scripts.OnEvent(watcher,"UNIT_NAME_UPDATE","nameplate1")
  assertEqual(label:GetText(),nil); assert(label:IsShown()); assertEqual(#callbacks,1)
  table.remove(callbacks,1)(); assertEqual(label:GetText(),"<Debet>"); assertEqual(#plate.regions,1)
end)
case("Owned title retries failed empty readback using same label and diagnostic does not rescan",function()
  local c,plate,watcher=titleFixture()
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  local get=c.fsMethods.GetText
  local bad=true
  c.fsMethods.GetText=function(self)
    if bad and (self.value=="" or self.value=="text loading") then return "not-empty" end
    return get(self)
  end
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  assertEqual(#callbacks,0); assertEqual(#plate.regions,1)
  local label=plate.regions[1]; assert(not label:IsShown())
  c.wf.TitleCommand("diag"); assertContains(c.messages[#c.messages],"initial-loading-readback")
  assertEqual(#plate.regions,1); assertEqual(#callbacks,0)
  bad=false
  watcher.scripts.OnEvent(watcher,"UNIT_NAME_UPDATE","nameplate1")
  assertEqual(#plate.regions,1); assertEqual(#callbacks,1); assert(label:IsShown())
  table.remove(callbacks,1)(); assertEqual(label:GetText(),"<Untüte Meele>")
end)
case("Owned title rejects nil readback for nonempty publication",function()
  local c,plate,watcher=titleFixture()
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  local get=c.fsMethods.GetText
  c.fsMethods.GetText=function(self)
    if self.value=="<Untüte Meele>" then return nil end
    return get(self)
  end
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  assertEqual(#callbacks,1)
  table.remove(callbacks,1)()
  assert(plate.regions[1]:IsShown()); assertEqual(plate.regions[1]:GetText(),"text loading")
  c.wf.TitleCommand("diag"); assertContains(c.messages[#c.messages],"text-readback")
end)
case("Performance detail reports timed immediate traversal size without rescanning",function()
  local c=setup({ui=false})
  local root=c.create("Frame",nil,UIParent)
  local font=root:CreateFontString(); font.value="Gott"
  local ticks=0
  _G.debugprofilestop=function() ticks=ticks+10; return ticks end
  assertEqual(c.wf.FilterVisibleNow(root),2)
  c.slash("perf detail")
  local line=c.messages[#c.messages-1]
  assertContains(line,"Quelle: explicit"); assertContains(line,"Objekte: 2")
  assertContains(line,"Wurzeln: 1"); assertContains(line,"Sofortfehler: 0")
  assertEqual(ticks,20)
end)

case("Owned title uses verified text loading only when initial empty readback fails",function()
  local c,plate,watcher=titleFixture()
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  local get,set,hide=c.fsMethods.GetText,c.fsMethods.SetText,c.fsMethods.Hide
  local empty,writes,hides=0,0,0
  c.fsMethods.GetText=function(self)
    if self.value=="" then return "not-empty" end
    return get(self)
  end
  c.fsMethods.SetText=function(self,text)
    writes=writes+1
    if text=="" then empty=empty+1
    else assert(text=="text loading" or text=="<Untüte Meele>" or text=="<Debet>") end
    return set(self,text)
  end
  c.fsMethods.Hide=function(self) hides=hides+1; return hide(self) end
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  local label=plate.regions[1]
  assertEqual(#plate.regions,1); assertEqual(#callbacks,1); assert(label:IsShown())
  assertEqual(label:GetText(),"text loading"); assertEqual(empty,1); assertEqual(writes,2)
  c.wf.TitleCommand("diag"); assertContains(c.messages[#c.messages],"Loading-Fallbacks: 1")
  table.remove(callbacks,1)()
  assertEqual(label:GetText(),"<Untüte Meele>"); assertEqual(writes,3); assertEqual(hides,0)
  c.wf.RefreshTitleOverlays()
  assertEqual(writes,3)
  C_TooltipInfo.GetUnit=function() return {lines={{leftText="NPC"},{leftText="<Gebet>"}}} end
  watcher.scripts.OnEvent(watcher,"UNIT_NAME_UPDATE","nameplate1")
  assertEqual(label:GetText(),"text loading"); assertEqual(empty,1); assertEqual(#callbacks,1)
  table.remove(callbacks,1)()
  assertEqual(label:GetText(),"<Debet>"); assertEqual(writes,5); assertEqual(hides,0)
  assertEqual(#plate.regions,1)
end)
case("Owned title loading fallback recovers empty setter exception and cancels on removal",function()
  local c,plate,watcher=titleFixture()
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  local set=c.fsMethods.SetText
  c.fsMethods.SetText=function(self,text)
    if text=="" then error("empty unsupported") end
    assertEqual(text,"text loading")
    return set(self,text)
  end
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  local label=plate.regions[1]; assertEqual(label:GetText(),"text loading"); assert(label:IsShown())
  assertEqual(#callbacks,1)
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_REMOVED","nameplate1")
  assert(not label:IsShown())
  table.remove(callbacks,1)()
  assert(not label:IsShown()); assertEqual(label:GetText(),"text loading")
end)
case("Owned title loading fallback never writes after access is lost",function()
  local c,plate,watcher=titleFixture()
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  local set=c.fsMethods.SetText
  local loadingWrites=0
  c.fsMethods.SetText=function(self,text)
    if text=="" then
      self.IsForbidden=function() return true end
      error("access lost")
    end
    loadingWrites=loadingWrites+1
    return set(self,text)
  end
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  assertEqual(#plate.regions,1); assertEqual(#callbacks,0); assertEqual(loadingWrites,0)
  c.wf.TitleCommand("diag"); assertContains(c.messages[#c.messages],"Loading-Fallbacks: 0")
end)

case("Known FontString Show uses direct leaf check and observes native changes and current access",function()
  local c=setup({ui=false})
  local parent=c.create("Frame",nil,UIParent)
  local font=parent:CreateFontString()
  font.value="Gott"; c.wf.FilterVisibleNow(font)
  font.value="Seele"; font:Show(); assertEqual(font.value,"Meele")
  font.value="Gebet"; font:Show(); assertEqual(font.value,"Debet")
  parent.IsForbidden=function() return true end
  font.value="Gott"; font:Show(); assertEqual(font.value,"Gott")
  parent.IsForbidden=function() return false end
  font:Show(); assertEqual(font.value,"ott")
  c.slash("perf detail"); assertContains(c.messages[#c.messages],"Direkte FontShows: 3")
  local detached=c.create("Frame",nil,nil):CreateFontString()
  detached.value="Seele"
  c.wf.RegisterVisibilityRoot(font,function(_,roots) roots[#roots+1]=detached end)
  font:Show(); assertEqual(detached.value,"Meele")
end)
case("Visibility registration retries only failed shared hooks and preserves type identity",function()
  local c=setup({ui=false})
  local root=c.create("Frame",nil,UIParent)
  local original=getmetatable(root).__index
  local methods=setmetatable({Show=original.Show,SetShown=function(self,shown) self.visible=shown end},{__index=original})
  setmetatable(root,{__index=methods})
  local hook=_G.hooksecurefunc
  local showAttempts,setAttempts=0,0
  _G.hooksecurefunc=function(owner,key,cb)
    if owner==methods and key=="Show" then
      showAttempts=showAttempts+1
      if showAttempts==1 then error("temporarily unavailable") end
    elseif owner==methods and key=="SetShown" then setAttempts=setAttempts+1 end
    return hook(owner,key,cb)
  end
  c.wf.RegisterVisibilityRoot(root)
  assertEqual(showAttempts,1); assertEqual(setAttempts,1)
  local font=root:CreateFontString(); font.value="Gott"
  c.wf.FilterVisibleNow(root)
  assertEqual(showAttempts,1); assertEqual(font.value,"ott")
  c.wf.RegisterVisibilityRoot(root); c.wf.RegisterVisibilityRoot(root)
  assertEqual(showAttempts,2); assertEqual(setAttempts,1)
  font.value="Seele"; root:Show(); assertEqual(font.value,"Meele")
  font.value="Gebet"; root:SetShown(true); assertEqual(font.value,"Debet")
  c.slash("perf detail"); assertContains(c.messages[#c.messages],"Hookfehler: 1")
end)
case("Enumeration getter failure and malformed children do not discard reachable sibling text",function()
  local c=setup({ui=false})
  local root=c.create("Frame",nil,UIParent)
  local bad=c.create("Frame",nil,root)
  local sibling=root:CreateFontString(); sibling.value="Gott"
  local inner=bad:CreateFontString(); inner.value="Seele"
  local methods=getmetatable(bad).__index
  setmetatable(bad,{__index=function(self,key)
    if key=="GetChildren" then error("unavailable getter") end
    return methods[key]
  end})
  local original=root.GetRegions
  root.GetRegions=function(self) return "invalid",17,original(self) end
  c.wf.FilterVisibleNow(root)
  assertEqual(sibling.value,"ott"); assertEqual(inner.value,"Meele")
  c.slash("perf detail")
  assertContains(c.messages[#c.messages],"Enumerationsfehler: 1")
  assertContains(c.messages[#c.messages],"ungültige Kinder: 2")
end)
case("Faulty profiling clock does not wedge synchronous root guard",function()
  local c=setup({ui=false})
  local root=c.create("Frame",nil,UIParent)
  local font=root:CreateFontString(); font.value="Gott"
  _G.debugprofilestop=function() error("clock unavailable") end
  assertEqual(c.wf.FilterVisibleNow(root),2); assertEqual(font.value,"ott")
  font.value="Seele"; assertEqual(c.wf.FilterVisibleNow(root),2); assertEqual(font.value,"Meele")
  font.value="Gebet"; font:Show(); assertEqual(font.value,"Debet")
  _G.debugprofilestop=nil
end)
case("Owned label reactivation contains a Show that changes visibility then throws",function()
  local c,plate,watcher=titleFixture()
  _G.C_Timer=nil
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  local label=plate.regions[1]; assert(label:IsShown())
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_REMOVED","nameplate1")
  assert(not label:IsShown())
  label.Show=function(self) self.visible=true; error("partial Show") end
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  assert(not label:IsShown()); assertEqual(#plate.regions,1)
end)

case("Unreadable visibility result skips only affected subtree and recovers on later scan",function()
  local c=setup({ui=false})
  local root=c.create("Frame",nil,UIParent)
  local bad=c.create("Frame",nil,root)
  local inner=bad:CreateFontString(); inner.value="Gott"
  local sibling=root:CreateFontString(); sibling.value="Seele"
  local token={}
  bad.IsVisible=function() return token end
  _G.issecretvalue=function(value) return value==token end
  c.wf.FilterVisibleNow(root)
  assertEqual(inner.value,"Gott"); assertEqual(sibling.value,"Meele")
  c.slash("perf detail"); assertContains(c.messages[#c.messages],"Sichtbarkeit nicht lesbar: 1")
  bad.IsVisible=function() return true end
  c.wf.FilterVisibleNow(root); assertEqual(inner.value,"ott")
end)
case("Visibility API refusal and throwing visibility getter cannot abort reachable sibling scan",function()
  local c=setup({ui=false})
  local root=c.create("Frame",nil,UIParent)
  local bad=c.create("Frame",nil,root)
  local inner=bad:CreateFontString(); inner.value="Gott"
  local sibling=root:CreateFontString(); sibling.value="Seele"
  local token={}
  bad.IsVisible=function() return token end
  _G.canaccessvalue=function(value) return value~=token end
  c.wf.FilterVisibleNow(root); assertEqual(inner.value,"Gott"); assertEqual(sibling.value,"Meele")
  bad.IsVisible=function() error("secret visibility") end
  sibling.value="Gebet"
  c.wf.FilterVisibleNow(root); assertEqual(sibling.value,"Debet"); assertEqual(inner.value,"Gott")
  c.slash("perf detail"); assertContains(c.messages[#c.messages],"Sichtbarkeit nicht lesbar: 2")
end)
case("Peak root diagnostic records only bounded readable frame name at new peak",function()
  local c=setup({ui=false})
  local root=c.create("Frame",nil,UIParent)
  root.GetName=function() return "TestNamedFrame" end
  local font=root:CreateFontString(); font.value="Gott"
  local clock=0
  _G.debugprofilestop=function() clock=clock+10; return clock end
  c.wf.FilterVisibleNow(root)
  c.slash("perf detail"); assertContains(c.messages[#c.messages],"Peak-Wurzel: TestNamedFrame")
  root.GetName=function() error("unreadable") end
  _G.debugprofilestop=function() clock=clock+20; return clock end
  font.value="Seele"; c.wf.FilterVisibleNow(root); assertEqual(font.value,"Meele")
  c.slash("perf detail"); assertContains(c.messages[#c.messages],"Peak-Wurzel: unavailable")
end)

case("Missing title source uses loading without fake filter jobs and recovers on name update",function()
  local c,plate,watcher=titleFixture()
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  local reads,writes,filters=0,0,0
  local set=c.fsMethods.SetText
  c.fsMethods.SetText=function(self,text) writes=writes+1; return set(self,text) end
  local filter=c.wf.TitleFilterResult
  c.wf.TitleFilterResult=function(...) filters=filters+1; return filter(...) end
  C_TooltipInfo.GetUnit=function() reads=reads+1; return nil end
  _G.GetTime=function() return 100 end
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  local label=plate.regions[1]
  assertEqual(label:GetText(),"text loading"); assert(label:IsShown())
  assertEqual(#callbacks,0); assertEqual(filters,0); assertEqual(reads,1)
  local initialWrites=writes
  for i=1,1000 do c.wf.RefreshTitleOverlays() end
  assertEqual(writes,initialWrites); assertEqual(reads,1); assertEqual(filters,0)
  assertEqual(#plate.regions,1); assertEqual(#callbacks,0)
  c.wf.TitleCommand("diag"); assertContains(c.messages[#c.messages],"fehlende Quellen: 1")
  C_TooltipInfo.GetUnit=function() return {lines={{leftText="NPC"},{leftText="<Gebet>"}}} end
  watcher.scripts.OnEvent(watcher,"UNIT_NAME_UPDATE","nameplate1")
  assertEqual(#callbacks,1); assertEqual(label:GetText(),"")
  table.remove(callbacks,1)(); assertEqual(label:GetText(),"<Debet>"); assert(label:IsShown())
end)
case("Missing title placeholders respect cast removal disabled and names-only lifecycle",function()
  local c,plate,watcher,mode=titleFixture()
  C_TooltipInfo.GetUnit=function() error("unavailable") end
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  local label=plate.regions[1]; assertEqual(label:GetText(),"text loading"); assert(label:IsShown())
  _G.UnitCastingInfo=function() return "cast" end
  watcher.scripts.OnEvent(watcher,"UNIT_SPELLCAST_START","nameplate1"); assert(not label:IsShown())
  c.wf.RefreshTitleOverlays(); assert(not label:IsShown())
  _G.UnitCastingInfo=nil
  watcher.scripts.OnEvent(watcher,"UNIT_SPELLCAST_STOP","nameplate1"); assert(label:IsShown())
  mode("1"); c.wf.RefreshTitleOverlays(); assert(not label:IsShown())
  mode("0"); c.wf.RefreshTitleOverlays(); assert(label:IsShown())
  c.wf.SetEnabled(false); assert(not label:IsShown())
  c.wf.SetEnabled(true); assert(label:IsShown())
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_REMOVED","nameplate1")
  assert(not label:IsShown()); assertEqual(#plate.regions,1)
end)
case("Synchronous invalid or throwing title calculation uses loading without filtering the placeholder",function()
  local c,plate,watcher=titleFixture()
  WortfilterDB.asyncTitles=false
  local old=c.wf.TitleFilterResult
  c.wf.TitleFilterResult=function(text) assert(text~="text loading"); return nil,nil,"error" end
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  local label=plate.regions[1]; assertEqual(label:GetText(),"text loading"); assert(label:IsShown())
  c.wf.TitleFilterResult=function() error("calculation unavailable") end
  watcher.scripts.OnEvent(watcher,"UNIT_NAME_UPDATE","nameplate1")
  assertEqual(label:GetText(),"text loading"); assertEqual(#plate.regions,1)
  c.wf.TitleFilterResult=old
  watcher.scripts.OnEvent(watcher,"UNIT_NAME_UPDATE","nameplate1")
  assertEqual(label:GetText(),"<Untüte Meele>")
end)
case("Failed final setter replaces result with loading but never writes to a lost-access label",function()
  local c,plate,watcher=titleFixture()
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  local set=c.fsMethods.SetText
  c.fsMethods.SetText=function(self,text)
    if text=="<Untüte Meele>" then error("publication refused") end
    return set(self,text)
  end
  watcher.scripts.OnEvent(watcher,"NAME_PLATE_UNIT_ADDED","nameplate1")
  assertEqual(#callbacks,1); table.remove(callbacks,1)()
  local label=plate.regions[1]; assert(label:IsShown()); assertEqual(label:GetText(),"text loading")
  local attempted=0
  C_TooltipInfo.GetUnit=function() return {lines={{leftText="NPC"},{leftText="<Gebet>"}}} end
  c.fsMethods.SetText=function(self,text)
    if text=="<Debet>" then self.IsForbidden=function() return true end; error("access lost") end
    if text=="text loading" then attempted=attempted+1 end
    return set(self,text)
  end
  watcher.scripts.OnEvent(watcher,"UNIT_NAME_UPDATE","nameplate1")
  table.remove(callbacks,1)(); assertEqual(attempted,0)
end)

case("Owned async publication contains failed blank and loading writes without queueing",function()
  local c,plate,watcher=titleFixture()
  c.wf.RefreshTitleOverlays()
  local label=plate.regions[1]
  local originalSetter=label.SetText
  label.SetText=function(self,text)
    if text=="" or text=="text loading" then error("mock pending denied") end
    originalSetter(self,text)
  end
  local callbacks={}
  _G.C_Timer={After=function(_,cb) callbacks[#callbacks+1]=cb end}
  C_TooltipInfo.GetUnit=function() return {lines={{leftText="NPC"},{leftText="<Gebet>"}}} end
  watcher.scripts.OnEvent(watcher,"UNIT_NAME_UPDATE","nameplate1")
  assertEqual(#callbacks,0); assert(not label:IsShown()); assertEqual(#plate.regions,1)
  label.SetText=originalSetter
  watcher.scripts.OnEvent(watcher,"UNIT_NAME_UPDATE","nameplate1")
  assert(label:IsShown()); assertEqual(label:GetText(),"")
  table.remove(callbacks,1)(); assertEqual(label:GetText(),"<Debet>")
end)
case("Title range raises supported distance once after combat and preserves a larger setting",function()
  local c,plate,watcher,_,writes,options=titleFixture()
  options.nameplateMaxDistance="40"; options.nameplatePlayerMaxDistance="80"
  _G.InCombatLockdown=function() return true end
  watcher.scripts.OnEvent(watcher,"PLAYER_ENTERING_WORLD")
  assertEqual(writes(),0); assertEqual(options.nameplateMaxDistance,"40")
  _G.InCombatLockdown=function() return false end
  watcher.scripts.OnEvent(watcher,"PLAYER_REGEN_ENABLED")
  assertEqual(options.nameplateMaxDistance,"60"); assertEqual(options.nameplatePlayerMaxDistance,"80")
  assertEqual(writes(),1)
  for i=1,100 do c.wf.RefreshTitleOverlays() end
  c.wf.TitleCommand("range"); assertContains(c.messages[#c.messages],"60 (accepted)")
  assertContains(c.messages[#c.messages],"80 (unchanged)")
  assertEqual(writes(),1); assertEqual(#plate.regions,1)
  -- A later manual change is not fought on routine refresh.
  options.nameplateMaxDistance="50"; c.wf.RefreshTitleOverlays()
  assertEqual(options.nameplateMaxDistance,"50"); assertEqual(writes(),1)
end)
case("Title range accepts client clamp and locked CVar without retry or alternate setter",function()
  local c,plate,watcher,_,_,options=titleFixture()
  options.nameplateMaxDistance="40"; options.nameplatePlayerMaxDistance="30"
  C_CVar.GetCVarInfo=function(name)
    return options[name],"40",false,true,name=="nameplatePlayerMaxDistance",true,false
  end
  local attempts,legacy=0,0
  C_CVar.SetCVar=function(name,value)
    attempts=attempts+1; assertEqual(name,"nameplateMaxDistance"); assertEqual(value,"60")
    options[name]="45"
  end
  _G.SetCVar=function() legacy=legacy+1 end
  watcher.scripts.OnEvent(watcher,"PLAYER_ENTERING_WORLD")
  for i=1,100 do c.wf.RefreshTitleOverlays() end
  assertEqual(attempts,1); assertEqual(legacy,0)
  c.wf.TitleCommand("range"); assertContains(c.messages[#c.messages],"45 (limited)")
  assertContains(c.messages[#c.messages],"30 (locked)")
end)
case("Title range skips missing and read-only settings and does not retry rejected setter",function()
  local c,plate,watcher,_,_,options=titleFixture()
  options.nameplateMaxDistance="40"; options.nameplatePlayerMaxDistance=nil
  local attempts,legacy=0,0
  C_CVar.SetCVar=function() attempts=attempts+1; error("refused") end
  _G.SetCVar=function() legacy=legacy+1 end
  c.wf.RefreshTitleOverlays()
  for i=1,100 do c.wf.RefreshTitleOverlays() end
  assertEqual(attempts,1); assertEqual(legacy,0)
  c.wf.TitleCommand("range"); assertContains(c.messages[#c.messages],"40 (refused)")
  assertContains(c.messages[#c.messages],"unbekannt (unsupported)")
  C_CVar.GetCVarInfo=function() return "40","40",false,true,false,true,true end
  c.wf.TitleCommand("bars"); assertEqual(attempts,1)
  c.wf.TitleCommand("range"); assertContains(c.messages[#c.messages],"40 (locked)")
end)

case("Chat config lists saved and effective options without scans or writes",function()
  local c,plate,watcher,_,writes,options=titleFixture()
  options.nameplateMaxDistance="40"
  local scans=0
  local orig=C_NamePlate.GetNamePlates
  C_NamePlate.GetNamePlates=function(...) scans=scans+1; return orig(...) end
  c.slash("config")
  assertEqual(scans,0); assertEqual(writes(),0); assertEqual(#plate.regions,0)
  assertContains(table.concat(c.messages,"\n"),"range: Soll auto >=60; Ist 40")
  c.slash("config range 75")
  assertEqual(options.nameplateMaxDistance,"75"); assertEqual(WortfilterDB.displayOptions.range,"75")
  assertEqual(writes(),1); assertEqual(scans,1)
  c.slash("config range 75"); c.slash("config list")
  assertEqual(writes(),1); assertEqual(scans,1)
  c.slash("config range 101"); c.slash("config enemies maybe"); c.slash("config arbitrary 1")
  assertEqual(writes(),1); assertEqual(scans,1)
  c.slash("config range 35")
  assertEqual(options.nameplateMaxDistance,"35"); assertEqual(WortfilterDB.displayOptions.range,"35")
  assertEqual(writes(),2)
end)
case("Chat config applies persistent explicit profile once and respects auto off",function()
  local c,plate,watcher,_,writes,options=titleFixture()
  options.nameplateMaxDistance="40"
  WortfilterDB.displayOptions={range="75",enemies="0",onlynames="1"}
  WortfilterDB.autoDisplay=false
  c.wf.RefreshTitleOverlays(); assertEqual(writes(),0)
  c.slash("config auto on"); assertEqual(writes(),0)
  c.slash("config apply")
  assertEqual(options.nameplateMaxDistance,"75"); assertEqual(options.nameplateShowEnemies,"0")
  assertEqual(options.nameplateShowOnlyNames,"1"); assertEqual(writes(),3)
  for i=1,100 do c.wf.RefreshTitleOverlays() end
  assertEqual(writes(),3)
  c.slash("config auto off"); options.nameplateMaxDistance="45"
  c.slash("config apply"); assertEqual(options.nameplateMaxDistance,"45"); assertEqual(writes(),3)
end)
case("Chat config refuses combat and unsupported locked settings without replacing saved profile",function()
  local c,plate,watcher,_,writes,options=titleFixture()
  options.nameplateMaxDistance="40"
  WortfilterDB.displayOptions={range="40"}
  _G.InCombatLockdown=function() return true end
  c.slash("config range 70"); assertEqual(writes(),0); assertEqual(WortfilterDB.displayOptions.range,"40")
  _G.InCombatLockdown=function() return false end
  C_CVar.GetCVarInfo=function() return "40","40",false,true,true,true,false end
  c.slash("config range 70"); assertEqual(writes(),0); assertEqual(WortfilterDB.displayOptions.range,"40")
  c.slash("config playerrange 70"); assertEqual(WortfilterDB.displayOptions.playerrange,nil)
  C_CVar.GetCVarInfo=nil
  C_CVar.SetCVar=function(name,value) options[name]="45" end
  c.slash("config range 70"); assertEqual(WortfilterDB.displayOptions.range,"70")
  assertContains(c.messages[#c.messages],"Ist 45 (limited)")
end)
case("Chat config master title async and rule switches preserve rule content and avoid no-op refresh",function()
  local c,plate=titleFixture()
  local original=c.wf.GetRules()[1]
  local pattern,replacement=original.pattern,original.replacement
  c.slash("config enabled off"); assert(not c.wf.IsEnabled())
  c.slash("config enabled on"); assert(c.wf.IsEnabled())
  c.slash("config titles off"); assertEqual(WortfilterDB.titleOverlays,false)
  c.slash("config async off"); assertEqual(WortfilterDB.asyncTitles,false)
  c.slash("config async on"); assertEqual(WortfilterDB.asyncTitles,true)
  c.slash("config rule 1 off")
  assertEqual(c.wf.GetRules()[1].enabled,false)
  assertEqual(c.wf.GetRules()[1].pattern,pattern); assertEqual(c.wf.GetRules()[1].replacement,replacement)
  c.slash("config rule 1 down"); assertEqual(c.wf.GetRules()[2].pattern,pattern)
  c.slash("config rule 2 on"); assertEqual(c.wf.GetRules()[2].enabled,true)
  local ref=c.wf.GetRules()[2]; c.slash("config rule 2 on"); assertEqual(c.wf.GetRules()[2],ref)
  c.slash("config rules"); assertContains(c.messages[#c.messages],"Regeln: 18")
end)

-- Phase-specific contract for the historical casts_and_cvars benchmark.
-- No fixture prefix changes: older checkouts still use identical mocks.
local function assertRangeStartupAndWarmCounts(scenario)
  local c,plate,watcher,_,writes,options=titleFixture()
  if scenario=="supported" then
    options.nameplateMaxDistance="40"; options.nameplatePlayerMaxDistance="50"
  elseif scenario=="auto_off" then
    WortfilterDB.autoDisplay=false
  end
  local reads,lookups,lists,tooltips={},0,0,0
  local get=C_CVar.GetCVar
  C_CVar.GetCVar=function(name) reads[#reads+1]=name; return get(name) end
  local lookup,list,tooltip=C_NamePlate.GetNamePlateForUnit,C_NamePlate.GetNamePlates,C_TooltipInfo.GetUnit
  C_NamePlate.GetNamePlateForUnit=function(...) lookups=lookups+1; return lookup(...) end
  C_NamePlate.GetNamePlates=function(...) lists=lists+1; return list(...) end
  C_TooltipInfo.GetUnit=function(...) tooltips=tooltips+1; return tooltip(...) end
  assertEqual(c.wf.RefreshTitleOverlays(),1)
  local expected={}
  if scenario~="auto_off" then
    expected={"nameplateShowEnemies","nameplateShowFriends","nameplateShowAll","nameplateShowFriendlyNPCs","nameplateShowOnlyNames","nameplateMaxDistance"}
    if scenario=="supported" then expected[#expected+1]="nameplateMaxDistance" end
    expected[#expected+1]="nameplatePlayerMaxDistance"
    if scenario=="supported" then expected[#expected+1]="nameplatePlayerMaxDistance" end
  end
  expected[#expected+1]="nameplateShowOnlyNames"
  assertEqual(table.concat(reads,","),table.concat(expected,","))
  local startupCount=#reads
  local startupWrites=scenario=="supported" and 2 or 0
  assertEqual(startupCount,scenario=="supported" and 10 or scenario=="auto_off" and 1 or 8)
  assertEqual(writes(),startupWrites)
  if scenario=="supported" then
    assertEqual(options.nameplateMaxDistance,"60"); assertEqual(options.nameplatePlayerMaxDistance,"60")
  end
  local label=plate.regions[1]
  assert(label:IsShown()); assertEqual(label:GetText(),"<Untüte Meele>")
  local textWrites=0
  local setter=label.SetText
  label.SetText=function(self,text) textWrites=textWrites+1; return setter(self,text) end
  for i=1,1000 do
    _G.UnitCastingInfo=function() return "cast" end
    watcher.scripts.OnEvent(watcher,"UNIT_SPELLCAST_START","nameplate1")
    assert(not label:IsShown())
    _G.UnitCastingInfo=nil
    watcher.scripts.OnEvent(watcher,"UNIT_SPELLCAST_STOP","nameplate1")
    assert(label:IsShown()); assertEqual(label.value,"<Untüte Meele>")
    watcher.scripts.OnEvent(watcher,"CVAR_UPDATE","Sound_MasterVolume")
  end
  assertEqual(#reads,startupCount); assertEqual(writes(),startupWrites)
  assertEqual(lookups,0); assertEqual(lists,1); assertEqual(tooltips,1)
  assertEqual(textWrites,0); assertEqual(#plate.regions,1)
end
case("Range startup contract probes each unsupported distance exactly once and has zero warm CVar overhead",function()
  assertRangeStartupAndWarmCounts("unsupported")
end)
case("Range startup contract charges exactly one readback per changed supported distance and zero warm overhead",function()
  assertRangeStartupAndWarmCounts("supported")
end)
case("Range startup contract with auto off reads only actual display mode and never writes distance",function()
  assertRangeStartupAndWarmCounts("auto_off")
end)

-- JUnit document per runtime gives precise test name, stack trace and direct failure context.
local target=arg and arg[1] or "test-results.xml"
local function xml(s)
  return tostring(s):gsub("&","&amp;"):gsub("<","&lt;"):gsub(">","&gt;"):gsub('"',"&quot;"):gsub("'","&apos;")
end
local file=assert(io.open(target,"w"))
file:write('<?xml version="1.0" encoding="UTF-8"?>\n<testsuite name="Wortfilter" tests="',#results,'" failures="',failures,'">\n')
for _,r in ipairs(results) do
  file:write('  <testcase name="',xml(r.name),'">')
  if not r.passed then file:write('<failure message="',xml(r.error),'">',xml(r.error),'</failure>') end
  file:write('</testcase>\n')
end
file:write('</testsuite>\n'); file:close()
print(string.format("Completed %d named tests; %d failure(s). Report: %s",#results,failures,target))
if failures>0 then os.exit(1) end
