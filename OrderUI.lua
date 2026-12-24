local _, ns = ...
local Orders, UI, call = ns.Orders, ns.UI, ns.Util.Call
local panel, mode, recipe, page, confirmID
local refresh
local auctionLink, atBank
local PAGE = 5

local function nameOf(id)
    return call(C_Item and C_Item.GetItemNameByID, id) or call(C_Item and C_Item.GetItemInfo or GetItemInfo, id)
        or ("Item " .. id)
end

local function itemID(value)
    return tonumber(value:match("|Hitem:(%d+)") or value:match("^item:(%d+)") or value:match("^%s*(%d+)%s*$"))
end

local function whole(text)
    local n = tonumber(text:match("^%d+$"))
    if n and n > 0 then return n end
end

-- A recipe can consume the same item in several slots. Count the bags only
-- once. A slot with several possible inputs needs a choice from the crafter.
local function materials(id)
    local schematic = call(C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic, id, false)
    if not schematic then return end
    local list, byID = {}, {}
    for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
        local choices = slot.reagents or {}
        local reagent = choices[1]
        if slot.required ~= false and not slot.hiddenInCraftingForm and reagent and reagent.itemID
            and not choices[2] and slot.quantityRequired and slot.quantityRequired > 0 then
            local item = byID[reagent.itemID]
            if not item then
                item = {id=reagent.itemID, need=0}
                byID[item.id] = item
                list[#list+1] = item
            end
            item.need = item.need + slot.quantityRequired
        end
    end
    return {name=schematic.name or ("Recipe " .. id), items=list}
end

local function missing(item, crafts)
    local have = call(C_Item and C_Item.GetItemCount or GetItemCount, item.id, false, false)
    if type(have) == "number" and crafts then
        return math.max(0, item.need * crafts - have), have
    end
end

local function selectMaterial(index)
    local item = recipe.items[index]
    recipe.index = index
    local count, have = missing(item, whole(panel.crafts:GetText()))
    recipe.count = count
    panel.material.text:SetText(nameOf(item.id) .. "  ▼")
    panel.quantity:SetText(count and tostring(count) or "")
    panel.hint:SetText(count and ("%d per craft · %d in bags · %d missing"):format(item.need, have, count)
        or "Enter a craft count and wait for inventory data.")
end

local function chooseMaterial()
    local keys, labels = {}, {}
    local crafts = whole(panel.crafts:GetText())
    for i, item in ipairs(recipe.items) do
        local count = missing(item, crafts)
        keys[i] = i
        labels[i] = nameOf(item.id) .. (count and (" · " .. count .. " missing") or "")
    end
    local selected = recipe
    UI.Menu(panel.material, keys, labels, recipe.index, function(i)
        if selected ~= recipe or not panel:IsShown() then return end
        selectMaterial(i)
        panel.message:SetText("")
    end, 270)
end

local function request()
    local id = recipe and recipe.items[recipe.index].id or itemID(panel.item:GetText())
    local quantity = whole(panel.quantity:GetText())
    if not id or id < 1 then return panel.message:SetText("Shift-click an item or enter its item ID.") end
    if recipe then
        local count = missing(recipe.items[recipe.index], whole(panel.crafts:GetText()))
        if count ~= recipe.count or not count or count == 0 then
            selectMaterial(recipe.index)
            return panel.message:SetText("Check the current shortfall before requesting materials.")
        end
    end
    if not quantity then return panel.message:SetText("Enter a positive whole quantity.") end
    if panel.bank ~= ns.Config.BankAlt() then
        refresh()
        return panel.message:SetText("The bank alt changed. Review the recipient before requesting.")
    end
    local success, message = Orders.Request(id, quantity)
    if success then
        panel.item:SetText("")
        panel.quantity:SetText("")
        page = 1
        refresh()
    end
    panel.message:SetText(message or "")
end

local function placed(row)
    return row.mine or (row.kind=="craftSupply" and row.fulfiller)
end

local function act(button)
    local row = button.order
    if not row then return end
    if placed(row) and (mode == "manage" or mode == "mine") then
        if confirmID ~= row.id then
            confirmID = row.id
            refresh()
            panel.message:SetText(row.kind=="craft" and "Cancel this order and its unsent material requests?" or "Click Confirm cancellation to remove this request.")
            return
        end
        confirmID = nil
        local _, message = Orders.Cancel(row.id)
        refresh()
        panel.message:SetText(message or "")
    elseif mode == "bank" and atBank and panel:IsShown() and row.fulfiller and row.take>0 then
        panel.message:SetText("")
        Orders.Withdraw(row, function(message)
            refresh()
            panel.message:SetText(message)
        end)
        refresh()
    elseif row.fulfiller and mode == "mail" then
        local ok, message = Orders.Prepare(row.id)
        if ok then
            panel:Hide()
            if message then ns.Print(message) end
        else
            panel.message:SetText(message or "")
        end
    end
end

refresh = function()
    if not panel or not panel:IsShown() then return end
    local rows, shopping, bankKnown, hasShopping = {}, mode == "shopping", false, false
    for _, row in ipairs(Orders.List()) do
        if row.fulfiller and row.kind == "shopping" then hasShopping = true end
        if mode == "mine" then
            if placed(row) then rows[#rows+1] = row end
        elseif row.fulfiller or (mode == "manage" and row.mine) then
            rows[#rows+1] = row
        end
    end
    if mode == "bank" and atBank then Orders.BankOptions(rows) end
    if shopping then rows, bankKnown = Orders.ShoppingNeeds() end
    local bank = ns.Config.BankAlt()
    panel.bank = bank
    local entry = mode == "manage" and not ns.Config.IsBankAltHere()
    panel.entry:SetShown(entry)
    panel.request.text:SetText(bank and ("Request from " .. bank) or "Choose bank alt")
    panel.heading:SetText(mode == "mine" and "My orders" or shopping and "Shopping orders"
        or mode == "bank" and "Bank withdrawals" or mode == "mail" and "Fill orders" or "Mail orders")
    panel.shopping:SetShown(mode ~= "mine" and (hasShopping or shopping))
    panel.shopping.text:SetText(shopping and "All orders" or "AH shopping list")
    panel.export:SetShown(shopping and #rows > 0 and Auctionator ~= nil)
    panel.list:ClearAllPoints()
    panel.list:SetPoint("TOPLEFT", 16, entry and -175 or -84)
    local pages = math.max(1, math.ceil(#rows/PAGE))
    page = math.max(1, math.min(page, pages))
    panel.previous.SetOff(page == 1)
    panel.next.SetOff(page == pages)
    panel.position:SetText(("Page %d of %d"):format(page, pages))
    panel.previous:SetShown(pages > 1)
    panel.next:SetShown(pages > 1)
    panel.position:SetShown(pages > 1)
    panel.summary:SetText(shopping and (#rows == 0 and "No purchases needed"
        or bankKnown and "To buy after bags and last recorded bank stock" or "Up to these quantities · Bank stock unknown") or #rows == 0 and "No open orders" or
        mode == "mail" and "Review the attachments, then click Send in the mail window."
        or ("Open orders (%d)"):format(#rows))
    local shown = math.min(PAGE, #rows - (page-1)*PAGE)
    panel:SetHeight((entry and 224 or 133) + shown*48 + (pages > 1 and 32 or 0))
    for i, line in ipairs(panel.rows) do
        local row = rows[(page-1)*PAGE+i]
        line:SetShown(row ~= nil)
        line.action.order = row
        if row then
            line.icon:SetTexture(call(C_Item and C_Item.GetItemIconByID, row.itemID) or 134400)
            line.title:SetText((row.name or nameOf(row.itemID)) .. " ×" .. (shopping and row.quantity or row.remaining))
            local action
            if shopping then
                line.info:SetText("Requested for delivery by mail")
            elseif mode == "bank" then
                local ready = row.carried+row.staged
                local status = row.withdraw==0 and "Ready to mail" or ("%d in bags · %d short"):format(ready,row.withdraw)
                line.info:SetText(row.requester.." · "..status)
                action = row.bankLabel
            elseif placed(row) and mode ~= "mail" then
                local source = row.kind=="shopping" and "Shop via " or row.kind=="craft" and "Craft by " or "From "
                if row.fulfiller then
                    line.info:SetText(("Send to %s · %d in bags"):format(row.requester,row.carried))
                else
                    line.info:SetText(("%s%s · %d of %d left"):format(source,row.bank,row.remaining,row.quantity))
                end
                action = confirmID == row.id and "Confirm cancellation" or "Cancel request"
            else
                local progress = row.staged > 0 and ("%d attached · %d in bags"):format(row.staged, row.carried)
                    or (row.withdraw==0 and ("%d in bags · Ready"):format(row.carried)
                        or ("%d in bags · Withdraw %d"):format(row.carried, row.withdraw))
                if row.kind=="craft" and row.withdraw>0 then
                    progress = ("Craft %d · %d ready"):format(row.withdraw,row.carried+row.staged)
                end
                line.info:SetText(row.requester .. (row.kind == "shopping" and " · Shopping · " or " · ") .. progress)
                if mode == "mail" then action = "Fill " .. row.requester .. "'s order" end
            end
            line.action:SetShown(action ~= nil)
            line.action.text:SetText(action or "")
            line.action.SetOff(mode == "mail" and row.carried == 0 or mode == "bank" and row.take == 0)
            line:EnableMouse(mode == "bank" and row.take > 0)
        end
    end
end

local function label(parent, size, x, y, width)
    local text = UI.Text(parent, size, "LEFT")
    text:SetPoint("TOPLEFT", x, -y)
    text:SetWidth(width)
    text:SetWordWrap(false)
    return text
end

local function button(parent, text, width, click)
    local b = UI.Button(parent, text, 25)
    b:SetWidth(width)
    b.text:SetWidth(width-10)
    b.text:SetWordWrap(false)
    b:SetScript("OnClick", click)
    return b
end

local function box(parent, hint, x, width, digits)
    local edit = UI.Input(parent, {hint=hint, height=25, maxLetters=digits or 300})
    edit:SetPoint("TOPLEFT", x, -24)
    edit:SetWidth(width)
    if digits then edit:SetNumeric(true) end
    edit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    return edit
end

local function insertLink(link)
    if not panel.item:IsVisible() or not panel.item:HasFocus() or type(link) ~= "string" then return end
    local id = itemID(link)
    if id then
        panel.item:SetText(tostring(id))
        panel.quantity:SetFocus()
        panel.quantity:HighlightText()
    end
end

local function turn(delta)
    confirmID = nil
    page = page + delta
    panel.message:SetText("")
    refresh()
end

local function build()
    local f = CreateFrame("Frame", "MailStewardOrders", UIParent, "BackdropTemplate")
    panel = f
    f:HookScript("OnHide",function() if mode=="bank" then Orders.StopWithdrawal() end end)
    f:Hide()
    f:SetWidth(592)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    f:SetBackdropColor(.065,.07,.085,.98)
    f:SetBackdropBorderColor(.31,.36,.42,1)
    f.heading = label(f, "title", 16, 12, 522)
    UI.Close(f, function() f:Hide() end):SetPoint("TOPRIGHT",-8,-8)
    f.shopping = button(f, "AH shopping list", 137, function()
        if mode == "shopping" then Orders.Show() else Orders.ShowShopping() end
    end)
    f.shopping:SetPoint("TOPRIGHT",-36,-9)
    f.export = button(f, "Save to Auctionator", 143, function()
        local rows = Orders.ShoppingNeeds()
        local ok, message = MailStewardOrderAPI.ExportShoppingList("Mail Steward - "..ns.PlayerName(), rows)
        f.message:SetText(message)
    end)
    f.export:SetPoint("TOPRIGHT",f.shopping,"TOPLEFT",-5,0)
    tinsert(UISpecialFrames, f:GetName())
    local entry = CreateFrame("Frame", nil, f)
    f.entry = entry
    entry:SetPoint("TOPLEFT", 16, -47)
    entry:SetSize(560, 90)
    f.recipeName = label(entry, "small", 0, 1, 277)
    f.item = box(entry, "Shift-click an item or enter an item ID", 0, 277)
    f.item:HookScript("OnTextChanged", function(self)
        if recipe then return end
        local id = itemID(self:GetText())
        f.hint:SetText(id and nameOf(id) or "")
    end)
    f.craftLabel = label(entry, "small", 0, 1, 63)
    f.craftLabel:SetText("Crafts")
    f.crafts = box(entry, "1", 0, 59, 4)
    f.crafts:HookScript("OnTextChanged", function()
        if recipe and recipe.index then selectMaterial(recipe.index) end
    end)
    f.material = button(entry, "", 212, chooseMaterial)
    f.material:SetPoint("TOPLEFT",65,-24)
    label(entry,"small",284,1,68):SetText("Quantity")
    f.quantity = box(entry, "Qty", 284, 68, 6)
    f.request = button(entry, "", 201, function()
        if not ns.Config.BankAlt() then f:Hide(); ns.SettingsUI.Show() else request() end
    end)
    f.request:SetPoint("TOPLEFT",359,-24)
    f.hint = label(entry,"small",0,57,560)
    f.list = CreateFrame("Frame",nil,f)
    f.list:SetSize(560,1)
    f.summary = UI.Text(f.list,"body","LEFT")
    f.summary:SetPoint("BOTTOMLEFT",f.list,"TOPLEFT",0,7)
    f.rows = {}
    for i=1,PAGE do
        local line = CreateFrame("Button",nil,f.list)
        line:SetScript("OnClick",function(self)
            if mode=="bank" then act(self.action) end
        end)
        line:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        line:SetPoint("TOPLEFT",0,-(i-1)*48)
        line:SetSize(560,48)
        line.icon = line:CreateTexture(nil,"ARTWORK")
        line.icon:SetPoint("TOPLEFT",0,-5)
        line.icon:SetSize(34,34)
        line.title = label(line,"body",42,3,310)
        line.info = label(line,"small",42,23,310)
        line.action = button(line,"",201,act)
        line.action:SetPoint("TOPRIGHT",0,-8)
        f.rows[i] = line
    end
    f.previous = button(f,"Previous",86,function() turn(-1) end)
    f.previous:SetPoint("BOTTOMLEFT",16,45)
    f.next = button(f,"Next",86,function() turn(1) end)
    f.next:SetPoint("BOTTOMRIGHT",-16,45)
    f.position = UI.Text(f,"small","CENTER")
    f.position:SetPoint("BOTTOM",0,51)
    f.message = UI.Text(f,"small","LEFT")
    f.message:SetPoint("BOTTOMLEFT",16,10)
    f.message:SetWidth(560)
    f.message:SetWordWrap(true)
    if HandleModifiedItemClick then
        hooksecurefunc("HandleModifiedItemClick", function(link)
            if IsShiftKeyDown() then insertLink(link) end
        end)
    end
    if ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil,"InsertLink",insertLink) end
    if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink",insertLink) end
end

local function open(kind, selected, crafts)
    if not panel then build() end
    if mode=="bank" then Orders.StopWithdrawal() end
    mode, recipe, page, confirmID = kind, selected, 1, nil
    panel:ClearAllPoints()
    panel:SetPoint("CENTER", UIParent, "CENTER", kind == "bank" and 235 or 0, 0)
    panel.message:SetText("")
    panel.item:SetShown(not recipe)
    panel.craftLabel:SetShown(recipe ~= nil)
    panel.crafts:SetShown(recipe ~= nil)
    panel.material:SetShown(recipe ~= nil)
    panel.item:SetText("")
    panel.quantity:SetText("1")
    if recipe then
        panel.crafts:SetText(tostring(crafts))
        panel.recipeName:ClearAllPoints()
        panel.recipeName:SetPoint("TOPLEFT",65,-1)
        panel.recipeName:SetWidth(212)
        panel.recipeName:SetText(recipe.name)
        local first = 1
        for i, item in ipairs(recipe.items) do
            if (missing(item, crafts) or 0) > 0 then first = i; break end
        end
        selectMaterial(first)
    else
        panel.recipeName:ClearAllPoints()
        panel.recipeName:SetPoint("TOPLEFT",0,-1)
        panel.recipeName:SetText("Item")
        panel.hint:SetText("")
    end
    panel:Show()
    refresh()
    panel:Raise()
end

function Orders.Show(mailbox) open(mailbox and "mail" or atBank and "bank" or "manage") end
function Orders.ShowShopping() open("shopping") end

function MailStewardOrderAPI.ShowMyOrders()
    open("mine")
end

function MailStewardOrderAPI.OnOrdersChanged(callback)
    ns.On("STEWARD_ORDERS_CHANGED",callback)
end

local function profession(parent, daylight)
    if not parent then return end
    local shortcut = button(parent, "Request reagents", 152, function()
        local id, count
        if daylight then
            local craft = DaylightUI.Craft
            id = call(craft.Window.Picked)
            count = craft.Make and craft.Make.amount
        else
            local form, input = parent.SchematicForm, parent.CreateMultipleInputBox
            local info = form and call(form.GetRecipeInfo, form)
            id = info and info.recipeID
            count = input and call(input.GetNumber, input)
        end
        if not id then return ns.Print("Select a recipe first.") end
        local selected = materials(id)
        if not selected or #selected.items == 0 then return ns.Print("No fixed required reagents for this recipe.") end
        open("manage", selected, math.max(1, tonumber(count) or 1))
    end)
    shortcut:SetPoint("TOPRIGHT",parent,"BOTTOMRIGHT",0,-4)
    shortcut:SetClampedToScreen(true)
    return shortcut
end

local shortcuts, hooked = {}, false
local function attach()
    local craft = DaylightUI and DaylightUI.Craft
    local custom = craft and craft.Window and craft.Window.frame
    local native = ProfessionsFrame and ProfessionsFrame.CraftingPage
    if custom and not shortcuts[custom] then shortcuts[custom] = profession(custom,true) end
    if native and not shortcuts[native] then shortcuts[native] = profession(native,false) end
    local show = ns.Config.BankAlt() ~= nil and not ns.Config.IsBankAltHere()
        and not (ProfessionStewardPage and ProfessionStewardPage:IsVisible())
    for _, shortcut in pairs(shortcuts) do
        shortcut:SetShown(show)
    end
end

if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("ProfessionSteward.VisibilityChanged",attach,Orders)
end

ns.On("PLAYER_ENTERING_WORLD",function()
    local api = DaylightUI and DaylightUI.API
    if not hooked and api and api.On and (api.minor or 0) >= 2 then
        api.On("CraftShown",attach,"Mail Steward")
        hooked = true
    end
    attach()
end)
ns.On("TRADE_SKILL_SHOW",function() C_Timer.After(0,attach) end)
ns.On("BANKFRAME_OPENED",function()
    atBank = true
    for _, row in ipairs(Orders.List()) do
        if row.fulfiller then open("bank");return end
    end
end)
ns.On("BANKFRAME_CLOSED",function()
    atBank = false
    Orders.StopWithdrawal()
    if mode == "bank" then panel:Hide() end
end)
ns.On("PLAYERBANKSLOTS_CHANGED",function() if atBank and mode=="bank" then refresh() end end)
ns.On("AUCTION_HOUSE_SHOW",function()
    for _, row in ipairs(Orders.List()) do
        if row.fulfiller and row.kind == "shopping" then
            if not auctionLink then
                auctionLink = button(UIParent, "Shopping orders", 145, Orders.ShowShopping)
                auctionLink:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -25, -85)
                auctionLink:SetFrameStrata("DIALOG")
            end
            auctionLink:Show()
            return
        end
    end
end)
ns.On("AUCTION_HOUSE_CLOSED",function()
    if auctionLink then auctionLink:Hide() end
    if mode == "shopping" then panel:Hide() end
end)
ns.On("MAIL_CLOSED",function() if mode == "mail" then panel:Hide() end end)
ns.On("STEWARD_ORDERS_CHANGED",refresh)
ns.On("BAG_UPDATE_DELAYED",function()
    if not panel or not panel:IsShown() then return end
    if recipe and missing(recipe.items[recipe.index],whole(panel.crafts:GetText())) ~= recipe.count then
        selectMaterial(recipe.index)
    end
    refresh()
end)
