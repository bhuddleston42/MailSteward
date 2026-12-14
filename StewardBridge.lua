local _,ns=...
local ready=false
local watchedSteward,watchedRoster
local function steward() return BagSteward and BagSteward.initialized and BagSteward end
local function upgradeOf(row)
    return row and (row.altEquipmentUpgrade or row.altBagUpgrade or row.altRecipe or row.altMaterial)
end
local function upgradeProviders(bs,upgrade)
    if not bs or not AltSteward or type(upgrade)~="table" then return end
    if upgrade.kind=="recipe" then return bs.CanMailAltRecipe,bs.RecordRecipeDelivery end
    if upgrade.kind=="material" then return bs.CanMailAltMaterial,bs.RecordMaterialDelivery end
    if upgrade.kind=="equipment" then
        return bs.CanMailAltEquipment,AltSteward.RecordEquipmentUpgradeDelivery
    end
    return bs.CanMailAltBag,AltSteward.RecordBagUpgradeDelivery
end
local function exact(id,link,slot)
    local bs=steward()
    if not bs or not slot or slot.bag==nil or slot.slot==nil then return end
    if bs.Decision then
        local row=bs.Decision(slot.bag,slot.slot,id,link,slot.count,slot.itemGUID or slot.guid)
        return row
    end
    local row=bs.bySlot and bs.bySlot[slot.bag..":"..slot.slot]
    if row and row.item.id==id and row.item.link==link and row.item.count==slot.count then return row end
end
function ns.PrepareStewardMail()
    local bs=steward()
    ready=bs~=nil
    if AltSteward and AltSteward~=watchedRoster and AltSteward.SetCharacterHidden and hooksecurefunc then
        watchedRoster=AltSteward
        hooksecurefunc(AltSteward,"SetCharacterHidden",function() ns.Bags.InputsChanged("Alt roster",false) end)
    end
    if bs and bs~=watchedSteward and bs.SetAltBagExcluded and hooksecurefunc then
        watchedSteward=bs
        hooksecurefunc(bs,"SetAltBagExcluded",function() ns.Bags.InputsChanged("Alt mail choice",false) end)
    end
    if bs then bs.Scan() end
end

-- Keep whole-stack decisions intact when a grouped item contains a carried
-- reserve and bankable spares. Never let the reserve inherit the spare's route.
function ns.StewardMailGroups(groups)
    if not ready then return groups end
    local out={}
    for _,item in ipairs(groups) do
        local buckets,order={},{}
        for _,slot in ipairs(item.slots) do
            local row=exact(item.itemID,item.link,slot)
            -- Each recommended physical upgrade fills one slot, even when several
            -- copies share a link and recipient. Preserve that identity through Part.
            local key=row and row.verdict or "Review"
            if upgradeOf(row) or (row and row.split) then key=slot end
            if row and row.altMailExcluded then key="Excluded from alt mail" end
            if not buckets[key] then buckets[key]={slots={},rows={}};order[#order+1]=key end
            local bucket=buckets[key]
            bucket.slots[#bucket.slots+1]=slot
            bucket.rows[#bucket.rows+1]=row or {verdict="Review",reason="Shared evaluation is not ready."}
        end
        for _,key in ipairs(order) do
            local bucket=buckets[key]
            local part=ns.Bags.Part(item,bucket.slots)
            part.sharedRows=bucket.rows
            out[#out+1]=part
        end
    end
    return out
end

function ns.StewardMailDecision(item,own,settings)
    local row=item.sharedRows and item.sharedRows[1]
    if row and row.split then
        return {action="keep",reason="Split this stack first",altMailExcluded=true,vendor=own.vendor}
    end
    if not row or ns.Valuation.HardKeep(own) then return own end
    if row.altMailExcluded then
        return {action="keep",reason="Removed from alt mail",altMailExcluded=true,vendor=own.vendor}
    end
    if item.pin then return own end
    if row.verdict=="Send to alt" then
        local upgrade=upgradeOf(row)
        local validate,record=upgradeProviders(steward(),upgrade)
        if type(upgrade)=="table" and type(upgrade.name)=="string" and upgrade.name~="" and
            item.stacks==1 and item.count==(upgrade.kind=="material" and upgrade.count or 1) and item.bound~=true and
            type(validate)=="function" and type(record)=="function" then
            return {action="mail",route="altUpgrade",to=upgrade.name,
                what=upgrade.kind=="material" and "Materials" or upgrade.kind=="recipe" and "Learn recipe" or upgrade.kind=="equipment" and "Equipment upgrade" or "Bag upgrade",
                reason=row.reason,altUpgrade=upgrade,altBagUpgrade=row.altBagUpgrade,
                postage=settings.postage or 30,vendor=own.vendor}
        end
        return {action="keep",reason="Alt upgrade unavailable",altMailExcluded=true,vendor=own.vendor}
    end
    if row.verdict~="AH" and row.verdict~="Bank" then
        return {action="keep",kind=ns.Valuation.K.notWorth,reason="Bag Steward: "..row.verdict,
            vendor=own.vendor,shared=true}
    end
    local r={action="mail",route=row.verdict=="Bank" and "bank" or "ah",
        reason=row.verdict=="Bank" and "Keep in bank / bank alt" or "Bag Steward: Auction",
        vendor=0,postage=(settings.postage or 30)*item.stacks,shared=true}
    local net,gain,known=0,0,true
    for _,decision in ipairs(item.sharedRows) do
        r.vendor=r.vendor+(decision.vendor or 0)
        if type(decision.auctionNet)=="number" and type(decision.auctionGain)=="number" then
            net=net+decision.auctionNet;gain=gain+decision.auctionGain
        else known=false end
    end
    if row.verdict=="AH" and known then
        r.ahNet,r.gain=net,gain
        local bs=steward()
        -- Older Bag Steward releases included postage in their auction figures.
        if bs and bs.Liquidate and r.postage>0 then
            r.ahNet,r.gain=net-r.postage,gain-r.postage
            r.threshold=ns.Valuation.Threshold(r.vendor,settings)
            if r.gain<r.threshold then
                r.action,r.route,r.kind="keep",nil,ns.Valuation.K.notWorth
                r.reason="Auction gain after postage is below your mailing minimum."
            end
        end
    end
    return r
end

-- Called with the actual letter recipient before attaching and before dispatch.
-- An attached item has left its original bag slot, so use its confirmed source
-- identity and recheck the planned recipient slot against current account data.
local function validateUpgrade(stack,recipient,staged,attached)
    local bs=steward()
    local part=stack and stack.item
    local result=part and part.result
    local upgrade=result and (result.altUpgrade or result.altBagUpgrade)
    local row=part and part.sharedRows and part.sharedRows[1]
    local source=row and row.item
    local to=ns.Characters.CleanSpaces(recipient)
    local why="Alt upgrade changed. Review the recipients again."
    local validate,record=upgradeProviders(bs,upgrade)
    local count=upgrade and upgrade.kind=="material" and upgrade.count or 1
    if type(validate)~="function" or type(record)~="function"
        or not source or type(upgrade)~="table" or result.route~="altUpgrade"
        or type(upgrade.name)~="string" or result.to~=upgrade.name or not to
        or to:lower()~=upgrade.name:lower() or source.id~=stack.itemID
        or source.link~=stack.link or source.count~=count or stack.count~=count or stack.slot~=source.slot
        or stack.bag~=source.bag or ns.Pins and ns.Pins.Effective(source.id) then return false,why end
    local item=source
    if not staged then
        item=bs.ReadItem and bs.ReadItem(stack.bag,stack.slot)
        if not item or item.id~=source.id or item.link~=source.link or item.count~=count
            or (source.guid and source.guid~=item.guid) then return false,why end
    end
    local claims={}
    for _,other in ipairs(attached or {}) do
        if other.altUpgrade and not ns.Mailer.ReserveUpgradeSlots(claims,other.altUpgrade) then return false,why end
    end
    if not validate(item,upgrade) then return false,why end
    return true
end
ns.ValidateAltBagUpgrade=validateUpgrade
ns.ValidateAltEquipmentUpgrade=validateUpgrade
ns.ValidateAltMaterial=validateUpgrade

function ns.SharedItemAdvice(id,link,stack)
    local bs=steward()
    if not bs then return false end
    local result=stack and stack.item and stack.item.result
    local current=exact(id,link,stack)
    if current and current.split then return true,"Split this stack first" end
    if current and current.altMailExcluded then return true,"Removed from alt mail" end
    if stack and stack.item and bs.IsAltBagExcluded then
        for _,source in ipairs(stack.item.sharedRows or {}) do
            local i=source.item
            if i and i.bag==stack.bag and i.slot==stack.slot and i.id==id and i.link==link
                and bs.IsAltBagExcluded(i) then return true,"Removed from alt mail" end
        end
    end
    if result and result.route=="altUpgrade" then
        local row=current
        local upgrade=upgradeOf(row)
        if row and row.verdict=="Send to alt" and type(upgrade)=="table"
            and (result.altUpgrade or result.altBagUpgrade)==upgrade and result.to==upgrade.name then return true,"" end
        return true,"Alt upgrade changed"
    end
    if bs.char.ignored[id] then return true,"Bag Steward: Keep" end
    if bs.char.banked and bs.char.banked[id] then return true,"" end
    local row=exact(id,link,stack)
    local staged=false
    if not row and stack and stack.item then
        for _,candidate in ipairs(stack.item.sharedRows or {}) do
            local item=candidate.item
            if item and item.id==id and item.link==link and item.bag==stack.bag and item.slot==stack.slot
                and item.count==stack.count then row=candidate;staged=true;break end
        end
    end
    if not row then return true,"Shared evaluation loading" end
    if bs.ActiveEvaluator and bs.ActiveEvaluator()~="legacy" and bs.ItemTreeFacts
        and not bs.ItemTreeFacts(row.item) then return true,"Shared evaluation loading" end
    if row.split then return true,"Split this stack first" end
    if staged and bs.ReadCarriedItems and bs.BuildSupplyContext and bs.EvaluateUsingProvider then
        -- Recheck a staged stack against today's settings and remaining supplies.
        -- Its synthetic location is used only for evaluation, never for an item action.
        local carried=bs.ReadCarriedItems()
        local target=bs.Copy(row.item);target.bag=999;target.slot=stack.slot
        carried[#carried+1]=target
        local context={}
        for key,value in pairs(bs.context or {}) do
            if key~="supplies" and key~="bankSurplus" then context[key]=value end
        end
        bs.BuildSupplyContext(carried,context)
        row=bs.EvaluateUsingProvider(target,context,bs.db,target.supplyFacts)
    end
    -- A fresh inventory scan may change the row while mail is staged. Manual
    -- releases and restores are honored directly; native send guards still run.
    if bs.char.releasedKeeps[id] and bs.EvaluateUsingProvider then
        row=bs.EvaluateUsingProvider(row.item,bs.context,bs.db)
    end
    if row.altMailExcluded then return true,"Removed from alt mail" end
    if row.verdict=="Send to alt" and not (stack and stack.item and stack.item.pin) then
        return true,"Reserved for alt upgrade"
    end
    if row.verdict=="Keep" then return true,"Bag Steward: Keep" end
    if row.verdict=="AH" or row.verdict=="Bank" then return true,"" end
    if stack and stack.item and stack.item.result and stack.item.result.to then return true,"" end
    return true,"Bag Steward: "..row.verdict
end

function ns.ShowStewardItemMenu(mailRow,owner)
    local bs=steward()
    if not bs or not MenuUtil or not MenuUtil.CreateContextMenu then return end
    local row=exact(mailRow.item.itemID,mailRow.item.link,mailRow.slot)
    if not row then return end
    local actions=bs.GetItemActions(row)
    MenuUtil.CreateContextMenu(owner,function(_,root)
        root:CreateTitle(row.item.name.." x"..row.item.count)
        for _,key in ipairs({"details","keep","bank"}) do
            local action=actions[key]
            root:CreateButton(action.label,function()
                action.run()
                ns.Bags.InputsChanged("Steward choice",false)
            end):SetEnabled(action.enabled)
        end
    end)
end

-- Both settings windows edit the same account-wide threshold and auction terms.
local aliases={minGain="minGain",minGainPct="relativeGain",duration="duration",cut="ahCut"}
local values,set=ns.Config.Values,ns.Config.Set
ns.Config.Values=function()
    local result=values()
    local bs=steward()
    if bs then for mail,key in pairs(aliases) do result[mail]=bs.db[key] end end
    return result
end
ns.Config.Set=function(key,value)
    local bs=steward()
    if bs and aliases[key] then
        bs.db[aliases[key]]=value
        bs.QueueScan()
    end
    return set(key,value)
end
