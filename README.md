# Forever Raid Dice

A WoW Forever raid addon where players earn dice from bosses and spend them on loot. Everyone sees the d100 rolls. A paid reroll keeps the player's best result, and guild balances carry over when another raid leader hosts.

Each raid has its own dice color and balance. For example, Molten Core awards red dice and Blackwing Lair awards violet dice. Each raid's dice carry over to future runs of that raid. The board ranks raiders by their best revealed roll and keeps each player's dice together on one line.

![Raid Rolls board showing animated d100 rolls](RaidDice-preview.gif)

## Install

Download **ForeverRaidDice.zip** from the [latest release](https://github.com/Issacchaos/forever-raid-dice/releases/latest) and extract it into the Forever client's `Interface/AddOns` folder. The addon manifest should land at `Interface/AddOns/ForeverRaidDice/ForeverRaidDice.toc`.

## Try it

Type `/frd test` while solo and pick **Molten Core** or **Blackwing Lair** from anywhere. Click **Start test bank**, add simulated raiders, and use **Credit boss** and **Open drop** to practice a raid. **Test ledger** shows balances, spending, adjustments, and winners. For a quick roll, Shift-click an item in the picker and confirm it directly.

For a live raid, the group leader starts the bank with `/frd host`. Use `/frd bank` to see balances, boss credits, spending, officer adjustments, and past drop results. [Full addon guide](ForeverRaidDice/README.md)

For a missing party drop, type `/frd debug on` before looting. Your chat shows the events your client received and why the addon queued, skipped, or deferred an item. Check `/frd debug status` for your current role and event count, then `/frd debug off` when finished.

## Publish a version

Update `## Version` in `ForeverRaidDice/ForeverRaidDice.toc` (for example, `1.10.1`) and push the change to `main`. GitHub Actions runs the Lua tests, builds **ForeverRaidDice.zip** from that commit, and publishes the matching release. A pushed `v1.10.1` tag also works when its version matches the TOC. To retry a failed release, rerun its workflow in **Actions**.

Share the [latest addon ZIP](https://github.com/Issacchaos/forever-raid-dice/releases/latest/download/ForeverRaidDice.zip) with the guild. The link follows new releases automatically.
