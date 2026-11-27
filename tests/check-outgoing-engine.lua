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
print("Outgoing engine: load, first login migration, detached legacy data, scan, routes, keep/locks, sender, slot replacement, live protection and draft guards passed.")
