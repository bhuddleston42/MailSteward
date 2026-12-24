# Mail Steward

Review what to send to your bank alt or profession contacts from your Send Mail window. Works with the standard mailbox, ForeverForge, and Daylight. See the recipient, whole stack, and reason before selecting anything.

![Requesting 12 Linen Cloth from a bank alt](https://media.forgecdn.net/attachments/2350/939/mail-steward-linen-png.png)

## See deliveries before you reach the mailbox

[Errand Steward](https://github.com/bhuddleston42/ErrandSteward) shows who needs what as soon as you get to town. In this Stormwind run, eight Small Eggs are ready for Bardun. Baravelle’s orders still need cloth from the bank. Click either stop for directions.

![Errand Steward in Stormwind with new mail, a delivery for Bardun and two bank withdrawals for Baravelle](https://raw.githubusercontent.com/bhuddleston42/ErrandSteward/main/assets/stormwind.png)

Hover a delivery to see the stacks and why they were suggested. Uncheck a stack in Mail Steward to leave it out. With Alt Steward, your last bank count helps distinguish what to withdraw from what you still need to buy. You review and send every letter yourself.

## Named settings profiles

Open **Profiles** to save sale rules, send preferences and display options. Each character starts with a separate profile. Choose a profile under **Current profile** to share future edits. **Copy from** replaces the active settings once. Use **Save as** first if you want a separate copy. Switching profiles takes effect in game.

Sale rules, send preferences and display options transfer. Recipients, routes, locks, drafts and orders stay here.

## Orders

To ask an alt to make something, select their recipe in **Alt Steward → Crafting → Order item**. You can also create a task to send them the required materials you have on hand. Review the tasks under **My orders**. Use **Fill orders** at the mailbox on each character to prepare the materials or the finished item. Canceling the craft clears unsent material requests. It cannot recall sent mail.

Open `/ms orders` anywhere. Shift-click an item or enter its item ID, review the quantity, and choose **Request from** your configured bank alt. In a profession window, **Request reagents** calculates the shortfall for the selected recipe and craft count using the materials in your bags. Choose a fixed required reagent and review its quantity. You can cancel a request from the same list.

Open your character bank and click an order or its **Withdraw** button to take the missing items. The oldest requests get first use of items in your bags. **Ready to mail** means you have enough. At the mailbox, choose **Fill orders**, then the requester's **Fill** button. Review the recipient and attachments and click **Send**. Only confirmed items count. Sending 10 of 12 leaves 2 outstanding.

Orders are local to this account. They require known character identities on the same realm and faction. No letters, chat messages or gold requests can create orders.

## Features

- Uses Bag Steward’s shared Keep / Vendor / Auction / Bank decisions, including its configurable auction threshold.
- Honors the stacks you selected even if attaching them changes Bag Steward’s advice. If the stacks are already attached and you have nothing else selected, use **Send** in the mail window.
- When your outgoing mail includes both alt upgrades and other items, choose **Mail items to your bank alt**, **Mail upgrades to your alts**, or **Review all outgoing mail**. Separate profession or other recipient routes also appear when available. Each task shows its stack count.
- With Bag Steward and Alt Steward, upgrade rows show which alt can use the equipment or larger bag. Review the rows and click **Send selected** to send that task's selected stacks. Use **Mail tasks** to switch lists. Bag Steward's **Send to alt** filter lets you exclude items from future upgrade mailings.
- The outgoing list shows stacks with a delivery destination. Review protected items in Bag Steward.
- Keeps eligible recommendations selected through refreshes and confirmed bank changes while preserving your individual unchecks.
- Asks before saving a new mail recipient as your bank alt. Recent-recipient history stays separate from bank routing.
- When the To field and bank alt differ, asks whether to set the new bank alt and review the list, use the shown recipients, or cancel.
- Names each package from its contents. Two stacks of 10 and 6 Boar Intestines show up as **Boar Intestines (16)**. Mixed packages list up to two items and how many other kinds are inside. Multiple packages to the same recipient are numbered.
- Combines an existing mail with selected stacks for the same recipient, keeping its attachments, subject and letter text. Overflow and other recipients get separate mails.
- Sends selected whole stacks after your click, with recipient and slot checks, postage protection, Stop, and a receipt.
- Shows Sending / Already sent on the main Send button to prevent an extra empty letter after the batch. New attachments, money, replies and authored drafts remain available normally.

## Requirements and setup

For WoW Forever. **DaylightUI is optional.** When its mailbox is active, Mail Steward uses that integration. Otherwise it attaches to the standard Send Mail window, including ForeverForge setups. Install [Bag Steward](https://www.curseforge.com/wow/addons/bag-steward) and [ItemTree](https://www.curseforge.com/wow/addons/itemtree) for the shared item advice.

Open a mailbox and select Send Mail, then click Mail Steward. Use `/ms` for settings away from a mailbox; the short alias registers only when unclaimed, and `/outmail` remains available. Routing and Settings are available in the panel.

**Send selected sends the batch automatically.** Wait for its receipt; no second press of the main Send button is needed. To send another manual letter afterward, attach its items, add money, or write the new draft.

## What's a broker?

A broker is a small icon or live readout from an addon. Hover over **Mail Steward** to see which orders you can fill, how many items are attached and what’s still missing. Shift-click to open orders.

Broker Steward brings your existing position over automatically. If a slot in another display is empty after updating, select the new name above.

- **Ellesmere UI** — In Data Bars, add a **Broker Plugin** block and choose the source.
- **Daylight** — Pick the broker for a **Data Texts** slot in the Info Panel.
- **Standalone bars** — Try [Broker Steward](https://github.com/bhuddleston42/BrokerWarden), Titan Panel or Bazooka. One display is enough.

## UI support

With **Daylight**, the send panel uses your mailbox’s buttons, menus and text styles. With **ForeverForge**, it uses the Forge font alongside the standard **Send Mail** window. The standard **Blizzard UI** works on its own. The **Profiles** window also supports **Ellesmere UI**.

## Credits and feedback

Includes the [Mailworthy engine by Jake Dodge](https://github.com/sjdodge123/mailworthy) under the MIT license.

[Source code](https://github.com/bhuddleston42/MailSteward) · [Report an issue](https://github.com/bhuddleston42/MailSteward/issues)

## Publishing

Push a stable annotated version tag matching the TOC, such as `v1.1.2`, to publish. GitHub Actions validates the source and packages a GitHub release; the connected CurseForge native packager handles the CurseForge Release file through its push webhook. No CurseForge publishing token belongs in this repository or its Actions secrets.

## Feedback

[Report an issue](https://github.com/bhuddleston42/MailSteward/issues) with the addon version, expected behavior and Lua error if available.

## Testing

Release packaging and Lua syntax are checked automatically. Included regression tests use simulated game APIs. Real gameplay and combinations of third-party addons can expose additional issues; please report them.

## Credits

Includes the [Mailworthy](https://github.com/sjdodge123/mailworthy) engine by Jake Dodge under the MIT license; see LICENSE and UPSTREAM.md.
