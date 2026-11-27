local source=assert(arg[1])
local checks=0
local function check(ok,label) checks=checks+1;assert(ok,label) end
local function box()
    local b={value="",hooks={}}
    function b:GetText()return self.value end
    function b:SetText(v) self.value=v;for _,fn in ipairs(self.hooks)do fn(self,false)end end
    function b:HookScript(_,fn)self.hooks[#self.hooks+1]=fn end
    function b:IsVisible()return true end
    return b
end
function hooksecurefunc(owner,key,fn)
    local original=owner[key]
    owner[key]=function(...)local result=original(...);fn(...);return result end
end
local events,bank,history,busy={},{}, {"Previous Alt"},false
bank=nil
local pane={to=box(),subject=box(),body=box()}
function pane:IsVisible()return true end
local send={page=pane,state={},Recent=function()return history end,Remember=function(name)history={name}end,Fill=function()end}
DaylightUI={Mail={Send=send,Window={}}}
C_Timer={After=function(_,fn)fn()end}
local ns={Mailer={SUBJECT="Outgoing Mail",Busy=function()return busy end},
    Config={BankAlt=function()return bank end,Clean=function(name)return type(name)=="string" and name:match("^%s*(.-)%s*$") or nil end,
        SetBankAlt=function(name)bank=name end},PlayerName=function()return "My Character"end,
    On=function(event,fn)events[event]=fn end}
assert(loadfile(source.."/DraftDefaults.lua"))("DaylightOutgoingMail",ns)
events.PLAYER_ENTERING_WORLD()
check(pane.to:GetText()=="Previous Alt","existing Daylight successful-recipient history fills a blank recipient")
check(pane.subject:GetText()=="Outgoing Mail","blank subject gets an automatic subject")
check(ns.IsOutgoingDefault(pane.to) and ns.IsOutgoingDefault(pane.subject),"own untouched defaults are distinguishable from a draft")
pane.to:SetText("New Recipient")
check(not ns.IsOutgoingDefault(pane.to),"editing a recipient makes it a real draft")
send.Fill(pane)
check(pane.to:GetText()=="New Recipient","reopening preserves a recipient the user typed")
check(bank==nil,"typing or opening does not change the remembered successful bank recipient")
send.Remember("New Recipient")
check(bank=="New Recipient","Daylight's successful-send callback remembers the recipient across characters")
pane.to:SetText("");send.Fill(pane)
check(pane.to:GetText()=="New Recipient","the next blank form uses the last successful recipient")
bank="Bank Changed";send.Fill(pane)
check(pane.to:GetText()=="Bank Changed","a still-automatic default follows an updated bank choice")
pane.subject:SetText("My subject");send.Fill(pane)
check(pane.subject:GetText()=="My subject" and not ns.IsOutgoingDefault(pane.subject),"custom subjects stay intact")
ns.ClearOutgoingDefaults()
check(pane.to:GetText()=="" and pane.subject:GetText()=="My subject","batch preparation clears only the helper's own defaults")
pane.to:SetText("");pane.subject:SetText("");send.state.reply=99
send.Fill(pane)
check(pane.to:GetText()=="" and pane.subject:GetText()=="","blank reply fields do not gain bank defaults")
send.state.reply=nil;DaylightUI.Mail.Window.replyTo={name="Reply Sender"}
ns.FillOutgoingDefaults(pane)
check(pane.to:GetText()=="","a pending inbox reply takes priority")
DaylightUI.Mail.Window.replyTo=nil;busy=true;send.Fill(pane)
check(pane.to:GetText()=="" and pane.subject:GetText()=="","batch sending cannot insert form defaults halfway through")
busy=false;bank="My Character";send.Fill(pane)
check(pane.to:GetText()=="","the bank alt never defaults mail to itself")
bank="Bank Changed";send.Fill(pane)
pane.to:SetText(pane.to:GetText())
check(not ns.IsOutgoingDefault(pane.to),"even an edit retaining the same name becomes a deliberate draft")
ns.ClearOutgoingDefaults()
check(pane.to:GetText()=="Bank Changed" and pane.subject:GetText()=="","explicit edits remain when the batch clears defaults")
events.MAIL_SHOW();events.PLAYER_ENTERING_WORLD()
check(#pane.to.hooks==1 and #pane.subject.hooks==1,"repeated mailbox visits do not duplicate hooks")
print("Passed "..checks.." outgoing mail draft-default checks.")
