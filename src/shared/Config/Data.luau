--!strict
return {
	schemaVersion = 2, -- v2 adds ammo (Phase 3)
	receiptHistory = 50,
	storeName = "PlayerData",
	-- Starting a session gives up after this many seconds (ProfileStore's own default).
	loadTimeoutSeconds = 120,
}
