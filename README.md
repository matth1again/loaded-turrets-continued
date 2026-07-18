> **Loaded Turrets Continued** is a fork of [infogulch's Loaded Turrets](https://github.com/infogulch/loaded-turrets/), updated to be compatible with Factorio 2.0. All credit for the original design and implementation goes to infogulch.

*Loaded Turrets* adds recipes to craft ammo-based turrets with pre-filled ammo of your choice. This makes it easier to perform turret creep, requiring less microing to assault enemy bases.

> As of version 1.0.0, *Loaded Turrets* attempts to support all ammo-based turrets and ammo added by any loaded mod. Artillery and fluid turrets and derivatives are not yet supported. If you encounter any issues with a particular mod please open a discussion.

Loaded turrets act the same as normal ammo turrets, and when mined the result is a normal turret which is ready to be crafted into a loaded turret again. This means you can use pick item on them (Q), blueprint them, and place them with bots.

But watch out! Loaded turrets have some tradeoffs:

Ammo is added ***1 second*** after the turret is placed. (Adjustable with mod setting.)

The recipe crafts quickly (0.5s) but ***consumes an electronic circuit***. (Think of it like you're jerry-rigging the brains of an inserter into the turret.) Make sure you bring enough circuits with you if you want to re-load your turrets a lot.

### Research progression

Each loaded-turret variant is unlocked progressively:

1. The default ammo type, once you have Military 1.
2. Each further ammo type (e.g. armor-piercing rounds), as soon as the technology that unlocks that ammo itself is researched — for vanilla bullet turrets this means armor-piercing loaded turrets become available alongside Military 2.
3. Additional tiers unlocking every remaining ammo type (e.g. uranium rounds), gated on the technology that unlocks that last ammo type (Uranium Ammo, for vanilla bullets).

This is derived automatically from each ammo's own unlock technology, so it also works sensibly for turrets and ammo added by other mods. Turrets whose ammo category only has one ammo type just stop at tier 1. Ammo that has no unlock tech but is available from the start is folded into tier 1, and ammo whose recipe is neither available from the start nor ever unlocked by any technology (e.g. a leftover vanilla item some mods repurpose/replace without removing) is excluded entirely.

Every loaded turret always loads the turret's normal ammo count; there's no separate doubled-count variant.

## Gallery

![Loaded turrets technology](assets/tech1.png)

![Loaded turrets 2 technology](assets/tech2.png)

![aftermath](assets/aftermath.png)

![Rampant Arsenal techs](assets/tech-rampant.png)

![Crafting base](assets/crafting-base.png)

![Crafting rampant](assets/crafting-rampant.png)

## Upstream history

This fork starts its own `changelog.txt` at version 1.0.0, forked from [infogulch/loaded-turrets](https://github.com/infogulch/loaded-turrets/) v1.0.4. That project's changelog up to that point:

- **1.0.4** — Support being constructed by `script_raised_revive`, in particular the Repair Turrets mod
- **1.0.3** — Fix crash due to assuming the tech tree has no cycles; fix various unusual-case issues
- **1.0.2** — Fix crash due to not checking optional `tech.order` field for nil
- **1.0.1** — Fix stack overflow calculating technology prerequisites
- **1.0.0** — Rewrite to support ammo turrets added by all mods in the game
- **0.3.0** — Fix multiplayer desync/crash; bot, blueprint, and picker support; halved stack size; renamed internal item ids; added tech icons and screenshots
- **0.2.0** — Spill magazines on ground if inventory full; added insertion-delay setting; added uranium rounds recipes; requires military 2 & 3; added locale descriptions
- **0.1.0** — Initial implementation

