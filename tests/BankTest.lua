-- Runs the bank code against a small simulated client: bags and bank tabs with
-- real stacks, a cursor, and a clock that C_Timer steps through.
-- luacheck: globals C_Item GetItemCount C_Bank C_Container C_Timer C_AuctionHouse ItemLocation FlagsUtil Enum LuckyLog LuckyUtils
-- luacheck: globals LuckyBankRun LuckyItem LuckyUI NUM_BAG_SLOTS LE_EXPANSION_LEVEL_CURRENT GetCursorInfo ClearCursor PutItemInBackpack
-- luacheck: globals GetMoney GetMoneyString GameTooltip AuctionHouseFrame CreateFrame SlashCmdList WarbandStockist_Commands print
-- luacheck: globals UnitFullName UnitName GetRealmName UnitLevel

local passed = 0
local function check(label, actual, expected)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)), 2)
    end
    passed = passed + 1
end

local realPrint, printed = print, {}
function print(...) printed[#printed + 1] = table.concat({ ... }, " ") end
local function said(text)
    for _, line in ipairs(printed) do
        if line:find(text, 1, true) then return true end
    end
    return false
end

-- Clock ----------------------------------------------------------------------
local now, timers = 0, {}
C_Timer = { After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn, order = #timers } end }
local function run(seconds)
    local stop = now + seconds
    while true do
        table.sort(timers, function(a, b)
            if a.at ~= b.at then return a.at < b.at end
            return a.order < b.order
        end)
        if not timers[1] or timers[1].at > stop then break end
        local timer = table.remove(timers, 1)
        now = timer.at
        timer.fn()
    end
    now = stop
end

-- Containers -----------------------------------------------------------------
local MAX_STACK, TAB = 20, 13
local containers, cursor
local function reset()
    containers = { [0] = { slots = 4 }, [TAB] = { slots = 4 } }
    cursor, printed, timers = nil, {}, {}
end
local function put(bag, slot, itemID, count, fields)
    local info = { itemID = itemID, stackCount = count, isBound = false, quality = 3 }
    for key, value in pairs(fields or {}) do info[key] = value end
    containers[bag][slot] = info
end
local function count(bag, itemID)
    local total = 0
    for slot = 1, containers[bag].slots do
        local info = containers[bag][slot]
        if info and info.itemID == itemID then total = total + info.stackCount end
    end
    return total
end
local function freeSlots(bag)
    local free = {}
    for slot = 1, containers[bag] and containers[bag].slots or 0 do
        if not containers[bag][slot] then free[#free + 1] = slot end
    end
    return free
end

C_Container = {
    GetContainerNumSlots = function(bag) return containers[bag] and containers[bag].slots or 0 end,
    GetContainerItemInfo = function(bag, slot) return containers[bag] and containers[bag][slot] end,
    GetContainerFreeSlots = freeSlots,
    SplitContainerItem = function(bag, slot, amount)
        cursor = { itemID = containers[bag][slot].itemID, count = amount, bag = bag, slot = slot }
    end,
    PickupContainerItem = function(bag, slot)
        local target = containers[bag][slot]
        if not cursor then
            if target then cursor = { itemID = target.itemID, count = target.stackCount, bag = bag, slot = slot } end
            return
        end
        local moved = target and math.min(cursor.count, MAX_STACK - target.stackCount) or cursor.count
        if target then target.stackCount = target.stackCount + moved else put(bag, slot, cursor.itemID, moved) end
        local source = containers[cursor.bag][cursor.slot]
        source.stackCount = source.stackCount - moved
        if source.stackCount == 0 then containers[cursor.bag][cursor.slot] = nil end
        cursor.count = cursor.count - moved
        if cursor.count == 0 then cursor = nil end
    end,
    UseContainerItem = function(bag, slot)
        local free = freeSlots(0)[1]
        if free then containers[0][free], containers[bag][slot] = containers[bag][slot], nil end
    end,
}
function GetCursorInfo() if cursor then return "item", cursor.itemID end end
function ClearCursor() cursor = nil end
function PutItemInBackpack() end
ItemLocation = { CreateFromBagAndSlot = function(_, bag, slot) return { bag = bag, slot = slot } end }
NUM_BAG_SLOTS, LE_EXPANSION_LEVEL_CURRENT = 0, 11

local flags = { ExpansionCurrent = 1, ExpansionLegacy = 2, ClassEquipment = 4, ClassConsumables = 8,
    ClassProfessionGoods = 16, ClassReagents = 32, ClassJunk = 64 }
Enum = {
    BankType = { Account = 2 }, BagIndex = { ReagentBag = 5 }, BagSlotFlags = flags,
    ItemQuality = { Poor = 0 },
    ItemClass = { Armor = 4, Weapon = 2, Consumable = 0, Tradegoods = 7, Container = 1, Profession = 19, Gem = 3 },
    ItemBind = { None = 0, OnEquip = 2, OnUse = 3 },
}
FlagsUtil = { IsSet = function(value, flag) return value & flag ~= 0 end }
C_Bank = {
    FetchPurchasedBankTabIDs = function() return { TAB } end,
    FetchPurchasedBankTabData = function() return { { ID = TAB, depositFlags = 0 } } end,
    IsItemAllowedInBankType = function(_, location)
        return not containers[location.bag][location.slot].soulbound
    end,
    CanViewBank = function() return true end,
}
C_Item = {
    GetItemCount = function(itemID, _, _, _, withBank)
        return count(0, itemID) + (withBank and count(TAB, itemID) or 0)
    end,
    GetItemMaxStackSizeByID = function() return MAX_STACK end,
    -- Quality 3, class 0, bind type none.
    GetItemInfo = function(itemID)
        return "Item " .. itemID, nil, 3, nil, nil, nil, nil, nil, nil, nil, nil, 0, 0, 0, 11, nil, false
    end,
    GetItemInfoInstant = function(itemID) return itemID, nil, nil, nil, nil, 0 end,
    GetItemNameByID = function(itemID) return "Item " .. itemID end,
}

-- Library stand-ins ----------------------------------------------------------
LuckyLog = { New = function() return function() end end }
LuckyUtils = { CharacterKey = function() return "Main-Area52" end, Debounced = function(_, fn) return fn end }
LuckyStrings = { New = function(_, strings) return strings end }
LuckyItem = { GetMany = function(_, _, fn) fn() end }
SlashCmdList = {}
local bankEvent
CreateFrame = function()
    return { RegisterEvent = function() end, SetScript = function(_, _, fn) bankEvent = fn end }
end
local job
local function newJob()
    job = { ticks = 0, done = 0 }
    function job:Tick() self.ticks = self.ticks + 1 end
    function job:After(delay, fn) C_Timer.After(delay, function() if self.done == 0 then fn() end end) end
    function job:Done() self.done = self.done + 1 end
    return job
end
LuckyBankRun = { Queue = function(_, spec) spec.run(newJob(), spec.plan()) end }

WarbandStorage, WarbandStockistDB = nil, nil
for _, name in ipairs({ "Strings", "StockRules", "StandardItems", "StandardSets", "Sets", "common-utils", "utils",
    "inventory", "bank", "deposit-commands" }) do
    dofile("src/" .. name .. ".lua")
end
WarbandStorage.Settings = { Refresh = function() end }
local Sets, S = WarbandStorage.Sets, WarbandStorage.Strings
WarbandStockistDB = { sets = {}, characters = { ["Main-Area52"] = { sets = {} } }, reserves = {}, ignoredCharacters = {} }

local POTION, FLASK = 101, 102
local set = Sets:Create("Raid")
Sets:SetEveryCharacter(set.id, true)
Sets:SetItem(set.id, POTION, 15)

-- Restock and deposit ---------------------------------------------------------
reset()
put(0, 1, POTION, 5)
put(TAB, 1, POTION, 20)
WarbandStorage:RunWithdrawPlan(WarbandStorage:PlanRestock(), newJob())
run(30)
check("restock fills the bags to the set's amount", count(0, POTION), 15)
check("and leaves the rest in the bank", count(TAB, POTION), 10)
check("and finishes once", job.done, 1)

Sets:SetReserve(POTION, 18)
reset()
put(TAB, 1, POTION, 20)
WarbandStorage:RunWithdrawPlan(WarbandStorage:PlanRestock(), newJob())
run(30)
check("a reserve stays in the bank", count(TAB, POTION), 18)
Sets:RemoveReserve(POTION)

reset()
put(0, 1, POTION, 20)
put(0, 2, POTION, 7)
put(TAB, 1, POTION, 18)
WarbandStorage:ProcessDepositQueue(WarbandStorage:PlanExcessDeposits(), 1, newJob())
run(30)
check("a deposit keeps the set's amount", count(0, POTION), 15)
check("and banks the extras", count(TAB, POTION), 30)
check("and finishes once", job.done, 1)

-- A slot the server never unlocks must not hold up every other addon's jobs.
reset()
put(TAB, 1, POTION, 20, { isLocked = true })
WarbandStorage:RunWithdrawPlan(WarbandStorage:PlanRestock(), newJob())
run(60)
check("a slot stuck before its turn ends the run", job.done, 1)
check("and says so", said(S.bank.stuck), true)

-- A slot that is only busy for a moment is waited for.
reset()
put(TAB, 1, POTION, 20, { isLocked = true })
WarbandStorage:RunWithdrawPlan(WarbandStorage:PlanRestock(), newJob())
run(1)
containers[TAB][1].isLocked = false
run(30)
check("a slot busy for a moment is still used", count(0, POTION), 15)

-- The bags can change between planning a deposit and making it.
reset()
put(0, 1, FLASK, 3)
WarbandStorage:TryDepositItem(FLASK, 3, function() end)
put(0, 1, POTION, 1)
run(30)
check("another item moved into the slot stays in the bags", count(0, POTION), 1)

reset()
put(0, 1, FLASK, 3)
local canView = C_Bank.CanViewBank
WarbandStorage:TryDepositItem(FLASK, 3, function() end)
C_Bank.CanViewBank = function() return false end
cursor = { itemID = POTION, count = 1, bag = 0, slot = 2 }
run(30)
C_Bank.CanViewBank = canView
check("closing the bank stops the deposit", count(0, FLASK), 3)
check("and leaves the player's cursor alone", GetCursorInfo(), "item")

-- The player takes something else in hand while a stack is on its way.
reset()
put(0, 1, FLASK, 3)
put(0, 2, POTION, 1)
WarbandStorage:TryDepositItem(FLASK, 3, function() end)
run(0.15)
cursor = { itemID = POTION, count = 1, bag = 0, slot = 2 }
run(30)
check("an item the player picked up is not put in the bank", count(TAB, POTION), 0)

-- The bank closes and opens again between two steps, so it looks open throughout.
reset()
put(0, 1, FLASK, 3)
put(0, 2, FLASK, 4)
WarbandStorage:TryDepositItem(FLASK, 7, function() end)
run(0.15)
bankEvent(nil, "BANKFRAME_CLOSED")
run(30)
check("a deposit from before the bank closed does not carry on", count(TAB, FLASK), 0)
check("and leaves nothing in hand", GetCursorInfo(), nil)

reset()
put(TAB, 1, POTION, 20)
WarbandStorage:RunWithdrawPlan(WarbandStorage:PlanRestock(), newJob())
cursor = nil
bankEvent(nil, "BANKFRAME_CLOSED")
cursor = { itemID = FLASK, count = 1, bag = TAB, slot = 1 }
run(30)
check("a restock from before the bank closed leaves the cursor alone", select(2, GetCursorInfo()), FLASK)

-- /wbdeposit ------------------------------------------------------------------
local success = S.commands.depositSuccess:format("Item " .. FLASK)
reset()
put(0, 1, FLASK, 3)
SlashCmdList.WBDEPOSIT(tostring(FLASK))
run(30)
check("the command deposits one", count(TAB, FLASK), 1)
check("and says so", said(success), true)

reset()
put(0, 1, FLASK, 3)
SlashCmdList.WBDEPOSIT("|cff0070dd|Hitem:" .. FLASK .. "::::|h[Flask]|h|r")
run(30)
check("the command takes an item link", count(TAB, FLASK), 1)

reset()
SlashCmdList.WBDEPOSIT(tostring(FLASK))
run(30)
check("nothing to deposit is not a success", said(success), false)
check("and is reported", said("Item " .. FLASK), true)
check("and the job still ends", job.done, 1)

reset()
put(0, 1, FLASK, 3)
for slot = 1, 4 do put(TAB, slot, POTION, 20) end
SlashCmdList.WBDEPOSIT(tostring(FLASK))
run(30)
check("a full bank is not a success", said(success), false)
check("and keeps the item", count(0, FLASK), 3)

-- Restock button at the Auction House -----------------------------------------
local handler, onClick
local started, confirmed = 0, 0
CreateFrame = function()
    return { RegisterEvent = function() end, SetScript = function(_, _, fn) handler = fn end }
end
LuckyUI = {
    C = { textMuted = { 1, 1, 1 } },
    SideColumn = function()
        return { AddButton = function()
            return { SetScript = function(_, _, fn) onClick = fn end, Show = function() end, Hide = function() end }
        end }
    end,
}
GameTooltip = { IsOwned = function() return false end }
function GetMoney() return 1000000 end
function GetMoneyString(copper) return tostring(copper) end
C_AuctionHouse = {
    StartCommoditiesPurchase = function() started = started + 1 end,
    ConfirmCommoditiesPurchase = function() confirmed = confirmed + 1 end,
    CancelCommoditiesPurchase = function() end,
}
dofile("src/AuctionHouse.lua")
reset()
handler(nil, "AUCTION_HOUSE_SHOW")
onClick()
handler(nil, "COMMODITY_PRICE_UPDATED", 10, 150)
check("the price is announced before any gold moves", said("150") and confirmed == 0, true)
handler(nil, "COMMODITY_PRICE_UPDATED", 10, 150)
onClick()
check("the second click buys at that price", confirmed, 1)
handler(nil, "COMMODITY_PURCHASE_FAILED")

onClick()
handler(nil, "COMMODITY_PRICE_UPDATED", 10, 150)
handler(nil, "COMMODITY_PRICE_UPDATED", 90, 1350)
onClick()
check("a price that moved is not bought blind", confirmed, 1)
check("the next click asks for the price again", started, 3)

print = realPrint
print(string.format("%d Bank tests passed", passed))
