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

function Orders.Cancel(id)
    local guid = identity()
    for i, order in ipairs(records()) do
        if order.id == id and guid and order.requesterGUID == guid then
            table.remove(records(), i)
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
            if order.remaining == 0 then table.remove(records(), i) end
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
