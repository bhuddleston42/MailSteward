local _,ns=...
local ready=false
local function steward() return BagSteward and BagSteward.initialized and BagSteward end
local function exact(id,link,slot)
    local bs=steward()
    local row=bs and slot and slot.bag~=nil and slot.slot~=nil and bs.bySlot[slot.bag..":"..slot.slot]
    if row and row.item.id==id and row.item.link==link and row.item.count==slot.count then return row end
end
function ns.PrepareStewardMail()
    local bs=steward()
    ready=bs~=nil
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
            local key=row and row.verdict or "Review"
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
    if not row or ns.Valuation.HardKeep(own) or item.pin then return own end
    if row.verdict=="Keep" then return own end -- offered keeps remain unchecked and explicitly selectable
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
    if row.verdict=="AH" and known then r.ahNet,r.gain=net,gain end
    return r
end

function ns.SharedItemAdvice(id,link,stack)
    local bs=steward()
    if not bs then return false end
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
