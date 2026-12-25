--!strict
-- Hair colors. Hair and beards from the Marketplace come painted; here they all lose their paint and take one of these.
-- TWINS: things in Config.Wardrobe that were only another color of the same cut. They stay (somebody may own one), but
-- nobody is offered the same cut twice.

local HairColors = {}

HairColors.LIST = {
	"#1b1716",
	"#2e211b",
	"#4a3022",
	"#6b4630",
	"#8a5a36",
	"#a8784a",
	"#cfa566",
	"#ead3a0",
	"#8c3a1e",
	"#c2571f",
	"#8d8b8a",
	"#e8e6e2",
	"#b3202c",
	"#e5649f",
	"#6b3fa8",
	"#2f62c9",
	"#2f9a5c",
}
HairColors.DEFAULT = "#4a3022"
-- Something bought by its id may also keep the paint it came with.
HairColors.OWN = "own"
-- What people on the street have, the common ones more than once.
HairColors.NATURAL = {
	"#1b1716",
	"#1b1716",
	"#1b1716",
	"#2e211b",
	"#2e211b",
	"#2e211b",
	"#4a3022",
	"#4a3022",
	"#6b4630",
	"#8a5a36",
	"#a8784a",
	"#cfa566",
	"#ead3a0",
	"#8c3a1e",
	"#c2571f",
	"#8d8b8a",
}

HairColors.twins = {} :: { [string]: boolean }
local TWINS =
	"ha301818464 braidsblack braidsred braidsbrown ha14815761 ha13476917 ha293316608 ha417457909 actionblonde actionbrown bunblonde bunauburn longblack straightred ha727320877 ha878922157 ha365632597 tailblonde tailred wavyblack wavyblonde sleekbrown sleekblonde ha62724852 ha301819845 afrored afrobrown afroblonde shortbrown shortblonde shortred curlsred curlsbrown curlsblonde fringebrown fringered fringeblonde spikesblack ha233615637 ha3185830268 ha376805560 ha15442826217 ha15442710926 ha4935029747 ha6026456165 ha7062039086 ha4685691433 ha4708265828 ha99506103723523 ha5355336282 ha6187500468 ha6128258377 ha6128348357 ha6128266797 ha6128235287 ha6187518199 ha6128331397 ha6098012118 ha6187511072 ha6187505011 ha6128305988 ha6471990109 ha7544618619 ha6471994826 ha5860180256 ha5860187340 ha5832723245 ha1678342350 ha1974977753 ha4602272400 ha104305206228066 ha113047750922798 ha11748925327 ha8863068753 ha7544747787 ha7544759285 ha7544751537 ha7544744326 ha9128875127 ha7441942522 ha8596216247 ha76059443 ha6536243519 ha185812332 ha846803597 ha1033117580 be4124765627 be4940496302 be5574909496 be4940434834 be6276636425 be12967482479 be4531092806"
for key in string.gmatch(TWINS, "%S+") do
	HairColors.twins[key] = true
end

return HairColors
