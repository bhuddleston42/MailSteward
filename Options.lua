local _, ns = ...
local Config, Routes = ns.Config, ns.Routes
local api = ns.UI or DaylightUI.API
local frame, panels, tabs, current, render = nil, {}, {}, nil, {}
local selectedRoute
local open

local function text(parent, value, x, y, size)
    local label = api.Text(parent, size or "body", "LEFT")
    label:SetPoint("TOPLEFT", x, -y)
    label:SetText(value)
    return label
end

local function button(parent, value, x, y, width, click)
    local b = api.Button(parent, value, 24)
    b:SetPoint("TOPLEFT", x, -y)
    b:SetWidth(width)
    b:SetScript("OnClick", click)
    return b
end

local function input(parent, hint, x, y, width)
    local box = api.Input(parent, {hint = hint, maxLetters = 60, height = 24})
    box:SetPoint("TOPLEFT", x, -y)
    box:SetWidth(width)
    return box
end

local function menu(owner, keys, values, selected, pick)
    if #keys > 0 then
        api.Menu(owner, keys, values, selected, pick, math.max(owner:GetWidth(), 170))
    end
end

local function recipientPicker(owner, edit)
    local keys, values = {}, {}
    local function add(name)
        if not name or values[name] then return end
        keys[#keys + 1], values[name] = name, name
    end
    for _, row in ipairs(Config.Choices()) do add(row.name) end
    add(ns.PlayerName())
    menu(owner, keys, values, edit:GetText(), function(name) edit:SetText(name) end)
end

local function buildSettings(p)
    text(p, "Bank alt", 16, 4)
    local bank = input(p, "Character name", 16, 26, 212)
    button(p, "Characters", 236, 26, 97, function(b) recipientPicker(b, bank) end)
    local bankStatus = text(p, "", 16, 56, "small")
    local pending
    local function saveBank()
        local name = Config.Clean(bank:GetText())
        if not name then
            bankStatus:SetText("Enter the name of the character who receives your mail.")
            return
        end
        local myself = ns.PlayerName()
        if myself and name:lower() == myself:lower() then
            Config.SetBankAltHere()
        else
            local recognized = false
            for _, row in ipairs(Config.Choices()) do
                if row.name:lower() == name:lower() then name, recognized = row.name, true; break end
            end
            if not recognized and pending ~= name:lower() then
                pending = name:lower()
                bankStatus:SetText("Unknown recipient. Check the full name, then press Save again.")
                return
            end
            Config.SetBankAlt(name)
        end
        pending = nil
        bank:ClearFocus()
        bank:SetText(Config.BankAlt() or "")
        bankStatus:SetText("Saved for this realm and faction.")
    end
    button(p, "Save", 341, 26, 54, saveBank)
    button(p, "Clear", 403, 26, 58, function()
        Config.ClearBankAlt()
        pending = nil
        bank:SetText("")
        bankStatus:SetText("Bank recipient cleared.")
    end)
    bank:SetScript("OnEnterPressed", saveBank)

    local refreshers = {}
    local function settingRow(y, label, key, formatter)
        local labelText = text(p, "", 16, y + 5)
        refreshers[#refreshers + 1] = function()
            labelText:SetText(label .. "   " .. formatter(Config.Get(key)))
        end
        for i, delta in ipairs({-1, 1}) do
            button(p, delta < 0 and "−" or "+", 349 + (i-1)*60, y, 52, function()
                Config.Step(key, delta)
                render.Settings()
            end)
        end
    end
    settingRow(85, "Minimum gain over vendor", "minGain", ns.Valuation.Money)
    settingRow(115, "Minimum gain as a percentage", "minGainPct", function(value)
        return ("%d%%"):format(math.floor(value * 100 + 0.5))
    end)
    local duration = button(p, "", 16, 152, 214, function(b)
        local hours, values = ns.Valuation.DURATION_HOURS, {}
        for i, value in ipairs(hours) do values[i] = value .. " hours" end
        menu(b, {1, 2, 3}, values, Config.Get("duration"), function(i)
            Config.Set("duration", i)
            render.Settings()
        end)
    end)
    local function toggle(key, title, x, y, width)
        local b = button(p, "", x, y, width, function()
            Config.Set(key, not Config.Get(key))
            render.Settings()
        end)
        refreshers[#refreshers + 1] = function()
            b.text:SetText(title .. (Config.Get(key) and "  On" or "  Off"))
        end
    end
    toggle("disenchant", "Disenchant value", 238, 152, 223)
    local matLabels = {"Keep here", "Send to bank alt", "Use sale rules"}
    local function matsMode()
        if not Config.Get("keepProfessionMats") then return 3 end
        return Config.Get("matsToBankAlt") and 2 or 1
    end
    local mats = button(p, "", 16, 184, 445, function(b)
        menu(b, {1, 2, 3}, matLabels, matsMode(), function(i)
            Config.Set("matsToBankAlt", i == 2)
            Config.Set("keepProfessionMats", i ~= 3)
            render.Settings()
        end)
    end)
    toggle("sellGathered", "Sell gathered materials", 16, 216, 445)
    text(p, "Send to the bank alt", 16, 258)
    local tags = ns.Valuation
    for i, tag in ipairs(tags.SEND_ORDER) do
        toggle(tags.SEND[tag], tags.SEND_LABEL[tag], 16 + (i - 1)*113, 284, 106)
    end
    render.Settings = function()
        for _, refresh in ipairs(refreshers) do refresh() end
        duration.text:SetText("Auction listing   " .. ns.Valuation.DURATION_HOURS[Config.Get("duration")] .. "h")
        mats.text:SetText("This character's crafting materials   " .. matLabels[matsMode()])
    end
    p:SetScript("OnShow", function()
        pending = nil
        bank:SetText(Config.BankAlt() or "")
        bankStatus:SetText("")
    end)
end

local function buildRoutes(p)
    text(p, "Saved routes", 16, 4)
    local routePicker = button(p, "", 16, 26, 445, function(b)
        local keys, values = {}, {}
        for _, r in ipairs(Routes.Personal()) do
            keys[#keys+1], values[r.key] = r.key, Routes.Describe(r)
        end
        menu(b, keys, values, selectedRoute, function(key) selectedRoute = key; render.Routes() end)
    end)
    local status = text(p, "", 16, 345, "small")
    local function editSelected(change)
        if selectedRoute then
            local ok = change(selectedRoute)
            status:SetText(ok == false and "The change could not be applied." or "")
            render.Routes()
        end
    end
    local scope = button(p, "", 16, 58, 237, function() editSelected(Routes.ToggleScope) end)
    local remove = button(p, "Remove route", 261, 58, 200, function() editSelected(Routes.Remove) end)
    local cap = text(p, "", 16, 95)
    local less = button(p, "−", 349, 90, 52, function() editSelected(function(k) return Routes.StepCap(k, -1) end) end)
    local more = button(p, "+", 409, 90, 52, function() editSelected(function(k) return Routes.StepCap(k, 1) end) end)
    local gear = button(p, "", 16, 122, 445, function() editSelected(Routes.ToggleGear) end)

    text(p, "New route", 16, 178)
    local to = input(p, "Recipient's full character name", 16, 201, 279)
    button(p, "Characters", 303, 201, 158, function(b) recipientPicker(b, to) end)
    local what, whatName, newScope = nil, nil, "account"
    local kind = button(p, "", 16, 233, 225, function(b)
        local keys, values = {}, {}
        for _, row in ipairs(Routes.Professions()) do
            keys[#keys + 1], values[row.id] = row.id, row.name
        end
        for _, token in ipairs(ns.Classes.ORDER) do
            keys[#keys + 1], values[token] = token, ns.Classes.NAMES[token]
        end
        menu(b, keys, values, what, function(k) what, whatName = k, values[k]; render.Routes() end)
    end)
    local from = button(p, "", 249, 233, 212, function(b)
        menu(b, {"account", "character"}, Routes.SCOPES, newScope, function(k) newScope = k; render.Routes() end)
    end)
    button(p, "Add route", 16, 273, 445, function()
        local name = Config.Clean(to:GetText())
        if not name or not what then status:SetText("Enter a recipient and choose a profession or class."); return end
        local added, why = Routes.Add(name, what, {scope = newScope})
        if added then
            selectedRoute = added.key
            status:SetText("Route saved.")
            to:SetText("")
            to:ClearFocus()
        else
            status:SetText(why or "Unable to save the route.")
        end
        render.Routes()
    end)
    render.Routes = function()
        local rows = Routes.Personal()
        local r = selectedRoute and Routes.Get(selectedRoute) or rows[1]
        if not r then r = rows[1] end
        selectedRoute = r and r.key
        routePicker.text:SetText(r and Routes.Describe(r) or "No saved routes")
        routePicker.SetOff(#rows == 0)
        for _, b in ipairs({scope, remove, less, more}) do b:SetShown(r ~= nil) end
        scope.text:SetText(r and Routes.SCOPES[r.scope] or "")
        cap:SetText(r and ("Price cap   " .. Routes.CapText(r)) or "")
        gear:SetShown(r ~= nil and Routes.TakesGear(r))
        if r then gear.text:SetText(Routes.GearText(r) or "") end
        kind.text:SetText(whatName or "Profession or class")
        from.text:SetText(Routes.SCOPES[newScope])
    end
end

local function buildLocks(p)
    text(p, "Items kept on this character", 16, 4)
    local title, removals, page = {}, {}, 1
    for i = 1, 7 do
        title[i] = text(p, "", 16, 42 + (i-1)*36)
        title[i]:SetWidth(334)
        title[i]:SetWordWrap(false)
        removals[i] = button(p, "Unlock", 356, 36 + (i-1)*36, 105, function(b)
            local row = b.item
            if row and ns.Locks.IsItemLocked(row.itemID) then
                ns.Locks.ToggleItem(row.itemID, row.link, "outgoing mail settings")
            end
            render.Locks()
        end)
    end
    local prev = button(p, "Previous", 16, 310, 98, function() page = page-1; render.Locks() end)
    local nextPage = button(p, "Next", 363, 310, 98, function() page = page+1; render.Locks() end)
    local position = text(p, "", 176, 316, "small")
    render.Locks = function()
        local items = ns.Locks.List()
        local pages = math.max(1, math.ceil(#items / #title))
        page = math.max(1, math.min(page, pages))
        for i, label in ipairs(title) do
            local row = items[(page-1)*#title+i]
            label:SetText(row and (row.link or row.name) or "")
            removals[i].item = row
            removals[i]:SetShown(row ~= nil)
        end
        prev.SetOff(page == 1)
        nextPage.SetOff(page == pages)
        position:SetText(#items == 0 and "No locked items" or ("Page %d of %d"):format(page, pages))
    end
end

local function create()
    frame = CreateFrame("Frame", "DaylightOutgoingMailOptions", UIParent, "BackdropTemplate")
    frame:SetSize(478, 448)
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1,
    })
    frame:SetBackdropColor(0.065, 0.07, 0.085, 0.98)
    frame:SetBackdropBorderColor(0.31, 0.36, 0.42, 1)
    text(frame, "Mail Steward", 16, 12, "title")
    if ns.ShowProfiles then button(frame,"Profiles",237,8,93,ns.ShowProfiles) end
    if ns.ShowWhatsNew then
        local gift=CreateFrame("Button",nil,frame)
        gift:SetPoint("TOPLEFT",205,-8)
        gift:SetSize(24,24)
        gift:SetNormalTexture("Interface\\Icons\\INV_Misc_Gift_01")
        gift:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
        gift:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_TOP")
            GameTooltip:SetText("What's New")
            GameTooltip:Show()
        end)
        gift:SetScript("OnLeave",function(self)
            if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end)
        gift:SetScript("OnClick",function()
            GameTooltip:Hide()
            ns.ShowWhatsNew()
        end)
    end
    ns.RefreshProfileSettings=function()
        if frame:IsShown() and render.Settings then render.Settings() end
    end
    button(frame, "Orders", 337, 8, 93, function()
        frame:Hide()
        ns.Orders.Show()
    end)
    api.Close(frame, function() frame:Hide() end):SetPoint("TOPRIGHT", -8, -8)
    tinsert(UISpecialFrames, frame:GetName())
    for i, name in ipairs({"Settings", "Routes", "Locks"}) do
        tabs[name] = button(frame, name, 16 + (i-1)*150, 41, 145, function() open(name) end)
        local panel = CreateFrame("Frame", nil, frame)
        panel:SetPoint("TOPLEFT", 0, -78)
        panel:SetPoint("BOTTOMRIGHT")
        panel:Hide()
        panels[name] = panel
    end
    buildSettings(panels.Settings)
    buildRoutes(panels.Routes)
    buildLocks(panels.Locks)
    frame:SetPoint("CENTER", UIParent, "CENTER")
end

open = function(name)
    if not frame then create() end
    current = name
    frame:Show()
    for key, panel in pairs(panels) do
        panel:SetShown(key == current)
        tabs[key].SetOff(key == current)
    end
    render[current]()
    frame:Raise()
end

ns.SettingsUI = {Show = function() open("Settings") end}
ns.RoutesUI = {Show = function() open("Routes") end}
ns.LocksUI = {Show = function() open("Locks") end}
