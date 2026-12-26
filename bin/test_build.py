"""Builds build/test.rbxl: the game plus a bot that plays it. Never publish this file."""
import json, pathlib, shutil, subprocess, sys
start = sys.argv[1] if len(sys.argv) > 1 else "1"
root = pathlib.Path(__file__).resolve().parent.parent
work = root / "build/test"
shutil.rmtree(work, ignore_errors=True)
shutil.copytree(root / "src", work / "src")
shutil.copy(root / "tests/bot.luau", work / "src/client/Bot.luau")
main = work / "src/client/Main.client.luau"
main.write_text(main.read_text() + """
require(script.Parent.Bot)({
	mode = function() return mode end, level = function() return levelIndex end, bodies = function() return View.bodies end,
	start = """ + start + """, state = function() local r, h = parts() return string.format("scene=%s mash=%s spool=%s hostage=%s dive=%s roll=%s slide=%s crouch=%s ws=%s st=%s floor=%s", tostring(scene ~= nil), tostring(mash ~= nil), tostring(spool ~= nil), tostring(hostage ~= nil), tostring(dive ~= nil), tostring(roll ~= nil), tostring(slide ~= nil), tostring(crouched), h and h.WalkSpeed or "-", h and h:GetState().Name or "-", h and h.FloorMaterial.Name or "-") end,
	begin = begin, finish = finish, aim = function(at) local from = camera.CFrame.Position clean = CFrame.lookAt(from, at) camera.CFrame = clean end,
	play = function(l) Hud.close() mode = "story" toServer:FireServer("Play", l) end,
})
""")
save = work / "src/server/Save.luau"
save.write_text(save.read_text().replace("level = 1, owned", f"level = {start}, owned"))
hud = work / "src/client/Hud.luau"
text = hud.read_text()
text = text.replace("	area.Activated:Connect(advance)\n", "	area.Activated:Connect(advance)\n	task.spawn(function() while f.Parent do task.wait(0.4) advance() end end)\n")
text = text.replace("function Hud.choice(line: string, choose: (boolean) -> ())\n", "function Hud.choice(line: string, choose: (boolean) -> ())\n	task.delay(1, choose, math.random() < 0.5)\n")
text = text.replace("	return mash\nend", "	task.spawn(function() while f.Parent do task.wait(0.12) mash() end end)\n	return mash\nend")
hud.write_text(text)
project = json.loads((root / "default.project.json").read_text())
project["name"] = "KILLTAPE-TEST"
project["tree"]["Workspace"]["$attributes"] = {"KilltapeTest": True}
(work / "default.project.json").write_text(json.dumps(project))
subprocess.run(["rojo", "build", str(work), "-o", str(root / "build/test.rbxl")], check=True)
