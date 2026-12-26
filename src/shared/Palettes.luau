--!strict
export type Palette = { wall: Color3, floor: Color3, a: Color3, b: Color3, top: Color3, low: Color3, ambient: Color3 }
local rgb = Color3.fromRGB
local palettes: { [string]: Palette } = {
	sunset = { wall = rgb(72, 58, 98), floor = rgb(48, 42, 70), a = rgb(255, 82, 60), b = rgb(119, 247, 226), top = rgb(30, 14, 62), low = rgb(255, 104, 66), ambient = rgb(128, 104, 142) },
	cyan = { wall = rgb(36, 82, 100), floor = rgb(28, 50, 66), a = rgb(80, 236, 255), b = rgb(255, 92, 160), top = rgb(8, 18, 42), low = rgb(36, 132, 156), ambient = rgb(96, 132, 146) },
	violet = { wall = rgb(66, 48, 104), floor = rgb(40, 34, 68), a = rgb(190, 110, 255), b = rgb(150, 255, 170), top = rgb(12, 8, 36), low = rgb(130, 60, 170), ambient = rgb(108, 96, 146) },
	amber = { wall = rgb(108, 66, 50), floor = rgb(64, 46, 46), a = rgb(255, 190, 74), b = rgb(255, 86, 70), top = rgb(48, 14, 34), low = rgb(255, 160, 72), ambient = rgb(142, 112, 104) },
	static = { wall = rgb(92, 96, 110), floor = rgb(50, 52, 62), a = rgb(255, 60, 46), b = rgb(240, 244, 255), top = rgb(12, 12, 18), low = rgb(150, 24, 34), ambient = rgb(118, 116, 128) },
}
return palettes
