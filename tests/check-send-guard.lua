local source = assert(arg[1])
local nativeSource = arg[2] -- optional actual installed Daylight source for the contract check
local checks = 0
local function check(ok, why) checks=checks+1; assert(ok, why) end
local events, timers, changed, sent = {}, {}, {}, {}
local function event(name) for _, fn in ipairs(events[name] or {}) do fn() end end
local function signal(list, ...) for _, fn in ipairs(list) do fn(...) end end
local function drain()
    local loops=0
    while #timers>0 do
        loops=loops+1;assert(loops<30,"no refresh loop")
        local run=timers;timers={};for _, fn in ipairs(run) do fn() end
    end
end
C_Timer={After=function(_, fn)timers[#timers+1]=fn end}
function hooksecurefunc(owner,key,fn)
    local original=owner[key]
    owner[key]=function(...) local result=original(...);fn(...);return result end
end
local function box()
    local b={value="",hooks={}}
    function b:GetText()return self.value end
    function b:SetText(v)self.value=v;for _,fn in ipairs(self.hooks)do fn(self,false)end end
    function b:UserText(v)self.value=v;for _,fn in ipairs(self.hooks)do fn(self,true)end end
    function b:HookScript(_,fn)self.hooks[#self.hooks+1]=fn end
    return b
end
local pane={foot={Set=function(self,list)self.last=list end}}
for _,key in ipairs({"to","subject","body","gold","silver","copper"})do pane[key]=box()end
function pane:IsVisible()return true end
local attachments,money,cod,calls,busy={},0,0,0,false
GetSendMailItem=function(i)return attachments[i] end
GetSendMailMoney=function()return money end
GetSendMailCOD=function()return cod end
SetSendMailMoney=function(v)money=v;return true end
SetSendMailCOD=function(v)cod=v end
SendMail=function()calls=calls+1 end
C_Mail={IsCommandPending=function()return false end}
DaylightUI={Mail={Window={}},L=setmetatable({},{__index=function(_,k)return k end}),Style={},Win={}}
DaylightUI.SafeCall=function(fn,...)local ok,result=pcall(fn,...);assert(ok,result);return true end
-- Load the real native entry point and footer renderer, then substitute only UI
-- painting/data helpers so no game calls, attachments or real mail are possible.
if nativeSource then
    assert(loadfile(nativeSource))("DaylightUI",DaylightUI)
else
    -- Portable guard fixture for CI. The installed-source run separately exercises
    -- Daylight's actual validation and dispatch without copying upstream code.
    local fixture={state={},Fill=function()end,Clear=function()end,Remember=function()end}
    fixture.Send=function()if not fixture.state.sending then fixture.state.sending=true;SendMail()end end
    fixture.PaintFooter=function(page)page.foot:Set({{text="Send",off=fixture.state.sending,onClick=fixture.Send},{text="Clear",onClick=fixture.Clear}})end
    DaylightUI.Mail.Send=fixture
end
local send=DaylightUI.Mail.Send
local unguardedSend=send.Send
send.page=pane
send.Items=function()local out={};for i,name in pairs(attachments)do out[#out+1]={slot=i,name=name}end;return out end
send.Chips=function()end
send.Say=function(text)send.lastSaid=text end
local ns={Util={Call=function(fn,...)if type(fn)=="function"then return fn(...)end end,RealmKey=function()return "Test|Horde"end},
    Mailer={SUBJECT="Outgoing Mail",Busy=function()return busy end,
        OnChanged=function(fn)changed[#changed+1]=fn end,OnSent=function(fn)sent[#sent+1]=fn end},
    Config={BankAlt=function()return "Bank Character"end,Clean=function(v)return v end},
    PlayerName=function()return "Test Character"end,
    On=function(name,fn)events[name]=events[name]or{};table.insert(events[name],fn)end}
assert(loadfile(source.."/DraftDefaults.lua"))("MailSteward",ns)
assert(loadfile(source.."/SendGuard.lua"))("MailSteward",ns)
local function resetNative()send.state.sending=false;send.state.waiting=false;send.state.reply=nil;DaylightUI.Mail.Window.replyTo=nil end
local function clear()
    resetNative();attachments={};money=0;cod=0
    for _,key in ipairs({"to","subject","body","gold","silver","copper"})do pane[key]:SetText("")end
    ns.FillOutgoingDefaults(pane);drain()
end
event("PLAYER_ENTERING_WORLD");drain()
check(pane.to:GetText()=="Bank Character" and ns.IsOutgoingDefault(pane.subject),"actual defaults filled")
check(pane.foot.last[1].off and pane.foot.last[1].text=="Empty letter","defaults alone disable Send on first open")
pane.foot.last[1].onClick();send.Send();check(calls==0,"empty first letter never reaches SendMail")
attachments[12]="Last slot";event("MAIL_SEND_INFO_UPDATE");drain()
check(not pane.foot.last[1].off,"an item in the last slot enables Send")
attachments[12]=nil;send.Send();check(calls==0,"removing the last attachment before repaint blocks Send")
busy=true;signal(changed);drain()
check(pane.foot.last[1].off and pane.foot.last[1].text=="Sending...","native Send visibly disabled during staging")
send.Send();check(calls==0,"direct native entry cannot race active batch")
pane.foot.last[1].onClick();check(calls==0,"captured footer callback also guarded")
attachments[1]="Selected item";send.Send();check(calls==0,"active batch remains owner even with staged attachments")
busy=false;attachments={};signal(changed);signal(sent,1);drain()
check(send.lastSaid=="Mail sent.","brief send confirmation")
check(pane.foot.last[1].off and pane.foot.last[1].text=="Already sent","automatic empty form disabled after completion")
unguardedSend();check(calls==1,"regression fixture: actual unprotected native Send accepts the empty automatic placeholders")
resetNative();calls=0
send.Send();check(calls==0,"reported second click sends no extra letter")
check(ns.OutgoingBatchMessage()=="Mail sent.","matching panel confirmation")
event("MAIL_SEND_INFO_UPDATE");drain();send.Send();check(calls==0,"attachment/default refresh cannot reopen empty Send")
pane.subject:SetText(pane.subject:GetText());drain();send.Send();check(calls==0,"unchanged programmatic text remains a placeholder")
pane.body:UserText("   ");drain();send.Send();check(calls==0,"whitespace alone is not a new letter")
pane.body:UserText("A new letter");drain();check(not pane.foot.last[1].off,"authored body enables native Send")
send.Send();check(calls==1,"real native Send still sends authored body")
clear();attachments[1]="New item";event("MAIL_SEND_INFO_UPDATE");drain()
check(not pane.foot.last[1].off,"new attachment enables Send")
send.Send();check(calls==2,"new item can be mailed normally")
clear();pane.gold:UserText("1");drain();send.Send();check(calls==3,"gold-only draft preserved")
clear();money=123;send.Send();check(calls==3,"stale held money cannot send a letter with empty money fields")
clear();cod=123;send.state.cod=true;pane.gold:UserText("1");send.Send();check(calls==3,"COD amount alone cannot send");send.state.cod=false
clear();send.state.reply=1;send.Send();check(calls==3,"empty reply blocked")
send.state.reply=nil;DaylightUI.Mail.Window.replyTo=1;send.Send();check(calls==3,"empty reply window blocked")
clear();pane.subject:UserText("Handwritten title");drain();send.Send();check(calls==3,"subject alone cannot send")
clear();pane.to:UserText("Another Recipient");drain();send.Send();check(calls==3,"recipient alone cannot send")
clear();event("MAIL_CLOSED");drain();check(ns.OutgoingMainSendBlock()=="Empty letter","new visit guards empty drafts")
event("MAIL_SHOW");event("MAIL_SHOW");drain();signal(sent,0);drain();send.Send()
check(calls==3 and ns.OutgoingMainSendBlock()=="Empty letter","zero-send batch keeps empty draft blocked")
print("Passed "..checks.." send-guard checks with "..(nativeSource and "actual installed Daylight Send" or "portable native-composer fixture").." and actual draft-default ownership.")
