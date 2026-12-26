--!strict
-- What a company name may look like. Whether its words are allowed is Roblox's decision (CompanySystem.rename).

local CompanyName = {
	MIN = 3,
	MAX = 24,
}

-- The name on the sign of a company that has none of its own.
function CompanyName.default(displayName: string): string
	return `{displayName}'s Moving Co.`
end

-- The name without needless spaces, "" to go back to the default one, or nil when it can't be used.
function CompanyName.clean(text: string): string?
	if #text > CompanyName.MAX * 4 or utf8.len(text) == nil or string.find(text, "%c") then
		return nil
	end
	local name = string.gsub(string.match(text, "^%s*(.-)%s*$") or "", "%s+", " ")
	local length = utf8.len(name) or 0
	return if length == 0 or (length >= CompanyName.MIN and length <= CompanyName.MAX) then name else nil
end

return CompanyName
