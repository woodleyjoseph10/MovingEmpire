--!strict
-- The player's language, where Roblox's own translation does not reach. Roblox translates a text on the screen when the
-- whole of it is in the game's list (docs/LANGUAGES.md); a line joined from several texts, or a title drawn letter by
-- letter, is never in that list. Those ask here first, piece by piece.

local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local RETRY_SECONDS = 5

local Language = {}

local translator: Translator? = nil

local player = Players.LocalPlayer
if player then -- nil on the server, where the unit tests load screens
	task.spawn(function()
		for _ = 1, 5 do
			local ok, found = pcall(function(): Translator
				return LocalizationService:GetTranslatorForPlayerAsync(player)
			end)
			if ok then
				translator = found
				return
			elseif RunService:IsStudio() then
				-- A place that is not published has no online list: take the one in the place, for tests.
				local list = LocalizationService:FindFirstChildOfClass("LocalizationTable")
				translator = if list then list:GetTranslator(player.LocaleId) else nil
				return
			end
			task.wait(RETRY_SECONDS)
		end
	end)
end

-- `source` in the player's language, or as it is when there is no translation.
function Language.text(source: string): string
	local now = translator
	if now == nil or source == "" then
		return source
	end
	local ok, translated = pcall(function(): string
		return now:Translate(game, source)
	end)
	return if ok and translated ~= "" then translated else source
end

-- Every part in the player's language, in one line.
function Language.join(parts: { string }, separator: string): string
	local translated: { string } = {}
	for index, part in parts do
		translated[index] = Language.text(part)
	end
	return table.concat(translated, separator)
end

-- The pieces a title is drawn in, one by one: its letters. Arabic, Hindi and Thai letters change shape next to each
-- other, so a title in those scripts is one piece.
function Language.letters(text: string): { string }
	for _, code in utf8.codes(text) do
		if code >= 0x0590 and code <= 0x0E7F then
			return { text }
		end
	end
	local letters: { string } = {}
	for first, last in utf8.graphemes(text) do
		table.insert(letters, string.sub(text, first, last))
	end
	return letters
end

-- About how wide `text` is in a display font, in text sizes. Chinese, Japanese and Korean letters are square.
function Language.width(text: string): number
	local width = 0
	for _, code in utf8.codes(text) do
		width += if code >= 0x1100 then 1.02 else 0.64
	end
	return width
end

return Language
