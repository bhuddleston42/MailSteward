local _, ns = ...
local Util = ns.Util
local call = Util.Call
local function lower(name) return tostring(name):lower() end
local Guild, Comms = {}, {}
ns.Guild, ns.Comms = Guild, Comms
Guild.GEAR_NO_CAP = 999999999

-- Routing uses saved contacts and locally accepted guild rules. This addon sends no guild or peer messages.
local function store() return Util.Store(DaylightOutgoingMailDB, "peers", (Util.RealmKey())) end
function Comms.Peers()
    return store()
end

function Comms.Peer(name)
    local key = Util.NameKey(name)
    return key and store()[key] or nil
end

function Comms.Skill(name, profession)
    name = ns.Routes.Clean(name)
    if not name then return nil end
    local best
    for _, peer in pairs(store()) do
        local skills = type(peer) == "table" and type(peer.skills) == "table" and peer.skills[name:lower()]
        local rank = type(skills) == "table" and tonumber(skills[tonumber(profession)]) or nil
        if rank and (not best or rank > best) then best = rank end
    end
    return best
end

ns.On("PLAYER_LOGIN", function()
    local oldest = Util.Now() - 60 * 86400
    for key, row in pairs(store()) do
        if type(row) ~= "table" or (tonumber(row.at) or 0) < oldest then store()[key] = nil end
    end
end)

function Guild.On() return ns.Features.On("guildTemplate") end

--- This character's guild name and rank index (0 = guild master), or nil outside a guild
--- (and until the game knows the guild, shortly after login).
function Guild.Mine()
    if call(IsInGuild) ~= true then return nil end
    local name, _, rankIndex = call(GetGuildInfo, "player")
    if type(name) ~= "string" or name == "" then return nil end
    return name, tonumber(rankIndex)
end

function Guild.Key(guild)
    if type(guild) ~= "string" or guild == "" then guild = Guild.Mine() end
    if not guild then return nil end
    return Util.RealmKey() .. "|" .. guild
end

local function guildKey() return Guild.Key() end

local function store(field) return Util.Store(DaylightOutgoingMailDB, field) end

--- The template this character's guild uses, or nil: { rev, from, at, rules = { { profession, to,
--- cap, gear (Routes.GEAR_DE or nil; the Enchanting rule only) } }, use = nil (not chosen yet) /
--- true / false }.
function Guild.Template()
    local key = guildKey()
    local t = key and store("guildTemplates")[key]
    if type(t) ~= "table" then return nil end
    Guild.ReadSaved(t.rules)
    return t
end

--- Saved rules as this build reads them (in place). A Mailworthy from before the Gear switch
--- stored the Enchanting rule's cap as it travelled: an odd cap with no `gear` field. Once that
--- player updates, the odd cap is read as what it is, the switch on and the even cap below, so
--- their copy says the same as everyone else's of that revision and goes out again unchanged.
function Guild.ReadSaved(rules)
    for _, r in ipairs(type(rules) == "table" and rules or {}) do
        local cap = type(r) == "table" and tonumber(r.cap) or nil
        if cap and r.gear == nil and ns.Routes.TakesGear(r) and cap % 2 == 1 then
            r.cap, r.gear = Guild.ReadCap(r.profession, cap)
        end
    end
    return rules
end

function Guild.InUse()
    local t = Guild.Template()
    return Guild.On() and t ~= nil and t.use == true
end

function Guild.SetUse(on)
    local t = Guild.Template()
    if not t then return false end
    t.use = on == true
    ns.Log.Add("guild", "guild rules %s", t.use and "on" or "off")
    return true
end

function Guild.ToggleUse() return Guild.SetUse(not Guild.InUse()) end

--- The guild's rules that apply to this character, as bindings (scope "guild"), given the
--- player's own bindings (`personal`, Routes' lists): none while off; a rule for a
--- profession this character has, for a profession bound personally, or naming this
--- character, is left out ("personal wins").
function Guild.Rules(personal)
    if not Guild.InUse() then return {} end
    local own, bound = {}, {}
    for _, p in ipairs(ns.Characters.Professions()) do own[tonumber(p.skillLine) or -1] = true end
    for _, r in ipairs(personal or {}) do bound[tonumber(r.profession) or -1] = true end
    local me = lower(ns.PlayerName())
    local out = {}
    local t, key = Guild.Template(), guildKey()
    for _, r in ipairs(t.rules or {}) do
        local id = tonumber(r.profession)
        if id and not own[id] and not bound[id] and r.to and lower(r.to) ~= me then
            -- rev and guildKey travel with the binding to the mail log and the guild contributions
            -- (Contributions.lua): what this rule mails is counted for the guild under that revision.
            out[#out + 1] = { to = r.to, profession = id, cap = r.cap, gear = r.gear, scope = "guild",
                key = "guild|" .. ns.Routes.Key(id, r.to), from = t.from, rev = tonumber(t.rev), guildKey = key }
        end
    end
    return out
end

function Guild.ReadCap(profession, cap)
    cap = tonumber(cap) or 0
    if tonumber(profession) ~= ns.Routes.ENCHANTING or cap % 2 == 0 then return cap > 0 and cap or nil, nil end
    if cap >= Guild.GEAR_NO_CAP then return nil, ns.Routes.GEAR_DE end
    return cap > 1 and cap - 1 or nil, ns.Routes.GEAR_DE
end
