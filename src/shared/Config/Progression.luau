--!strict
-- Rank and XP (GAME_PROMPT 7.9). XP to reach the next rank = base + perRank * rank.
return {
	maxRank = 100,
	base = 250,
	perRank = 50,
	-- XP per source.
	xp = {
		CornerStore = 100,
		Jewelry = 300,
		ArmoredTruck = 300,
		Bank = 600,
		EvadePerLevel = 50, -- x Heat level when Heat is evaded
		ArrestPerHeat = 150, -- player cops, Phase 4
		RaceWin = 200,
	},
}
