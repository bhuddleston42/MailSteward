local source=assert(arg[1])
local checks=0
local deferred,textEvents=false,{}
local function check(ok,label) checks=checks+1;assert(ok,label) end
local function box()
    local b={value="",hooks={}}
    function b:GetText()return self.value end
    function b:SetText(v)
        self.value=v
        for _,fn in ipairs(self.hooks)do
            if deferred then textEvents[#textEvents+1]=function()fn(self,false)end else fn(self,false)end
        end
    end
    function b:UserText(v)self.value=v;for _,fn in ipairs(self.hooks)do fn(self,true)end end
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
StaticPopupDialogs={}
local popup,popupCount
popupCount=0
function StaticPopup_Show(key,text,_,data)popup={key=key,text=text,data=data};popupCount=popupCount+1;return popup end
local pane={to=box(),subject=box(),body=box()}
function pane:IsVisible()return true end
local send={page=pane,state={},Recent=function()return history end,Remember=function(name)history={name}end,Fill=function()end,
    Clear=function()pane.to:SetText("");pane.subject:SetText("");pane.body:SetText("")end}
DaylightUI={Mail={Send=send,Window={}}}
local timers,changed={},nil
C_Timer={After=function(_,fn)timers[#timers+1]=fn end}
local function drain()local run=timers;timers={};for _,fn in ipairs(run)do fn()end end
local realm="Fixture|Horde"
local writes=0
local ns={Util={RealmKey=function()return realm end},Mailer={SUBJECT="Outgoing Mail",Busy=function()return busy end},
    Config={BankAlt=function()return bank end,Clean=function(name)return type(name)=="string" and name:match("^%s*(.-)%s*$") or nil end,
        SetBankAlt=function(name)writes=writes+1;bank=name end},PlayerName=function()return "My Character"end,
    On=function(event,fn)events[event]=fn end}
ns.Mailer.OnChanged=function(fn)changed=fn end
assert(loadfile(source.."/DraftDefaults.lua"))("DaylightOutgoingMail",ns)
events.PLAYER_ENTERING_WORLD()
check(pane.to:GetText()=="Previous Alt","existing Daylight successful-recipient history fills a blank recipient")
check(pane.subject:GetText()=="Outgoing Mail","blank subject gets an automatic subject")
check(ns.IsOutgoingDefault(pane.to) and ns.IsOutgoingDefault(pane.subject),"own untouched defaults are distinguishable from a draft")
assert(loadfile(source.."/Draft.lua"))("DaylightOutgoingMail",ns)
ns.Util.Call=function(fn,...) if fn then return fn(...) end end
ns.Mailer.PER_MAIL=12
check(ns.ReadOutgoingDraft().autoSubject,"helper subject can be replaced at dispatch")
ns.Mailer.AttachmentSubject=function() return "Copper Ore (8)" end
events.MAIL_SEND_INFO_UPDATE();drain()
check(pane.subject:GetText()=="Copper Ore (8)" and ns.ReadOutgoingDraft().autoSubject,"preview follows attachments")
send.state.previousItem="Copper Ore (8)"
pane.subject:UserText("Copper Ore (8)")
ns.Mailer.AttachmentSubject=function() return "Copper Ore (12)" end
events.MAIL_SEND_INFO_UPDATE();drain()
check(not ns.ReadOutgoingDraft().autoSubject and pane.subject:GetText()=="Copper Ore (8)","typed title identical to a suggestion stays authored")
send.state.previousItem=nil
ns.Mailer.AttachmentSubject=nil
pane.subject:SetText("");send.Fill(pane)
pane.to:SetText("New Recipient")
check(not ns.IsOutgoingDefault(pane.to),"editing a recipient makes it a real draft")
send.Fill(pane)
check(pane.to:GetText()=="New Recipient","reopening preserves a recipient the user typed")
check(bank==nil,"typing or opening does not choose a bank recipient")
send.Remember("New Recipient")
drain()
check(bank==nil and history[1]=="New Recipient","successful manual mail updates recent history without assigning a bank alt")
check(popup and popup.text:find("New Recipient",1,true) and popup.text:find("None selected",1,true),"first bank suggestion asks and names its proposed recipient")
StaticPopupDialogs[popup.key].OnAccept(nil,popup.data)
check(bank=="New Recipient" and writes==1,"only explicit Set bank alt saves the proposed recipient")
pane.to:SetText("");send.Fill(pane)
check(pane.to:GetText()=="New Recipient","the next blank form uses the last successful recipient")
bank="Bank Changed";send.Fill(pane)
check(pane.to:GetText()=="Bank Changed","a still-automatic default follows an updated bank choice")
send.Remember("Ordinary Alt");drain()
check(bank=="Bank Changed" and history[1]=="Ordinary Alt","mailing another character cannot replace an explicitly selected bank alt")
pane.to:SetText("");send.Fill(pane)
check(pane.to:GetText()=="Bank Changed","the configured bank destination stays authoritative over recent recipients")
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
pane.to:UserText(pane.to:GetText())
check(not ns.IsOutgoingDefault(pane.to),"even an edit retaining the same name becomes a deliberate draft")
ns.ClearOutgoingDefaults()
check(pane.to:GetText()=="Bank Changed" and pane.subject:GetText()=="","explicit edits remain when the batch clears defaults")
events.MAIL_SHOW();drain();events.PLAYER_ENTERING_WORLD()
check(#pane.to.hooks==1 and #pane.subject.hooks==1,"repeated mailbox visits do not duplicate hooks")
pane.to:SetText("Manual Recipient");pane.subject:SetText("");busy=true
changed();events.MAIL_SEND_INFO_UPDATE();drain()
check(pane.subject:GetText()=="","batch attachment events cannot refill a subject while sending")
busy=false;changed();drain()
check(pane.subject:GetText()=="Outgoing Mail" and pane.to:GetText()=="Manual Recipient","idle after batch restores subject without replacing an explicit recipient")
pane.subject:SetText("Custom next draft");changed();drain()
check(pane.subject:GetText()=="Custom next draft","batch completion leaves custom next-draft subjects intact")
send.Clear();drain()
check(pane.to:GetText()=="Bank Changed" and pane.subject:GetText()=="Outgoing Mail","Clear prepares the next blank form with defaults")
pane.subject:SetText("");events.MAIL_SEND_INFO_UPDATE();drain()
check(pane.subject:GetText()=="Outgoing Mail","attaching items refills an empty subject")
pane.subject:SetText("");send.state.reply=44;changed();events.MAIL_SEND_INFO_UPDATE();drain()
check(pane.subject:GetText()=="","post-batch and attachment callbacks preserve replies")
send.state.reply=nil;deferred=true
send.Clear();drain()
local pending=textEvents;textEvents={};for _,fn in ipairs(pending)do fn()end
check(ns.IsOutgoingDefault(pane.to) and ns.IsOutgoingDefault(pane.subject),"deferred native notifications after Clear/refill retain helper ownership")
pane.to:SetText(pane.to:GetText());pane.subject:SetText(pane.subject:GetText())
pending=textEvents;textEvents={};for _,fn in ipairs(pending)do fn()end
check(ns.IsOutgoingDefault(pane.to) and ns.IsOutgoingDefault(pane.subject),"programmatic same-value writes are not a draft")
pane.subject:UserText(pane.subject:GetText())
check(not ns.IsOutgoingDefault(pane.subject),"an actual user edit retaining the subject still protects the draft")
deferred=false;send.Clear();drain()
check(ns.IsOutgoingDefault(pane.to) and ns.IsOutgoingDefault(pane.subject),"repeated Clear never creates a draft from defaults")
bank="Barmooney Kal";local countBefore=popupCount;local writesBefore=writes
send.Remember("Baraella Kal")
check(bank=="Barmooney Kal" and writes==writesBefore and popupCount==countBefore+1,"ordinary recipient cannot silently replace the Horde bank alt")
check(popup.text:find("Baraella Kal",1,true) and popup.text:find("Barmooney Kal",1,true),"question identifies both proposed and current bank names")
local declined=popup
check(StaticPopupDialogs[declined.key].button2=="Keep current" and bank=="Barmooney Kal","declining or dismissing an ordinary suggestion keeps the setting")
pane.to:UserText("Barmooney Kal");bank="Baraella Kal"
local continued,reviewed=0,0
local function mismatch()
    return ns.ConfirmOutgoingRecipient({to=pane.to:GetText()},function()continued=continued+1 end,function()reviewed=reviewed+1 end)
end
check(mismatch() and continued==0 and reviewed==0 and bank=="Baraella Kal","To/bank mismatch asks before sending or writing settings")
check(popup.key=="MAILSTEWARD_BANK_MISMATCH" and StaticPopupDialogs[popup.key].button3=="Use shown recipients","mismatch offers explicit current routing separately from saving a bank alt")
local pending=popup
check(StaticPopupDialogs[pending.key].button2=="Cancel" and StaticPopupDialogs[pending.key].hideOnEscape,"Cancel and Escape cannot send or save")
StaticPopupDialogs[pending.key].OnAlt(nil,pending.data)
check(continued==1 and reviewed==0 and bank=="Baraella Kal","Use shown recipients continues without altering the bank alt")
mismatch();pending=popup
StaticPopupDialogs[pending.key].OnAccept(nil,pending.data)
check(bank=="Barmooney Kal" and reviewed==1 and continued==1,"Set bank alt updates preview for review without sending")
local writesAfter=writes
StaticPopupDialogs[pending.key].OnAccept(nil,pending.data)
check(writes==writesAfter,"a repeated stale confirmation cannot write again")
countBefore=popupCount
check(not mismatch() and popupCount==countBefore,"matching To and bank destination needs no question")
bank="Original Bank";pane.to:UserText("Different Recipient");mismatch();pending=popup
pane.to:UserText("Changed Recipient")
StaticPopupDialogs[pending.key].OnAccept(nil,pending.data)
StaticPopupDialogs[pending.key].OnAlt(nil,pending.data)
check(bank=="Original Bank" and continued==1,"changed To invalidates both confirmation actions")
mismatch();pending=popup;bank="User Chosen Bank"
StaticPopupDialogs[pending.key].OnAccept(nil,pending.data)
check(bank=="User Chosen Bank","a newer explicit bank setting cannot be overwritten by an old question")
mismatch();pending=popup;realm="Another Realm|Alliance"
StaticPopupDialogs[pending.key].OnAccept(nil,pending.data)
check(bank=="User Chosen Bank","switching realm/faction invalidates a pending bank question")
realm="Fixture|Horde";countBefore=popupCount
busy=true;send.Remember("Batch Recipient");busy=false
ns.rememberingOutgoingBatch=true;send.Remember("Late Batch Recipient");ns.rememberingOutgoingBatch=nil
send.state.reply=1;send.Remember("Reply Recipient");send.state.reply=nil
send.Remember("My Character");send.Remember(bank)
check(popupCount==countBefore and bank=="User Chosen Bank","batch bookkeeping, replies, self and existing bank do not propose new bank settings")
ns.Orders={IsOrderRecipient=function(name)return name=="Order Recipient" end}
send.Remember("Order Recipient")
check(popupCount==countBefore and bank=="User Chosen Bank","delivering an order never asks to change bankers")
send.Remember("Different Character")
check(popupCount==countBefore+1 and bank=="User Chosen Bank","other manual recipients remain independent")
pane.to:UserText("My Character");continued=0
check(mismatch() and continued==0 and bank=="User Chosen Bank","an invalid self-recipient mismatch cannot silently send using the bank instead")
print("Passed "..checks.." draft-default and explicit bank-recipient confirmation checks.")
