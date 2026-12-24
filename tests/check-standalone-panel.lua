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
    Bags={Evaluate=function() return data end, OnInputsChanged=noop, InputsChanged=noop,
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
local sender={On=noop,Util={Signal=function() return {} end,NameKey=function(s)return s and s:lower() end}}
SetSendMailShowing=noop
function hooksecurefunc(key,hook)
    local original=_G[key]
    _G[key]=function(...) original(...);hook(...) end
end
assert(loadfile(arg[1].."/Engine/Mailer.lua"))("DaylightOutgoingMail",sender)
ns.Mailer.UpgradeDraftChoice=sender.Mailer.UpgradeDraftChoice
ns.Mailer.UpgradeIdentity=sender.Mailer.UpgradeIdentity
assert(loadstring(PANEL))("DaylightOutgoingMail", ns)
-- Short aliases register conditionally after login; the stable handler exists now.
assert(SLASH_DAYLIGHTOUTGOINGMAIL1 == "/outmail" and type(SlashCmdList.DAYLIGHTOUTGOINGMAIL)=="function")
local function click(w) assert(w:IsVisible() and w.enabled); w.scripts.OnClick(w,"LeftButton",false) end
local function checked(w) return w.check.value:find("[X]", 1, true) ~= nil end
local function resetVisit()
    events.MAIL_CLOSED()
    events.MAIL_SHOW()
    SlashCmdList.DAYLIGHTOUTGOINGMAIL()
end
-- The native composer exists during mailbox startup. Daylight only creates
-- its own Send page after the player leaves Inbox for the first time.
local nativePane=widget(anchor)
nativePane:Hide()
DaylightUI.Mail.Send.page=nativePane
events.PLAYER_ENTERING_WORLD()
events.MAIL_SHOW()
DaylightUI.Mail.Send.page=pane
SetSendMailShowing(true)
local f = assert(DaylightOutgoingMailPanel,"first click on a newly built Send page must open the panel")
assert(f.parent == anchor and f:IsVisible() and f.point == "TOPRIGHT")
f:Hide()
SetSendMailShowing(true)
assert(not f:IsVisible(),"another compose notification must respect manual dismissal")
pane:Hide();pane:Show()
assert(f:IsVisible(),"re-entering Send must reopen the panel")
local alwaysOn=ns.Features.On
ns.Features.On=function() return false end
pane:Hide();pane:Show()
assert(not f:IsVisible(),"auto-open disabled")
local function launcherFor(parent)
    local found
    for _,w in ipairs(widgets) do
        if w.parent==parent and w.text and w.text.value=="Mail Steward" then
            assert(not found,"duplicate launcher")
            found=w
        end
    end
    return assert(found)
end
click(launcherFor(pane))
assert(f:IsVisible(),"launcher opens the panel with auto-open disabled")
ns.Features.On=alwaysOn
DaylightUI.Mail.Send.page=nativePane
nativePane:Show()
pane:Hide()
assert(f:IsVisible(),"old Send page hiding must not hide the new host's panel")
nativePane:Hide()
DaylightUI.Mail.Send.page=pane
pane:Show()
assert(f:IsVisible() and launcherFor(pane):IsVisible(),"return to the original host")
assert(f.rows[1].row.to=="Zed" and checked(f.rows[1]) and checked(f.rows[2]))
assert(not f.rows[3]:IsVisible(), "ItemTree Keep must not occupy an outgoing row")
do
    local oldAdvice=ns.ItemTreeAdvice
    ns.ItemTreeAdvice=function() return "Bag Steward: Keep" end
    events.BAG_UPDATE_DELAYED()
    assert(not f.send.enabled and f.status.value:find("No stacks to mail",1,true))
    for _,row in ipairs(f.rows) do assert(not row:IsVisible() and not row.row) end
    ns.ItemTreeAdvice=function(_,_,stack) return stack.slot==2 and "" or "Bag Steward: Keep" end
    events.BAG_UPDATE_DELAYED()
    assert(f.send.enabled and f.rows[1].row.slot.slot==2 and not f.rows[2]:IsVisible())
    ns.ItemTreeAdvice=oldAdvice
    resetVisit()
end
local menuOpened=0
ns.ShowStewardItemMenu=function(row,owner)assert(row==owner.row);menuOpened=menuOpened+1 end
f.rows[1].scripts.OnClick(f.rows[1],"RightButton")
assert(menuOpened==1 and checked(f.rows[1]) and f.rows[1].clicks[2]=="RightButtonUp")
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
click(f.rows[1]); click(f.send)
assert(#sent==1,"normal LeftButton click must start the batch: "..tostring(f.status.value))
assert(pane.to:GetText()=="Anne" and pane.subject:GetText()=="Outgoing Mail")
assert(sent[1].draft.to=="Anne" and sent[1].draft.subject=="Outgoing Mail")
assert(#sent==1 and #sent[1].items==1 and sent[1].items[1].slots[1].slot==2)
assert(sent[1].items[1].result.postage==30 and a.result.postage==60)
assert(sent[1].settings==data.settings)
-- Changing a recommendation during the click cannot cancel the selection.
local originalAdvice=ns.ItemTreeAdvice
ns.ItemTreeAdvice=function() return "Bag Steward: Keep" end
click(f.send)
assert(#sent==2 and #sent[2].items==1 and sent[2].items[1].slots[1].slot==2)
table.remove(sent)
ns.ItemTreeAdvice=function() return "" end
do
    local all=data.mail
    data.mail={b}
    resetVisit()
    local revised=item(2,nil,{{bag=0,slot=3,count=3}})
    revised.result={action="keep",shared=true}
    data.mail,data.keep={},{revised}
    click(f.send)
    assert(#sent==2 and sent[2].alt==bank and sent[2].items[1].itemID==2,"a bank selection remains valid after Bag Steward moves it to Keep")
    table.remove(sent)
    data.mail,data.keep={b},nil
    resetVisit()
    revised.result.altMailExcluded=true
    data.mail,data.keep={},{revised}
    click(f.send)
    assert(#sent==1,"an explicit removal from alt mail still cancels the old selection")
    data.mail,data.keep=all,nil
end
resetVisit()
bank="Changed"; click(f.send)
assert(#sent==1 and f.status.value:find("changed"))
ns.ItemTreeAdvice=originalAdvice
resetVisit()
a.slots[1].count=7; click(f.send)
assert(#sent==1 and f.status.value:find("changed"))
resetVisit()
click(f.rows[2]) -- Explicitly exclude the second stack; other recommendations keep their defaults.
a.slots[1].slot=6
data.mail[#data.mail+1]=item(3,"Zed",{{bag=0,slot=4,count=3}})
events.BAG_UPDATE_DELAYED()
assert(f.send.enabled)
assert(not f.rows[4]:IsVisible())
for i=1,3 do
    local r=f.rows[i].row
    if r.slot.slot==2 or r.item.itemID==2 then assert(not checked(f.rows[i]),"explicit uncheck and Keep stay excluded")
    else assert(checked(f.rows[i]),"moved/new eligible stacks retain recommendation defaults")end
end
resetVisit()
ready=false; events.BAG_UPDATE_DELAYED()
assert(not f.send.enabled and not f.rows[1]:IsVisible() and f.status.value:find("Checking outgoing stacks",1,true))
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
local unchecked={}
for _,row in ipairs(f.rows) do
    if row:IsVisible() and row.row and checked(row) then unchecked[#unchecked+1]=row;click(row) end
end
assert(not f.send.enabled and f.status.value:find("Use Send in the mail window",1,true) and not f.send.text.value:find("draft + 0",1,true))
for _,row in ipairs(unchecked) do click(row) end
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
assert(checked(f.rows[1]) and checked(f.rows[2]) and not f.rows[3]:IsVisible())
click(f.rows[1])
assert(not checked(f.rows[1]) and checked(f.rows[2]),"unchecking one stack must leave other recommendations selected")
pane.to:SetText("Chosen Bank");priorSendCount=#sent;click(f.send)
StaticPopupDialogs[bankPopup.key].OnAccept(nil,bankPopup.data)
assert(bank=="Chosen Bank" and #sent==priorSendCount,"bank confirmation still requires review before sending")
assert(not checked(f.rows[1]) and checked(f.rows[2]) and not f.rows[3]:IsVisible(),
    "bank change must retain explicit uncheck, select eligible stacks and omit Keeps")
data.mail[#data.mail+1]=item(12,nil,{{bag=0,slot=4,count=1}})
events.BAG_UPDATE_DELAYED()
assert(not checked(f.rows[1]) and checked(f.rows[2]) and checked(f.rows[3]) and not f.rows[4]:IsVisible(),
    "new eligible stacks use recommendation defaults after another stack was toggled")
ready=false;events.BAG_UPDATE_DELAYED()
assert(not f.send.enabled,"unavailable advice cannot select anything")
ready=true;events.BAG_UPDATE_DELAYED()
assert(not checked(f.rows[1]) and checked(f.rows[2]) and checked(f.rows[3]) and not f.rows[4]:IsVisible(),
    "advice loading and recovery cannot clear the rest of the selection")
local ordinaryAdvice=ns.ItemTreeAdvice
ns.ItemTreeAdvice=function(id,...)if id==11 then return "Bag Steward: Keep" end;return ordinaryAdvice(id,...)end
events.BAG_UPDATE_DELAYED()
assert(f.rows[2].row.item.itemID==12 and checked(f.rows[2]) and not f.rows[3]:IsVisible(),"a new Keep decision removes only the affected stack")
ns.ItemTreeAdvice=ordinaryAdvice;events.BAG_UPDATE_DELAYED()
pane.to:SetText("Another Bank");priorSendCount=#sent;click(f.send)
StaticPopupDialogs[bankPopup.key].OnAccept(nil,bankPopup.data)
assert(#sent==priorSendCount and not checked(f.rows[1]) and checked(f.rows[2]) and checked(f.rows[3]) and not f.rows[4]:IsVisible(),
    "rerouting preserves exclusions while Keeps remain outside the list")
resetVisit()
assert(checked(f.rows[1]) and checked(f.rows[2]) and checked(f.rows[3]) and not f.rows[4]:IsVisible(),
    "a new mailbox visit starts with normal recommendations rather than stale checkbox state")
busy=true; click(f.send); assert(stops==1)
pane:Hide(); assert(stops==2 and not f:IsVisible() and not ns.DaylightSendTab())
busy=false; pane:Show(); assert(ns.DaylightSendTab() and f:IsVisible())
local gift=item(19,"Recipient Kal",{{bag=0,slot=5,count=1}})
gift.result.route="altUpgrade";gift.result.what="Bag upgrade"
gift.sharedRows={{item={guid="Item-19"}}}
gift.result.altBagUpgrade={name="Recipient Kal",guid="Player-r",at=11,size=6,slot=1,capacity=10}
bank=nil;data.mail={gift};resetVisit();pane.to:SetText("Recipient Kal")
priorSendCount=#sent;bankPopup=nil;click(f.send)
assert(#sent==priorSendCount+1 and not bankPopup and not bank,"matching upgrade needs no bank setting")
pane.to:SetText("Other Kal");pane.body:SetText("Authored draft")
priorSendCount=#sent;click(f.send)
assert(#sent==priorSendCount and bankPopup.key=="MAILSTEWARD_UPGRADE_RECIPIENTS")
assert(bankPopup.text:find("Other Kal",1,true) and bankPopup.text:find("Recipient Kal",1,true))
pane.body:SetText("New edit");StaticPopupDialogs[bankPopup.key].OnAccept(nil,bankPopup.data)
assert(#sent==priorSendCount and not bank,"stale prompt protects subsequent draft edits")
click(f.send);StaticPopupDialogs[bankPopup.key].OnAccept(nil,bankPopup.data)
assert(#sent==priorSendCount+1 and sent[#sent].items[1].result.to=="Recipient Kal" and not bank)
-- Mixed work opens the task chooser. It must never dispatch on navigation,
-- apply a previous task's approval or silently broaden an emptied selection.
local shirt=item(20,"Second Kal",{{bag=1,slot=3,count=1}})
shirt.result.route="altUpgrade";shirt.result.what="Equipment upgrade"
shirt.result.altUpgrade={kind="equipment",guid="Player-s",name="Second Kal",slot=5,slotName="Chest",
    itemLink=shirt.link,itemID=20,at=12,gain=18,previousLink="[Old robe]"}
shirt.sharedRows={{item={guid="Item-20"}}}
bank="Chosen Bank";pane.to:SetText("");pane.body:SetText("")
local bankItem=item(17,nil,{{bag=0,slot=2,count=1}})
data.mail={gift,shirt,bankItem,a};resetVisit()
priorSendCount=#sent
assert(f.tasks.bank:IsVisible() and f.tasks.upgrades:IsVisible() and f.tasks.other:IsVisible())
assert(f.tasks.upgrades.text.value:find("(2)",1,true) and not f.send:IsVisible() and not f.rows[1]:IsVisible())
click(f.tasks.bank);assert(f.rows[1].row.to==bank and not f.rows[2]:IsVisible() and #sent==priorSendCount)
assert(pane.to:GetText()==bank and pane.subject:GetText()=="Linen Cloth","bank mail fills To and preserves the authored subject")
click(f.send);assert(#sent==priorSendCount+1 and #sent[#sent].items==1 and sent[#sent].items[1].itemID==17)
click(f.changeTask);click(f.tasks.upgrades)
assert(f.rows[2].route.value:find("Chest upgrade",1,true) and not f.rows[3]:IsVisible())
click(f.rows[1]);click(f.changeTask);click(f.tasks.upgrades)
assert(not checked(f.rows[1]) and checked(f.rows[2]))
assert(pane.to:GetText()==bank,"authored subject preserves existing draft")
compose.Clear()
assert(pane.to:GetText()=="Second Kal","single selected upgrade owns the helper To")
click(f.rows[1])
assert(pane.to:GetText()=="","two selected alts must not suggest one recipient")
click(f.rows[1]);compose.Fill(pane)
assert(pane.to:GetText()=="Second Kal" and ns.IsOutgoingDefault(pane.to),"queued Fill follows selection")
click(f.changeTask);click(f.tasks.bank)
assert(pane.to:GetText()==bank,"return to bank restores bank default")
click(f.changeTask);click(f.tasks.upgrades)
pane.to:SetText("Wrong Recipient");priorSendCount=#sent
click(f.send);local pending=bankPopup
click(f.changeTask);click(f.tasks.bank);StaticPopupDialogs[pending.key].OnAccept(nil,pending.data)
assert(pane.to:GetText()==bank and ns.IsOutgoingDefault(pane.to),"choosing Bank mail replaces the previous task recipient on an otherwise empty draft")
assert(#sent==priorSendCount,"an upgrade confirmation cannot send bank mail")
click(f.changeTask);click(f.tasks.upgrades);pane.to:SetText("Second Kal");click(f.send)
assert(#sent==priorSendCount+1 and #sent[#sent].items==1 and sent[#sent].items[1].itemID==20)
data.mail={bankItem,a};events.BAG_UPDATE_DELAYED()
assert(not f.send.enabled and not f.rows[1]:IsVisible() and f.changeTask:IsVisible())
click(f.changeTask);click(f.tasks.other)
assert(f.rows[1].row.item==a and f.rows[2].row.item==a and not f.rows[3]:IsVisible())
click(f.changeTask);click(f.tasks.all)
assert(f.rows[1]:IsVisible() and f.rows[3]:IsVisible())
pane:Hide()
pane.to:SetText("");pane.subject:SetText("")
pane:Show()
assert(pane.to:GetText()==bank and pane.subject:GetText()=="Outgoing Mail","Send tab restores defaults even with a cached Fill function")
local openOrders, orderDraft, ordersMode = 2, false
ns.Orders={Count=function() return openOrders end, DraftActive=function() return orderDraft end,
    Show=function(mailbox) ordersMode=mailbox end}
data.mail={};resetVisit()
assert(f.tasks.orders:IsVisible() and not f.send:IsVisible(),"bank alt with only orders sees tasks")
click(f.tasks.orders)
assert(ordersMode and f.tasks.orders.text.value=="Fill orders (2)","orders open for draft preparation")
data.mail={bankItem};events.BAG_UPDATE_DELAYED()
click(f.tasks.bank)
orderDraft=true;events.STEWARD_ORDERS_CHANGED()
assert(not f.send.enabled and f.status.value:find("Review the order",1,true),"order draft cannot be batched")
local prior=#sent
f.send.scripts.OnClick(f.send,"LeftButton",false)
assert(#sent==prior,"order review never dispatches via Send selected")
orderDraft=false;openOrders=0;events.STEWARD_ORDERS_CHANGED()
assert(f.send.enabled,"ordinary sending returns after clearing an order")
SlashCmdList.DAYLIGHTOUTGOINGMAIL("orders")
assert(ordersMode==false,"requester can create orders while at the mailbox")
print("Standalone panel passed stack selection, ItemTree, partial postage, bag moves, recipient changes, all draft fields, attachments, Stop and Send-tab lifecycle.")
