-- Options window (UI/Options.lua).
local H = dofile("tests/harness/wow.lua")
local ns = H.Boot()
local UI = ns.UI
SlashCmdList.FOREVERJUNKITEMS("")
H.Check(UI.IsShown(), "/fji opens the options")
H.Check(H.createdNames.ForeverJunkItemsOptions, "named window for Esc to close")
H.Equal(UISpecialFrames[1], "ForeverJunkItemsOptions", "closes with Esc")

-- Grey value steps.
H.Equal(UI.StepGrey(500, 1), 1000, "5s -> 10s")
H.Equal(UI.StepGrey(500, -1), 200, "5s -> 2s")
H.Equal(UI.StepGrey(0, -1), 0, "floor at 0")
H.Equal(UI.StepGrey(50000, 1), 50000, "ceiling at 5g")
H.Equal(UI.StepGrey(750, 1), 1000, "an odd saved value moves to the next step")

local win = ForeverJunkItemsOptions

-- Status card and main switch.
H.Equal(win.statusTitle.text, "Looting for you", "status card when on")
H.Check(win.enabledSwitch.on, "main switch on")
win.enabledSwitch.scripts.OnClick(win.enabledSwitch)
H.Check(not ns.db.enabled, "main switch turns the filter off")
H.Equal(win.statusTitle.text, "Filter off: the game's Auto Loot is used", "status card when off")
win.enabledSwitch.scripts.OnClick(win.enabledSwitch)
H.Check(ns.db.enabled, "main switch turns the filter back on")
H.Check(win.summary.text:find("Left behind this session: 0 items", 1, true), "session summary")
H.Check(win.professions.text:find("^Your professions: none found yet"), "footer hint without professions")

-- Drag an item onto the Always box.
H.Item(600, { name = "Wool Cloth", quality = 1 })
H.cursor = 600
win.drops.always.scripts.OnReceiveDrag(win.drops.always)
H.Check(ns.db.always[600], "dropped item added")
H.Equal(H.cursor, nil, "cursor cleared after the drop")
local ids = UI.Sorted({ [3] = true, [1] = true, [2] = true })
H.Equal(table.concat(ids, ","), "1,2,3", "lists sorted by item number")

-- Rows: name in quality colour, the cross removes the item.
local card = win.lists.always
H.Check(card.rows[1].shown and card.rows[1].label.text == "|cffffffffWool Cloth|r", "item row with coloured name")
H.Check(not card.rows[2].shown, "unused rows hidden")
H.Equal(win.lists.never.note.text, "Empty: drag an item from your bags onto the box.", "empty list text")
card.rows[1].remove.scripts.OnClick(card.rows[1].remove)
H.Check(not ns.db.always[600], "cross removes the item")
H.Check(not card.rows[1].shown, "row hidden after removal")

-- More entries than rows: the last line counts the rest.
for id = 1, UI.LIST_ROWS + 2 do ns.db.never[id] = true end
UI.Refresh()
H.Equal(win.lists.never.note.text, "and 3 more (/fji remove <item>)", "overflow line")
H.Check(win.lists.never.rows[UI.LIST_ROWS - 1].shown and not win.lists.never.rows[UI.LIST_ROWS].shown,
    "overflow line takes the last row")
H.Done("test_options")
