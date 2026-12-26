"""Adds sky, sun, glow and titles to the renders. Usage: python3 compose.py <render folder>"""
import pathlib, subprocess, sys
here, renders = pathlib.Path(__file__).resolve().parent, pathlib.Path(sys.argv[1]).resolve()
FONTS = "/Applications/RobloxStudio.app/Contents/Resources/content/fonts"
SUN = {"sunset": ("#1e0e3e", "#7a1f56", "#ff6842", "#ffe9a0", "#ff4a3a"), "violet": ("#0b0724", "#3a1668", "#a345d0", "#f6e4ff", "#c04cff")}

def sky(w, h, palette, cx, cy, r):
    top, mid, low, sun1, sun2 = SUN[palette]
    slits = "".join(f'<rect x="{cx-r}" y="{cy - r*0.1 + i*r*0.17}" width="{2*r}" height="{r*(0.018+0.012*i)}" fill="black"/>' for i in range(8))
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}"><defs>
<linearGradient id="s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{top}"/><stop offset=".42" stop-color="{mid}"/><stop offset=".78" stop-color="{low}"/></linearGradient>
<linearGradient id="u" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{sun1}"/><stop offset="1" stop-color="{sun2}"/></linearGradient>
<radialGradient id="g"><stop offset=".45" stop-color="{sun2}" stop-opacity=".75"/><stop offset="1" stop-color="{sun2}" stop-opacity="0"/></radialGradient>
<mask id="m"><circle cx="{cx}" cy="{cy}" r="{r}" fill="white"/>{slits}</mask></defs>
<rect width="100%" height="100%" fill="url(#s)"/><circle cx="{cx}" cy="{cy}" r="{r*1.9}" fill="url(#g)"/>
<rect x="{cx-r}" y="{cy-r}" width="{2*r}" height="{2*r}" fill="url(#u)" mask="url(#m)"/></svg>'''

def magick(*a):
    subprocess.run(["magick", *map(str, a)], check=True)

def title(out, w, h, big, small, x, y, size, color="#fff5e3"):
    # Red and cyan offsets like a worn tape.
    a = ["-size", f"{w}x{h}", "xc:none", "-font", f"{FONTS}/Oswald-Bold.ttf", "-pointsize", size]
    for dx, c in ((-size * 0.035, "#ff2f4ecc"), (size * 0.035, "#2ff0ffcc")):
        a += ["-fill", c, "-annotate", f"+{int(x+dx)}+{y}", big]
    a += ["-fill", color, "-annotate", f"+{x}+{y}", big]
    if small:
        a += ["-font", f"{FONTS}/RobotoMono-Regular.ttf", "-pointsize", int(size * 0.2), "-fill", "#77f7e2", "-stroke", "#77f7e2", "-strokewidth", 1, "-annotate", f"+{x+6}+{int(y+size*0.3)}", small]
    magick(*a, out)

def build(name, palette, sun, text, final, resize=None):
    src = renders / f"r_{name}.png"
    w, h = map(int, subprocess.check_output(["magick", "identify", "-format", "%w %h", str(src)]).split())
    svg, bg, text_png, tmp = (renders / f"{name}_{n}" for n in ("sky.svg", "sky.png", "text.png", "tmp.png"))
    svg.write_text(sky(w, h, palette, *sun))
    subprocess.run(["rsvg-convert", str(svg), "-o", str(bg)], check=True)
    magick(bg, src, "-composite", "-alpha", "off", "(", "+clone", "-level", "62%,100%", "-blur", "0x26", ")", "-compose", "screen", "-composite",
           "(", "+clone", "-fill", "black", "-colorize", 100, "-fill", "white", "-draw", f"ellipse {w//2},{h//2} {int(w*.56)},{int(h*.62)} 0,360", "-blur", "0x90", "-level", "0,100%", "+level", "45%,100%", ")", "-compose", "multiply", "-composite", tmp)
    if text:
        shade = text.pop("shade", None)
        if shade:
            magick(tmp, "(", "-size", f"{w}x{h}", f"gradient:{shade}", "-channel", "A", "-level", "55%,100%", "+channel", ")", "-compose", "over", "-composite", tmp)
        title(text_png, w, h, **text)
        magick(tmp, "(", text_png, "(", "+clone", "-fill", "#05030e", "-colorize", 100, "-blur", "0x14", ")", "+swap", "-background", "none", "-layers", "merge", "+repage", ")", "-gravity", "northwest", "-compose", "over", "-composite", tmp)
    magick(tmp, *(["-resize", resize] if resize else []), "-strip", here / final)

build("icon", "sunset", (540, 430, 370), None, "icon.png", "512x512")
build("dive", "sunset", (700, 560, 330), dict(big="REWIND '87", small="SLOW TIME. REWIND. FIGHT BESIDE YOURSELF.", x=70, y=930, size=230, shade="none-#05030ecc"), "thumbnail-1-title.png")
build("echo", "sunset", (960, 560, 330), dict(big="FIGHT BESIDE YOUR ECHO", small=None, x=70, y=1015, size=130, shade="none-#05030ecc"), "thumbnail-2-echo.png")
build("stealth", "violet", (900, 520, 290), dict(big="STAY OUT OF SIGHT", small=None, x=905, y=1015, size=125, shade="none-#05030ecc"), "thumbnail-3-stealth.png")
