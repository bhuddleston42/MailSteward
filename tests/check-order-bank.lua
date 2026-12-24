-- Stock client with just Mail Steward. Real order allocation, simulated bank.
local ns={}
local function module(name) assert(loadfile(arg[1].."/"..name..".lua"))("DaylightOutgoingMail",ns) end
module("Engine/Util")
local function current()return "Current Banker","Realm","Horde" end
ns.Characters={Current=current,Clean=function(n)return n end}
function UnitGUID()return "Player-test" end
local orders={}
local function request(n,id,qty,name)
    orders[n]={id=n,itemID=id,name="Item "..id,bank="Current Banker",bankGUID=UnitGUID(),
        requester=name,requesterGUID=name,realm="Realm",faction="Horde",remaining=qty,kind="shopping"}
end
request(1,2589,4,"First Player")
request(2,2592,3,"First Player")
request(3,2770,11,"First Player")
request(4,2589,51,"Second Player")
DaylightOutgoingMailDB={orders=orders,characters={}}
for _,name in ipairs({"First Player","Second Player"}) do
    table.insert(DaylightOutgoingMailDB.characters,{name=name,guid=name,realm="Realm",faction="Horde"})
end
local bags,held,picks,timers,combat,reject,full
local function stack(itemID,stackCount)
    return {itemID=itemID,stackCount=stackCount,hyperlink="|Hitem:"..itemID.."|h[Stack]|h"}
end
local function reset()
    bags={[0]={stack(2589,55)},[5]={stack(2770,1)},[6]={stack(2592,20),stack(2770,6),stack(2770,4)},[7]={}}
    held,picks,timers,combat,reject,full=nil,0,{},false,false,false
end
reset()
C_Timer={After=function(_,fn)table.insert(timers,fn) end}
local function drain()while #timers>0 do table.remove(timers,1)() end end
function InCombatLockdown()return combat end
function GetCursorInfo()if held then return "item",held.id end end
function ClearCursor()
    local src=bags[held.bag]
    src[held.slot]=stack(held.id,(src[held.slot] and src[held.slot].stackCount or 0)+held.count)
    held=nil
end
C_Item={GetItemInfo=function()return "Item",nil,nil,nil,nil,nil,nil,100 end}
C_Container={}
function C_Container.GetContainerNumSlots(b)return bags[b] and 8 or 0 end
function C_Container.GetContainerNumFreeSlots(b)return full and 0 or 3,b==5 and 1 or 0 end
function C_Container.GetContainerItemInfo(b,s)return bags[b][s] end
function C_Container.SplitContainerItem(b,s,n)
    local src=bags[b][s]
    assert(not held and b==6 and n>0 and n<=src.stackCount)
    picks=picks+1
    held={bag=b,slot=s,id=src.itemID,count=n}
    src.stackCount=src.stackCount-n
    if src.stackCount==0 then bags[b][s]=nil end
end
function C_Container.PickupContainerItem(b,s)
    local dest=bags[b][s]
    if not held then return C_Container.SplitContainerItem(b,s,dest.stackCount) end
    if reject then return end
    assert(b<=5 and (not dest or dest.itemID==held.id))
    bags[b][s]=stack(held.id,(dest and dest.stackCount or 0)+held.count)
    held=nil
end
ns.Bags={LastBag=function()return 5 end,IsBag=function(b)return b>=0 and b<=5 end}
function ns.Bags.Slots()
    local result={}
    for b=0,5 do
        for s,v in pairs(bags[b] or {}) do
            table.insert(result,{bag=b,slot=s,itemID=v.itemID,count=v.stackCount,link=v.hyperlink,inUse=v.isLocked})
        end
    end
    return result
end
function ns.Bags.StillThere(v,how)
    local now=bags[v.bag][v.slot]
    return now and now.itemID==v.itemID and now.stackCount==v.count and not now.isLocked and not (how.bound and now.isBound)
end
module("Orders")
module("OrderBank")
local O=ns.Orders
local function view()
    local rows=O.List()
    O.BankOptions(rows)
    return rows
end
local msg
local function click(r)
    msg=nil
    O.Withdraw(r,function(s)msg=s end)
end
assert(O.IsOrderRecipient("first player") and not O.IsOrderRecipient("Someone Else"))
orders[4].faction="Alliance"
assert(not O.IsOrderRecipient("Second Player"))
orders[4].faction="Horde"
local rows=view()
assert(rows[1].take==0 and rows[4].take==0 and rows[2].take==3 and rows[3].take==10)
assert(picks==0)
click(rows[2])
click(rows[2])
drain()
assert(picks==1 and bags[6][1].stackCount==17 and view()[2].bankLabel=="Covered" and not held)
assert(orders[2].remaining==3)
click(rows[3])
drain()
assert(picks==3 and bags[5][1].stackCount==11 and view()[3].take==0 and orders[3].remaining==11)
reset()
bags[5][1]=nil
assert(view()[3].take==10)
click(view()[3])
O.StopWithdrawal()
drain()
assert(picks==1 and view()[3].take==4)
reset()
local wool=view()[2]
combat=true;click(wool);combat=false
held={id=1234};click(wool);assert(held.id==1234);held=nil
full=true;click(wool);assert(msg:find("room"));full=false
bags[0][2]=stack(2592,3);bags[0][2].isLocked=true;click(wool);bags[0][2]=nil
bags[6][1].isLocked=true;click(wool);bags[6][1].isLocked=nil
bags[6][1].isBound=true;click(wool);bags[6][1].isBound=nil
orders[2].requesterGUID="other";click(wool);orders[2].requesterGUID="First Player"
assert(picks==0)
reject=true;click(wool);assert(not held and bags[6][1].stackCount==20);reject=false
bags[0][2]=stack(2592,2)
full=true;click(wool);drain()
assert(bags[0][2].stackCount==3 and bags[6][1].stackCount==19)
reset()
bags[0][1]=nil
bags[6][4]=stack(2589,60)
assert(view()[4].take==0 and view()[1].take==4)
click(view()[1]);drain();assert(view()[4].take==51)
Enum={BankType={Character=0,Account=2}}
C_Bank={CanViewBank=function(k)assert(k==0);return true end,
    FetchPurchasedBankTabData=function(k)assert(k==0);return {{ID=6}} end}
assert(view()[2].take==3)
C_Bank.CanViewBank=function()return false end
click(wool);drain()
assert(picks==1 and view()[2].take==0)
print("Bank orders passed covered rows, shortages, splits, repeats, multi-stack, cancel, changed stock, locks, space, cursor, identity and character tabs.")
