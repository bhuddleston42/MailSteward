local ns = {}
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
local function take(i,allow)
  local r=inv[i]
  return {itemID=r.itemID,link=r.hyperlink,slots={{bag=0,slot=i,count=r.stackCount}}, result={action="mail",postage=30},stacks=1,count=r.stackCount,allowItemTreeKeep=allow}
end
local function start(allow) return m.Start({take(3,allow)},"Banker",ns.Config.Values()) end
flags[303]=true
assert(start()); drain(); assert(sent==0 and not m.Busy())
assert(start(true)); assert(#attachments==1); drain(); assert(sent==1 and m.Busy())
attachments={}; ns.Fire("MAIL_SEND_SUCCESS"); drain()
assert(not m.Busy() and m.Receipt().sent==1)
flags[303]=nil
assert(start()); attachments[1] = inv[1]; drain()
assert(sent==1 and not m.Busy() and attachments[1].itemID==301)
attachments={}
assert(start()); flags[303]=true; drain()
assert(sent==1 and not m.Busy() and #attachments==0)
flags[303]=nil
assert(start()); flags.loading=true; drain()
assert(sent==1 and not m.Busy() and #attachments==0)
flags.loading=false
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
sharedMode="Bank";shared=ns.Bags.Evaluate()
assert(#shared.mail==13 and shared.mail[1].result.route=="bank")
sharedMode="Keep";shared=ns.Bags.Evaluate()
local first=shared.mail[1]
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

-- A selected stack may become protected; never discard the player's draft on stop.
prepare(1)
draft=assert(ns.ReadOutgoingDraft());assert(m.Start({take(1)},"Banker Kal",ns.Config.Values(),draft))
flags[901]=true;drain()
assert(#outgoing==0 and not m.Busy() and #attachments==2 and page.subject:GetText()=="Linen Cloth")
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
