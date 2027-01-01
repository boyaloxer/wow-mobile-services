# WoW Mobile: Services

Get a summon, a portal, or food and water from other players, or offer your own. An app for [WoW Mobile](https://github.com/boyaloxer/wow-mobile), in World of Warcraft: Forever.

![Services: the first page, and mages who open portals](docs/services.jpg)

- **Get a summon.** Which warlocks summon right now, where to, and for how much. Ask one, and follow it from the invite to the arrival.
- **Get a portal.** Mages in one list, by price. Ask one of them, or all of them for a price of your own.
- **Order food and water.** Choose how many stacks, pick a mage and see how far away they are. They walk over and trade it to you.
- **Offer your own.** Warlocks and mages set a price, and players ask them. You accept each one yourself; the rest wait in line.
- **You stay in charge.** Invites, summons and gold all go through the game's own windows. The app never accepts, trades or pays for you.

Enchanting, crafting, lockpicking, tanking, healing, buffs, carries, bounties and companions are planned. The app shows them as coming soon.

## Install

1. Install [WoW Mobile](https://github.com/boyaloxer/wow-mobile).
2. Press **Code**, then **Download ZIP**. Put the folder from it in `World of Warcraft/_forever_/Interface/AddOns` and rename it to `WoWMobile_Services`.
3. Restart the game, type `/phone` and open Services.

## Good to know

- **Nobody is put first.** Offers are sorted by price. Any price goes, even free. For portals, some mages only see offers of 30 silver or more.
- **Nothing is written in chat.** Players find each other through hidden messages.
- **What others get to see.** If you offer something: your zone and where in it you stand. If you ask for a summon: where you want to go. For a portal: the city you want, what you pay, and for some mages the place you're in.
  If you order food or water: your zone and level, and once a mage accepts, you both see where the other is until the order is over.
- **Something isn't working?** The button at the top right opens a log of what the app did and what others answered. It stays on your computer.

## For developers

`python3 tools/test.py`, `python3 tools/test_food.py` and `python3 tools/test_portals.py` run the app in a simulated game. It needs [wow-mobile](https://github.com/boyaloxer/wow-mobile) in the folder beside this one.

## License

Copyright (C) 2026 boyaloxer. Free software under the [GPL-2.0-only](LICENSE).

Forks are welcome. The license asks you to keep the copyright notices, say what you changed, and share your version's source under the same license.
Please also link back here and give your version a name and an icon of its own, so nobody mistakes it for this one.

Not affiliated with Blizzard Entertainment.
