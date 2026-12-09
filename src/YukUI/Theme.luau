--[[ Paletas de Yuk UI. Los widgets se repintan al cambiar de tema. ]]

local Signal = require(script.Parent.Signal)

local Theme = {}
Theme.__index = Theme

local function tokens(overrides)
	local base = {
		bg = Color3.fromRGB(8, 9, 12),
		surface = Color3.fromRGB(16, 19, 24),
		surfaceAlt = Color3.fromRGB(22, 26, 33),
		stroke = Color3.fromRGB(42, 50, 62),
		accent = Color3.fromRGB(140, 220, 255),
		accentSoft = Color3.fromRGB(44, 92, 122),
		text = Color3.fromRGB(236, 243, 250),
		textMuted = Color3.fromRGB(124, 138, 156),
		ok = Color3.fromRGB(116, 226, 166),
		warn = Color3.fromRGB(246, 200, 116),
		danger = Color3.fromRGB(255, 118, 130),
		radius = 8,
		windowRadius = 14,
		transparency = 0.06,
		font = Enum.Font.GothamMedium,
		fontBold = Enum.Font.GothamBold,
	}
	for key, value in overrides do base[key] = value end
	return base
end

local PALETTES = {
	dark = tokens({}),
	midnight = tokens({
		bg = Color3.fromRGB(4, 6, 14),
		surface = Color3.fromRGB(11, 14, 26),
		surfaceAlt = Color3.fromRGB(17, 22, 38),
		accent = Color3.fromRGB(126, 176, 255),
	}),
	light = tokens({
		bg = Color3.fromRGB(244, 246, 249),
		surface = Color3.fromRGB(255, 255, 255),
		surfaceAlt = Color3.fromRGB(233, 237, 243),
		stroke = Color3.fromRGB(205, 212, 222),
		accent = Color3.fromRGB(28, 120, 176),
		accentSoft = Color3.fromRGB(178, 213, 235),
		text = Color3.fromRGB(20, 24, 30),
		textMuted = Color3.fromRGB(108, 118, 132),
		transparency = 0.02,
	}),
}
PALETTES.white = PALETTES.light

local ALIASES = { white = "light", night = "dark" }

function Theme.new(name)
	local instance = setmetatable({
		Changed = Signal.new(),
		Name = "dark",
		Tokens = PALETTES.dark,
	}, Theme)
	instance:Apply(name or "dark")
	return instance
end

function Theme:Apply(name)
	local key = ALIASES[name or ""] or name or "dark"
	local palette = PALETTES[key]
	if not palette then palette = PALETTES.dark; key = "dark" end
	self.Name = key
	self.Tokens = palette
	self.Changed:Fire(palette)
end

function Theme:Get(key)
	return self.Tokens[key]
end

function Theme:Destroy()
	self.Changed:Clear()
end

return Theme
