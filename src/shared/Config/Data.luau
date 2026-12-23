--!strict
return {
	schemaVersion = 3, -- v2 adds ammo (Phase 3), v3 the inventory
	receiptHistory = 50,
	storeName = "PlayerData",
	-- Starting a session gives up after this many seconds (ProfileStore's own default).
	loadTimeoutSeconds = 120,
}
