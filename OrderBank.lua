-- Only a click in the open personal bank can start a withdrawal. Nothing here
-- attaches mail or credits an order. Bags are allocated by Orders.List as usual.
local _, ns = ...
local Orders, call = ns.Orders, ns.Util.Call
local pending

local function bankBags()
    local kind = Enum and Enum.BankType and Enum.BankType.Character
    if kind and C_Bank and C_Bank.FetchPurchasedBankTabData then
        if C_Bank.CanViewBank and not call(C_Bank.CanViewBank, kind) then return {} end
        local ids = {}
        for _, tab in ipairs(call(C_Bank.FetchPurchasedBankTabData, kind) or {}) do
            if tab.ID and not ns.Bags.IsBag(tab.ID) then ids[#ids+1] = tab.ID end
        end
        return ids
    end
    local ids = {BANK_CONTAINER or -1}
    for n=1,NUM_BANKBAGSLOTS or 7 do ids[#ids+1] = ns.Bags.LastBag()+n end
    return ids
end

local function stock(wanted)
    local result = {}
    for _, bag in ipairs(bankBags()) do
        for slot=1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and wanted[info.itemID] and info.hyperlink and info.stackCount then
                local entry = result[info.itemID] or {count=0}
                result[info.itemID] = entry
                local source = {bag=bag, slot=slot, itemID=info.itemID, count=info.stackCount, link=info.hyperlink}
                local quest = call(C_Container.GetContainerItemQuestInfo, bag, slot)
                if not (quest and quest.isQuestItem) and ns.Bags.StillThere(source,{bound=true}) then
                    entry.count = entry.count + source.count
                    if not entry.source or source.count > entry.source.count then entry.source = source end
                end
            end
        end
    end
    return result
end

function Orders.BankOptions(rows)
    local wanted, earlier = {}, {}
    for _, row in ipairs(rows) do
        if row.fulfiller and row.withdraw>0 then wanted[row.itemID] = true end
    end
    local items = next(wanted) and stock(wanted) or {}
    for _, row in ipairs(rows) do
        if row.fulfiller then
            local item = items[row.itemID]
            row.take = 0
            if pending then
                row.bankLabel = pending.id == row.id and "Withdrawing..." or "Please wait"
            elseif row.withdraw == 0 then
                row.bankLabel = "Covered"
            elseif not item then
                row.bankLabel = row.kind=="craft" and "Craft "..row.withdraw or "Not in bank"
            elseif not item.source then
                row.bankLabel = "Unavailable"
            elseif earlier[row.itemID] then
                row.bankLabel = "Earlier order first"
            else
                row.take = math.min(item.count,row.withdraw)
                row.bankLabel = "Withdraw "..row.take
                earlier[row.itemID] = true
            end
        end
    end
    return items
end

-- Prefer a matching partial stack. Never put the cursor onto an unrelated item.
local function destination(source)
    local _,_,_,_,_,_,_,max = call(C_Item and C_Item.GetItemInfo or GetItemInfo,source.link)
    local family = call(C_Item and C_Item.GetItemFamily or GetItemFamily,source.link)
    local empty
    for bag=0,ns.Bags.LastBag() do
        local free, mask = C_Container.GetContainerNumFreeSlots(bag)
        local fits = bag==0 or mask==0 or (family and mask and bit.band(family,mask)~=0)
        for slot=1,C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag,slot)
            if not info then
                if not empty and fits and free and free>0 then
                    empty = {bag=bag,slot=slot,count=0,space=source.count}
                end
            elseif info.itemID==source.itemID and info.hyperlink==source.link and not info.isLocked
                and not info.isBound and max and info.stackCount < max then
                return {bag=bag,slot=slot,count=info.stackCount,space=max-info.stackCount}
            end
        end
    end
    return empty
end

local function move(source,dest,n)
    if not ns.Bags.StillThere(source,{bound=true}) then return false end
    if n == source.count then
        C_Container.PickupContainerItem(source.bag,source.slot)
    else
        C_Container.SplitContainerItem(source.bag,source.slot,n)
    end
    local kind,id = GetCursorInfo()
    if kind~="item" or id~=source.itemID then return false end
    local now = C_Container.GetContainerItemInfo(dest.bag,dest.slot)
    if dest.count==0 then
        if now then return false end
    elseif not now or now.isLocked or now.isBound or now.itemID~=id or now.hyperlink~=source.link
        or now.stackCount~=dest.count then return false end
    C_Container.PickupContainerItem(dest.bag,dest.slot)
    return not GetCursorInfo()
end

function Orders.StopWithdrawal()
    pending = nil
end

function Orders.Withdraw(clicked, notify)
    if pending or not clicked.take or clicked.take<1 then return end
    local job = {id=clicked.id}
    local left = clicked.take
    local function finish(message)
        pending = nil
        notify(message)
    end
    local function step()
        if InCombatLockdown() then return finish("Leave combat first.") end
        if GetCursorInfo() then return finish("Clear the cursor first.") end
        local rows = Orders.List()
        local row
        for _, r in ipairs(rows) do
            if r.id==clicked.id and r.fulfiller and r.itemID==clicked.itemID
                and r.requesterGUID==clicked.requesterGUID then row=r;break end
        end
        if not row or not Orders.ValidRecipient(row) then return finish("Check the order and its recipient again.") end
        -- Orders.Stock temporarily excludes locked stacks. Never mistake a
        -- stack still moving inside the bags for a genuine shortfall.
        for _, slot in ipairs(ns.Bags.Slots()) do
            if slot.itemID==row.itemID and slot.inUse then return finish("Wait for your bags to update.") end
        end
        local items = Orders.BankOptions(rows)
        if row.take<1 then return finish("The order or bank stock changed. Check the list.") end
        local source = items[row.itemID].source
        local dest = destination(source)
        if not dest then return finish("Make room in your bags to withdraw more.") end
        local n = math.min(left,row.take,source.count,dest.space)
        pending = job
        local ok, moved = pcall(move,source,dest,n)
        if not ok or not moved then
            local kind,id = GetCursorInfo()
            if kind=="item" and id==row.itemID then pcall(ClearCursor) end
            return finish("Could not move that stack. Check your bags and try again.")
        end
        local attempts = 0
        local function verify()
            if pending ~= job then return end
            local from = C_Container.GetContainerItemInfo(source.bag,source.slot)
            local to = C_Container.GetContainerItemInfo(dest.bag,dest.slot)
            if to and not to.isLocked and to.itemID==row.itemID and to.stackCount==dest.count+n
                and ((not from and n==source.count) or (from and not from.isLocked
                    and from.itemID==row.itemID and from.stackCount==source.count-n)) then
                left = left-n
                pending = nil
                if left>0 then return step() end
                return finish(("Withdrew %d × %s for %s."):format(clicked.take,row.name,row.requester))
            end
            attempts = attempts+1
            if attempts>=20 then return finish("Could not verify the move. Check your bags.") end
            C_Timer.After(.1,verify)
        end
        C_Timer.After(.1,verify)
    end
    step()
end
