--!strict
-- Persistence settings. Bump schemaVersion with every SaveData change (see Logic/MigrationSteps).
return {
	schemaVersion = 1,
	receiptHistory = 50, -- PurchaseIds kept for idempotent receipts
	storeName = "PlayerData",
	loadTimeoutSeconds = 120, -- give up starting a session after this (ProfileStore's own default, which Cancel turns off)
}
