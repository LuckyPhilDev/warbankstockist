## [Unreleased]

### Fixed
- **Stuck bank slots** A Warband Bank slot the server never unlocks no longer holds up the whole bank queue. The restock now stops after five seconds and tells you.
- **Deposits** Moving or sorting items while a deposit is running no longer risks depositing whatever landed in the same bag slot, and closing the bank stops the deposit.
- **Closing the bank** Closing and reopening the bank quickly no longer leaves the old deposit or restock running beside the new one, and an item you pick up yourself during a run is left alone.
- **/wbdeposit** Only says it deposited an item when it did, and takes an item link as well as an item ID.
- **Warbound gear quality** A warbound set that takes no armor or weapons no longer lowers the quality floor of the sets that do, and one with nothing ticked no longer undoes the items your other sets leave out.
- **Auction House restock** If the price changes after the Restock button shows it, the button asks for the new price instead of buying.
- **Item amounts** An amount typed in a set's list but not saved with Enter goes back to the saved amount when you click away, so the list always shows what the bank will use.
- **Character names** Showing a character's class color no longer writes to a global Blizzard's own interface uses.

## [2.5.3] - 2026-12-02

### Improved
- **Patch 12.1.7** Updated for the new game patch, so the addon loads without being flagged out of date.

## [2.5.2] - 2026-11-14

### Improved
- **Looting in the open world** Picking up items no longer hitches when you have stock sets, as only sets with a low-stock warning are checked on each loot.

## [2.5.1] - 2026-11-01

### Improved
- **Bank runs** The low-stock count and reminder rows update once a bank run finishes instead of after every stack it moves, so runs stay smooth.
- **Bank drop drawer** The Warband Bank drop drawer only watches your cursor while the bank is open, so dragging spells and items elsewhere costs nothing.

## [2.5.0] - 2026-10-26

### Added
- **Wago Addons** Warband Stockist is now published on Wago Addons too, so you can install and update it with the Wago app.

### Improved
- **Deposits** Items now go into the Warband Bank tab whose filters match them, and into a stack they fit into whole.
