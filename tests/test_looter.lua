-- Looting flow against the fake client (Core/Looter.lua, Core/Events.lua).
local H = dofile("tests/harness/wow.lua")

local function boot(setup)
    local ns = H.Boot(setup)
    H.cvars.autoLootDefault = "0" -- the add-on switched it off at login
    return ns
end

-- 1. Corpse: junk stays, the rest is taken, the window never opens.
local ns = boot()
local grey = H.Item(100, { quality = 0, sellPrice = 3 })
local white = H.Item(101, { quality = 1, sellPrice = 10, stack = 20 })
local green = H.Item(102, { quality = 2, sellPrice = 900 })
H.OpenLoot({
    [1] = { money = true },
    [2] = { link = grey, quality = 0 },
    [3] = { link = white, quality = 1 },
    [4] = { link = green, quality = 2 },
})
H.Check(H.Taken(1) and H.Taken(3) and H.Taken(4), "money, white and green taken")
H.Check(not H.Taken(2), "worthless grey left on the corpse")
H.Equal(H.lootCalls[1], 1, "money requested first")
H.Equal(H.lootFrameOpened, 0, "Blizzard's loot window not opened")
H.Equal(H.closed, 1, "loot closed once the wanted slots were cleared")
H.Check(LootFrame:IsEventRegistered("LOOT_OPENED"), "window handed back its LOOT_OPENED")
H.Check(H.LastChat():find("left behind") and H.LastChat():find("Item100"), "chat lists what was left")
H.Equal(ns.session.left, 1, "session counter")
H.Equal(ns.db.stats.left, 1, "all-time counter")

-- 2. Only junk: closed at once.
H.closed = 0
H.OpenLoot({ [1] = { link = grey, quality = 0 } })
H.Equal(#H.lootCalls, 0, "nothing requested")
H.Equal(H.closed, 1, "closed straight away")
H.Equal(H.lootFrameOpened, 0, "LOOT_OPENED after the close does not open the window")

-- 3. Shift held (the game's Auto Loot takes everything): hands off.
H.closed, H.lootFrameOpened = 0, 0
H.OpenLoot({ [1] = { link = grey, quality = 0 } }, true)
H.Equal(#H.lootCalls, 0, "add-on requests nothing while the game auto loots")
H.Equal(H.closed, 0, "add-on does not close the loot")
H.Equal(H.lootFrameOpened, 1, "window behaves as normal")
H.Fire("LOOT_CLOSED")

-- 4. Turned off: hands off.
ns.Control.SetEnabled(false)
H.lootFrameOpened = 0
H.OpenLoot({ [1] = { link = grey, quality = 0 } }, false)
H.Equal(#H.lootCalls, 0, "off: nothing requested")
H.Equal(H.lootFrameOpened, 1, "off: window as normal")
H.Fire("LOOT_CLOSED")
ns.Control.SetEnabled(true)
H.cvars.autoLootDefault = "0"

-- 5. Not a corpse (chest, herb, ore, container): everything taken.
H.OpenLoot({ [1] = { link = grey, quality = 0, source = "GameObject-0-1-2-3-4-5" } })
H.Check(H.Taken(1), "chest loot taken whole")
H.fishing = true
H.OpenLoot({ [1] = { link = grey, quality = 0 } })
H.Check(H.Taken(1), "fishing loot taken whole")
H.fishing = false
H.OpenLoot({ [1] = { link = grey, quality = 0, source = "Item-0-1-2-3" } })
H.Check(H.Taken(1), "container opened in the bags taken whole")

-- 6. Few free slots: only essentials, stacks still join.
H.bags[0].free = 3 -- default reserve is 4
local cloth = H.Item(2589, { quality = 1, stack = 20 }) -- Linen Cloth
local meat = H.Item(2672, { quality = 1, stack = 10 })  -- Stringy Wolf Meat
H.skills = { { name = "Professions", header = true }, { name = "Tailoring" } }
H.Fire("SKILL_LINES_CHANGED")
H.bagCount[2672] = 3
H.OpenLoot({
    [1] = { link = cloth, quality = 1 },
    [2] = { link = white, quality = 1 },
    [3] = { link = meat, quality = 1, quantity = 2 },
})
H.Check(H.Taken(1), "tailor keeps Linen Cloth with few slots")
H.Check(not H.Taken(2), "other white items left with few slots")
H.Check(H.Taken(3), "meat joins the stack already carried")
H.bags[0].free = 10
H.bagCount[2672] = nil

-- 7. Bags full: a wanted item is reported, not requested.
H.bags[0].free = 0
ns.db.reserveSlots = 0
H.OpenLoot({ [1] = { link = green, quality = 2 } })
H.Check(not H.Taken(1), "no request without room")
H.Check(H.LastChat():find("no room"), "player told the item stayed for lack of room")
H.bags[0].free = 10
ns.db.reserveSlots = 4

-- Special bags take their own items.
H.bags[0].free = 0
H.bags[1] = { free = 2, family = 32 } -- herb bag
local herb = H.Item(2447, { quality = 1, family = 32 })
H.OpenLoot({ [1] = { link = herb, quality = 1 } })
-- tight (0 general slots) and not a herbalist: left for space.
H.Check(not H.Taken(1), "herb left when not a material of yours and bags are tight")
H.skills = { { name = "Herbalism" } }
H.Fire("SKILL_LINES_CHANGED")
H.OpenLoot({ [1] = { link = herb, quality = 1 } })
H.Check(H.Taken(1), "herbalist: herb goes into the herb bag")
H.bags[0].free, H.bags[1] = 10, nil

-- 8. Group roll / locked item: the window opens for the player.
H.lootFrameOpened, H.closed = 0, 0
H.OpenLoot({ [1] = { link = green, quality = 2, locked = true }, [2] = { link = grey, quality = 0 } })
H.Equal(H.lootFrameOpened, 1, "window shown for a locked item")
H.Equal(H.closed, 0, "loot left open for the player")
H.Fire("LOOT_CLOSED")
H.Check(LootFrame:IsEventRegistered("LOOT_OPENED"), "window events restored after closing")

-- 9. Master looter: items at or above the threshold go to the window.
H.lootMethod = { "master", 0 }
H.lootFrameOpened = 0
H.OpenLoot({ [1] = { link = green, quality = 2 } })
H.Equal(H.lootFrameOpened, 1, "master looter decides in the window")
H.Fire("LOOT_CLOSED")
H.lootMethod = { "freeforall" }

-- 10. Bind on pickup: the window opens so the question can be answered.
local bop = H.Item(103, { quality = 3, bind = 1 })
H.lootFrameOpened = 0
H.OpenLoot({ [1] = { link = bop, quality = 3, bind = 1 } })
H.Equal(H.lootFrameOpened, 1, "window shown for a bind-on-pickup item")
H.Fire("LOOT_CLOSED")
-- Binding not cached: the question itself opens the window.
H.items[104] = nil
local bop2 = "|Hitem:104::|h[Uncached]|h"
H.lootFrameOpened = 0
H.OpenLoot({ [1] = { link = bop2, quality = 3, bind = 1 } })
H.Advance(1)
H.Equal(H.lootFrameOpened, 1, "LOOT_BIND_CONFIRM opens the window")
H.Fire("LOOT_CLOSED")

-- 11. Price not cached yet: wait, then judge.
local slow = H.Item(105, { quality = 0, sellPrice = 1, uncached = true })
H.closed = 0
H.OpenLoot({ [1] = { link = slow, quality = 0 } })
H.Equal(#H.lootCalls, 0, "nothing decided while the price is unknown")
H.items[105].uncached = false
H.Advance(0.2)
H.Check(not H.Taken(1), "junk left once its price arrived")
H.Equal(H.closed, 1, "closed after the delayed decision")
-- Never cached: taken (never leave what cannot be judged).
local never = H.Item(106, { quality = 0, sellPrice = 1, uncached = true })
H.OpenLoot({ [1] = { link = never, quality = 0 } })
H.Advance(1)
H.Check(H.Taken(1), "an item that could not be judged is taken")
H.Fire("LOOT_CLOSED")

-- 12. A lost request is retried, then the loot closes and reports it.
H.closed = 0
H.OpenLoot({ [1] = { link = green, quality = 2, stuck = true } })
H.Equal(#H.lootCalls, 1, "first request")
H.Advance(0.5)
H.Equal(#H.lootCalls, 2, "one retry")
H.Advance(1.5)
H.Equal(H.closed, 1, "gave up and closed")
H.Check(H.LastChat():find("no room") and H.LastChat():find("Item102"), "missed item reported")

-- 13. Skinnable corpse and a skinner: everything taken.
H.skills = { { name = "Skinning" } }
H.Fire("SKILL_LINES_CHANGED")
H.units.mouseover = { guid = "Creature-0-1-2-3-4-5", dead = true, lines = { "Wolf", "Skinnable" } }
H.OpenLoot({ [1] = { link = grey, quality = 0 } })
H.Check(H.Taken(1), "skinner empties a skinnable corpse")
ns.db.gatherCorpses = false
H.OpenLoot({ [1] = { link = grey, quality = 0 } })
H.Check(not H.Taken(1), "option off: junk stays even on skinnable corpses")
ns.db.gatherCorpses = true
H.skills = { { name = "Tailoring" } }
H.Fire("SKILL_LINES_CHANGED")
H.OpenLoot({ [1] = { link = grey, quality = 0 } })
H.Check(not H.Taken(1), "not a skinner: junk stays")
-- A different corpse under the mouse does not count.
H.skills = { { name = "Skinning" } }
H.Fire("SKILL_LINES_CHANGED")
H.units.mouseover.guid = "Creature-9-9-9-9-9-9"
H.OpenLoot({ [1] = { link = grey, quality = 0 } })
H.Check(not H.Taken(1), "another corpse's tooltip is ignored")
-- Secret GUID or tooltip text (in game 2026-11-21: Lua errors while
-- looting): unknown, never compared or used as a key; the junk stays.
local SECRET = newproxy(true)
getmetatable(SECRET).__index = function() error("secret value indexed") end
_G.issecretvalue = function(value) return value == SECRET end
H.units.mouseover = { guid = SECRET, dead = true, lines = { "Wolf", "Skinnable" } }
H.OpenLoot({ [1] = { link = grey, quality = 0 } })
H.Check(not H.Taken(1), "secret corpse GUID: no gathering assumed, no error")
H.units.mouseover = { guid = "Creature-0-1-2-3-4-5", dead = true, lines = { "Wolf", SECRET } }
H.OpenLoot({ [1] = { link = grey, quality = 0 } })
H.Check(not H.Taken(1), "secret tooltip line: skipped, no error")
H.units.mouseover.lines = { SECRET, "Skinnable" }
H.OpenLoot({ [1] = { link = grey, quality = 0 } })
H.Check(H.Taken(1), "a plain line after a secret one still counts")
_G.issecretvalue = nil
H.units.mouseover = nil

-- 14. Without LOOT_READY the add-on starts on LOOT_OPENED.
ns = boot(function() H.unknownEvents.LOOT_READY = true end)
H.cvars.autoLootDefault = "0"
green = H.Item(102, { quality = 2, sellPrice = 900 })
grey = H.Item(100, { quality = 0, sellPrice = 3 })
H.loot = { [1] = { link = green, quality = 2 }, [2] = { link = grey, quality = 0 } }
H.lootCalls = {}
H.Fire("LOOT_OPENED", false)
H.Check(H.Taken(1) and not H.Taken(2), "filter works from LOOT_OPENED")
H.Equal(H.closed, 1, "and closes the loot")
H.Check(LootFrame:IsEventRegistered("LOOT_OPENED"), "window events restored")

-- 15. A rare (blue) or better item: one chime per loot, the game's "epic loot" sound.
H.sounds = {}
local blue = H.Item(200, { quality = 3, sellPrice = 5000 })
local purple = H.Item(201, { quality = 4, sellPrice = 9000 })
H.OpenLoot({ [1] = { link = green, quality = 2 }, [2] = { link = grey, quality = 0 } })
H.Equal(#H.sounds, 0, "no sound for green and grey")
H.OpenLoot({ [1] = { link = blue, quality = 3 }, [2] = { link = purple, quality = 4 } })
H.Equal(#H.sounds, 1, "one sound for two rare items")
H.Equal(H.sounds[1], 31578, "the epic loot sound")
H.Check(H.Taken(1) and H.Taken(2), "and both are taken")
H.Advance(1)
H.OpenLoot({ [1] = { link = blue, quality = 3 } })
H.Equal(#H.sounds, 2, "again on the next loot")
ns.db.rareSound = false
H.OpenLoot({ [1] = { link = blue, quality = 3 } })
H.Equal(#H.sounds, 2, "option off: silent")
ns.db.rareSound = true
ns.db.never[200] = true
H.OpenLoot({ [1] = { link = blue, quality = 3 } })
H.Equal(#H.sounds, 2, "an item on the Never list stays silent")
ns.db.never[200] = nil
H.bags = { [0] = { free = 0, family = 0 } }
H.OpenLoot({ [1] = { link = blue, quality = 3 } })
H.Equal(#H.sounds, 3, "bags full: the sound still points at it")
H.bags = { [0] = { free = 10, family = 0 } }
local fresh = H.Item(202, { quality = 3, sellPrice = 100, uncached = true })
H.OpenLoot({ [1] = { link = fresh, quality = 3 } })
H.Advance(1)
H.Equal(#H.sounds, 4, "an item not cached yet: one sound after the waits")
local before = #H.sounds
ns.Commands.Run("sound")
H.Equal(#H.sounds, before + 1, "/fji sound plays it")
ns.Commands.Run("sound off")
H.Equal(ns.db.rareSound, false, "/fji sound off")
ns.Commands.Run("sound on")
H.Equal(ns.db.rareSound, true, "/fji sound on")

-- 16. Secret values (instances, battlegrounds, combat): comparing them,
-- doing sums or string work with them or using them as keys raises an
-- error, and type() still reports the real type. Every slot value is
-- checked first and a secret one counts as unknown: the item is taken.
ns = boot()
green = H.Item(102, { quality = 2, sellPrice = 900 })
grey = H.Item(100, { quality = 0, sellPrice = 3 })
white = H.Item(101, { quality = 1, sellPrice = 10, stack = 20 })
meat = H.Item(2672, { quality = 1, stack = 10 })
local SECRET_VALUE = newproxy(true)
do
    local mt = getmetatable(SECRET_VALUE)
    local function refuse() error("secret value used") end
    for _, event in ipairs({ "__index", "__eq", "__lt", "__le", "__add", "__sub", "__mul", "__div",
                             "__mod", "__unm", "__concat", "__len", "__call" }) do
        mt[event] = refuse
    end
end
local secretChecks = 0
_G.issecretvalue = function(value)
    secretChecks = secretChecks + 1
    return rawequal(value, SECRET_VALUE)
end
local SECRET = SECRET_VALUE

-- ns.Plain: issecretvalue is asked before anything else touches the value
-- (even nil goes through it), and a failing check counts as secret.
secretChecks = 0
H.Equal(ns.Plain(nil), nil, "Plain(nil)")
H.Equal(secretChecks, 1, "nil is checked with issecretvalue too: the check comes first")
H.Check(ns.Plain(SECRET) == nil, "a secret value is nil (unknown)")
H.Equal(ns.Plain("x"), "x", "a plain value is kept")
H.Check(ns.Corpse.plain == ns.Plain, "the corpse checks use the same function")
local realCheck = _G.issecretvalue
_G.issecretvalue = function() error("check failed") end
H.Equal(ns.Plain("x"), nil, "a failing check counts as secret")
_G.issecretvalue = realCheck

local junk = H.Item(300, { quality = 0, sellPrice = 3 })      -- worthless grey: normally left
H.OpenLoot({ [1] = { link = junk, quality = 0, quantity = SECRET } })
H.Check(H.Taken(1), "secret quantity: no error, the grey is taken (unknown stack value)")
H.Fire("LOOT_CLOSED")
H.OpenLoot({ [1] = { link = junk, quality = SECRET } })
H.Check(H.Taken(1), "secret quality: no error, taken")
H.Fire("LOOT_CLOSED")
H.OpenLoot({ [1] = { link = SECRET, quality = 0 } })
H.Advance(1) -- no item ID: its price never arrives
H.Check(H.Taken(1), "secret link: no error, taken")
H.Fire("LOOT_CLOSED")
H.OpenLoot({ [1] = { link = junk, quality = 0, questID = SECRET } })
H.Check(H.Taken(1), "secret quest ID: no error, taken")
H.Fire("LOOT_CLOSED")
H.OpenLoot({ [1] = { link = junk, quality = 0, quest = SECRET } })
H.Check(H.Taken(1), "secret quest flag: no error, taken")
H.Fire("LOOT_CLOSED")
H.items[300].sellPrice = SECRET
H.OpenLoot({ [1] = { link = junk, quality = 0 } })
H.Check(H.Taken(1), "secret sell price: no error, taken")
H.Fire("LOOT_CLOSED")
H.items[300].sellPrice = 3
H.bags[0].free = SECRET -- would be "few slots left" if it were read as 0
H.OpenLoot({ [1] = { link = white, quality = 1 } })
H.Check(H.Taken(1), "secret free bag slots: no limit applied, white taken")
H.Fire("LOOT_CLOSED")
H.bags[0].free = 10
H.bagCount[2672] = SECRET
H.OpenLoot({ [1] = { link = meat, quality = 1 } })
H.Check(H.Taken(1), "secret bag count: no error, taken")
H.Fire("LOOT_CLOSED")
H.bagCount[2672] = nil
-- Secret slot count: the add-on stays out of the way and the game's window opens.
local realCount = _G.GetNumLootItems
_G.GetNumLootItems = function() return SECRET end
H.lootFrameOpened, H.closed = 0, 0
H.OpenLoot({ [1] = { link = junk, quality = 0 } })
H.Equal(#H.lootCalls, 0, "secret slot count: nothing requested")
H.Equal(H.closed, 0, "secret slot count: loot left open")
H.Equal(H.lootFrameOpened, 1, "secret slot count: the game's window opens")
H.Fire("LOOT_CLOSED")
_G.GetNumLootItems = realCount
H.Equal(#ns.errors, 0, "no error was raised by any secret value")
H.Check(not H.LastChat():find("went wrong"), "nothing to tell the player")
H.lootFrameOpened, H.closed = 0, 0
H.OpenLoot({ [1] = { link = junk, quality = 0 } })
H.Check(not H.Taken(1) and H.closed == 1, "plain values again: junk stays, loot closed")
_G.issecretvalue = nil

-- 17. An error inside the loot flow: Blizzard's window is given back so the
-- player can loot by hand, the state is reset, the error is kept and told
-- once, and the next loot is filtered again. Nothing reaches the game's
-- error window (here: the event would raise out of H.Fire).
local function told()
    local n = 0
    for _, line in ipairs(H.chat) do if line:find("went wrong") then n = n + 1 end end
    return n
end
local realDecide = ns.Rules.Decide
ns.Rules.Decide = function() error("boom in the rules") end
H.lootFrameOpened, H.closed = 0, 0
H.OpenLoot({ [1] = { link = green, quality = 2 }, [2] = { link = grey, quality = 0 } })
ns.Rules.Decide = realDecide
H.Equal(H.lootFrameOpened, 1, "error while judging: the loot window opens")
H.Equal(H.closed, 0, "error while judging: loot left to the player")
H.Check(LootFrame:IsEventRegistered("LOOT_OPENED"), "window events handed back")
H.Equal(ns.Looter.state.open, false, "loot state reset")
H.Equal(#ns.errors, 1, "error kept")
H.Check(ns.errors[1].message:find("boom in the rules"), "with its message")
H.Equal(told(), 1, "player told once")
H.Fire("LOOT_CLOSED")
H.lootFrameOpened, H.closed = 0, 0
H.OpenLoot({ [1] = { link = green, quality = 2 }, [2] = { link = grey, quality = 0 } })
H.Check(H.Taken(1) and not H.Taken(2) and H.closed == 1 and H.lootFrameOpened == 0, "next loot filtered again")

-- Error in the report at LOOT_CLOSED: the state was already reset.
local realRefresh = ns.UI.Refresh
ns.UI.Refresh = function() error("boom in the report") end
H.OpenLoot({ [1] = { link = green, quality = 2 }, [2] = { link = grey, quality = 0 } })
ns.UI.Refresh = realRefresh
H.Equal(#ns.errors, 2, "report error kept")
H.Equal(ns.Looter.state.open, false, "report error: loot state not left open")
H.Check(LootFrame:IsEventRegistered("LOOT_OPENED"), "report error: window events handed back")
H.Equal(told(), 1, "still told only once")
H.lootFrameOpened, H.closed = 0, 0
H.OpenLoot({ [1] = { link = green, quality = 2 }, [2] = { link = grey, quality = 0 } })
H.Check(H.Taken(1) and not H.Taken(2) and H.closed == 1, "next loot filtered after a report error")

-- Error in a timer (the retry of a lost request), after LOOT_OPENED: the
-- hidden window is shown through Blizzard's own handler.
local realLootSlot = _G.LootSlot
H.lootFrameOpened, H.closed = 0, 0
H.OpenLoot({ [1] = { link = green, quality = 2, stuck = true } })
_G.LootSlot = function() error("boom in the retry") end
H.Advance(0.5)
_G.LootSlot = realLootSlot
H.Equal(#ns.errors, 3, "timer error kept")
H.Equal(H.lootFrameOpened, 1, "timer error: the loot window is shown")
H.Equal(ns.Looter.state.open, false, "timer error: loot state reset")
H.Advance(2)
H.Equal(H.closed, 0, "the give-up timer of that loot does nothing")
H.Fire("LOOT_CLOSED")
H.lootFrameOpened, H.closed = 0, 0
H.OpenLoot({ [1] = { link = green, quality = 2 }, [2] = { link = grey, quality = 0 } })
H.Check(H.Taken(1) and not H.Taken(2) and H.closed == 1 and H.lootFrameOpened == 0, "next loot filtered after a timer error")

-- Errors outside the loot flow are caught too, and the list stays short.
local realScan = ns.Professions.Scan
ns.Professions.Scan = function() error("boom in the scan") end
for _ = 1, 30 do H.Fire("SKILL_LINES_CHANGED") end
ns.Professions.Scan = realScan
H.Equal(#ns.errors, 20, "at most 20 errors kept")
H.Equal(ns.errors[20].where, "SKILL_LINES_CHANGED", "the newest kept last")
H.Equal(told(), 1, "one chat line per login")

H.Done("test_looter")
