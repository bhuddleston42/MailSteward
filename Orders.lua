local _, ns = ...
local Orders, Util = {}, ns.Util
ns.Orders = Orders

-- Orders are local account records. Only the request form writes a new one.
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
