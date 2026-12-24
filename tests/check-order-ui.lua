local events, focus, menu, controls = {}, nil, nil, {}
local function noop() end
local function node(parent)
    local f={parent=parent,shown=true,hooks={},value=""}
    function f:SetScript(key,fn) self.hooks[key]=fn end
    function f:HookScript(key,fn) self.hooks[key]=fn end
    function f:SetHighlightTexture(path) self.highlight=path end
    function f:EnableMouse(value) self.mouse=value end
    function f:SetShown(value) self.shown=value end
    function f:Hide() self.shown=false end
    function f:Show() self.shown=true end
    function f:IsShown() return self.shown end
    function f:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
    function f:GetName() return self.name end
    function f:SetText(value)
        self.value=value
        if self.hooks.OnTextChanged then self.hooks.OnTextChanged(self,false) end
    end
    function f:GetText() return self.value end
    function f:HasFocus() return focus==self end
    function f:SetFocus() focus=self end
    function f:ClearFocus() focus=nil end
    function f:CreateTexture() return node(self) end
    function f:click()
        assert(self:IsVisible() and not self.disabled,"inaccessible button")
        self.hooks.OnClick(self,"LeftButton",false)
    end
    return setmetatable(f,{__index=function(_,k)
        if k:match("^Set") or k=="ClearAllPoints" or k=="RegisterForDrag" or k=="EnableMouse"
            or k=="Raise" or k=="HighlightText" then return noop end
    end})
end
UIParent, UISpecialFrames, tinsert = node(), {}, table.insert
C_Timer={After=function(_,fn)fn()end}
function CreateFrame(_,name,parent)
    local f=node(parent)
    if name then f.name=name;_G[name]=f end
    return f
end
local function button(parent,label)
    local b=node(parent)
    b.text=node(b)
    b.text:SetText(label)
    b.SetOff=function(off)b.disabled=off end
    if label=="Request reagents" then controls[parent]=b end
    return b
end
function IsShiftKeyDown() return true end
HandleModifiedItemClick=noop
function hooksecurefunc(name,fn)
    local before=_G[name]
    _G[name]=function(...)before(...);fn(...)end
end
local bank, here, rows, placed, cancelled, prepared = "Barbank Kal", false, {}, {}, nil, nil
local ns={
    UI={Text=node,Close=node,Input=node,Button=button,Menu=function(_,keys,labels,_,fn)menu={keys=keys,labels=labels,pick=fn}end},
    Util={Call=function(fn,...)if fn then return fn(...)end end},
    On=function(name,fn)events[name]=fn end,
    Config={BankAlt=function()return bank end,IsBankAltHere=function()return here end},
    Orders={
        List=function()return rows end,
        Request=function(itemID,qty)placed[#placed+1]={id=itemID,qty=qty};return true,"Requested."end,
        Cancel=function(id)cancelled=id;rows={};return true,"Removed."end,
        Prepare=function(id)prepared=id;return true,"Review the attachments."end,
    },
    Print=noop,
}
local owned={[2589]=4,[2320]=1}
C_Item={
    GetItemNameByID=function(id)return id==2589 and "Linen Cloth" or "Coarse Thread" end,
    GetItemCount=function(id,includeBank)assert(not includeBank);return owned[id] end,
}
C_TradeSkillUI={GetRecipeSchematic=function(id)
    assert(id==77)
    return {name="Sample",reagentSlotSchematics={
        {quantityRequired=2,reagents={{itemID=2589}}},
        {quantityRequired=1,reagents={{itemID=2320}}},
        {quantityRequired=2,reagents={{itemID=2589}}},
        {quantityRequired=20,required=false,reagents={{itemID=2589}}},
        {quantityRequired=20,hiddenInCraftingForm=true,reagents={{itemID=2589}}},
        {quantityRequired=2,reagents={{itemID=2589},{itemID=2320}}},
    }}
end}
local native=node(UIParent)
native.SchematicForm={GetRecipeInfo=function()return {recipeID=77}end}
native.CreateMultipleInputBox={GetNumber=function()return 4 end}
ProfessionsFrame={CraftingPage=native}
local refreshShortcut
EventRegistry={RegisterCallback=function(_,event,fn)
    if event=="ProfessionSteward.VisibilityChanged" then refreshShortcut=fn end
end}
MailStewardOrderAPI={}
assert(loadfile(arg[1].."/OrderUI.lua"))("DaylightOutgoingMail",ns)
events.PLAYER_ENTERING_WORLD()
events.TRADE_SKILL_SHOW()
ProfessionStewardPage=node(UIParent)
refreshShortcut()
assert(not controls[native]:IsVisible(),"Native reagent shortcut leaked into Steward")
events.TRADE_SKILL_SHOW()
assert(not controls[native]:IsVisible(),"Refreshing professions revealed the covered shortcut")
ProfessionStewardPage:Hide()
refreshShortcut()
controls[native]:click()
local f=MailStewardOrders
assert(#placed==0 and f.request.text.value=="Request from Barbank Kal")
assert(f.crafts.value=="4" and f.quantity.value=="12","aggregate required materials then subtract owned quantity once")
f.material:click()
assert(#menu.keys==2 and menu.labels[2]=="Coarse Thread · 3 missing")
menu.pick(2)
assert(f.quantity.value=="3")
f.crafts:SetText("7")
assert(f.quantity.value=="6")
owned[2320]=3
f.request:click()
assert(#placed==0 and f.quantity.value=="4","a stale prefill is reviewed again")
f.request:click()
assert(#placed==1 and placed[1].qty==4 and placed[1].id==2320)
f.request:click()
assert(#placed==1,"double click never submits twice")
local daylight=node(UIParent)
DaylightUI={Craft={Window={frame=daylight,Picked=function()return 77 end},Make={amount=1}},
    API={minor=22,On=function(event,fn)events[event]=fn end}}
events.PLAYER_ENTERING_WORLD()
events.CraftShown()
controls[daylight]:click()
f.crafts:SetText("4")
assert(f.quantity.value=="12" and #placed==1)
owned[2589]=5
events.BAG_UPDATE_DELAYED()
assert(f.quantity.value=="11")
ns.Orders.Show()
HandleModifiedItemClick("|Hitem:2589:0|h[Linen Cloth]|h")
assert(f.item.value=="","no unfocused item capture")
f.item:SetFocus()
HandleModifiedItemClick("|Hitem:2589:0|h[Linen Cloth]|h")
assert(f.item.value=="2589" and f.quantity:HasFocus())
f.quantity:SetText("12")
bank="New Bank"
f.request:click()
assert(#placed==1 and f.request.text.value=="Request from New Bank")
f.request:click()
assert(#placed==2 and placed[2].qty==12 and placed[2].id==2589)
rows={{id=91,itemID=2589,name="Linen Cloth",mine=true,remaining=2,quantity=12,bank=bank}}
events.STEWARD_ORDERS_CHANGED()
assert(f.rows[1].info.value:find("2 of 12",1,true))
f.rows[1].action:click()
assert(not cancelled)
f.rows[1].action:click()
assert(cancelled==91 and not f.rows[1]:IsShown())
rows={{id=93,itemID=2320,fulfiller=true,remaining=3,quantity=3,kind="shopping"},
    {id=94,itemID=2589,name="Linen Cloth",mine=true,remaining=2,quantity=12,kind="shopping",bank=bank}}
MailStewardOrderAPI.ShowMyOrders()
assert(f.heading.value=="My orders" and not f.entry:IsShown() and not f.shopping:IsShown())
assert(not f.rows[2]:IsShown() and f.rows[1].info.value:find("2 of 12",1,true))
f.rows[1].action:click()
assert(cancelled==91 and f.rows[1].action.text.value=="Confirm cancellation")
f.rows[1].action:click()
assert(cancelled==94 and f.summary.value=="No open orders")
here=true
rows={{id=92,itemID=2589,name="Linen Cloth",requester="Baruisa Kal",fulfiller=true,remaining=12,quantity=12,carried=4,withdraw=8,staged=0}}
local moves=0
function ns.Orders.BankOptions(list)
    local r=list[1]
    r.take=r.withdraw
    r.bankLabel=r.take>0 and "Withdraw "..r.take or "Covered"
end
function ns.Orders.Withdraw(row,notify)
    assert(row.id==92 and row.take==8)
    moves=moves+1
    notify("Moved.")
end
function ns.Orders.StopWithdrawal() end
events.BANKFRAME_OPENED()
assert(f:IsShown() and not f.entry:IsShown() and f.rows[1].info.value:find("8 short",1,true))
assert(f.rows[1].action.text.value=="Withdraw 8" and f.rows[1].mouse and not prepared and moves==0)
f.rows[1]:click()
assert(moves==1 and f.message.value=="Moved.")
f.rows[1].action:click()
assert(moves==2)
rows[1].carried,rows[1].withdraw=12,0
events.BAG_UPDATE_DELAYED()
assert(f.rows[1].info.value:find("Ready to mail",1,true) and f.rows[1].action.text.value=="Covered")
assert(f.rows[1].action.disabled and not f.rows[1].mouse and moves==2)
events.BANKFRAME_CLOSED()
assert(not f:IsShown())
f.rows[1].hooks.OnClick(f.rows[1])
assert(moves==2)
ns.Orders.Show(true)
assert(f.rows[1].action.text.value=="Fill Baruisa Kal's order" and not prepared)
f.rows[1].action:click()
assert(prepared==92 and not f:IsShown())
rows[1].kind="shopping"
local shopping={{itemID=2589,name="Linen Cloth",quantity=8}}
ns.Orders.ShoppingNeeds=function()return shopping,false end
Auctionator={}
ns.PlayerName=function()return "Buyer" end
local exported
MailStewardOrderAPI={ExportShoppingList=function(name,lines)
    assert(name=="Mail Steward - Buyer" and lines==shopping)
    exported=true
    return true,"Saved Auctionator list."
end}
ns.Orders.Show()
f.shopping:click()
assert(f.heading.value=="Shopping orders" and f.summary.value:find("Bank stock unknown",1,true))
assert(f.rows[1].title.value=="Linen Cloth ×8" and not f.rows[1].action:IsShown() and not exported)
f.export:click()
assert(exported and f.message.value=="Saved Auctionator list.")
shopping={}
events.BAG_UPDATE_DELAYED()
assert(f.summary.value=="No purchases needed" and not f.export:IsShown())
f.shopping:click()
assert(f.heading.value=="Mail orders" and f.rows[1].info.value:find("Shopping",1,true))
print("Order UI passed native and Daylight recipe, request review, cancellation, withdrawal and Fill controls.")
