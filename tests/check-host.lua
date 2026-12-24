local source=arg[1] or "."
local checks=0
local function check(ok,why)checks=checks+1;assert(ok,why)end
local noop=function()end
local function widget(parent)
    local w={parent=parent,shown=true,enabled=true,value="",scripts={},width=500}
    function w:GetScript(k)return self.scripts[k]end
    function w:SetScript(k,fn)self.scripts[k]=fn end
    function w:HookScript(k,fn)local old=self.scripts[k];self.scripts[k]=function(...)if old then old(...)end;fn(...)end end
    function w:SetText(v)self.value=v;if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self,false)end end
    function w:UserText(v)self.value=v;if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self,true)end end
    function w:GetText()return self.value end
    function w:SetShown(v)if self.shown==v then return end;self.shown=v;local fn=self.scripts[v and "OnShow" or "OnHide"];if fn then fn(self)end end
    function w:Show()self:SetShown(true)end
    function w:Hide()self:SetShown(false)end
    function w:IsShown()return self.shown end
    function w:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible())end
    function w:IsEnabled()return self.enabled end
    function w:SetEnabled(v)self.enabled=v end
    function w:Enable()self:SetEnabled(true)end
    function w:Disable()self:SetEnabled(false)end
    function w:GetChecked()return self.checked end
    function w:SetChecked(v)self.checked=v end
    function w:SetParent(p)self.parent=p end
    function w:GetWidth()return self.width end
    function w:GetHeight()return 32 end
    function w:SetPoint(...)self.point={...}end
    function w:SetScale(s)self.scale=s end
    function w:GetEffectiveScale()return (self.scale or 1)*(self.parent and self.parent:GetEffectiveScale() or 1) end
    function w:GetRight()return self.right or 500 end
    function w:GetLeft()return self.left or 0 end
    function w:SetSize(v)self.width=v end
    function w:SetFont(font,size)assert(font and size);self.font=font end
    function w:CreateFontString()return widget(self)end
    function w:CreateTexture()return widget(self)end
    function w:GetName()return self.name end
    return setmetatable(w,{__index=function(_,key)
        if key:match("^Set") or key:match("^Register") or key:match("^Clear") or key=="Raise" or key=="EnableMouse" or key=="StartMoving" or key=="StopMovingOrSizing" then return noop end
    end})
end
local created={}
function CreateFrame(_,name,parent)local w=widget(parent);created[#created+1]=w;w.name=name;if name then _G[name]=w end;return w end
UIParent=widget();STANDARD_TEXT_FONT="Fonts\\FRIZQT__.TTF";GameFontNormal={};ChatFontNormal={};UISpecialFrames={};SlashCmdList={};tinsert=table.insert
local events,timers,changed,sent,confirmed={},{},{},{},{}
local busy,waiting=false,false
C_Timer={After=function(_,fn)timers[#timers+1]=fn end}
local function drain()local n=0;while #timers>0 do n=n+1;assert(n<40,"no polling/paint loop");local q=timers;timers={};for _,fn in ipairs(q)do fn()end end end
local function event(name,...)for _,fn in ipairs(events[name]or{})do fn(...)end end
local function signal(list,...)for _,fn in ipairs(list)do fn(...)end end
function hooksecurefunc(owner,key,fn)
    if type(owner)=="string" then fn=key;key=owner;owner=_G end
    local original=assert(owner[key]);owner[key]=function(...)local r=original(...);fn(...);return r end
end
local attachments,calls,bankWrites,popups={}, {},0,{}
local bank
local function clean(s)return type(s)=="string" and s:match("^%s*(.-)%s*$") or nil end
local ns={Print=noop,Features={On=function()return true end},Util={Call=function(fn,...)if fn then return fn(...)end end,RealmKey=function()return "test"end},
    Config={BankAlt=function()return bank end,Clean=clean,SetBankAlt=function(v)bank=v;bankWrites=bankWrites+1 end},PlayerName=function()return "Player Example"end,
    Bags={OnInputsChanged=noop},Mailer={Busy=function()return busy end,WaitingForConfirmation=function()return waiting end,PER_MAIL=12,
        OnChanged=function(fn)changed[#changed+1]=fn end,OnSent=function(fn)sent[#sent+1]=fn end,
        OnMailSent=function(fn)confirmed[#confirmed+1]=fn end,RefreshSentForm=function(mail)return ns.CompleteOutgoingMail(mail)end}}
-- RefreshSentForm closes over ns only when invoked.
ns.Mailer.RefreshSentForm=function(mail)return ns.CompleteOutgoingMail(mail)end
ns.On=function(name,fn)events[name]=events[name] or {};table.insert(events[name],fn)end
ATTACHMENTS_MAX_SEND=12;ATTACHMENTS_MAX=16;ATTACHMENTS_PER_ROW_SEND=7;ATTACHMENTS_MAX_ROWS_SEND=2
MAX_COD_AMOUNT=10000;COPPER_PER_GOLD=10000;NORMAL_FONT_COLOR={r=1,g=1,b=1};GRAY_FONT_COLOR={r=.5,g=.5,b=.5};SEND_MAIL="Send"
GetSendMailItem=function(i)local it=attachments[i];if it then return it.name,it.id,1,it.count,1 end end
GetSendMailItemLink=function(i)local it=attachments[i];return it and it.link end
HasSendMailItem=function(i)return attachments[i]~=nil end
GetSendMailPrice=function()return math.max(1,#attachments)*30 end
GetSendMailMoney=function()return 0 end;GetSendMailCOD=GetSendMailMoney;GetMoney=function()return 10000 end
SetSendMailMoney=noop;SetSendMailCOD=noop;SetItemButtonCount=noop;SetItemButtonQuality=noop;MoneyFrame_Update=noop;SetMoneyFrameColor=noop
MoneyInputFrame_GetCopper=function()return tonumber(SendMailMoneyCopper:GetText()) or 0 end
MoneyInputFrame_ResetMoney=function()SendMailMoneyGold:SetText("");SendMailMoneyCopper:SetText("")end
C_Mail={IsCODEnabled=function()return true end};CVarCallbackRegistry={GetCVarValueBool=function()return false end}
floor=math.floor;min=math.min
SOUNDKIT={IG_MAINMENU_OPTION_CHECKBOX_ON=1,IG_ABILITY_PAGE_TURN=2};PlaySound=noop
StaticPopupDialogs={};StaticPopup_Show=function(key,text,_,data)popups[#popups+1]={key=key,data=data,text=text}end
local function module(name)assert(loadfile(source.."/"..name))("DaylightOutgoingMail",ns)end
module("Host.lua")
check(DaylightUI==nil and ns.Compose()==nil,"loads without Daylight or a preloaded Blizzard mailbox")
local label=ns.UI.Text(UIParent,"title");check(label.font~=nil,"fallback text has a real font")
local b=ns.UI.Button(UIParent,"Test",24);b.SetOff(true);check(not b:IsEnabled() and b.text:GetText()=="Test","fallback button contract")
local input=ns.UI.Input(UIParent,{hint="Recipient"});input:SetText("Example Bank");check(input:GetText()=="Example Bank","fallback input contract")
event("PLAYER_ENTERING_WORLD");drain()

MailFrame=widget(UIParent);SendMailFrame=widget(MailFrame);SendMailFrame.SendMailAttachments={}
for _,name in ipairs({"SendMailNameEditBox","SendMailSubjectEditBox","SendMailBodyEditBox","SendMailMoneyGold","SendMailMoneyCopper","SendMailMailButton","SendMailMoney","SendMailSendMoneyButton","SendMailCODButton","SendMailCODButtonText","SendMailScrollFrame","SendMailScrollChildFrame","SendMailHorizontalBarLeft2","SendStationeryBackgroundLeft","SendStationeryBackgroundRight","SendMailErrorCoin","SendMailErrorText","SendMailMoneyText"})do _G[name]=widget(SendMailFrame)end
for i=1,16 do local w=widget(SendMailFrame);_G["SendMailAttachment"..i]=w;SendMailFrame.SendMailAttachments[i]=w end
SendMailFrame.sendMode="send";SendMailSendMoneyButton.checked=true
local resets=0
MailMixin={};SendMailButtonMixin={}
if NATIVE then assert(loadstring(NATIVE))() else
    function SendMailFrame_CanSend()SendMailMailButton:SetEnabled(SendMailNameEditBox:GetText()~="" and SendMailSubjectEditBox:GetText()~="")end
    function SendMailFrame_Update()
        if #attachments>0 and (SendMailSubjectEditBox:GetText()=="" or SendMailSubjectEditBox:GetText()==SendMailFrame.previousItem) then
            SendMailFrame.previousItem=attachments[1].name;SendMailSubjectEditBox:SetText(SendMailFrame.previousItem)
        elseif #attachments==0 then
            if SendMailSubjectEditBox:GetText()==SendMailFrame.previousItem then SendMailSubjectEditBox:SetText("")end
            SendMailFrame.previousItem=""
        end
        SendMailFrame_CanSend()
    end
    function SendMailFrame_Reset()SendMailNameEditBox:SetText("");SendMailSubjectEditBox:SetText("");SendMailBodyEditBox:SetText("");SendMailFrame_Update()end
    function MailMixin:OnEvent(name)if name=="MAIL_SEND_SUCCESS" then SendMailFrame_Reset()end end
    function SendMailFrame_SendMail()SendMail(SendMailNameEditBox:GetText(),SendMailSubjectEditBox:GetText(),SendMailBodyEditBox:GetText(),SendMailFrame.sendMode=="reply" and SendMailFrame.replyMailID or nil)end
    function SendMailButtonMixin:OnClick()SendMailFrame_SendMail()end
end
local reset=SendMailFrame_Reset;SendMailFrame_Reset=function(...)resets=resets+1;return reset(...)end
SendMail=function(...)calls[#calls+1]={...}end
MailFrame:SetScript("OnEvent",MailMixin.OnEvent)
SendMailMailButton:SetScript("OnClick",SendMailButtonMixin.OnClick)
for _,box in ipairs({SendMailNameEditBox,SendMailSubjectEditBox})do box:SetScript("OnTextChanged",function()SendMailFrame_CanSend()end)end
event("ADDON_LOADED","Blizzard_MailFrame");drain()
local native,host=ns.Compose()
check(native.kind=="native" and native.page.frame==SendMailFrame and host.Window.frame==MailFrame,"lazy native composer and anchor")
check(SendMailFrame.to==nil and SendMailFrame.subject==nil,"Blizzard frames have no added generic fields")
module("DraftDefaults.lua");module("Draft.lua");module("SendGuard.lua")
event("MAIL_SHOW");drain()
check(SendMailSubjectEditBox:GetText()=="Outgoing Mail","native blank subject gets the same default")
check(bankWrites==0,"opening a native mailbox never sets a bank alt")
-- The native mailbox may restore its last recipient after a tab switch.
bank="Bank Recipient"
SendMailNameEditBox:SetText("Previous Recipient")
ns.FillBankTaskRecipient()
check(SendMailNameEditBox:GetText()==bank and ns.IsOutgoingDefault(SendMailNameEditBox),"bank task fills the native To even after an external autofill")
SendMailNameEditBox:UserText("Manual Recipient")
ns.FillOutgoingDefaults()
check(SendMailNameEditBox:GetText()=="Manual Recipient","background fill respects later edits")
SendMailBodyEditBox:UserText("Hello")
ns.FillBankTaskRecipient()
check(SendMailNameEditBox:GetText()=="Manual Recipient","bank task preserves addressed body")
SendMailBodyEditBox:SetText("")
SendMailMoneyCopper:SetText("1")
ns.FillBankTaskRecipient()
check(SendMailNameEditBox:GetText()=="Manual Recipient","bank task preserves money recipient")
SendMailMoneyCopper:SetText("")
SendMailFrame.sendMode="reply"; SendMailFrame.replyMailID=123
ns.FillBankTaskRecipient()
check(SendMailNameEditBox:GetText()=="Manual Recipient","bank task preserves reply recipient")
SendMailFrame.sendMode="send"; SendMailFrame.replyMailID=nil; bank=nil
local function letter(subject,body)
    ns.ClearOutgoingDefaults();SendMailNameEditBox:UserText("Example Bank");SendMailSubjectEditBox:UserText(subject);SendMailBodyEditBox:UserText(body or "")
    SendMailFrame.previousItem=nil;SendMailFrame.sendMode="send";attachments={};waiting=false;busy=false
end
local function success(mail,coreFirst)
    attachments={}
    if not coreFirst then MailFrame:GetScript("OnEvent")(MailFrame,"MAIL_SEND_SUCCESS")end
    ns.CompleteOutgoingMail(mail);signal(confirmed,mail);waiting=false
    if coreFirst then MailFrame:GetScript("OnEvent")(MailFrame,"MAIL_SEND_SUCCESS")end
    busy=false;drain()
end
for _,coreFirst in ipairs({false,true})do
    letter("My items","A real letter")
    local mail={to="Example Bank",draft=assert(ns.ReadOutgoingDraft())};ns.CaptureOutgoingMail(mail)
    check(mail.composeSent and mail.composeSent.owned,"native dispatch captures owned draft")
    waiting=true;busy=true;local before=resets;success(mail,coreFirst)
    check(resets==before,"native unconditional reset suppressed in either event order")
    check(SendMailBodyEditBox:GetText()=="","confirmed unchanged body cleared")
end
letter("Old title","Old body")
local mail={to="Example Bank",draft=assert(ns.ReadOutgoingDraft())};ns.CaptureOutgoingMail(mail)
SendMailSubjectEditBox:UserText("New letter");SendMailBodyEditBox:UserText("Keep this newer text")
waiting=true;busy=true;success(mail,true)
check(SendMailSubjectEditBox:GetText()=="New letter" and SendMailBodyEditBox:GetText()=="Keep this newer text","newer authored letter survives native success and redraw")
letter("Item title","");SendMailFrame.previousItem="Item title"
mail={to="Example Bank",draft=assert(ns.ReadOutgoingDraft())};ns.CaptureOutgoingMail(mail)
SendMailSubjectEditBox:UserText("Item title");waiting=true;busy=true;success(mail,false)
check(SendMailSubjectEditBox:GetText()=="Item title","deliberate same-title edit survives automatic subject cleanup")
letter("Reply","Reply text");SendMailFrame.sendMode="reply";SendMailFrame.replyMailID=77
local reply=assert(ns.ReadOutgoingDraft());check(reply.replyID==77 and ns.OutgoingReplyID({draft=reply})==77,"native reply identity is retained for the first letter")
check(ns.OutgoingReplyID({})==nil,"overflow does not inherit reply identity")
letter("New manual letter","")
busy=true;signal(changed);drain();local before=#calls;SendMailMailButton:GetScript("OnClick")(SendMailMailButton)
check(#calls==before and not SendMailMailButton:IsEnabled(),"native main Send cannot race a batch")
busy=false;signal(changed);drain()
SendMailMailButton:GetScript("OnClick")(SendMailMailButton)
check(#calls==before and not SendMailMailButton:IsEnabled(),"native subject-only letter blocked before first batch")
SendMailBodyEditBox:UserText("Hello");drain()
SendMailMailButton:GetScript("OnClick")(SendMailMailButton)
check(#calls==before+1,"authored native manual letter retains its original send callback")
check(bankWrites==0,"manual click alone never sets the bank recipient")
MailFrame:GetScript("OnEvent")(MailFrame,"MAIL_SEND_SUCCESS");event("MAIL_SEND_SUCCESS");drain()
check(resets>0,"ordinary manual success retains native reset behavior")
check(bankWrites==0 and #popups>0,"successful different recipient asks before bank setting")
local choice=popups[#popups];StaticPopupDialogs[choice.key].OnAccept(nil,choice.data)
check(bankWrites==1 and bank=="Example Bank","only explicit confirmation changes bank recipient")
DaylightUI={mailOwnWindow=true,Mail={Send={page=widget()},Window={frame=widget()}}}
check(ns.Compose()==DaylightUI.Mail.Send,"active Daylight mailbox keeps its original integration")
DaylightUI.mailOwnWindow=false;check(ns.Compose()==native,"loaded Daylight with native mail selected uses native adapter")
DaylightUI=nil
ns.Tiers={KEEP={}}
ns.Conjured={REASON="Conjured"};ns.Ammo={REASON="Ammo"}
module("Engine/Valuation.lua")
ns.Routes={Personal=function()return {}end,SCOPES={account="Account",character="Character"}}
ns.Locks={List=function()return {}end}
ns.Config.Get=function(key)return ns.Valuation.DEFAULTS[key]end
ns.Config.Choices=function()return {}end
ns.Util.LinkName=function(link)return link end
ns.ItemTreeAdvice=function()return ""end
ns.Bags.Evaluate=function()return {settings={},mail={{itemID=2589,link="Linen Cloth",icon=1,slots={{bag=0,slot=1,count=20}},result={route="bank",reason="Bank"}}}}end
ns.Mailer.Stopping=function()return false end;ns.Mailer.Status=function()return ""end
MailStewardOrderAPI={}
ns.Util.NameKey=function(s) return s and s:lower() end
local changed
ns.Bags.InputsChanged=function(why,lazy) changed=lazy and why end
module("Options.lua");module("Panel.lua")
do
    local evaluate,previous,n=ns.Bags.Evaluate,bank,#calls
    ns.Bags.Evaluate=function(settings,reuse)
        check(reuse==true,"an errand query reuses decisions without triggering another bag scan")
        return evaluate()
    end
    local query=MailStewardOrderAPI.OutgoingSuggestions
    local rows=query()
    check(#rows==1 and rows[1].recipient==bank and rows[1].itemID==2589 and rows[1].count==20 and rows[1].bag==0 and rows[1].slot==1,"outgoing route available away from the mailbox")
    rows[1].recipient="Elsewhere"
    check(query()[1].recipient==bank and #calls==n and bankWrites==1,"read-only suggestions")
    bank="player example";check(#query()==0,"no self mail")
    bank=nil;check(#query()==0,"no unspecified recipient")
    bank,ns.Bags.Evaluate=previous,evaluate
end
event("MAIL_SHOW");drain()
check(DaylightOutgoingMailPanel and DaylightOutgoingMailPanel:IsVisible() and DaylightOutgoingMailPanel.parent==MailFrame,"actual review panel opens beside the native mailbox without Daylight")
check(DaylightOutgoingMailPanel.rows[1].row.to=="Example Bank" and DaylightOutgoingMailPanel.rows[1].check:GetText():find('[X]',1,true),"eligible native row retains default selection")
do
    local pick=DaylightOutgoingMailPanel.rows[1]
    pick:GetScript("OnClick")(pick)
    check(changed=="outgoing selection" and #MailStewardOrderAPI.OutgoingSuggestions()==0,"unchecked mail is removed from suggestions")
    pick:GetScript("OnClick")(pick)
    check(#MailStewardOrderAPI.OutgoingSuggestions()==1,"reselected stack returns")
end
do
    local panel,launcher=DaylightOutgoingMailPanel
    for _,w in ipairs(created) do
        if w.parent==SendMailFrame and w.text and w.text:GetText()=="Mail Steward" then launcher=w end
    end
    check(launcher and launcher.point[4]==8 and panel.point[4]==8,"standard mailbox retains normal gap")
    UIParent.width=1500
    SendMailFrame:Hide()
    Postal_QuickAttachButton1=widget(SendMailFrame)
    Postal_QuickAttachButton1:SetScale(.73);Postal_QuickAttachButton1.right=740
    Postal_QuickAttachButton2=widget(SendMailFrame)
    Postal_QuickAttachButton2:SetScale(.73);Postal_QuickAttachButton2.right=800
    SendMailFrame:Show()
    -- Quick Recipients is created after our OnShow.
    PostyQR_Frame=widget(SendMailFrame);PostyQR_Frame.right=715
    drain()
    check(panel.point[4]==223 and launcher.point[4]==223,"both surfaces clear Posty recipients after late creation")
    PostyQR_Frame.right=840;PostyQR_Frame.scripts.OnSizeChanged();drain()
    check(panel.point[4]==348 and launcher.point[4]==348,"extra recipient columns move both surfaces")
    PostyQR_Frame:Hide();drain()
    check(math.abs(panel.point[4]-92)<.01 and launcher.point[4]==panel.point[4],"scaled Quick Attach columns alone")
    Postal_QuickAttachButton1:Hide();Postal_QuickAttachButton2:Hide();drain()
    check(panel.point[4]==8 and launcher.point[4]==8,"disabled Posty modules release space")
    MailFrame.left=520;MailFrame.right=1020;PostyQR_Frame.right=1270;PostyQR_Frame:Show();drain()
    check(panel.point[1]=="TOPRIGHT" and launcher.point[1]=="TOPRIGHT" and panel.scale==1,"recipients alone with room on left")
    MailFrame.left=0;MailFrame.right=500;UIParent.width=1100;PostyQR_Frame.right=750
    PostyQR_Frame.scripts.OnSizeChanged();drain()
    check(panel.scale<1 and math.abs(panel.point[4]*panel.scale-258)<.01 and math.abs(758+panel.width*panel.scale-1100)<.01,"fit remaining width without clamping over Posty")
    PostyQR_Frame:Hide();drain()
    check(panel.scale==1 and launcher.scale==1 and panel.point[4]==8,"normal scale restores")
    check(panel.rows[1].check:GetText():find('[X]',1,true),"layout changes preserve selection")
    PostyQR_Frame,Postal_QuickAttachButton1,Postal_QuickAttachButton2=nil,nil,nil
end
SendMailFrame:Hide();check(not DaylightOutgoingMailPanel:IsVisible(),"native tab hide closes the review")
SendMailFrame:Show();check(DaylightOutgoingMailPanel:IsVisible(),"native tab show restores the review")
ns.SettingsUI.Show()
check(DaylightOutgoingMailOptions and DaylightOutgoingMailOptions:IsVisible(),"actual Settings window builds with standalone controls")
check(DaylightUI==nil,"standalone UI never manufactures or enables Daylight")
-- A completed bank letter leaves only helper defaults. Preview the next alt
-- even when the player has unchecked the single remaining upgrade.
do
    local old,prior=ns.Bags.Evaluate,#calls
    local panel=DaylightOutgoingMailPanel
    SendMailFrame_Reset();ns.FillOutgoingDefaults();drain()
    local gift={itemID=123,link="Upgrade",icon=1,slots={{bag=0,slot=2,count=1}},
        result={route="altUpgrade",to="Barzee Kal",reason="Main hand upgrade"}}
    ns.Bags.Evaluate=function()return {settings={},mail={gift}}end
    event("BAG_UPDATE_DELAYED");drain()
    check(SendMailNameEditBox:GetText()=="Barzee Kal" and ns.IsOutgoingDefault(SendMailNameEditBox),"preview replaces bank default")
    panel.rows[1]:GetScript("OnClick")(panel.rows[1],"LeftButton")
    event("MAIL_SEND_INFO_UPDATE");drain()
    check(SendMailNameEditBox:GetText()=="Barzee Kal" and not panel.send:IsEnabled(),"unchecked single alt survives queued refill")
    check(not panel.status:GetText():find("Mail sent.",1,true) and not SendMailMailButton:IsEnabled(),"fresh preview keeps empty native send guarded")
    attachments[1]={name="Linen Cloth",id=2589,count=1,link="|Hitem:2589|h[Linen Cloth]|h"}
    gift.result.to="Different Kal";event("BAG_UPDATE_DELAYED");drain()
    check(SendMailNameEditBox:GetText()=="Barzee Kal","attached draft cannot be redirected")
    attachments={};SendMailBodyEditBox:UserText("My letter");event("BAG_UPDATE_DELAYED");drain()
    check(SendMailNameEditBox:GetText()=="Barzee Kal","authored body retains original recipient")
    SendMailBodyEditBox:UserText("");SendMailNameEditBox:UserText("Manual Kal");event("BAG_UPDATE_DELAYED");drain()
    check(SendMailNameEditBox:GetText()=="Manual Kal","manual To survives refresh")
    SendMailNameEditBox:UserText("");ns.Bags.Evaluate=old;event("BAG_UPDATE_DELAYED");drain()
    check(SendMailNameEditBox:GetText()==bank and bankWrites==1 and #calls==prior,"restore bank without sending or saving a different bank")
end
-- The real native button must go through the guard even though the page
-- and its callback were created lazily, before the order was prepared.
do
    local order={id=1,fulfiller=true,requester="Baruisa Kal",requesterGUID="Player-R",
        itemID=2589,remaining=12,carried=12}
    ns.Orders={List=function()return {order}end,ValidRecipient=function(r)return r==order end,
        Stock=function()return {{itemID=2589,bag=0,slot=1,count=20}}end,Changed=noop,
        Count=function()return 1 end}
    ns.Ammo.Is=function()return false end
    ns.Quests={For=noop};ns.Locks.IsItemLocked=noop
    ns.Config.Values=function()return {}end
    ns.Bags.StillThere=function()return true end
    InCombatLockdown=function()return false end
    local held,reviewed
    GetCursorInfo=function()if held then return "item",2589 end end
    C_Container={SplitContainerItem=function(b,s,n)held=n end}
    ClickSendMailItemButton=function(i)
        attachments[i]={name="Linen Cloth",id=2589,count=held,link="|Hitem:2589|h[Linen Cloth]|h"}
        held=nil
    end
    ns.Mailer.Start=function(items,recipient,settings,draft)
        assert(#items==0 and recipient==nil and ns.Orders.ValidateDraft(draft))
        reviewed=draft
        return true
    end
    module("OrderDraft.lua")
    SendMailFrame_Reset();ns.FillOutgoingDefaults();drain()
    local before=#calls
    check(ns.Orders.Prepare(1),"Fill accepts untouched native defaults")
    check(#calls==before and SendMailNameEditBox:GetText()=="Baruisa Kal" and attachments[1].count==12
        and SendMailMailButton:IsEnabled(),"native order opens addressed, split and unsent")
    SendMailMailButton:GetScript("OnClick")(SendMailMailButton,"LeftButton")
    check(reviewed and reviewed.to=="Baruisa Kal" and reviewed.order.count==12 and #calls==before,
        "native Send submits only the reviewed order via Mailer")
    check(bankWrites==1 and bank=="Example Bank","order recipient never changes bank settings")
    SendMailNameEditBox:UserText("Manual Kal")
    SendMailMailButton:GetScript("OnClick")(SendMailMailButton,"LeftButton")
    check(#calls==before+1 and calls[#calls][1]=="Manual Kal" and not ns.Orders.DraftActive(),
        "editing a staged letter sends it once through the original mail button")
end
print('PASS: '..checks..' optional host and native mail lifecycle checks'..(NATIVE and ' using actual Forever source' or ' (portable fixture)'))
