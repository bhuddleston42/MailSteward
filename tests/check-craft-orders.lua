local root,alt,prof,tests=unpack(arg)
local A={}
if alt then
    assert(loadfile(tests.."/tests/mock.lua"))()
    A=TestAddon
    for _,f in ipairs({"Model","Equipment","Spells","Talents","Progress","Gold","Capture","Counts","View","Core"}) do
        assert(loadfile(alt.."/"..f..".lua"))("AltSteward",A)
    end
end
local recipe={id=3755,name="Linen Bag",link="item:4238",reagents={{ids={2996},quantity=3},{ids={2320},quantity=3}}}
local book={line=197,name="Tailoring",at=99000,items={recipe}}
local me={guid="Player-1-one",name="Examplemage Kal"}
local tailor={guid="Player-1-two",name="Tailor Kal",recipes={[197]=book}}
local current=me
UnitGUID=function()return current.guid end
AltSteward=A
A.db={characters={[me.guid]=me,[tailor.guid]=tailor},options={}}
A.MailRecipients=function()return {current==me and tailor or me}end
A.Inventory=function(c,k) if c==tailor and k=="bank" then return {items={{id=2996,count=1}}} end end
local slots={{itemID=2996,count=7},{itemID=2320,count=3},{itemID=2320,count=8,bound=true}}
local ns={Characters={Clean=function(n)return n end,Current=function()return current.name,"Forever","Alliance" end},
    Fire=function()end,Config={BankAlt=function()end},
    Bags={Slots=function()return slots end,StillThere=function(s)return not s.bound end}}
DaylightOutgoingMailDB={}
C_Item=C_Item or {}
local bind=0
C_Item.GetItemInfo=function(id)return "Item"..id,"item:"..id,1,1,1,nil,nil,nil,nil,nil,nil,1,nil,bind end
GetServerTime=function()return 100000 end
for _,file in ipairs({"Engine/Util","Orders"})do assert(loadfile(root.."/"..file..".lua"))("DaylightOutgoingMail",ns)end
local api,O=MailStewardOrderAPI,ns.Orders
local function review(n)return api.ReviewCraftOrder(tailor.guid,3755,n)end
assert(not review(0) and not review(1000) and not api.ReviewCraftOrder(me.guid,3755,1))
bind=1
assert(not review(1))
bind=0
local r=assert(review(2))
assert(r.estimated and r.lines[1].send==3 and r.lines[2].send==5)
slots[1].count=3
assert(not api.PlaceCraftOrder(r,true) and #O.List()==0)
slots[1].count=7
assert(api.PlaceCraftOrder(r,false))
assert(#O.List()==1 and O.Cancel(O.List()[1].id))
recipe.minYield=2
assert(review(2).crafts==1)
recipe.minYield=1
if alt then
    local V=A.View
    V:Create()
    local row={kind="recipe",title=recipe.name,recipe=recipe,character=tailor,snapshot=book}
    local function click(b)b.scripts.OnClick(b)end
    V:Details(row)
    click(V.craft)
    local p=V.orderPanel
    p.quantity:SetText("2")
    assert(p.review.quantity==2 and not p.send:GetChecked())
    p.send:SetChecked(true);click(p.send)
    V:Details(row)
    assert(p.send:GetChecked() and p.review.lines[2].send==5)
    slots[1].count=4;V:Details(row)
    assert(not p.send:GetChecked() and p.review.lines[2].send==4)
    slots[1].count=7;V:Details(row)
    p.send:SetChecked(true);click(p.send)
    click(p.place)
    assert(p.done,p.status:GetText())
    click(p.back)
    assert(not p:IsShown())
else
    assert(api.PlaceCraftOrder(assert(review(2)),true))
end
local rows=O.List()
assert(#rows==3 and rows[1].mine and rows[2].fulfiller and rows[3].remaining==5)
assert(not review(2))
local second={id=3760,outputItemID=4240,minYield=1,reagents={{ids={2996},quantity=8},{ids={2320,2321},quantity=1}}}
book.items[2]=second
local other=assert(api.ReviewCraftOrder(tailor.guid,3760,1))
assert(other.manual and #other.lines==1 and other.lines[1].send==2,"reserve promised bolts and leave choices manual")
assert(O.ValidRecipient(rows[2]))
assert(O.Confirm(rows[2].id,tailor.name,2320,3)==3 and #O.List()==2)
current=tailor
slots={{itemID=4238,count=1}}
assert(O.ValidRecipient(O.List()[1]))
if prof then
    local S={}
    assert(loadfile(prof.."/AltAdvice.lua"))("ProfessionSteward",S)
    local advice=S.AltCrafts({{itemID=4238,known=true}})
    assert(#advice==1 and advice[1].count==1)
end
assert(O.Confirm(rows[1].id,me.name,4238,2)==2 and #O.List()==0)
current=me
slots={{itemID=2996,count=4}}
assert(api.PlaceCraftOrder(assert(review(1)),true))
assert(#O.List()==2 and O.Cancel(O.List()[1].id) and #O.List()==0)
print("PASS craft orders, reverse supply, reservations, stale and bound items, completion and cancellation")
