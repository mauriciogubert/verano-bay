--!strict
-- Persistence settings. Bump schemaVersion with every SaveData change (see Logic/MigrationSteps).
return {
	schemaVersion = 1,
	receiptHistory = 50, -- PurchaseIds kept for idempotent receipts
	storeName = "PlayerData",
}
