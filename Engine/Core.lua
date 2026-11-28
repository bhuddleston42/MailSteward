local addon, ns = ...
ns.NAME, ns.VERSION = addon, "1.1.2"

function ns.Print(message)
    print("|cff56d9f7Daylight Outgoing Mail|r: " .. tostring(message))
end

local accountFields = { "settings", "bankAlts", "names", "realms", "routes", "pins", "characters",
    "tierCheck", "guildTemplates", "peers", "realmIDs", "realmGuesses", "realmServers", "features" }
local charFields = { "settings", "routes", "lockedItems", "lockedSlots", "pinMode", "realm", "realmToken", "inferred" }

local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, entry in pairs(value) do result[key] = copy(entry) end
    return result
end

local function import(saved, legacy, fields)
    saved = type(saved) == "table" and saved or {}
    if saved.schema ~= nil then return saved end
    if type(legacy) == "table" then
        for _, field in ipairs(fields) do
            if saved[field] == nil then saved[field] = copy(legacy[field]) end
        end
    end
    saved.schema = 1
    return saved
end

local supported = { autoOpen = true, tiers = true, tierCheck = true, guildTemplate = true, questNeeds = true,
    tsmAge = true, priceWatch = true }
ns.Features = {}
function ns.Features.On(feature)
    local flags = DaylightOutgoingMailDB and DaylightOutgoingMailDB.features
    return supported[feature] == true and (not flags or flags[feature] ~= false)
end

local events, handlers = CreateFrame("Frame"), {}
local dispatching, afterEvent = 0, {}
function ns.On(event, handler)
    if not handlers[event] then
        handlers[event] = {}
        if not C_EventUtils or not C_EventUtils.IsEventValid or C_EventUtils.IsEventValid(event) then
            pcall(events.RegisterEvent, events, event)
        end
    end
    table.insert(handlers[event], handler)
end

function ns.AfterEvent(handler)
    if dispatching == 0 then return handler() end
    table.insert(afterEvent, handler)
end

local function deliver(handler, ...)
    local ok, err = pcall(handler, ...)
    if not ok then geterrorhandler()(err) end
end

function ns.Fire(event, ...)
    dispatching = dispatching + 1
    for _, handler in ipairs(handlers[event] or {}) do deliver(handler, ...) end
    dispatching = dispatching - 1
    if dispatching == 0 and #afterEvent > 0 then
        local queue = afterEvent
        afterEvent = {}
        for _, handler in ipairs(queue) do deliver(handler) end
    end
end
events:SetScript("OnEvent", function(_, event, ...) ns.Fire(event, ...) end)
local function initialize(atLogin)
    local account, character
    if ns.LegacySeed then account, character = ns.LegacySeed() end
    account = account or MailworthyDB
    if not account and not atLogin then return end
    DaylightOutgoingMailDB = import(DaylightOutgoingMailDB, account, accountFields)
    for _, field in ipairs({ "characters", "log", "features", "routes", "pins", "realmIDs", "realmGuesses", "realmServers" }) do
        ns.Util.Store(DaylightOutgoingMailDB, field)
    end
    character = character or MailworthyCharDB
    if not character and not atLogin then return end
    DaylightOutgoingMailCharDB = import(DaylightOutgoingMailCharDB, character, charFields)
    ns.Util.Store(DaylightOutgoingMailCharDB, "routes")
    ns.Util.Store(DaylightOutgoingMailCharDB, "lockedItems")
end
ns.On("ADDON_LOADED", function(name)
    if name == addon then initialize(false) end
end)
ns.On("PLAYER_LOGIN", function() initialize(true) end)

function ns.IsKeepAdvice(advice)
    return advice=="ItemTree: Keep" or advice=="Bag Steward: Keep"
end
function ns.ItemTreeAdvice(id, link, stack)
    if ns.SharedItemAdvice then
        local handled,advice=ns.SharedItemAdvice(id,link,stack)
        if handled then return advice end
    end
    local api = ItemTreeAPI
    if not api then return "" end
    local ok, ready = pcall(api.IsReady)
    if not ok or not ready then return "ItemTree loading" end
    local success, facts = pcall(api.GetItemFacts, id, link)
    if not success or type(facts) ~= "table" then return "ItemTree loading" end
    local keep = facts.keep
    if keep and not keep.off and not keep.never then
        if keep.marked or keep.always then return "ItemTree: Keep" end
        for _, tag in ipairs(keep.tags or {}) do
            if tag == "keep" then return "ItemTree: Keep" end
        end
    end
    return ""
end
