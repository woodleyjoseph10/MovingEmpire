// The passes and products on Roblox: name, description, price and picture of each one.
// Reads game.json (what the game sells, printed by dump.luau), writes products.json and docs/SHOP_PRODUCTS.md.
// Run: node tools/shop/list.js, then node tools/shop/pictures.js
const fs = require("fs"), path = require("path"), assert = require("assert");
const items = JSON.parse(fs.readFileSync(path.join(__dirname, "game.json"), "utf8"));

// Kind of look -> [words before its name, what it does].
const KINDS = {
  Paint: ["Truck Paint", (n) => `Paints all your trucks in ${n}.`],
  Uniform: ["Uniform", (n) => `The ${n} uniform for you and your whole crew.`],
  Hat: ["Hat", (n) => `The ${n} for you and your whole crew.`],
  Plate: ["Name Plate", (n) => `Shows your name on a ${n} plate over your head.`],
  Title: ["Title", (n) => `Shows the title "${n}" under your name.`],
  Effect: ["Job Effect", (n) => `${n} around you every time you finish a job.`],
  Logo: ["Company Logo", (n) => `Puts the ${n} logo on your company's sign and on your trucks.`],
  Sign: ["Gate Sign", (n) => `Shows your company's name in the ${n} colors over the gate of your lot.`],
  Figure: ["Gate Figure", (n) => `Puts a ${n} on top of the gate of your lot.`],
  Lights: ["Gate Lights", (n) => `Puts ${n} around the gate of your lot.`],
};
const ONCE = " Buy it once and keep it. Only changes how things look.";
const PASS = " Buy it once and keep it. Only changes how things look, no advantage in jobs.";
const TEXT = {
  FundsSmall: "Adds 400 game dollars to your moving company. You can also earn them with moving jobs.",
  FundsMedium: "Adds 1,200 game dollars to your moving company. You can also earn them with moving jobs.",
  FundsLarge: "Adds 2,800 game dollars to your moving company. You can also earn them with moving jobs.",
  FundsPremium: "Adds 6,000 game dollars to your moving company. You can also earn them with moving jobs.",
  BoostShort: "25% more XP from jobs for 15 minutes of play. The time only runs while you are in the game.",
  BoostExtended: "25% more XP from jobs for 30 minutes of play. The time only runs while you are in the game.",
  BoostPremium: "25% more XP from jobs for 60 minutes of play. The time only runs while you are in the game.",
  Tow: "One tow for your truck without the wait. You keep it until you use it. A free tow is ready every 5 minutes.",
  VIP: "For your company: a purple VIP truck paint, the VIP suit and crown for you and your crew, a VIP name plate, the title VIP Boss, the Crown Burst effect, and a giant crown, a purple sign and Royal Lights for your gate." + PASS,
  Fleet: "For all your trucks: four shiny paints with matching rims (Solid Gold, Silver, Ruby Night, Emerald), a blue and a pink glow below the truck, and roof lights." + PASS,
  Pro: "Two pro uniforms for you and your crew (Pro Crew, Heavy Lifter), golden and chrome tools, the title Pro Mover and the Gold Shower effect." + PASS,
  Branding: "For your company: four more logos, four more sign colors, a giant hand truck and Ice Lights for your gate." + PASS,
};

const list = items.map(({ id, name, price, productId, slot }) => {
  const kind = KINDS[slot];
  return {
    id,
    type: slot === "Passes" ? "pass" : "product",
    group: slot,
    once: slot === "Passes" || kind !== undefined,
    name: kind ? `${kind[0]}: ${name}` : name,
    description: kind ? kind[1](name) + ONCE : TEXT[id],
    price,
    productId, // for a pass its pass id; 0: not on Roblox yet
    picture: `assets/blender/export/ui/shop/${id}.png`,
  };
});
assert.strictEqual(new Set(list.map((p) => p.name)).size, list.length, "Roblox refuses two products with the same name");
for (const p of list) assert(p.description && p.name.length <= 50 && p.description.length <= 1000 && p.price > 0, p.id);
fs.writeFileSync(path.join(__dirname, "products.json"), JSON.stringify(list, null, 2) + "\n");

const table = (rows) =>
  "| Name on Roblox | Robux | Description | Picture | Number on Roblox |\n|---|---|---|---|---|\n" +
  rows.map((p) => `| ${p.name} | ${p.price} | ${p.description} | \`${p.id}.png\` | ${p.productId || "not created"} |`).join("\n") + "\n";
const passes = list.filter((p) => p.type === "pass"), again = list.filter((p) => !p.once), looks = list.filter((p) => p.type === "product" && p.once);
fs.writeFileSync(path.join(__dirname, "../../docs/SHOP_PRODUCTS.md"), `# Passes and products on Roblox

Written by \`tools/shop/list.js\`; change the texts there and the prices in \`src/shared/Config\`. Pictures (512 x 512):
\`assets/blender/export/ui/shop/\`, made by \`tools/shop/pictures.js\`; all of them:
\`ui/shop-products.jpg\`.

**All created and put on sale on Roblox on 2026-12-26.** Every name, text and price there was compared with this list by a script.

${list.length} items: ${passes.length} passes and ${list.length - passes.length} developer products.

## Rules

- A new item is created off sale. A pass or product can never be deleted, but its name, description, price and picture can be changed.
- Free trials and Roblox's own price changes stay off.
- Products are not listed in Roblox's own Shop: a look bought there twice would be paid twice. They are sold in the
  game's shop only. Products made our way start as "Unlisted"; the Roblox page (Shop, Item catalog) only shows
  this once they are on sale, so look there **right after a new item goes on sale** (all 40 checked on 2026-12-26). Put items on sale before the game with the shop is published: the shop button is there as soon as
  an item has a number. Roblox always lists passes.

## Passes (bought once)

${table(passes)}
## Products that can be bought again

${table(again)}
## Looks (bought once each)

${table(looks)}`);
console.log(`${list.length} items, ${passes.length} passes, ${again.length} repeatable, ${looks.length} looks; all once: ${list.reduce((s, p) => s + (p.once ? p.price : 0), 0)} Robux`);
