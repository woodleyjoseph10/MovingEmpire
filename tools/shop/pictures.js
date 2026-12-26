// Draws the 512 x 512 picture of every pass and product of products.json, with the game's icons and the cut-outs of
// assets/blender/ui/products.py. Roblox shows them round: keep everything that matters inside the circle.
// Run: node tools/shop/pictures.js [ids]. Needs Edge and Roblox Studio (its fonts).
const fs = require("fs"), os = require("os"), path = require("path"), { execFile } = require("child_process");
const UI = path.join(__dirname, "../../assets/blender/export/ui").replace(/\\/g, "/"), OUT = `${UI}/shop`;
const EDGE = "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe";
const versions = `${os.homedir()}/AppData/Local/Roblox/Versions`.replace(/\\/g, "/");
const fonts = fs.readdirSync(versions).map((v) => `${versions}/${v}/content/fonts`).find((d) => fs.existsSync(`${d}/FredokaOne-Regular.ttf`));
const game = Object.fromEntries(JSON.parse(fs.readFileSync(`${__dirname}/game.json`, "utf8")).map((g) => [g.id, g]));
const INK = "#12162e";

const img = (file, x, y, w, turn = 0) => // x, y: its middle
  `<img src="file:///${UI}/${file}.png" style="left:${x - w / 2}px;top:${y - w / 2}px;width:${w}px;transform:rotate(${turn}deg)">`;
const part = (id, ...at) => img(`shop/parts/${id}`, ...at);
const text = (t, y, size, color = "#fff", edge = true) =>
  `<div class="t" style="top:${y - size * 0.6}px;font-size:${size}px;color:${color};${edge ? `-webkit-text-stroke:${size * 0.2}px ${INK}` : ""}">${t}</div>`;
const board = (x, y, w, h, color, inside = "") =>
  `<div class="b" style="left:${x - w / 2}px;top:${y - h / 2}px;width:${w}px;height:${h}px;background:#${color}">${inside}</div>`;
const svg = (s) => `<svg width="512" height="512">${s}</svg>`;
const dots = (list, r) => svg(list.map(([x, y, c]) => `<circle cx="${x}" cy="${y}" r="${r}" fill="${c}" stroke="${INK}" stroke-width="5"/>`).join(""));
const burst = (x, y, r, c) => {
  let s = "";
  for (const [n, d, size] of [[12, 1, 9], [12, 0.68, 7], [6, 0.34, 5]])
    for (let i = 0; i < n; i++) { const a = ((i + (d < 1 ? 0.5 : 0)) / n) * 2 * Math.PI; s += `<circle cx="${x + Math.cos(a) * r * d}" cy="${y + Math.sin(a) * r * d}" r="${size}" fill="${c}"/>`; }
  return s;
};
const gate = (bulbs) => { // posts and beam with the sign, as over a lot
  const at = [];
  for (let y = 400; y > 200; y -= 40) at.push([98, y]);
  for (let x = 98; x < 414; x += 39.5) at.push([x, 160]);
  for (let y = 160; y < 410; y += 40) at.push([414, y]);
  return board(98, 290, 26, 250, "8a93a8") + board(414, 290, 26, 250, "8a93a8") + board(256, 160, 342, 26, "8a93a8") +
    board(256, 232, 270, 92, "345ca8") + text("Your<br>Company", 206, 36) + dots(at.map(([x, y], i) => [x, y, bulbs[i % bulbs.length]]), 14);
};
const sun = `<div class="sun"></div>`;

// Kind -> [light and dark colour of the ground, what is on it].
const KIND = {
  Paint: (g) => ["#ffd95a", "#f59a1c", part(g.id, 256, 262, 420)],
  Uniform: (g) => ["#8fe0ff", "#2f86e0", part(g.id, 256, 256, 440)],
  Hat: (g) => ["#c9a4ff", "#6a3fd0", part(g.id, 256, 256, 350)],
  Plate: (g) => ["#6fb6ff", "#2350b8", board(256, 256, 380, 124, g.color, text("Your Name", 52, 66, `#${g.ink}`, false))],
  Title: (g) => ["#4a62c8", "#1d2664", text("Your Name", 168, 44) + text(g.name.replace(" ", "<br>"), 236, 88, `#${g.color}`)],
  Logo: (g) => [`#${g.color}`, `#${g.color}`, `<div class="disc"></div>` + img({ LogoTrophy: "trophy", LogoBolt: "bolt", LogoCrown: "crown" }[g.id], 256, 256, 300)],
  Sign: (g) => ["#a6ecff", "#3aa0e8", board(140, 350, 26, 190, "8a93a8") + board(372, 350, 26, 190, "8a93a8") + board(256, 226, 390, 180, g.color, text("Your<br>Company", 52, 66, `#${g.ink}`, g.ink === "ffffff"))],
  Figure: (g) => ["#a6ecff", "#3aa0e8", board(256, 408, 270, 34, "12162e") + part(g.id, 256, g.id === "FigureSofa" ? 290 : 236, g.id === "FigureBox" ? 310 : 360)],
};
const DARK = ["#3a4696", "#141838"], GREEN = ["#b6f27a", "#1f9a4a"], PURPLE = ["#7ad0ff", "#2a5ad8"];
const boost = (minutes) => [...PURPLE, sun + img("bolt", 256, 218, 330) + text(`${minutes} min`, 400, 76, "#ffe14a")];
const ONE = {
  FundsSmall: [...GREEN, img("money", 256, 256, 300)],
  FundsMedium: [...GREEN, img("money", 188, 226, 250) + img("money", 318, 306, 250)],
  FundsLarge: [...GREEN, img("money", 256, 162, 240) + img("money", 160, 296, 240) + img("money", 340, 316, 240)],
  FundsPremium: ["#ffe88a", "#f0a010", sun + img("money", 168, 176, 220) + img("money", 344, 176, 220) + img("money", 130, 290, 220) + img("money", 382, 290, 220) + img("money", 256, 344, 260)],
  BoostShort: boost(15), BoostExtended: boost(30), BoostPremium: boost(60),
  Tow: ["#ffd070", "#e8701a", img("truck", 238, 300, 330, -8) + img("hook", 372, 170, 220)],
  EffectBoxes: ["#8fe0ff", "#2f86e0", sun + [[256, 250, 170, 0], [110, 200, 105, -18], [404, 210, 105, 20], [180, 92, 95, -10], [334, 92, 95, 14], [150, 366, 110, 16], [362, 372, 110, -14]].map((a) => img("boxes", ...a)).join("")],
  EffectMoney: ["#8fe0ff", "#2f86e0", [[256, 90, 120, 10], [130, 160, 120, -16], [380, 176, 125, 18], [250, 236, 150, -8], [110, 312, 120, 12], [390, 330, 125, -12], [256, 402, 135, 8]].map((a) => img("money", ...a)).join("")],
  EffectFireworks: [...DARK, svg(burst(256, 250, 84, "#ffaa00") + burst(120, 172, 72, "#ff3c8c") + burst(392, 160, 76, "#4a9aff") + burst(142, 372, 76, "#b06aff") + burst(380, 368, 80, "#3cd66a"))],
  LightsWarm: [...DARK, gate(["#ffcc6e"])],
  LightsParty: [...DARK, gate(["#ff485c", "#ffce3c", "#50d66e", "#46a0ff", "#d65aff"])],
  VIP: ["#b27aff", "#4a1c9c", sun + part("PaintVip", 316, 312, 270) + part("VipPerson", 178, 268, 330) + img("crown", 330, 128, 170, 8)],
  Fleet: ["#7ad0ff", "#1c3f9c", sun + part("PaintEmerald", 330, 158, 220) + part("PaintRuby", 160, 176, 220) + part("PaintGold", 256, 318, 320)],
  Pro: ["#7af0dc", "#12808a", sun + part("UniformHarness", 178, 230, 300) + part("UniformPro", 316, 262, 320) + part("ToolsGold", 116, 330, 210)],
  Branding: ["#ffb0a0", "#d8403c", sun + board(256, 262, 380, 126, "148082", text("Your Company", 54, 50, "#ffe896", false)) + img("office", 146, 146, 140) + img("cap", 256, 118, 140) + img("money", 366, 146, 140) + img("hook", 180, 388, 130) + img("dolly", 316, 382, 150)],
};

const css = `@font-face{font-family:F;src:url("file:///${fonts}/FredokaOne-Regular.ttf")}*{margin:0;box-sizing:border-box}
body{width:512px;height:512px;overflow:hidden;position:relative;font-family:F}img,.t,.b,svg,.sun,.disc{position:absolute}svg{left:0;top:0}
img{filter:drop-shadow(0 8px 0 #0003)}.t{left:0;width:100%;text-align:center;line-height:1;paint-order:stroke fill}.b{border:7px solid ${INK};border-radius:14px;box-shadow:0 8px 0 #0003}
.sun{inset:0;background:repeating-conic-gradient(#fff3 0 12deg,#0000 12deg 24deg);-webkit-mask:radial-gradient(#000 30%,#0000 72%)}.disc{left:66px;top:66px;width:380px;height:380px;border-radius:50%;background:#fff3;border:10px solid #fff8}`;

async function draw(id, dir) {
  const [light, dark, inside] = ONE[id] || KIND[game[id].slot](game[id]);
  const page = `${dir}/p.html`;
  fs.writeFileSync(page, `<!doctype html><meta charset="utf-8"><style>${css}body{background:radial-gradient(circle at 50% 40%,${light},${dark} 75%)}</style>${inside}`);
  await new Promise((done, fail) => execFile(EDGE, ["--headless=new", "--disable-gpu", "--hide-scrollbars", "--allow-file-access-from-files", `--user-data-dir=${dir}/edge`,
    "--window-size=512,512", `--screenshot=${OUT}/${id}.png`, `file:///${page.replace(/\\/g, "/")}`], { timeout: 60000 }, (e) => (e ? fail(e) : done())));
}
const want = process.argv.length > 2 ? process.argv.slice(2) : Object.keys(game);
for (const id of want) if (!game[id]) throw new Error(`unknown id ${id}`);
Promise.all([0, 1, 2, 3].map(async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "shop-")); // Edge starts much faster in a profile it has used
  while (want.length) await draw(want.shift(), dir);
  fs.rmSync(dir, { recursive: true, force: true, maxRetries: 10, retryDelay: 300 });
})).then(() => console.log("done"));
