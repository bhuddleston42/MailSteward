local source=assert(arg[1])
local nativeSource=arg[2]
local checks=0
local function check(ok,why)checks=checks+1;assert(ok,why)end
local events,timers,changed,sent,confirmed={},{},{},{},{}
local function event(name)for _,fn in ipairs(events[name]or{})do fn()end end
local function signal(list,...)for _,fn in ipairs(list)do fn(...)end end
local function drain()
    local rounds=0
    while #timers>0 do
        rounds=rounds+1;assert(rounds<30,"bounded refresh without polling")
        local run=timers;timers={};for _,fn in ipairs(run)do fn()end
    end
end
C_Timer={After=function(_,fn)timers[#timers+1]=fn end}
function hooksecurefunc(owner,key,fn)
    local original=owner[key];owner[key]=function(...)local r=original(...);fn(...);return r end
end
local function box()
    local b={value="",hooks={}}
    function b:GetText()return self.value end
    function b:SetText(v)self.value=v;for _,fn in ipairs(self.hooks)do fn(self,false)end end
    function b:UserText(v)self.value=v;for _,fn in ipairs(self.hooks)do fn(self,true)end end
    function b:HookScript(_,fn)self.hooks[#self.hooks+1]=fn end
    function b:SetShown(v)self.shown=v end
    return b
end
local pane={foot={Set=function(self,list)self.last=list end},stack={Begin=function()end,
    Items=function(self,list)self.tiles=list end,End=function()return 1 end},postage=box(),said=box(),
    cod={SetOn=function()end},goldLabel=box()}
for _,key in ipairs({"to","subject","body","gold","silver","copper"})do pane[key]=box()end
function pane:IsVisible()return true end
local attachments,busy,calls,clears={},false,0,0
GetSendMailItem=function(i)local it=attachments[i];if it then return it.name,it.id,1,it.count,1 end end
GetSendMailItemLink=function(i)local it=attachments[i];return it and ("|Hitem:"..it.id.."|h[Test]|h")end
GetSendMailPrice=function()return math.max(1,#attachments)*30 end
GetSendMailMoney=function()return 0 end
GetSendMailCOD=GetSendMailMoney
GetMoney=function()return 99999 end
ClearSendMail=function()clears=clears+1;attachments={}end
SendMail=function()calls=calls+1 end
DaylightUI={Mail={Window={}},L=setmetatable({},{__index=function(_,k)return k end}),
    Pad={On=function()return false end},
    Style={INK={LABEL={},BAD={},MONEY={}},InkText=function()end},
    Win={Parts={Hex=function()return ""end}},MoneyString=tostring}
local nativeSent
if nativeSource then
    assert(loadfile(nativeSource))("DaylightUI",DaylightUI)
    local f=assert(io.open(nativeSource));local contents=f:read("*a");f:close()
    local body=assert(contents:match("(local function sent%(%).-\nend)\n\n%-%- A red"),"actual native success handler")
    nativeSent=assert(loadstring("return function(S,Send,DUI,ns) "..body.." return sent end"))()
else
    -- Portable seam fixture; actual-source runs below execute native Render,
    -- ItemSubject, PaintFooter, and the success handler without copying them.
    local send={state={},Fill=function()end,Clear=function()end,Remember=function()end}
    send.Send=function()SendMail()end
    send.PaintFooter=function(page)page.foot:Set({{text="Send",onClick=send.Send},{text="Clear"}})end
    send.Render=function(page)
        local title=attachments[1]and attachments[1].name
        if title then
            if page.subject:GetText()=="" or page.subject:GetText()==send.state.previousItem then page.subject:SetText(title)end
            send.state.previousItem=title
        else
            if page.subject:GetText()==send.state.previousItem then page.subject:SetText("")end
            send.state.previousItem=nil
        end
        local tiles={};for _,it in ipairs(attachments)do tiles[#tiles+1]={name=it.name}end
        tiles[#tiles+1]={empty=true};page.stack:Items(tiles)
        page.postage:SetText(tostring(GetSendMailPrice()));send.PaintFooter(page)
    end
    nativeSent=function()return function()end end
    DaylightUI.Mail.Send=send
end
local send=DaylightUI.Mail.Send
send.page=pane;send.Remember=function()end;send.Chips=function()end
local nativeSuccess=nativeSent(send.state,send,DaylightUI,DaylightUI.Mail)
local lastConfirmed
local ns={Util={Call=function(fn,...)if type(fn)=="function"then return fn(...)end end,RealmKey=function()return "Test|Horde"end},
    Mailer={SUBJECT="Outgoing Mail",PER_MAIL=12,Busy=function()return busy end,
        OnChanged=function(fn)changed[#changed+1]=fn end,OnSent=function(fn)sent[#sent+1]=fn end,
        OnMailSent=function(fn)confirmed[#confirmed+1]=fn end},
    Config={BankAlt=function()return "Bank Character"end,Clean=function(v)return v end},PlayerName=function()return "Test Character"end,
    On=function(name,fn)events[name]=events[name]or{};table.insert(events[name],fn)end}
assert(loadfile(source.."/DraftDefaults.lua"))("MailSteward",ns)
assert(loadfile(source.."/Draft.lua"))("MailSteward",ns)
assert(loadfile(source.."/SendGuard.lua"))("MailSteward",ns)
ns.Mailer.RefreshSentForm=function(mail)
    if mail==lastConfirmed then return ns.CompleteOutgoingMail and ns.CompleteOutgoingMail(mail) end
end
event("PLAYER_ENTERING_WORLD");drain()
local function prepare()
    event("MAIL_CLOSED");drain();busy=false;attachments={};send.state.reply=nil;DaylightUI.Mail.Window.replyTo=nil
    for _,key in ipairs({"to","subject","body","gold","silver","copper"})do pane[key]:SetText("")end
    ns.FillOutgoingDefaults(pane);busy=true;signal(changed);drain()
    pane.subject:SetText("")
    attachments={{name="Torn Bear Pelt",id=1,count=1},{name="Silk Cloth",id=2,count=2},
        {name="Dwarven Mild",id=3,count=1},{name="Big Bear Meat",id=4,count=1}}
    send.Render(pane)
    local mail={to="Bank Character",draft=assert(ns.ReadOutgoingDraft())}
    if ns.CaptureOutgoingMail then ns.CaptureOutgoingMail(mail)end
    return mail
end
local function success(mail,lateClear)
    if not lateClear then attachments={}end
    nativeSuccess() -- external batch: native state.waiting is false, so no refresh
    if not lateClear then check(#pane.stack.tiles==5,"regression: actual native external success leaves four stale tiles")end
    mail.sent=true;lastConfirmed=mail
    if ns.CompleteOutgoingMail then ns.CompleteOutgoingMail(mail)
    else ns.CompleteOutgoingDraft(mail.draft)end
    signal(confirmed,mail)
    if lateClear then attachments={}end
    busy=false;signal(changed);signal(sent,1);drain()
end
local mail=prepare()
check(pane.subject:GetText()=="Torn Bear Pelt","actual native item subject matches screenshot")
check(#pane.stack.tiles==5,"four staged native attachment tiles plus empty slot")
success(mail)
check(#pane.stack.tiles==1 and pane.stack.tiles[1].empty,"confirmed send removes all four stale native tiles")
check(pane.subject:GetText()=="Outgoing Mail" and ns.IsOutgoingDefault(pane.subject),"old automatic item subject is replaced with owned default")
check(pane.postage:GetText():find("30",1,true),"postage refresh reflects empty composer")
check(pane.foot.last[1].text=="Already sent" and pane.foot.last[1].off,"completion footer visibly guarded")
send.Send();check(calls==0,"no additional postage call from second Send")
check(clears==0,"refresh never calls destructive composer Clear")
mail=prepare();pane.body:UserText("New letter while waiting");pane.subject:UserText("Next subject");success(mail)
check(pane.body:GetText()=="New letter while waiting" and pane.subject:GetText()=="Next subject","new authored fields survive old success")
check(not pane.foot.last[1].off,"new authored draft stays usable")
mail=prepare();pane.subject:UserText("Torn Bear Pelt");success(mail)
check(pane.subject:GetText()=="Torn Bear Pelt" and pane.foot.last[1].off,"explicit subject survives cleanup while the empty letter stays blocked")
mail=prepare();attachments={{name="New attachment",id=9,count=1}};lastConfirmed=mail;mail.sent=true
signal(confirmed,mail);busy=false;signal(sent,1);drain()
check(#attachments==1 and pane.stack.tiles[1].name=="New attachment","newer attached draft is rendered and retained")
check(clears==0 and not pane.foot.last[1].off,"new attachments never cleared or blocked")
mail=prepare();success(mail,true)
check(#pane.stack.tiles==1 and ns.IsOutgoingDefault(pane.subject),"deferred API removal is reconciled on next event turn")
mail=prepare();busy=false;signal(changed);drain()
check(#pane.stack.tiles==5 and pane.subject:GetText()=="Torn Bear Pelt","failure or Stop without success retains attached draft")
attachments={};mail.sent=true;lastConfirmed=mail;signal(confirmed,mail);drain()
check(#pane.stack.tiles==1 and pane.foot.last[1].off,"late confirmed success after Stop reconciles composer and guards Send")
mail=prepare();send.state.reply=7;attachments={};lastConfirmed=mail;mail.sent=true
signal(confirmed,mail);busy=false;signal(sent,1);drain()
check(send.state.reply==7 and pane.foot.last[1].off,"new empty reply survives prior confirmation and waits for content")
check(clears==0,"all scenarios avoid clearing attachments")
print("Passed "..checks.." composer-refresh checks with "..(nativeSource and "actual native Render/ItemSubject/success handler" or "portable native-composer fixture")..".")
