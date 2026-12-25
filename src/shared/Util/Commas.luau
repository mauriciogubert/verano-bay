--!strict
-- "$5000" -> "$5,000" wherever it stands in a text.
return function(text: string): string
	return (
		string.gsub(text, "%$(%d%d%d%d+)", function(digits: string): string
			local out = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
			return "$" .. (string.gsub(out, "^,", ""))
		end)
	)
end
