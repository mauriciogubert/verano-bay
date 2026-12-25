--!strict
return {
	schemaVersion = 5, -- v2 adds ammo (Phase 3), v3 the inventory, v4 the stash instead of bag slots, v5 drops ranks and XP
	receiptHistory = 50,
	storeName = "PlayerData",
	-- Starting a session gives up after this many seconds (ProfileStore's own default).
	loadTimeoutSeconds = 120,
}
