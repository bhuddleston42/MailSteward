local f=assert(io.open((arg[1] or ".").."/Panel.lua","r"))
PANEL=f:read("*a");f:close()
-- Exercise the real panel with a simulated Daylight send tab. The sender is a recorder.
local noop = function() end
local widgets = {}
local function widget(parent)
    local w = {parent = parent, visible = true, enabled = true, scripts = {}, value = ""}
    widgets[#widgets+1] = w
    function w:IsVisible() return self.visible and (not self.parent or self.parent:IsVisible()) end
    function w:IsShown() return self.visible end
    function w:SetScript(k, fn) self.scripts[k] = fn end
    function w:HookScript(k, fn)
        local prior = self.scripts[k]
        self.scripts[k] = function(...) if prior then prior(...) end; fn(...) end
    end
    function w:SetShown(flag)
        if self.visible == flag then return end
        self.visible = flag
        local fn = self.scripts[flag and "OnShow" or "OnHide"]
        if fn then fn(self) end
    end
    function w:Show() self:SetShown(true) end
    function w:Hide() self:SetShown(false) end
    function w:SetParent(p) self.parent = p end
    function w:SetText(t) self.value = t;if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self,false)end end
    function w:GetText() return self.value end
    function w:SetEnabled(flag) self.enabled = flag end
    function w:RegisterForClicks(...) self.clicks={...} end
    function w:SetSize(width) self.width = width end
    function w:GetWidth() return self.width or 500 end
    function w:GetLeft() return self.left end
    function w:GetRight() return self.right end
    function w:GetEffectiveScale() return 1 end
    function w:SetPoint(point) self.point = point end
    function w:CreateTexture() return widget(self) end
    return setmetatable(w, {__index = function(_, key)
        if key:match("^Set") or key == "ClearAllPoints" or key == "EnableMouse"
            or key == "RegisterEvent" or key == "UnregisterEvent" then return noop end
    end})
end
function CreateFrame(_, name, parent)
    local frame = widget(parent)
    if name then _G[name] = frame end
    return frame
end
UIParent = widget()
UIParent.width = 1200
local anchor = widget(UIParent)
anchor.left, anchor.right = 640, 1140
local pane = widget(anchor)
for _, k in ipairs({"to","subject","body","gold","silver","copper"}) do pane[k] = widget(pane) end
DaylightUI = {API = {Text = widget}, mailOwnWindow = true, Mail = {Send = {page = pane}, Window = {frame = anchor}}}
C_Timer = {After = function(_, fn) fn() end}
SlashCmdList = {}
local draft = {}
GetSendMailItem = function(slot)
    local value=draft[slot]
    if type(value)=="table" then return value.name,value.id,nil,value.count end
    return value
end
GetSendMailItemLink=function(slot)return type(draft[slot])=="table" and draft[slot].link end
GetSendMailMoney = function() return draft.money end
GetSendMailCOD = function() return draft.cod end

local function item(id, to, slots)
    local count = 0
    for _, s in ipairs(slots) do count = count + s.count end
    return {itemID=id, link="[Item "..id.."]", slots=slots, count=count, stacks=#slots,
        result={route="ah", to=to, reason="Auction value", postage=30*#slots}}
end
local a = item(1,"Zed",{{bag=0,slot=1,count=1},{bag=0,slot=2,count=2}})
local b = item(2,nil,{{bag=0,slot=3,count=3}})
local data = {mail={a,b}, settings={duration=3}}
local bank, ready, busy, stops = "Anne", true, false, 0
local events, sent = {}, {}
local ns = {
    Features={On=function() return true end},
    Util={LinkName=function(s) return s end,Call=function(fn,...)if fn then return fn(...)end end}, Config={BankAlt=function() return bank end},
    Bags={Evaluate=function() return data end, OnInputsChanged=noop,
        Part=function(it,slots,result)
            local n=0; for _,s in ipairs(slots) do n=n+s.count end
            return {itemID=it.itemID,slots=slots,count=n,stacks=#slots,result=result}
        end},
    Mailer={Busy=function() return busy end, Stopping=function() return false end, OnChanged=noop,
        PER_MAIL=12,Start=function(items,alt,settings,draft) sent[#sent+1]={items=items,alt=alt,settings=settings,draft=draft} end,
        RequestStop=function() stops=stops+1 end, Status=noop, GainOf=noop},
    ItemTreeAdvice=function(id)
        if not ready then return "ItemTree loading" end
        return id==2 and "ItemTree: Keep" or ""
    end,
    On=function(e, fn)
        local before=events[e]
        events[e]=function(...)if before then before(...)end;fn(...)end
    end,
    SettingsUI={Show=noop},
}
assert(loadstring(PANEL))("DaylightOutgoingMail", ns)
-- Short aliases register conditionally after login; the stable handler exists now.
assert(SLASH_DAYLIGHTOUTGOINGMAIL1 == "/outmail" and type(SlashCmdList.DAYLIGHTOUTGOINGMAIL)=="function")
local function click(w) assert(w:IsVisible() and w.enabled); w.scripts.OnClick(w) end
local function checked(w) return w.check.value:find("[X]", 1, true) ~= nil end
local function resetVisit()
    events.MAIL_CLOSED()
    SlashCmdList.DAYLIGHTOUTGOINGMAIL()
end
events.PLAYER_ENTERING_WORLD()
local f = assert(DaylightOutgoingMailPanel)
assert(f.parent == anchor and f:IsVisible() and f.point == "TOPRIGHT")
assert(f.rows[1].row.to=="Anne" and not checked(f.rows[1]))
assert(f.rows[2].row.to=="Zed" and checked(f.rows[2]) and checked(f.rows[3]))
local menuOpened=0
ns.ShowStewardItemMenu=function(row,owner)assert(row==owner.row);menuOpened=menuOpened+1 end
f.rows[1].scripts.OnClick(f.rows[1],"RightButton")
assert(menuOpened==1 and not checked(f.rows[1]) and f.rows[1].clicks[2]=="RightButtonUp")
-- Exercise the real default ownership hooks together with the real panel.
ns.Config.Clean=function(v)return v end
ns.PlayerName=function()return "Current Character"end
ns.Mailer.SUBJECT="Outgoing Mail"
local compose=DaylightUI.Mail.Send
compose.state={};compose.Fill=noop;compose.Remember=noop
StaticPopupDialogs={}
local bankPopup
function StaticPopup_Show(key,text,_,data)bankPopup={key=key,text=text,data=data};return bankPopup end
ns.Config.SetBankAlt=function(name)bank=name end
compose.Clear=function()for _,key in ipairs({"to","subject","body","gold","silver","copper"})do pane[key]:SetText("")end end
function hooksecurefunc(owner,key,fn)local before=owner[key];owner[key]=function(...)local result=before(...);fn(...);return result end end
assert(loadfile(arg[1].."/DraftDefaults.lua"))("DaylightOutgoingMail",ns)
assert(loadfile(arg[1].."/Draft.lua"))("DaylightOutgoingMail",ns)
events.PLAYER_ENTERING_WORLD()
compose.Clear()
-- A native/autocomplete refresh can write the unchanged default again.
pane.to:SetText(pane.to:GetText());pane.subject:SetText(pane.subject:GetText())
assert(not ns.OutgoingDraftHasText(),"Clear and helper refill must not block Send selected")
click(f.rows[2]); click(f.send)
assert(pane.to:GetText()=="Anne" and pane.subject:GetText()=="Outgoing Mail")
assert(sent[1].draft.to=="Anne" and sent[1].draft.subject=="Outgoing Mail")
assert(#sent==1 and #sent[1].items==1 and sent[1].items[1].slots[1].slot==2)
assert(sent[1].items[1].result.postage==30 and a.result.postage==60)
assert(sent[1].settings==data.settings)
click(f.rows[1]); click(f.send)
assert(#sent==2 and sent[2].items[1].itemID==2 and sent[2].items[1].allowItemTreeKeep)
bank="Changed"; click(f.send)
assert(#sent==2 and f.status.value:find("changed") and not checked(f.rows[1]))
resetVisit()
a.slots[1].count=7; click(f.send)
assert(#sent==2 and f.status.value:find("changed"))
resetVisit()
click(f.rows[3]) -- Explicitly exclude the second stack; other recommendations keep their defaults.
a.slots[1].slot=6
data.mail[#data.mail+1]=item(3,"Zed",{{bag=0,slot=4,count=3}})
events.BAG_UPDATE_DELAYED()
assert(f.send.enabled)
for i=1,4 do
    local r=f.rows[i].row
    if r.slot.slot==2 or r.item.itemID==2 then assert(not checked(f.rows[i]),"explicit uncheck and Keep stay excluded")
    else assert(checked(f.rows[i]),"moved/new eligible stacks retain recommendation defaults")end
end
resetVisit()
ready=false; events.BAG_UPDATE_DELAYED()
assert(not f.send.enabled and not f.rows[1].enabled)
ready=true; events.BAG_UPDATE_DELAYED(); assert(f.send.enabled)
local before = #sent
for _, field in ipairs({"to","subject","body","gold","silver","copper"}) do
    local value = field=="to" and "Someone Else" or field=="subject" and "Draft subject" or field=="body" and "Draft body" or "4"
    pane[field]:SetText(value); click(f.send)
    if field=="to" then
        assert(#sent==before and bankPopup.key=="MAILSTEWARD_BANK_MISMATCH","recipient mismatch must ask before sending")
        StaticPopupDialogs[bankPopup.key].OnAlt(nil,bankPopup.data)
    end
    if field=="to" or field=="subject" or field=="body" then
        before=before+1
        assert(#sent==before and sent[#sent].draft.fields[field]==value and pane[field]:GetText()==value,field)
    else
        assert(#sent==before and pane[field]:GetText()==value and f.status.value:find("gold/COD"),field)
    end
    pane[field]:SetText("")
end
for _, field in ipairs({1,12,"money","cod"}) do
    draft[field] = 1; click(f.send)
    assert(#sent==before and draft[field]==1)
    draft[field] = nil
end
click(f.send); assert(#sent==before+1 and sent[#sent].alt=="Changed")
bank="Banker Kal";resetVisit();pane.to:SetText(bank);pane.subject:SetText("Linen Cloth");pane.body:SetText("My letter")
for i=1,4 do draft[i]={name="Linen Cloth",id=2589,count=20,link="|cffffffff|Hitem:2589:0|h[Linen Cloth]|h|r"}end
events.MAIL_SEND_INFO_UPDATE()
assert(f.send.text.value:find("Send draft +",1,true) and f.status.value:find("4 attached",1,true))
click(f.send)
assert(#sent[#sent].draft.stacks==4 and sent[#sent].draft.to==bank and pane.body:GetText()=="My letter")
for i=1,4 do draft[i]=nil end
bank="Baraella Kal";resetVisit();pane.to:SetText("Barmooney Kal")
local priorSendCount=#sent
click(f.send)
assert(#sent==priorSendCount and bank=="Baraella Kal","To/bank mismatch never silently sends or changes the setting")
StaticPopupDialogs[bankPopup.key].OnAccept(nil,bankPopup.data)
assert(bank=="Barmooney Kal" and #sent==priorSendCount and f.status.value:find("Review",1,true),"explicit bank confirmation refreshes the preview and waits for review")
for _,row in ipairs(f.rows)do
    if row.row and row.row.item.itemID==2 then assert(row.row.to=="Barmooney Kal","fallback route uses only the bank the user confirmed")end
    if row.row and row.row.item.itemID==1 then assert(row.row.to=="Zed","explicit profession route remains separate from bank routing")end
end
click(f.send)
assert(#sent==priorSendCount+1 and sent[#sent].alt=="Barmooney Kal","the next deliberate send uses the confirmed bank without asking again")
-- A confirmed bank change must preserve intentional unchecks and keep normal
-- recommendations selected. A single toggle must not freeze the whole list.
bank="Former Bank";pane.to:SetText(bank)
data.mail={item(10,nil,{{bag=0,slot=1,count=1}}),item(11,nil,{{bag=0,slot=2,count=1}}),item(2,nil,{{bag=0,slot=3,count=1}})}
resetVisit()
assert(checked(f.rows[1]) and checked(f.rows[2]) and not checked(f.rows[3]))
click(f.rows[1])
assert(not checked(f.rows[1]) and checked(f.rows[2]),"unchecking one stack must leave other recommendations selected")
pane.to:SetText("Chosen Bank");priorSendCount=#sent;click(f.send)
StaticPopupDialogs[bankPopup.key].OnAccept(nil,bankPopup.data)
assert(bank=="Chosen Bank" and #sent==priorSendCount,"bank confirmation still requires review before sending")
assert(not checked(f.rows[1]) and checked(f.rows[2]) and not checked(f.rows[3]),
    "bank change must retain explicit uncheck, select eligible stacks and leave Keeps unchecked")
data.mail[#data.mail+1]=item(12,nil,{{bag=0,slot=4,count=1}})
events.BAG_UPDATE_DELAYED()
assert(not checked(f.rows[1]) and checked(f.rows[2]) and not checked(f.rows[3]) and checked(f.rows[4]),
    "new eligible stacks use recommendation defaults after another stack was toggled")
ready=false;events.BAG_UPDATE_DELAYED()
assert(not f.send.enabled,"unavailable advice cannot select anything")
ready=true;events.BAG_UPDATE_DELAYED()
assert(not checked(f.rows[1]) and checked(f.rows[2]) and not checked(f.rows[3]) and checked(f.rows[4]),
    "advice loading and recovery cannot clear the rest of the selection")
local ordinaryAdvice=ns.ItemTreeAdvice
ns.ItemTreeAdvice=function(id,...)if id==11 then return "Bag Steward: Keep" end;return ordinaryAdvice(id,...)end
events.BAG_UPDATE_DELAYED()
assert(not checked(f.rows[2]) and checked(f.rows[4]),"a new Keep decision stays unchecked without unselecting other eligible stacks")
ns.ItemTreeAdvice=ordinaryAdvice;events.BAG_UPDATE_DELAYED()
click(f.rows[3]);assert(checked(f.rows[3]),"an explicit Keep override remains available")
pane.to:SetText("Another Bank");priorSendCount=#sent;click(f.send)
StaticPopupDialogs[bankPopup.key].OnAccept(nil,bankPopup.data)
assert(#sent==priorSendCount and not checked(f.rows[1]) and checked(f.rows[2]) and not checked(f.rows[3]) and checked(f.rows[4]),
    "rerouting preserves exclusions without carrying an old Keep approval to another recipient")
resetVisit()
assert(checked(f.rows[1]) and checked(f.rows[2]) and not checked(f.rows[3]) and checked(f.rows[4]),
    "a new mailbox visit starts with normal recommendations rather than stale checkbox state")
busy=true; click(f.send); assert(stops==1)
pane:Hide(); assert(stops==2 and not f:IsVisible() and not ns.DaylightSendTab())
busy=false; pane:Show(); assert(ns.DaylightSendTab() and f:IsVisible())
print("Standalone panel passed stack selection, ItemTree, partial postage, bag moves, recipient changes, all draft fields, attachments, Stop and Send-tab lifecycle.")
