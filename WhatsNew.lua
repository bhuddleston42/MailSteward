-- Generated from CHANGELOG.md by tools/release-notes.cjs --write.
local addon, ns = ...
local notes = {
    {"version", "1.12.0"},
    {"heading", "New"},
    {"item", "Click an order at the bank to withdraw the missing items. Covered orders show Ready to mail."},
    {"item", "Choose the gift beside Profiles in Mail Steward settings to read recent changes."},
    {"heading", "Improved"},
    {"item", "When you have a draft and no extra stacks selected, Mail Steward points you to Send in the mail window."},
    {"heading", "Fixed"},
    {"item", "Mailing an order to the character who requested it no longer suggests making them your bank alt."},
    {"item", "Changing a Bank recommendation to Keep as items are attached no longer stops a reviewed mailing. Recipient, contents and postage checks still run."},
    {"version", "1.11.0"},
    {"item", "Alt Steward can place a craft order and optional material requests in the opposite direction. Completing or canceling the craft clears its unsent material requests."},
}
function ns.ShowWhatsNew()
    LibStub("StewardProfiles-1.0"):ShowNews(addon, "Mail Steward", notes)
end
