# Changelog

## 1.3.2 - 2026-12-11

- **No more error messages while looting in dungeons, battlegrounds and
  combat.** There the game sometimes hides details about an item (how many,
  its quality, its price). The add-on now simply takes any item it cannot
  judge, as it already does for items it does not know yet.
- **If something ever goes wrong, you can still loot.** The usual loot window
  opens so you can pick things up by hand, a short note appears in chat once,
  and the next corpse is filtered as usual.

## 1.3.1 - 2026-12-09

- **Tidier options window**: shorter lines under "Free bag slots to keep"
  and at the bottom, so nothing is cramped, and on/off switches that are
  easier to read at a glance.

## 1.3.0 - 2026-12-09

- **A new, cleaner options window.** A dark, simple layout: the switch at the
  top turns the add-on on or off and shows what was left behind this
  session, and every setting is a switch or a - / + button.
- **Remove items from your lists with one click** on the cross next to them.
  Your Always loot and Never loot lists now sit side by side, with item icons.

## 1.2.1 - 2026-11-21

- **No more error messages while looting.** In some places the game hides
  whether a corpse can still be skinned or gathered, and the add-on showed
  Lua errors when you looted it. Looting now just carries on as usual.

## 1.2.0 - 2026-11-20

- **A sound for rare finds.** When a blue or purple item drops, you hear the
  game's "epic loot" chime, so you never miss it, even if your bags are full.
  Type `/fji sound` to hear it, and turn it off in the options or with
  `/fji sound off`.

## 1.1.1 - 2026-11-20

- **Bags are always picked up**, also when your bags are almost full. A bag
  gives you more room, so it no longer stays on the corpse.

## 1.1.0 - 2026-11-19

- **Minimap button** with the add-on icon: left-click opens the options,
  right-click turns the filter on or off. Drag it to move it around the
  minimap; hide it in the options or with `/fji minimap`.

## 1.0.0 - 2026-11-18

First release for WoW Forever.

- **Loots for you and leaves junk behind.** Gold, quest items and everything
  white or better are picked up; grey items stay on the corpse unless they
  sell for at least the amount you choose (5 silver by default).
- **Smarter when your bags are almost full.** With only a few free slots
  left, just quest items, green or better items, the materials for your own
  professions and items that fit on a stack you carry are picked up.
- **Ready to skin.** Corpses you can skin, mine or gather from are emptied
  completely, so you can use your profession right away.
- **Chests, herbs, ore and fishing** are always emptied completely.
- **Hold Shift** while looting to take everything.
- **Always loot and Never loot lists**: drag an item onto a list in the
  options.
- **Options window** (`/fji`) with your professions and how many items were
  left behind.
