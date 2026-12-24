local ns,secureHooks = {},{}
unpack = unpack or table.unpack
table.maxn = table.maxn or function(t) local last=0; for k in pairs(t) do if type(k)=="number" and k>last then last=k end end; return last end
local errors = {}
geterrorhandler = function() return function(err) errors[#errors+1] = tostring(err) end end
CreateFrame = function() return {RegisterEvent=function() end, SetScript=function() end} end
time=function() return 1770000000 end
date=function() return "date" end
GetTime = function() return 100 end
GetMoney = function() return 99999 end
GetServerTime=time
GetRealmName=function() return "Realm" end
UnitName=function() return "Tester" end
GetUnitName=UnitName
UnitFactionGroup=function() return "Alliance" end
UnitClass=function() return "Mage", "MAGE" end
UnitGUID=function() return "Player-1-Test" end
InCombatLockdown=function() return false end
GetSendMailPrice=function() return 30 end
GetSendMailMoney=function() return 0 end
GetSendMailCOD=GetSendMailMoney
local timers={}
local function drain()
    local old=timers; timers={}
    table.sort(old,function(a,b) return a[1]<b[1] end)
    for _,t in ipairs(old) do t[2]() end
end
C_Timer={After=function(delay,fn) table.insert(timers,{delay,fn}) end}
local inv, attachments, sent, clears = {},{},0,0
local function item(id, count)
  local link = "|cffffffff|Hitem:"..id..":0:0:0:0:0:0:0|h[Item "..id.."]|h|r"
  return {itemID=id, hyperlink=link, stackCount=count, quality=1}
end
GetSendMailItem = function(i) local r=attachments[i]; if r then return "Item",r.itemID,1,r.stackCount,1 end end
GetSendMailItemLink = function(i) return attachments[i] and attachments[i].hyperlink end
ClearSendMail = function() clears=clears+1; attachments={} end
SendMail=function(to,subject,body) assert(to=="Banker"); sent=sent+1 end
C_Container={
  GetContainerNumSlots=function(b) return b==0 and #inv or 0 end,
  GetContainerItemInfo=function(b,s) return b==0 and inv[s] end,
  UseContainerItem=function(b,s) table.insert(attachments,inv[s]) end,
}
C_Item={GetItemInfo=function(item) return "Item",item,1,1,1,"Miscellaneous","Junk",20,"",1,5 end,
  GetItemInfoInstant=function(item) return 1,"Miscellaneous","Junk","",1,15,0 end}
local mockChar={lockedItems={[301]={link="Locked"}}, settings={keepProfessionMats=false}}
local mockAccount={bankAlts={["Realm|Alliance"]="Banker"},settings={minGain=321},routes={["Realm|Alliance"]={{profession=333,to="Enchanter",cap=500}}},pins={[302]={kind="vendor"}},features={autoOpen=false}}
local login=false
ns.LegacySeed=function() if login then return mockAccount,mockChar end end
local function loadEngine() assert(loadfile((arg[1] or ".").."/Engine/Core.lua"))("DaylightOutgoingMail",ns)
assert(loadfile((arg[1] or ".").."/Engine/Log.lua"))("DaylightOutgoingMail",ns)
assert(loadfile((arg[1] or ".").."/Engine/Util.lua"))("DaylightOutgoingMail",ns)
assert(loadfile((arg[1] or ".").."/Engine/Characters.lua"))("DaylightOutgoingMail",ns)
assert(loadfile((arg[1] or ".").."/Engine/Locks.lua"))("DaylightOutgoingMail",ns)
assert(loadfile((arg[1] or ".").."/Engine/Pins.lua"))("DaylightOutgoingMail",ns)
assert(loadfile((arg[1] or ".").."/Engine/Prices.lua"))("DaylightOutgoingMail",ns)
assert(loadfile((arg[1] or ".").."/Engine/Disenchant.lua"))("DaylightOutgoingMail",ns)
assert(loadfile((arg[1] or ".").."/Engine/Tiers.lua"))("DaylightOutgoingMail",ns)
assert(loadfile((arg[1] or ".").."/Engine/TierData.lua"))("DaylightOutgoingMail",ns)
assert(loadfile((arg[1] or ".").."/Engine/TierCheck.lua"))("DaylightOutgoingMail",ns)
assert(loadfile((arg[1] or ".").."/Engine/Quests.lua"))("DaylightOutgoingMail",ns)
assert(loadfile((arg[1] or ".").."/Engine/Conjured.lua"))("DaylightOutgoingMail",ns)
assert(loadfile((arg[1] or ".").."/Engine/Recipes.lua"))("DaylightOutgoingMail",ns)
assert(loadfile((arg[1] or ".").."/Engine/Ammo.lua"))("DaylightOutgoingMail",ns)
assert(loadfile((arg[1] or ".").."/Engine/Valuation.lua"))("DaylightOutgoingMail",ns)
assert(loadfile((arg[1] or ".").."/Engine/Config.lua"))("DaylightOutgoingMail",ns)
assert(loadfile((arg[1] or ".").."/Engine/Classes.lua"))("DaylightOutgoingMail",ns)
assert(loadfile((arg[1] or ".").."/Engine/ClassSkills.lua"))("DaylightOutgoingMail",ns)
assert(loadfile((arg[1] or ".").."/Engine/Routes.lua"))("DaylightOutgoingMail",ns)
assert(loadfile((arg[1] or ".").."/Engine/Contacts.lua"))("DaylightOutgoingMail",ns)
assert(loadfile((arg[1] or ".").."/Engine/Bags.lua"))("DaylightOutgoingMail",ns)
hooksecurefunc=function(name,fn) secureHooks[name]=fn end
SendMailFrame_EnableSendMailButton=function()end
assert(loadfile((arg[1] or ".").."/Engine/Mailer.lua"))("DaylightOutgoingMail",ns)
assert(loadfile((arg[1] or ".").."/StewardBridge.lua"))("DaylightOutgoingMail",ns)
end
loadEngine()
ns.Fire("ADDON_LOADED","DaylightOutgoingMail")
login=true
ns.Fire("PLAYER_LOGIN")
assert(#errors==0,table.concat(errors,"\n"))
assert(ns.Config.BankAlt()=="Banker")
assert(ns.Config.Get("minGain")==321 and ns.Config.Get("duration")==3 and ns.Config.Get("keepProfessionMats")==false)
assert(not ns.Features.On("autoOpen") and ns.Locks.IsItemLocked(301) and ns.Pins.Effective(302)=="vendor")
assert(ns.Routes.Personal()[1].to=="Enchanter" and ns.Routes.Personal()[1].cap==500)
ns.Config.Set("minGain",100); assert(mockAccount.settings.minGain==321)
ns.Config.Set("keepProfessionMats",true); assert(mockChar.settings.keepProfessionMats==false)
inv={item(301,1),item(302,1),item(303,3)}
ns.Fire("MAIL_SHOW"); ns.Fire("BAG_UPDATE_DELAYED"); ns.Fire("QUEST_LOG_UPDATE")
local scan=ns.Bags.Evaluate()
assert(type(scan.mail)=="table" and type(scan.keep)=="table" and #scan.mail+#scan.keep+#scan.unmailable==3)
assert(sent==0)
local flags={}
ItemTreeAPI={IsReady=function() return not flags.loading end,GetItemFacts=function(id) return {keep={marked=flags[id]}} end}
ns.DaylightSendTab=function() return true end
local m=ns.Mailer
local function take(i)
  local r=inv[i]
  return {itemID=r.itemID,link=r.hyperlink,slots={{bag=0,slot=i,count=r.stackCount}}, result={action="mail",postage=30},stacks=1,count=r.stackCount}
end
local function start() return m.Start({take(3)},"Banker",ns.Config.Values()) end
flags[303]=true
assert(start()); assert(#attachments==1); drain(); assert(sent==1 and m.Busy())
attachments={}; ns.Fire("MAIL_SEND_SUCCESS"); drain()
assert(not m.Busy() and m.Receipt().sent==1)
flags[303]=nil
assert(start()); attachments[1] = inv[1]; drain()
assert(sent==1 and not m.Busy() and attachments[1].itemID==301)
attachments={}
do
    local savedSend=SendMail
    local approved=0
    SendMail=function(to) assert(to=="Banker");approved=approved+1 end
    for _,key in ipairs({303,"loading"}) do
        assert(start()); flags[key]=true; drain()
        assert(m.Busy() and #attachments==1,"advice cannot cancel attached mail")
        attachments={};ns.Fire("MAIL_SEND_SUCCESS");drain()
        flags[key]=nil
    end
    assert(approved==2)
    SendMail=savedSend
end
assert(start())
ns.OutgoingDraftHasText=function() return true end
drain(); assert(sent==1 and not m.Busy() and #attachments==1)
attachments={}
start(); assert(sent==1 and not m.Busy() and #attachments==0)
ns.OutgoingDraftHasText=nil
GetSendMailCOD=function() return 5 end
start(); assert(sent==1 and not m.Busy() and #attachments==0)
GetSendMailCOD=GetSendMailMoney
Auctionator={API={v1={GetAuctionPriceByItemLink=function(source) assert(source=="DaylightOutgoingMail"); return 250 end,
    GetAuctionAgeByItemLink=function() return 0 end}}}
local price=ns.Prices.Lookup(inv[3].hyperlink)
assert(price.source=="Auctionator" and price.ah==250)
assert(type(ns.Bags.Evaluate().totals.postage)=="number")
Auctionator=nil
local batch={}
for i=1,13 do inv[i]=item(400+i,1); batch[i]=take(i) end
assert(m.Start(batch,"Banker",ns.Config.Values()) and #attachments==12)
drain(); assert(sent==2 and m.Busy())
attachments={}; ns.Fire("MAIL_SEND_SUCCESS")
drain(); assert(sent==2 and #attachments==1 and m.Busy())
drain(); assert(sent==3 and m.Busy())
attachments={}; ns.Fire("MAIL_SEND_SUCCESS")
drain(); assert(not m.Busy() and m.Receipt().sent==2 and m.Receipt().stacks==13)
assert(#errors==0,table.concat(errors,"\n"))
for _,line in ipairs(DaylightOutgoingMailDB.log) do assert(not line:find("%[error%]"),line) end
assert(not MailworthyDB and not MailworthyCharDB)
-- The real Bags pipeline consumes the shared classifier, including the native
-- no-price path. This is synthetic inventory; sending was recorded above.
local wandSettings=ns.Config.Values();wandSettings.keepProfessionMats=false
local oldWand=ns.Valuation.Evaluate({itemID=999,link="item:999",vendor=293,count=1,stacks=1,quality=2,classID=2},
    {ah=528,age=0},wandSettings)
assert(oldWand.action=="keep" and oldWand.gain==94)
local sharedMode="Vendor"
BagSteward={initialized=true,db={minGain=100,relativeGain=.25,duration=3,ahCut=.05},
    char={ignored={},banked={},releasedKeeps={}},bySlot={}}
function BagSteward.Scan()
    BagSteward.bySlot={}
    for index,value in ipairs(inv)do
        BagSteward.bySlot["0:"..index]={verdict=sharedMode,letter=sharedMode=="AH" and "A" or sharedMode=="Bank" and "B" or sharedMode=="Keep" and "K" or "V",
            vendor=5,auctionNet=250,auctionGain=245,item={id=value.itemID,name="Item",link=value.hyperlink,bag=0,slot=index,count=value.stackCount}}
    end
end
local shared=ns.Bags.Evaluate()
assert(#shared.mail==0 and #shared.keep==13,"shared V must defeat native auction/common mail")
sharedMode="AH";shared=ns.Bags.Evaluate()
assert(#shared.mail==13 and shared.mail[1].result.route=="ah" and shared.mail[1].result.shared)
do
    local function offer(net, gain, stacks, postage)
        local settings=ns.Valuation.Settings({minGain=100,minGainPct=.25,postage=postage})
        settings.postage=postage
        local item={stacks=stacks,sharedRows={}}
        for i=1,stacks do item.sharedRows[i]={verdict="AH",vendor=net-gain,auctionNet=net,auctionGain=gain} end
        return ns.StewardMailDecision(item,{},settings)
    end
    assert(offer(600,300,1,30).gain==300,"older Bag Steward already counted postage")
    BagSteward.Liquidate=function() end
    local result=offer(600,300,2,30)
    assert(result.action=="mail" and result.gain==540 and result.ahNet==1140,"charge each mailed stack once")
    assert(offer(600,300,2,0).gain==600,"banker appraisal has no postage")
    assert(offer(650,150,1,30).action=="keep","postage can put a mail below the minimum")
    BagSteward.Liquidate=nil
end
sharedMode="Bank";shared=ns.Bags.Evaluate()
assert(#shared.mail==13 and shared.mail[1].result.route=="bank")
sharedMode="Keep";shared=ns.Bags.Evaluate()
assert(#shared.mail==0 and #shared.keep==13, 'Keep stacks must stay outside the outgoing evaluation')
local first=shared.keep[1]
assert(ns.ItemTreeAdvice(first.itemID,first.link,{bag=0,slot=1,count=1,item=first})=="Bag Steward: Keep")
print("Outgoing engine: load, first login migration, detached legacy data, scan, routes, keep/locks, sender, slot replacement and live protection passed.")

-- The actual draft reader and sender combine four manually attached stacks with
-- ten selected ones: twelve in the first letter and two in the next, no detach.
BagSteward=nil;flags={};attachments={}
local page={}
for _,key in ipairs({"to","subject","body","gold","silver","copper"})do
    page[key]={value="",GetText=function(self)return self.value end,SetText=function(self,v)self.value=v end}
end
local remembered={}
DaylightUI={Mail={Send={page=page,state={},Remember=function(to)
    assert(ns.rememberingOutgoingBatch,"batch bookkeeping must never infer a new bank-alt choice")
    remembered[#remembered+1]=to
end}}}
assert(loadfile((arg[1] or ".").."/Draft.lua"))("DaylightOutgoingMail",ns)
local outgoing={}
local confirmations=0
m.OnMailSent(function(mail)
    assert(mail.sent and mail.composeSent,"confirmation must carry the dispatched composer snapshot")
    confirmations=confirmations+1
end)
SendMail=function(to,subject,body)
    assert(m.state.mails[m.state.waiting].composeSent,"capture the actual form before dispatch")
    sent=sent+1;outgoing[#outgoing+1]={to=to,subject=subject,body=body,count=#attachments}
end
local function prepare(n,to)
    m.Stop("reset");timers={};attachments={};outgoing={}
    for _,box in pairs(page)do box:SetText("")end
    page.to:SetText(to or "Banker Kal");page.subject:SetText("Linen Cloth");page.body:SetText("My letter")
    for i=1,n do attachments[i]=item(800+i,20)end
end
local function complete()
    local before=confirmations
    attachments={};ns.Fire("MAIL_SEND_SUCCESS");drain()
    assert(confirmations==before+1,"one native refresh notification per confirmed letter")
end
prepare(4)
local draft=assert(ns.ReadOutgoingDraft())
assert(#draft.stacks==4 and ns.OutgoingDraftMatches(draft))
local selected={}
for i=1,10 do inv[i]=item(900+i,1);selected[i]=take(i)end
local oldClears=clears
assert(m.Start(selected,"Banker Kal",ns.Config.Values(),draft))
assert(#attachments==12 and clears==oldClears and m.state.mails[1].draft==draft)
drain()
assert(#outgoing==1 and outgoing[1].count==12 and outgoing[1].to=="Banker Kal")
assert(outgoing[1].subject=="Linen Cloth" and outgoing[1].body=="My letter")
complete();assert(#attachments==2 and #outgoing==1)
-- Native Daylight may automatically title the newly attached first item.
DaylightUI.Mail.Send.state.previousItem="Item 909";page.subject:SetText("Item 909")
drain();assert(#outgoing==2 and outgoing[2].count==2 and outgoing[2].body=="")
assert(outgoing[2].subject=="Item 909, Item 910 [2/2]")
complete();assert(not m.Busy() and m.Receipt().stacks==14 and m.Receipt().sent==2)
assert(remembered[#remembered]=="Banker Kal" and clears==oldClears)

-- A full draft goes first; other recipients retain their own routes and subject.
prepare(12,"First Alt")
local other=take(1);other.result.to="Other Alt";other.result.what="Profession materials"
draft=assert(ns.ReadOutgoingDraft())
assert(m.Start({other},"Banker Kal",ns.Config.Values(),draft))
drain();assert(outgoing[1].to=="First Alt" and outgoing[1].count==12)
complete();drain()
assert(outgoing[2].to=="Other Alt" and outgoing[2].count==1 and outgoing[2].subject:find("Profession materials"))
complete();assert(not m.Busy())

-- A new suggestion cannot veto a selected stack added to a draft.
prepare(1)
draft=assert(ns.ReadOutgoingDraft());assert(m.Start({take(1)},"Banker Kal",ns.Config.Values(),draft))
flags[901]=true;drain()
assert(#outgoing==1 and m.Busy() and #attachments==2)
complete()
do
    prepare(0)
    inv={item(3173,12),item(6889,6)}
    local chosen={take(1),take(2)}
    for i,it in ipairs(chosen) do
        it.result.route="bank"
        it.sharedRows={{verdict="Bank",item={id=it.itemID,link=it.link,bag=0,slot=i,count=it.count}}}
    end
    BagSteward={initialized=true,db={},char={ignored={},banked={},releasedKeeps={}},bySlot={},
        Copy=function(i)return i end,ReadCarriedItems=function()return {}end,BuildSupplyContext=function()end,
        EvaluateUsingProvider=function()return {verdict="Keep"}end}
    assert(m.Start(chosen,"Banker Kal",ns.Config.Values(),assert(ns.ReadOutgoingDraft())))
    assert(#attachments==2 and #outgoing==0)
    drain()
    assert(#outgoing==1 and outgoing[1].to=="Banker Kal" and outgoing[1].count==2,"send reviewed Bear Meat and Small Egg once")
    complete()
    assert(not m.Busy() and m.Receipt().stacks==2)
    BagSteward=nil
end
flags={}
prepare(1)
flags[801]=true -- manually attached Keep is an explicit choice, not automatic advice
draft=assert(ns.ReadOutgoingDraft());assert(m.Start({take(1)},"Banker Kal",ns.Config.Values(),draft))
drain();assert(#outgoing==1);complete();assert(not m.Busy());flags={}

-- Swaps, changed counts, recipient edits and money added during the delay stop.
for _,change in ipairs({
    function()attachments[1]=item(999,20)end,
    function()attachments[1].stackCount=19 end,
    function()page.to:SetText("Wrong Alt")end,
    function()page.body:SetText("Changed letter")end,
    function()GetSendMailMoney=function()return 1 end end,
})do
    prepare(1);draft=assert(ns.ReadOutgoingDraft())
    assert(m.Start({take(1)},"Banker Kal",ns.Config.Values(),draft));change();drain()
    assert(not m.Busy() and #outgoing==0 and #attachments==2 and clears==oldClears)
    GetSendMailMoney=function()return 0 end
end

-- Stop, failure and unaffordable postage leave the composed draft intact.
prepare(1);draft=assert(ns.ReadOutgoingDraft())
assert(m.Start({take(1)},"Banker Kal",ns.Config.Values(),draft));m.RequestStop();drain()
assert(not m.Busy() and #outgoing==0 and #attachments==2)
prepare(1);draft=assert(ns.ReadOutgoingDraft())
assert(m.Start({take(1)},"Banker Kal",ns.Config.Values(),draft));drain();ns.Fire("MAIL_FAILED")
assert(not m.Busy() and #attachments==2 and page.subject:GetText()=="Linen Cloth")
prepare(1);draft=assert(ns.ReadOutgoingDraft())
GetSendMailPrice=function()return 999999 end
assert(m.Start({take(1)},"Banker Kal",ns.Config.Values(),draft));drain()
assert(not m.Busy() and #outgoing==0 and #attachments==2)
GetSendMailPrice=function()return 30 end

-- No attachments: authored fields are usable input, never an empty-draft veto.
prepare(1);draft=assert(ns.ReadOutgoingDraft())
assert(m.Start({take(1)},"Banker Kal",ns.Config.Values(),draft));drain();m.Stop("timeout")
assert(page.subject:GetText()=="Linen Cloth");complete()
assert(page.subject:GetText()=="" and m.Receipt().sent==1)
prepare(0);draft=assert(ns.ReadOutgoingDraft())
assert(m.Start({take(1)},"Banker Kal",ns.Config.Values(),draft));drain()
assert(outgoing[1].subject=="Linen Cloth" and outgoing[1].body=="My letter")
-- Edits while awaiting success survive; the next mail will recheck them.
page.body:SetText("New unsent letter");complete()
assert(page.body:GetText()=="New unsent letter")
assert(#errors==0,table.concat(errors,"\n"))
print("Draft combining: 4+10 overflow, full draft, distinct recipients, subjects/body, manual Keeps, native auto-subject, swaps/counts/edits/money, Stop/failure/postage and confirmed cleanup passed.")

local delivered,stage={},{}
AltSteward={RecordBagUpgradeDelivery=function(u) delivered[#delivered+1]=u end}
local validFresh,validStaged=true,true
ns.ValidateAltBagUpgrade=function(stack,to,staged,attached)
    assert(stack.item.result.to==to and stack.altBagUpgrade.name==to)
    stage[#stage+1]=staged and "staged" or "fresh"
    if staged then
        assert(attached and #attached>0,"validate staged gift among the actual attachments")
        return validStaged,"Alt no longer needs this bag."
    end
    return validFresh,"Alt no longer needs this bag."
end
local function gift()
    local it=take(1,true)
    it.result.route="altUpgrade";it.result.to="Recipient Kal";it.result.what="Bag upgrade"
    it.result.altBagUpgrade={name="Recipient Kal",guid="Player-R",slot=1,size=6,at=100,capacity=12}
    return it
end
prepare(0,"Recipient Kal");local offer=gift()
assert(m.Start({offer},nil,ns.Config.Values(),assert(ns.ReadOutgoingDraft())))
assert(stage[#stage]=="fresh" and #attachments==1 and #delivered==0)
drain();assert(stage[#stage]=="staged" and #outgoing==1 and outgoing[1].to=="Recipient Kal" and #delivered==0)
local frozen=m.state.mails[1].attached[1].altBagUpgrade
offer.result.altBagUpgrade.name="Edited Elsewhere";complete()
assert(#delivered==1 and delivered[1]==frozen and delivered[1].name=="Recipient Kal")
ns.Fire("MAIL_SEND_SUCCESS");assert(#delivered==1,"no double credit")
prepare(0,"Recipient Kal");validFresh=false
assert(m.Start({gift()},nil,ns.Config.Values(),assert(ns.ReadOutgoingDraft())))
drain();assert(#outgoing==0 and #attachments==0 and #delivered==1,"stale bag rejected before attach")
prepare(0,"Recipient Kal");validFresh=true;validStaged=false
assert(m.Start({gift()},nil,ns.Config.Values(),assert(ns.ReadOutgoingDraft())))
assert(#attachments==1);drain()
assert(#outgoing==0 and not m.Busy() and #delivered==1,"manual Keep override cannot bypass a stale gift")
prepare(0,"Recipient Kal");validStaged=true;offer=gift()
assert(m.Start({offer},nil,ns.Config.Values(),assert(ns.ReadOutgoingDraft())))
offer.result.altBagUpgrade.slot=2;drain()
assert(#outgoing==0 and #delivered==1,"recipient slot cannot be swapped while staged")
prepare(0,"Recipient Kal")
assert(m.Start({gift()},nil,ns.Config.Values(),assert(ns.ReadOutgoingDraft())))
drain();ns.Fire("MAIL_FAILED");ns.Fire("MAIL_SEND_SUCCESS")
assert(#outgoing==1 and #delivered==1,"failed or unrelated send never credits a bag")
prepare(0,"Recipient Kal")
assert(m.Start({gift()},nil,ns.Config.Values(),assert(ns.ReadOutgoingDraft())))
drain();m.Stop("timeout");complete();assert(#delivered==2,"late actual success credits once")
prepare(1,"Draft Owner");offer=gift();draft=assert(ns.ReadOutgoingDraft())
local approval,question=m.UpgradeDraftChoice({offer},nil,draft)
assert(approval and question:find("Draft Owner",1,true) and question:find("Recipient Kal",1,true))
assert(not m.Start({offer},nil,ns.Config.Values(),draft) and #attachments==1 and #outgoing==0)
assert(m.Start({offer},nil,ns.Config.Values(),draft,approval))
drain();assert(outgoing[1].to=="Draft Owner" and outgoing[1].count==1)
complete();drain();assert(outgoing[2].to=="Recipient Kal" and #delivered==2)
complete();assert(#delivered==3,"only the confirmed upgrade letter credits delivery")
prepare(1,"Recipient Kal-OtherRealm");offer=gift();draft=assert(ns.ReadOutgoingDraft())
approval,question=m.UpgradeDraftChoice({offer},nil,draft)
assert(approval and question:find("Recipient Kal-OtherRealm",1,true))
assert(m.Start({offer},nil,ns.Config.Values(),draft,approval))
drain();assert(outgoing[1].to=="Recipient Kal-OtherRealm" and outgoing[1].count==1)
complete();drain();assert(outgoing[2].to=="Recipient Kal" and #delivered==3)
complete();assert(#delivered==4)
prepare(0,"rEcipient   Kal")
assert(not m.UpgradeDraftChoice({gift()},nil,assert(ns.ReadOutgoingDraft())),"cosmetic case and space do not create a conflict")
prepare(0,"Recipient Kal")
SendMail=function() error("synchronous dispatch failure") end
assert(m.Start({gift()},nil,ns.Config.Values(),assert(ns.ReadOutgoingDraft())))
drain();ns.Fire("MAIL_SEND_SUCCESS")
assert(not m.WaitingForConfirmation() and #delivered==4,"undispatched letter cannot credit later unrelated success")
print("Direct upgrades passed preview/staged recipient checks, stale advice, failure, confirmed and late success, and a filled draft addressed elsewhere.")

-- Real scan, grouping, plan, draft adoption, staged validation and success,
-- with the two optional Stewards supplying recorded equipment facts.
do
    local gearReceipts,checks,rows={},{},{}
    local valid=true
    BagSteward={initialized=true,db={},char={ignored={},banked={},releasedKeeps={}},bySlot=rows,
        Scan=function() end,ReadItem=function(b,s) return rows[b..":"..s].item end,
        CanMailAltEquipment=function(source,u)
            checks[#checks+1]=u.signature
            return valid and u.kind=="equipment" and u.itemID==source.id and u.itemLink==source.link
        end}
    AltSteward.RecordEquipmentUpgradeDelivery=function(u) gearReceipts[#gearReceipts+1]=u end
    SendMail=function(to,subject,body) outgoing[#outgoing+1]={to=to,subject=subject,body=body,count=#attachments} end
    local function snapshot(slots)
        inv={}
        for i,slot in ipairs(slots) do
            inv[i]=item(1900+i,1)
            local source={id=inv[i].itemID,link=inv[i].hyperlink,bag=0,slot=i,count=1,guid="Item-"..i}
            local u={kind="equipment",guid="Player-R",name="Recipient Kal",slot=slot,at=101,
                gain=2,signature="score-"..i,itemID=source.id,itemLink=source.link,previousLink="item:1714"}
            rows["0:"..i]={item=source,verdict="Send to alt",altEquipmentUpgrade=u,reason="Equipment upgrade"}
        end
        local scan=ns.Bags.Evaluate()
        assert(#scan.mail==#slots)
        for _,r in ipairs(scan.mail) do
            assert(r.result.route=="altUpgrade" and r.result.altUpgrade.kind=="equipment"
                and r.result.what=="Equipment upgrade" and r.result.to=="Recipient Kal" and not r.result.altBagUpgrade)
        end
        return scan.mail
    end
    prepare(0,"Recipient Kal")
    local gear=snapshot({1,11,12,13,16,17,18})
    assert(m.Start(gear,nil,ns.Config.Values(),assert(ns.ReadOutgoingDraft())))
    assert(#attachments==#gear and #checks==#gear)
    drain();assert(#outgoing==1 and outgoing[1].count==#gear and #checks==2*#gear)
    assert(#gearReceipts==0 and #delivered==4)
    complete();assert(#gearReceipts==#gear and #delivered==4)
    ns.Fire("MAIL_SEND_SUCCESS");assert(#gearReceipts==#gear)
    prepare(0,"Recipient Kal");gear=snapshot({15})
    local original=gear[1].result.altUpgrade
    assert(m.Start(gear,nil,ns.Config.Values(),assert(ns.ReadOutgoingDraft())))
    original.signature="replacement stat scale";drain()
    assert(#outgoing==0 and #gearReceipts==7,"changed comparison stops a staged equipment letter")
    prepare(0,"Recipient Kal");gear=snapshot({2});valid=false
    assert(m.Start(gear,nil,ns.Config.Values(),assert(ns.ReadOutgoingDraft())))
    drain();assert(#outgoing==0 and #attachments==0);valid=true
    prepare(0,"Recipient Kal");gear=snapshot({16,17});rows["0:1"].altEquipmentUpgrade.blocksOffHand=true
    assert(not m.Start(gear,nil,ns.Config.Values(),assert(ns.ReadOutgoingDraft())))
    assert(#attachments==0 and #gearReceipts==7,"a two-handed setup conflicts with a separate off-hand before attaching")
    gear=snapshot({11,11})
    assert(not m.Start(gear,nil,ns.Config.Values(),assert(ns.ReadOutgoingDraft())))
    gear=snapshot({16,17});rows["0:2"].altEquipmentUpgrade.blocksMainHand=true
    assert(not m.Start(gear,nil,ns.Config.Values(),assert(ns.ReadOutgoingDraft())))
    local claims={}
    assert(m.ReserveUpgradeSlots(claims,{guid="Player-R",slot=1,kind="equipment"}))
    assert(m.ReserveUpgradeSlots(claims,{guid="Player-R",slot=1,capacity=12}))
    assert(m.ReserveUpgradeSlots(claims,{guid="Player-S",slot=1,kind="equipment"}))
    assert(not m.ReserveUpgradeSlots(claims,{guid="Player-R",slot=1,kind="equipment"}))
    assert(m.ReserveUpgradeSlots(claims,{guid="Player-R",slot=11,kind="equipment",uniqueKey="category:Q"}))
    assert(not m.ReserveUpgradeSlots(claims,{guid="Player-R",slot=12,kind="equipment",uniqueKey="category:Q"}))
    assert(m.ReserveUpgradeSlots(claims,{guid="Player-S",slot=12,kind="equipment",uniqueKey="category:Q"}))
    print("Equipment routing passed named mail, frozen comparison, conditional delivery, hand and paired-slot conflicts.")
    prepare(0,"Recipient Kal")
    local receipts={}
    inv={item(733001,7)}
    local stack={id=733001,link=inv[1].hyperlink,count=7,bag=0,slot=1,guid="Material"}
    local recipient={kind="material",guid="Player-R",name="Recipient Kal",slot=stack.id,
        itemID=stack.id,count=7,have=3}
    rows["0:1"]={item=stack,verdict="Send to alt",altMaterial=recipient}
    local stillNeeded=true
    BagSteward.CanMailAltMaterial=function(s,u)
        return stillNeeded and s.count==7 and u.name==recipient.name and u.count==7
    end
    BagSteward.RecordMaterialDelivery=function(u) receipts[#receipts+1]=u end
    local function materials()
        local scan=ns.Bags.Evaluate()
        assert(#scan.mail==1 and scan.mail[1].result.what=="Materials")
        return scan.mail
    end
    assert(m.Start(materials(),nil,ns.Config.Values(),assert(ns.ReadOutgoingDraft())))
    stillNeeded=false
    drain()
    assert(#outgoing==0 and #receipts==0,"changed shortfall blocks staged material mail")
    stillNeeded=true
    prepare(0,"Recipient Kal");inv={item(733001,7)}
    assert(m.Start(materials(),nil,ns.Config.Values(),assert(ns.ReadOutgoingDraft())))
    drain()
    assert(#outgoing==1 and #receipts==0,"materials credited only after successful send")
    complete()
    assert(#receipts==1 and receipts[1].count==7 and receipts[1].itemID==733001)
    ns.Fire("MAIL_SEND_SUCCESS");assert(#receipts==1)
    prepare(0,"Recipient Kal");inv={item(733001,7)}
    rows["0:1"]={item=stack,verdict="Bank",letter="B",split=true,bankUnits=2,extra=5}
    local scan=ns.Bags.Evaluate()
    assert(#scan.mail==0 and ns.SharedItemAdvice(stack.id,stack.link,{bag=0,slot=1,count=7}))
    print("Direct material mail passed exact quantities, stale demand, success-only delivery and split-stack protection.")
end

-- Exercise real account records, draft reader, Send guard, sender and receipts.
-- Only cursor operations, the visible host and the server's answer are faked.
do
    prepare(0)
    BagSteward, AltSteward = nil, nil
    local function loadPart(file)
        assert(loadfile((arg[1] or ".").."/"..file..".lua"))("DaylightOutgoingMail",ns)
    end
    local actor = "Baruisa Kal"
    local requester = actor
    UnitGUID = function() return "Player-"..actor end
    ns.Characters.Current = function() return actor, "Realm", "Alliance" end
    ns.Config.BankAlt = function() return "Barbank Kal" end
    DaylightOutgoingMailDB.characters = {}
    for _, name in ipairs({"Baruisa Kal", "Barbank Kal"}) do
        DaylightOutgoingMailDB.characters[name] = {name=name, realm="Realm", faction="Alliance", guid="Player-"..name}
    end
    local send = DaylightUI.Mail.Send
    page.foot = {Set=function() end}
    page.frame = {}
    page.IsVisible = function() return true end
    local manualSends = 0
    send.Send = function() manualSends = manualSends + 1 end
    send.Render = function() end
    ns.Compose = function() return send, DaylightUI.Mail end
    local cursor
    GetCursorInfo = function() if cursor then return "item",cursor.itemID end end
    C_Container.SplitContainerItem = function(b,s,n)
        assert(b==0 and n < inv[s].stackCount)
        cursor=item(inv[s].itemID,n)
    end
    C_Container.PickupContainerItem = function(b,s) cursor=inv[s] end
    ClickSendMailItemButton = function(index)
        assert(cursor and not attachments[index])
        attachments[index],cursor=cursor,nil
    end
    ClearCursor = function() cursor=nil end
    loadPart("Orders")
    loadPart("SendGuard")
    loadPart("OrderDraft")
    local sendCall=SendMail
    SendMail=function(...)
        sendCall(...)
        secureHooks.SendMail()
    end
    local o = ns.Orders
    local function request(n)
        actor="Baruisa Kal"
        assert(o.Request(2589,n))
        actor="Barbank Kal"
        return o.List()[1].id
    end
    local id=request(12)
    inv={item(2589,20)}
    page.to:SetText("Another Kal")
    assert(not o.Prepare(id) and page.to:GetText()=="Another Kal")
    page.to:SetText("")
    assert(not o.Prepare(id) and page.body:GetText()=="My letter")
    page.body:SetText("")
    page.subject:SetText("")
    send.state.reply=true
    assert(not o.Prepare(id))
    send.state.reply=nil
    page.gold:SetText("1")
    assert(not o.Prepare(id))
    page.gold:SetText("")
    cursor=item(2589,4)
    assert(not o.Prepare(id) and cursor.stackCount==4)
    cursor=nil
    attachments={item(2589,3)}
    assert(not o.Prepare(id) and attachments[1].stackCount==3)
    attachments={}
    assert(o.Prepare(id))
    assert(o.DraftQuantity(id)==12 and attachments[1].stackCount==12 and #outgoing==0)
    assert(not o.Prepare(id) and not m.Start({},nil,nil,ns.ReadOutgoingDraft()))
    assert(o.List()[1].remaining==12 and page.to:GetText()=="Baruisa Kal")
    local function verifyManualClick(expected)
        local recipient, first, second = page.to:GetText(), attachments[1], attachments[2]
        send.Send()
        assert(manualSends==expected and not m.Busy() and not o.DraftActive())
        assert(page.to:GetText()==recipient and attachments[1]==first and attachments[2]==second)
        ns.Fire("MAIL_SEND_SUCCESS");drain()
        assert(o.List()[1].remaining==12)
        attachments={};page.to:SetText("");page.subject:SetText("")
        assert(o.Prepare(id))
    end
    page.to:SetText("Baruisa Kal-Elsewhere")
    verifyManualClick(1)
    attachments[2]=item(1234,3)
    verifyManualClick(2)
    attachments[1]=item(2589,13)
    verifyManualClick(3)
    attachments[1]=item(2589,10)
    send.Send();assert(m.Busy())
    page.to:SetText("Changed Kal")
    drain();assert(not m.Busy() and #outgoing==0)
    page.to:SetText("Baruisa Kal")
    send.Send();attachments[1]=item(2589,9);drain()
    assert(not m.Busy() and #outgoing==0)
    attachments[1]=item(2589,10)
    send.Send();DaylightOutgoingMailDB.characters["Baruisa Kal"].guid="Player-Reused";drain()
    assert(not m.Busy() and #outgoing==0)
    DaylightOutgoingMailDB.characters["Baruisa Kal"].guid="Player-Baruisa Kal"
    send.Send();drain()
    assert(m.WaitingForConfirmation() and #outgoing==1 and outgoing[1].to=="Baruisa Kal")
    ns.Fire("MAIL_FAILED");ns.Fire("MAIL_SEND_SUCCESS")
    assert(o.List()[1].remaining==12 and o.DraftActive())
    send.Send();drain();ns.Fire("SECURE_TRANSFER_CANCEL");ns.Fire("MAIL_SEND_SUCCESS")
    assert(o.List()[1].remaining==12 and not m.WaitingForConfirmation())
    C_Mail={IsCommandPending=function() return false end}
    send.Send();drain();secureHooks.SendMailFrame_EnableSendMailButton();ns.Fire("MAIL_SEND_SUCCESS")
    assert(o.List()[1].remaining==12 and not m.WaitingForConfirmation())
    send.Send();drain();m.Stop("timeout");secureHooks.SendMail();ns.Fire("MAIL_SEND_SUCCESS")
    assert(o.List()[1].remaining==12 and not m.WaitingForConfirmation())
    send.Send();drain();send.Send()
    assert(#outgoing==5 and o.List()[1].remaining==12)
    page.body:SetText("A new letter")
    complete();ns.Fire("MAIL_SEND_SUCCESS")
    assert(not o.DraftActive() and o.List()[1].remaining==2 and page.body:GetText()=="A new letter")
    page.body:SetText("")
    send.kind="native"
    inv={item(2589,1),item(2589,1)}
    assert(o.Prepare(id) and #attachments==2)
    attachments={};ns.Fire("MAIL_SEND_INFO_UPDATE");drain()
    assert(not o.DraftActive() and o.List()[1].remaining==2)
    assert(o.Prepare(id))
    send.Send();drain();m.Stop("timeout")
    assert(m.PendingOrder() and o.List()[1].remaining==2)
    send.Send();assert(#outgoing==6)
    assert(outgoing[6].subject=="Item 2589 (2)")
    local delivery
    ns.On("MAIL_SEND_SUCCESS",function()
        if delivery==nil then delivery=o.IsOrderRecipient(requester) end
    end)
    complete();ns.Fire("MAIL_SEND_SUCCESS")
    assert(#o.List()==0 and not o.DraftActive())
    assert(delivery and not o.IsOrderRecipient(requester),"suppress bank question through the last receipt only")
    assert(#errors==0,table.concat(errors,", "))
    print("Orders passed protected drafts, exact splits, edits, stop, cancellation, failed send, retry, partial and late confirmation.")
end

do
    local function stack(id, name, count)
        return {itemID=id, link="|Hitem:"..id.."|h["..name.."]|h", count=count}
    end
    local a=stack(1,"Boar Intestines",10)
    local b=stack(1,"Boar Intestines",6)
    local c=stack(2,"Linen Cloth",3)
    local mail={to="Bank",stacks={c},attached={a,b}}
    assert(m.Subject({mail},1)=="Boar Intestines (16)")
    mail.attached={a,c,b,stack(3,"Silverleaf",1)}
    assert(m.Subject({mail},1)=="Boar Intestines (16) +2 more")
    mail.attached={c,stack(3,"Silverleaf",1),a,b}
    assert(m.Subject({mail},1)=="Linen Cloth (3), Silverleaf +1 more")
    mail.attached={stack(4,string.rep("界",30),2)}
    local subject=m.Subject({mail,{to="Other"},mail},1)
    assert(#subject<=64 and subject:match("^"..string.rep("界",17).."%.%.%. %(2%) %[1/2%]$"))
    attachments={[2]=item(42,7),[7]=item(42,9)}
    assert(m.AttachmentSubject()=="Item (16)")
    attachments={}
    print("Subjects passed split stacks, actual contents, overflow, per-recipient numbering, UTF-8 and sparse slots.")
end
