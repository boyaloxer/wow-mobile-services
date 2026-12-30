# WoW Mobile: Services

Players who do something for others, and how to ask them. An app for [WoW Mobile](https://github.com/boyaloxer/wow-mobile), in World of Warcraft: Forever.
Summons from warlocks, and food and water from mages. The first page also shows the services that are planned: portals, enchanting, crafting, lockpicking,
tanking, healing, buffs, carries, bounties and companion (somebody to play with). They are marked as not ready yet.

**Not tried with other players yet.** It passes its tests in a simulated game; the first real summon and the first real delivery are still to come.

- **Get a summon.** Which warlocks summon right now, where to, and for how much. Ask one, and follow it from the invite to the arrival.
- **Give summons** (warlocks). Set your price, and players ask you. You accept each one yourself; the rest wait in line.
- **Order food and water.** Choose how many stacks, pick a mage and see how far away they are. They walk over and trade it to you.
- **Deliver food and water** (mages). Set a fee for an order, accept the ones you want, and see where to go.
- **Log.** What the app did and what others answered. If something doesn't work, look there first. It stays on your computer.

Invites, summons and gold all go through the game's own windows. The app never accepts, trades or pays for you.

## Install

1. Install [WoW Mobile](https://github.com/boyaloxer/wow-mobile).
2. Press **Code**, then **Download ZIP**. Put the folder from it in `World of Warcraft/_forever_/Interface/AddOns` and rename it to `WoWMobile_Services`.
3. Restart the game. If you have Wuber, turn it off in the game's addon list: while it is on, Services only tells you to use Wuber.

## Works with Wuber

Many players use the addon Wuber, by Anita Lift. Services sends and understands the same in-game messages, so you can ride with them and they with you.
It isn't made or approved by Wuber's author, and has none of its code, texts or art.

It is a quiet guest there: it joins the hidden channel only while the app is open, something is on its way or you offer something, asks who summons or cooks
only when you look at that page and at most once in a few minutes, and
repeats an offer every two minutes. Any price goes, free too. (Wuber shows its own players nothing under 50 silver.)
Nobody is put first: open offers are sorted by price alone, food by your zone and then by price.

What others get to see: an offer holds your zone and where in it you stand, so riders know where they land. Asking for a summon tells the warlock only where you want to go.
Ordering food or water tells the mage your zone and level. Once they accept, you both get to see where the other is, every 15 seconds at most, until the order is over.

Are you Wuber's author, and is something here not right? Please [open an issue](https://github.com/boyaloxer/wow-mobile-services/issues).

## For developers

`python3 tools/test.py` and `python3 tools/test_food.py` run the app in a simulated game. It needs [wow-mobile](https://github.com/boyaloxer/wow-mobile) in the folder beside this one.
All that is said to other addons is in `Wire.lua`.

## License

Copyright (C) 2026 boyaloxer. Free software under the [GPL-2.0-only](LICENSE).

Forks are welcome. The license asks you to keep the copyright notices, say what you changed, and share your version's source under the same license.
Please also link back here and give your version a name and an icon of its own, so nobody mistakes it for this one.

Not affiliated with Blizzard Entertainment.
