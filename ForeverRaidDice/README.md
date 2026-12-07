# Forever Raid Dice

Type **/frd test** to try any drop solo or with your party or raid.

With **Raid Rolls** visible, **Shift-click** an item in your bags, the loot window, or a chat link. The item appears in a drop preview. A hosting banker prepares a live drop. Solo players and group leaders without an active bank prepare a test drop. Shift-click a different item to replace the preview, then click **Confirm** to start rolling. An active chat input keeps priority for linking items in chat.

## Test a drop

1. While solo or leading a group, click **Test drop** on the **Raid Rolls** tab. Enter an item name, shift-click an item link into the field, or use **Next loot item** with the loot window open. You can also type **/frd test** followed by an item name or link. Finish any open live drop first.
2. Click **Confirm**. Eligible players start with 10 practice dice each. Group members running version 1.6 or later see the same animated board. Choose a count, roll, and spend more dice to reroll. Each player keeps their highest d100.
3. The test leader clicks **Finish drop** to reveal the winner and resolve ties. Use **Replay** to watch again. **Leave test** returns to the regular board. When the leader leaves, the test ends for the group. Each new test starts fresh. Rolls and results from practice are kept out of the guild bank and its history.

In a solo test, enter **1–40** in **Sim raiders**, then click **Add raiders** or press Enter. Choose **39** to roll alongside a full raid of 40, or **40** to watch 40 simulated raiders. Each starts with 10 practice dice, rolls one to three, then spends one or two more on a reroll. The board follows each raider’s initial roll and reroll before moving to the next. You can add another batch while the dice are rolling. Click **Finish drop** to resolve the winner, then **Replay** to see the same dice again.

For a quick solo demonstration with a preset item and two simulated raiders, use **/frd demo**.

### Practice a raid from anywhere

While solo, type **/frd test**. Choose **Molten Core** for red dice or **Blackwing Lair** for violet dice. **Auto** uses your current raid or selected guild-bank currency when available. You can shift-click an item and click **Confirm** for a quick roll, or click **Start test bank** with the item field empty to rehearse banking.

1. Enter a count and click **Add raiders**. You and each simulated raider start with 10 practice dice.
2. Click **Credit boss**, enter a boss name, and confirm. Each current raider earns one die. Use **Test ledger → Balances** to inspect a player's transactions or make a practice officer adjustment with a reason.
3. Click **Open drop**, choose an item, and confirm. Simulated raiders roll and reroll using their remaining balances. Click **Finish drop**, then **Test ledger → Test history** to inspect the result. **Open drop** starts another roll with the same roster and balances.

**Leave test**, reloading, or joining a group discards the solo bank. Practice credits, adjustments, and spending stay local to that session.

## Run a raid

1. Everyone who wants the board or wants to spend dice installs the addon. Extract the zip into the Forever client's `Interface/AddOns` folder. The final path is `Interface/AddOns/ForeverRaidDice/ForeverRaidDice.toc`. Restart the client if it was running during installation.
2. The party or raid leader types **/frd host**. A guilded leader opens their guild's shared dice bank. A different leader from the same guild can host the next raid. Unguilded leaders use their own local bank. After a leader reloads, **/frd host** resumes their drop.
3. Each successful boss event awards one die to each connected group member, including members who have yet to install the addon. Players in a different instance are excluded when the client supplies both instance IDs. The roster at the time of the award determines who earns a die. If a boss event is missing, click **Credit boss** and enter its name. Repeat reports for the same boss within three minutes are ignored.
4. Click **Open drop**. With the loot window open, **Next loot item** cycles through its item links. You can also enter a name or use **/frd open** followed by a shift-clicked item link in chat. Open each copy of an item as a separate drop.
5. Eligible players see the board open. Enter any whole number up to your balance, or choose **All**, then **Roll dice**. **Pass** keeps your balance. You can change a pass into a roll while the drop is open. Each additional submission costs the number of new dice selected. All your results stay on the board and your highest d100 counts.
6. The banker clicks **Finish drop** once everyone is done. If the highest rolls tie, the banker generates free d100 tiebreaks among the tied players until one wins. These appear on the shared board. If everyone passed, the board closes without a winner. The loot master awards the item in game.

In version 1.12, joining a party opens the waiting board. The leader clicks **Start bank**. Items at or above the group loot threshold in the banker's loot window, and items the banker receives a group-roll event for, are queued for review. Use **Next loot item** or **Skip item**, then **Confirm** to open one item for everyone. **Loot (n)** reopens pending items after the loot window closes. A drop from another player's personal bags can still be entered by item link. WoW handles the actual item distribution.

## Shared guild balances

### Raid dice

Version 1.11 assigns a separate currency to each raid instance. A credited boss awards one die per eligible player. Molten Core awards red dice, Blackwing Lair awards violet dice, and other raids have their own colors. The client’s raid map ID identifies the wallet across difficulties, lockouts, localized names, and guild raid leaders. A drop uses the currency of the raid where the banker opened it, including rerolls after the banker zones or reloads.

In **Guild Bank → Balances**, use the arrows next to the currency name to browse discovered raids and **General**. Balances, character activity, and officer adjustments use the displayed currency. **Guild history** includes all currencies and identifies the raid on each raid entry. Solo tests outside a raid can preview the selected raid’s color with disposable practice dice.

Balances and records from before 1.11 stay in **General**. Boss credits and drops outside a raid also use General. Everyone rolling on raid-specific drops should install 1.11 or later.

Each character has a balance in the hosting guild's bank. The guild name appears above the roll board. Type **/frd** outside a raid to see your own balance in your guild's latest local copy. Guest raiders earn and spend in the host guild's bank during that raid. Different guilds have separate ledgers.

Guildmates running version 1.1 or later exchange earnings and spends in the background, including while outside a raid. A new leader can use their saved copy or catch up from any online guildmate with a current copy. The previous leader can be offline. Two groups can run separate drops at the same time and contribute to the same ledger.

**Upgrading from 1.0:** Update the addon for everyone. Each former banker should log in once on the character that hosted, in the original guild, while another updated guildmate is online. Their old bank imports automatically, including balances for absent players. Each old bank contributes its remaining dice once. Let the guild sync before the next drop.

The copies live in addon SavedVariables on guild members' computers. If every current copy is offline, newly installed clients can receive the missing history when one of those members logs back in. The board shows a sync message while fetching known missing records. Ordinary rolls resume after the banker and the rolling guildmate agree on that player's balance. Active drops and roll animations belong to the raid that opened them.

## Guild Bank tab

Open **/frd bank**, or choose **Guild Bank** in the roll window. The character list shows balances for guild roster members, including offline characters, and anyone with a balance tracked in this guild's raids. Search by name or realm, then select a character. The arrows page through characters and activity independently.

The activity list shows the newest transactions first. Each boss credit identifies the boss and dice earned. Each paid roll or reroll identifies the drop and dice spent. Hover over a linked item for its tooltip. Passing, replaying an animation and free tiebreaks leave the balance unchanged.

Version 1.2 starts recording named transactions. Update raid leaders and guild viewers to see the full detail going forward. **Unitemized balance** accounts for dice without a recorded source, including amounts carried over from earlier versions. Guildmates share saved history in the background, including with members who were offline during a raid.

### Officer adjustments

Select a character in **Guild Bank** and click **Adjust dice**. Enter a positive whole number and a reason, then click **Add dice** or **Remove dice**. This works outside a raid and for offline players. A deduction is checked against the available balance on the officer's synced copy.

The guild leader and ranks with **Officer Chat Speak** permission can make adjustments. Each history entry shows the signed amount, the officer's character and realm, the time, and the reason. Hover over a long reason to read it in full. Install version 1.3 or later on guild viewers to see these details. Historical entries use the same trusted guild replicas as the rest of the bank.

### Guild history

Open **/frd bank** and choose **Guild history**. **All activity** shows boss credits, loot rolls, paid rerolls, and officer adjustments, newest first. Each row shows the player, signed dice amount, time, and boss, drop, or adjustment reason. A boss kill has one credit row per player who earned a die. Adjustment rows also name the officer.

Select **Adjustments only** to see just officer changes. **Player** filters every activity type, and **Officer** narrows the list to that officer’s adjustments. Both searches accept partial names or realms, ignore capitalization, and can be combined. **Clear filters** returns to all guild activity. Version 1.5 also displays previously synced boss and loot records from version 1.2 onward and adjustments from version 1.3 onward.

Click a loot roll, reroll, or **Drop result** to inspect that particular copy of the item. The detail view shows every participant’s initial dice, paid rerolls, best roll, passes, free tiebreaks and the roll winner. **Back to history** returns to the same filters and page. The recorded winner is the player selected by the addon. The loot master still hands out the item in game.

Version 1.6 bankers archive the board when they finish a guild drop, including a drop with no winner. Updated guildmates can share the result after the banker goes offline. Earlier spend records without a saved drop reference show that the details are unavailable.

## Watching and reconnecting

Each raider has one row for initial dice, paid rerolls, and free tiebreaks. The highest revealed best roll stays at the top, even when the board follows another raider’s animation. Equal best rolls share the lead until someone beats them or the drop closes and a tiebreak decides the winner. The arrows beside a long row browse its dice horizontally. Hover over a die to see which roll it belongs to. Use the mouse wheel or the bottom arrows to browse raiders. **Replay** animates the same results again locally for free.

The group leader's addon generates the random results. Each client receives those same numbers over the party or raid addon channel. A returning client requests the current board from the banker. Wait for confirmation before retrying a spend. The bank checks the drop and the player's last accepted submission to handle duplicate requests.

| Command | Action |
| --- | --- |
| `/frd` or `/raiddice` | Show or hide the board |
| `/frd debug` | Toggle party loot diagnostics in your own chat. Use `/frd debug on`, `off`, or `status` for explicit control |
| `/frd bank` | Open guild balances and character activity |
| `/frd test [item link or name]` | Start a solo or group test, or open the item picker |
| `/frd demo` | Play a solo practice drop |
| `/frd host` | Host a drop session using the guild balance or the unguilded leader's local balance |
| `/frd boss <boss name>` | Manually credit one boss |
| `/frd open <item link or name>` | Open a drop for the eligible group |
| `/frd close` | Finish rolling and resolve any ties |

### Troubleshoot a missing party drop

Type `/frd debug on` before opening the corpse. The banker sees the loot events, slot and group-roll decisions, and whether a preview opened or was deferred. Members see their own loot events and the roll received from the banker. Look for **Raid Dice debug** in your default chat window.

Use `/frd debug status` to see your role, how many loot events your client observed while tracing, and how many items are queued. The count starts fresh on reload or when you turn tracing back on. The setting survives a reload. Type `/frd debug off` when you finish.

Third-party communication libraries are included in `Libs`, along with the Ace3 license and the authors' notices.
