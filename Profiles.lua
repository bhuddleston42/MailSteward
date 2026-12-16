local _, ns = ...
local defaults={
    duration=3, minGain=100, minGainPct=.25, disenchant=false, automaticDE=true,
    keepProfessionMats=true, matsToBankAlt=false, sellGathered=false, sendAuction=true,
    sendDisenchant=true, sendBank=true, sendVendor=false,
    tooltips="full",minimapHidden=false,tagsEverywhere=false,glowEverywhere=false,
    hidePinWarning=false,hideSuggestions=false,hideNeeds=false,
}
local account={}
for key in pairs(defaults) do account[key]=not ns.Config.CHARACTER[key] end
ns.RegisterProfiles({
    title="Mail Steward", note="Sale rules, send preferences and display options transfer. Recipients, routes, locks, drafts and orders stay here.",
    defaults=defaults, account=account, panel={},
    rules={duration={1,3,true},minGain={0,50000},minGainPct={0,1},tooltips={"full","short","off"}},
    ready=function() return DaylightOutgoingMailDB and DaylightOutgoingMailCharDB end,
    read=function()
        local v=ns.Config.Values()
        local s=DaylightOutgoingMailDB.settings
        v.automaticDE=s.disenchant==nil
        if v.automaticDE then v.disenchant=false end
        for key in pairs(ns.Config.FLAGS) do v[key]=s[key] end
        return v
    end,
    write=function(v, old)
        for key,value in pairs(v) do
            if key~="automaticDE" and key~="disenchant" and old[key]~=value then ns.Config.Set(key,value) end
        end
        if v.automaticDE~=old.automaticDE or v.disenchant~=old.disenchant then
            local choice
            if not v.automaticDE then choice=v.disenchant end
            ns.Config.Set("disenchant",choice)
        end
        if ns.RefreshProfileSettings then ns.RefreshProfileSettings() end
    end,
})
