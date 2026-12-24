local _, ns = ...
local Orders, Util = {}, ns.Util
ns.Orders = Orders

-- Orders are local account records placed by a requester through an explicit UI action.
local function records()
    return Util.Store(DaylightOutgoingMailDB, "orders")
end

local function identity()
    local guid = Util.Call(UnitGUID, "player")
    local name, realm, faction = ns.Characters.Current()
    if type(guid) == "string" and guid:match("^Player%-") and name and realm and faction then
        return guid, name, realm, faction
    end
end

local function peer(name, realm, faction)
    local wanted = Util.NameKey(name)
    if AltSteward and AltSteward.db and AltSteward.MailRecipients then
        for _, c in ipairs(AltSteward.MailRecipients()) do
            if Util.NameKey(c.name) == wanted then return c.guid, c.name end
        end
        return
    end
    -- Mail Steward can also run by itself. Only use GUIDs witnessed at login.
    local match
    for _, c in pairs(DaylightOutgoingMailDB.characters or {}) do
        if c.realm == realm and c.faction == faction and Util.NameKey(c.name) == wanted and c.guid then
            if match and match.guid ~= c.guid then return end
            match = c
        end
    end
    if match then return match.guid, match.name end
end

function Orders.Changed()
    ns.Fire("STEWARD_ORDERS_CHANGED")
end

local function positive(n)
    return type(n) == "number" and n > 0 and n < math.huge and n == math.floor(n)
end

function Orders.Request(itemID, quantity)
    if not positive(itemID) or not positive(quantity) then return false, "Choose an item and a whole quantity." end
    local itemName = Util.Call(C_Item and C_Item.GetItemInfo or GetItemInfo, itemID)
    if not itemName then return false, "Waiting for item details. Try again in a moment." end
    local guid, name, realm, faction = identity()
    if not guid then return false, "Waiting for your character information." end
    local bank = ns.Config.BankAlt()
    if not bank then return false, "Choose a bank alt in Mail Steward settings first." end
    if Util.NameKey(bank) == Util.NameKey(name) then return false, "This character is the bank alt." end
    local bankGUID, bankName = peer(bank, realm, faction)
    if not bankGUID or bankGUID == guid then
        return false, "Check the bank name and log in to "..bank.." with Mail Steward enabled first."
    end
    local orders = records()
    for _, order in ipairs(orders) do
        if order.requesterGUID == guid and order.itemID == itemID then
            return false, "Already requested from "..order.bank.." ("..order.remaining.." outstanding)."
        end
    end
    local id = (DaylightOutgoingMailDB.lastOrderID or 0) + 1
    DaylightOutgoingMailDB.lastOrderID = id
    orders[#orders+1] = {id=id, itemID=itemID, name=itemName, quantity=quantity, remaining=quantity,
        requesterGUID=guid, requester=name, bankGUID=bankGUID, bank=bankName,
        realm=realm, faction=faction, created=Util.Now()}
    Orders.Changed()
    return true, "Requested "..quantity.." × "..itemName.." from "..bankName.."."
end

local function belongs(order, guid, name, realm, faction)
    return order.bankGUID == guid and order.faction == faction and order.realm == realm
        and Util.NameKey(order.bank) == Util.NameKey(name)
end

-- A requester is a delivery destination, even when the player fills the
-- letter by hand. This is only for the post-send bank suggestion.
function Orders.IsOrderRecipient(recipient)
    local guid, name, realm, faction = identity()
    local key = Util.NameKey(recipient)
    if not guid or not key then return false end
    if Orders.DeliveryRecipient and Util.NameKey(Orders.DeliveryRecipient())==key then return true end
    for _, order in ipairs(records()) do
        if belongs(order, guid, name, realm, faction) and Util.NameKey(order.requester)==key then
            return true
        end
    end
    return false
end

function Orders.Count()
    local guid, name, realm, faction = identity()
    local count = 0
    if guid then
        for _, order in ipairs(records()) do
            if belongs(order, guid, name, realm, faction) then count = count + 1 end
        end
    end
    return count
end

function Orders.Stock(wanted)
    local slots = {}
    for _, slot in ipairs(ns.Bags.Slots()) do
        if wanted[slot.itemID] and not slot.quest and ns.Bags.StillThere(slot, {bound=true}) then
            slots[#slots+1] = slot
        end
    end
    return slots
end

function Orders.List()
    local guid, name, realm, faction = identity()
    local out, wanted = {}, {}
    if not guid then return out end
    for _, order in ipairs(records()) do
        local mine = order.requesterGUID == guid
        local fulfiller = belongs(order, guid, name, realm, faction)
        if mine or fulfiller then
            local row = {mine=mine, fulfiller=fulfiller, carried=0, withdraw=0, staged=0}
            for key, value in pairs(order) do row[key] = value end
            out[#out+1] = row
            if fulfiller then wanted[row.itemID] = true end
        end
    end
    if not next(wanted) then return out end
    local available = {}
    for _, slot in ipairs(Orders.Stock(wanted)) do
        available[slot.itemID] = (available[slot.itemID] or 0) + slot.count
    end
    -- Preserve placement order. A unit in the bags can cover only one request.
    for _, row in ipairs(out) do
        if row.fulfiller then
            local stock = available[row.itemID] or 0
            row.staged = math.min(row.remaining, Orders.DraftQuantity and Orders.DraftQuantity(row.id) or 0)
            row.carried = math.min(stock, row.remaining - row.staged)
            row.withdraw = row.remaining - row.staged - row.carried
            available[row.itemID] = stock - row.carried
        end
    end
    return out
end

-- A completed or canceled craft no longer needs unsent supplies.
local function removeOrder(list,index)
    local order=table.remove(list,index)
    if order.kind=="craft" then
        for i=#list,1,-1 do
            if list[i].craftOrderID==order.id then table.remove(list,i) end
        end
    end
end

function Orders.Cancel(id)
    local guid = identity()
    for i, order in ipairs(records()) do
        if order.id == id and guid and (order.requesterGUID == guid or
            (order.kind=="craftSupply" and order.bankGUID==guid)) then
            removeOrder(records(), i)
            Orders.Changed()
            return true, "Request canceled."
        end
    end
    return false, "Only the requester can cancel an open order."
end

function Orders.ValidRecipient(order)
    local guid, name, realm, faction = identity()
    return guid and belongs(order, guid, name, realm, faction)
        and peer(order.requester, realm, faction) == order.requesterGUID
end

-- The dispatcher's one-shot success callback supplies the actual letter.
function Orders.Confirm(id, recipient, itemID, count)
    if not positive(count) then return 0 end
    local guid, name, realm, faction = identity()
    for i, order in ipairs(records()) do
        if guid and order.id == id and order.itemID == itemID and belongs(order, guid, name, realm, faction)
            and Util.NameKey(recipient) == Util.NameKey(order.requester) then
            local credited = math.min(count, order.remaining)
            order.remaining = order.remaining - credited
            if order.remaining == 0 then removeOrder(records(), i) end
            Orders.Changed()
            return credited
        end
    end
    return 0
end

-- A narrow interface for crafting planners. Return copies; the mailer retains
-- ownership of reservations, draft preparation, and confirmed delivery counts.
local api = {}
MailStewardOrderAPI = api
api.OpenOrders = Orders.List

function api.MaterialStatus()
    local guid, name, realm, faction = identity()
    local result = {reserved={}, outstanding={}, ordersBySupplier={}, requesterGUID=guid}
    if not guid then return result end
    result.bankName = ns.Config.BankAlt()
    if result.bankName then
        if Util.NameKey(result.bankName) == Util.NameKey(name) then
            result.bankGUID = guid
        else
            result.bankGUID = peer(result.bankName, realm, faction)
        end
    end
    for _, order in ipairs(records()) do
        if order.realm == realm and order.faction == faction and order.remaining > 0 then
            -- As seen by this supplier, including when another character is online.
            local rows = result.ordersBySupplier[order.bankGUID] or {}
            result.ordersBySupplier[order.bankGUID] = rows
            rows[#rows+1] = {fulfiller=true, requesterGUID=order.requesterGUID, requester=order.requester,
                itemID=order.itemID, remaining=order.remaining}
            local stock = result.reserved[order.bankGUID] or {}
            result.reserved[order.bankGUID] = stock
            stock[order.itemID] = (stock[order.itemID] or 0) + order.remaining
            if order.requesterGUID == guid then
                local pending = result.outstanding
                pending[order.itemID] = (pending[order.itemID] or 0) + order.remaining
            end
        end
    end
    return result
end

function api.PlaceMaterialOrders(lines, expectedRequester)
    local guid, name, realm, faction = identity()
    if not guid or guid ~= expectedRequester then return false, "Review the order on the requesting character." end
    if type(lines) ~= "table" or #lines == 0 then return false, "No new materials to request." end
    local status = api.MaterialStatus()
    local prepared = {}
    for _, line in ipairs(lines) do
        if type(line) ~= "table" or not positive(line.itemID) or not positive(line.quantity)
            or type(line.recipient) ~= "string" or (line.kind ~= "shopping" and line.kind ~= "stock") then
            return false, "Choose an item, quantity and supplier."
        end
        local supplier, supplierName = peer(line.recipient, realm, faction)
        if not supplier or supplier == guid or supplier ~= line.guid
            or (line.kind == "shopping" and supplier ~= status.bankGUID) then
            return false, "The supplier changed. Review your material orders again."
        end
        if (status.outstanding[line.itemID] or 0) ~= line.expected then
            return false, "An open order changed. Review your material orders again."
        end
        local itemName = Util.Call(C_Item and C_Item.GetItemInfo or GetItemInfo, line.itemID)
        if not itemName then
            Util.Call(C_Item and C_Item.RequestLoadItemDataByID, line.itemID)
            return false, "Waiting for item details. Review again when they load."
        end
        prepared[#prepared+1] = {itemID=line.itemID, name=itemName, quantity=line.quantity,
            remaining=line.quantity, kind=line.kind, requesterGUID=guid, requester=name,
            bankGUID=supplier, bank=supplierName, realm=realm, faction=faction, created=Util.Now()}
    end
    local orders, id = records(), DaylightOutgoingMailDB.lastOrderID or 0
    for _, order in ipairs(prepared) do
        id = id + 1
        order.id = id
        orders[#orders+1] = order
    end
    DaylightOutgoingMailDB.lastOrderID = id
    Orders.Changed()
    return true, ("Placed %d material order%s."):format(#prepared, #prepared == 1 and "" or "s")
end

-- A craft and its optional reverse shipments are reviewed and committed
-- together. The requester remains the only author of the craft order.
local function craftItem(id)
    local name, _, _, _, _, _, _, _, _, _, _, _, _, binding =
        Util.Call(C_Item and C_Item.GetItemInfo or GetItemInfo,id)
    if not name or binding == nil then
        Util.Call(C_Item and C_Item.RequestLoadItemDataByID,id)
        return nil, "Waiting for item details. Try again in a moment."
    end
    if binding ~= 0 and binding ~= 2 and binding ~= 3 then
        return nil, name.." cannot be ordered by mail."
    end
    return name
end

local function findRecipe(guid, spell)
    local a = AltSteward
    if not (a and a.db and a.MailRecipients and a.Inventory) then return end
    for _, crafter in ipairs(a.MailRecipients()) do
        if crafter.guid == guid then
            for _, book in pairs(crafter.recipes or {}) do
                for _, recipe in ipairs(book.items or {}) do
                    if recipe.id == spell then return crafter, recipe end
                end
            end
        end
    end
end

function api.ReviewCraftOrder(crafterGUID, spellID, quantity)
    local guid, name, realm, faction = identity()
    if not guid then return nil,"Waiting for your character information." end
    if not positive(quantity) or quantity > 999 then return nil,"Enter 1–999 items." end
    local crafter, recipe = findRecipe(crafterGUID,spellID)
    if not crafter or crafterGUID == guid then return nil,"Choose a mail-eligible alt who knows this recipe." end
    local id = recipe.outputItemID or tonumber((recipe.link or ""):match("item:(%d+)"))
    if not positive(id) then return nil,"Open this profession on the crafter to record the finished item." end
    local output, why = craftItem(id)
    if not output then return nil,why end
    local status = api.MaterialStatus()
    if status.outstanding[id] then return nil,"You already have an open order for "..output.."." end
    local result = {crafterGUID=crafterGUID,crafter=crafter.name,requesterGUID=guid,requester=name,
        realm=realm,faction=faction,spellID=spellID,itemID=id,name=output,quantity=quantity,
        lines={},sendCount=0}
    local available, incoming, mine = {}, {}, {}
    for _,location in ipairs({"bags","bank"}) do
        local snapshot = AltSteward.Inventory(crafter,location)
        for _,item in ipairs(snapshot and snapshot.items or {}) do
            if item.id and positive(item.count) and not item.bound and not item.isBound then
                available[item.id]=(available[item.id] or 0)+item.count
            end
        end
    end
    for _,order in ipairs(records()) do
        if order.requesterGUID==crafterGUID and order.realm==realm and order.faction==faction then
            incoming[order.itemID]=(incoming[order.itemID] or 0)+order.remaining
        end
    end
    local function free(item)
        local reserved = status.reserved[crafterGUID]
        return math.max(0,(available[item] or 0)-(reserved and reserved[item] or 0))
    end
    local yield = positive(recipe.minYield) and recipe.minYield or 1
    result.estimated = not positive(recipe.minYield)
    result.crafts = math.ceil(math.max(0,quantity-free(id))/yield)
    if result.crafts == 0 then return result end
    local amounts = {}
    for _,slot in ipairs(recipe.reagents or {}) do
        if not slot.ids or #slot.ids~=1 or not positive(slot.ids[1]) or not positive(slot.quantity) then
            result.manual=true
        else
            local item=slot.ids[1]
            amounts[item]=(amounts[item] or 0)+slot.quantity*result.crafts
        end
    end
    if not next(amounts) then result.manual=true end
    for _,stack in ipairs(Orders.Stock(amounts)) do
        mine[stack.itemID]=(mine[stack.itemID] or 0)+stack.count
    end
    local reserved = status.reserved[guid] or {}
    for item,need in pairs(amounts) do
        local have=free(item)+(incoming[item] or 0)
        local canSend=math.min(math.max(0,need-have),math.max(0,(mine[item] or 0)-(reserved[item] or 0)))
        local title=Util.Call(C_Item and C_Item.GetItemInfo or GetItemInfo,item)
        if canSend > 0 then
            local valid,problem=craftItem(item)
            if not valid and not title then return nil,problem end
            if not valid or id==item then canSend=0 end
        end
        result.lines[#result.lines+1]={itemID=item,name=title or ("Item #"..item),need=need,have=have,send=canSend}
        if canSend>0 then result.sendCount=result.sendCount+1 end
    end
    table.sort(result.lines,function(a,b) return a.itemID<b.itemID end)
    return result
end

function api.PlaceCraftOrder(review, send)
    if type(review)~="table" or type(review.lines)~="table" then return false,"Review the order first." end
    local now,why=api.ReviewCraftOrder(review.crafterGUID,review.spellID,review.quantity)
    if not now then return false,why end
    local changed="The recipe or supplies changed. Review the order again."
    for _,key in ipairs({"requesterGUID","requester","realm","faction","crafter","itemID","crafts","estimated","manual"}) do
        if now[key]~=review[key] then return false,changed end
    end
    if #now.lines~=#review.lines then return false,changed end
    for i,line in ipairs(now.lines) do
        local old=review.lines[i]
        if not old or old.itemID~=line.itemID or old.need~=line.need or old.have~=line.have or old.send~=line.send then
            return false,changed
        end
    end
    local orders=records()
    local id=(DaylightOutgoingMailDB.lastOrderID or 0)+1
    local parent=id
    local created=Util.Now()
    orders[#orders+1]={id=id,kind="craft",spellID=now.spellID,itemID=now.itemID,name=now.name,
        quantity=now.quantity,remaining=now.quantity,requesterGUID=now.requesterGUID,requester=now.requester,
        bankGUID=now.crafterGUID,bank=now.crafter,realm=now.realm,faction=now.faction,created=created}
    if send==true then
        for _,line in ipairs(now.lines) do
            if line.send>0 then
                id=id+1
                orders[#orders+1]={id=id,kind="craftSupply",craftOrderID=parent,itemID=line.itemID,name=line.name,
                    quantity=line.send,remaining=line.send,requesterGUID=now.crafterGUID,requester=now.crafter,
                    bankGUID=now.requesterGUID,bank=now.requester,realm=now.realm,faction=now.faction,created=created}
            end
        end
    end
    DaylightOutgoingMailDB.lastOrderID=id
    Orders.Changed()
    return true,("Ordered %d × %s from %s."):format(now.quantity,now.name,now.crafter)
end

function Orders.ShoppingNeeds()
    local stock, known, guid = {}, false, identity()
    if AltSteward and AltSteward.db and AltSteward.Characters and AltSteward.Inventory then
        for _, character in ipairs(AltSteward.Characters()) do
            if character.guid == guid then
                local bank = AltSteward.Inventory(character, "bank")
                if bank and bank.at and type(bank.items) == "table" then
                    known = true
                    for _, slot in ipairs(bank.items) do
                        if slot.id and slot.count then stock[slot.id] = (stock[slot.id] or 0) + slot.count end
                    end
                end
                break
            end
        end
    end
    local lines, byID = {}, {}
    for _, row in ipairs(Orders.List()) do
        if row.fulfiller then
            local available = stock[row.itemID] or 0
            local take = math.min(available, row.withdraw)
            stock[row.itemID] = available - take
            local missing = row.withdraw - take
            if row.kind == "shopping" and missing > 0 then
                local line = byID[row.itemID]
                if not line then
                    line = {itemID=row.itemID, name=row.name, quantity=0}
                    lines[#lines+1], byID[row.itemID] = line, line
                end
                line.quantity = line.quantity + missing
            end
        end
    end
    return lines, known
end

function api.ExportShoppingList(listName, rows)
    local auction = Auctionator and Auctionator.API and Auctionator.API.v1
    if not auction or not auction.CreateShoppingList or not auction.ConvertToSearchString then
        return false, "Enable Auctionator to save a shopping list."
    end
    if type(rows) ~= "table" or #rows == 0 then return false, "Nothing to add to a shopping list." end
    local terms = {}
    for _, row in ipairs(rows) do
        local itemName = Util.Call(C_Item and C_Item.GetItemInfo or GetItemInfo, row.itemID)
        if not itemName or not positive(row.quantity) then
            Util.Call(C_Item and C_Item.RequestLoadItemDataByID, row.itemID)
            return false, "Waiting for item details. Try again in a moment."
        end
        local term = Util.Call(auction.ConvertToSearchString, "Mail Steward",
            {searchString=itemName, isExact=true, quantity=row.quantity})
        if not term then return false, "Auctionator could not prepare a search for "..itemName.."." end
        terms[#terms+1] = term
    end
    local ok = pcall(auction.CreateShoppingList, "Mail Steward", listName, terms)
    return ok, ok and ("Saved Auctionator list: "..listName) or "Auctionator could not save the shopping list."
end
