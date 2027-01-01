// Writes texts.csv, the list of English texts that Roblox translates: one row per text, values as {1}, {2}.
// Reads the code (texts written in it) and config.json (texts of the catalogs, printed by dump.luau).
// Run: node tools/language/list.js        What to do with the list: docs/LANGUAGES.md
const fs = require("fs"), path = require("path"), assert = require("assert");
const ROOT = path.join(__dirname, "..", "..");

// Folders and files with texts a player can see.
const PLACES = ["src/client", "src/server/Systems", "src/shared/Logic"];
// Lines that hold words nobody sees: errors, names of instances, numbers for Creator Hub.
const SKIP_LINE = /\b(warn|error|assert|print|require|FindFirstChild\w*|WaitForChild|GetAttribute\w*|SetAttribute|IsA|GetService|Instance\.new|LogCustomEvent|trySpend|refund)\(|\.Name = |^\s*--|\bexport type\b|^\s*(local )?type\b/;
const SKIP_FILE = /AnalyticsSystem|ShopStatsSystem|DebugHooks|JobSiteSystem|PropertySystem|SpotController|TrafficController|PedestrianController|DogController|Stage\.luau|Brand/;

// Every string in a piece of Luau: "plain" or `with {values}`. Steps over comments.
function strings(code, start = 0, end = code.length) {
  const found = [];
  for (let i = start; i < end; i++) {
    const quote = code[i], from = i;
    if (code.startsWith("--", i)) { i = (code.startsWith("--[[", i) ? code.indexOf("]]", i) : code.indexOf("\n", i)); if (i < 0) break; continue; }
    if (quote !== '"' && quote !== "`") continue;
    let text = "", values = 0;
    for (i++; code[i] !== quote; i++) {
      assert(i < end, "a string without an end at " + code.slice(from, from + 60));
      if (code[i] === "\\") {
        const point = code.slice(i, i + 12).match(/^\\u\{([0-9A-Fa-f]+)\}/);
        if (point) { text += String.fromCodePoint(parseInt(point[1], 16)); i += point[0].length - 1; }
        else { i++; text += code[i] === "n" ? "\n" : code[i]; }
      } else if (quote === "`" && code[i] === "{") {
        const inside = i + 1;
        for (let depth = 1; depth > 0; ) { i++; assert(i < end, "a value without an end"); if (code[i] === "{") depth++; else if (code[i] === "}") depth--; }
        found.push(...strings(code, inside, i));
        text += `{${++values}}`;
      } else text += code[i];
    }
    found.push({ text, values, line: code.slice(code.lastIndexOf("\n", from) + 1, from) });
  }
  return found;
}

// A text has words; a key like "AtProperty", a colour or an asset id has none.
function isText(text) {
  const words = text.replace(/\{\d+\}/g, " ");
  if (/rbxasset|^[a-z]+[A-Z]|^[A-Za-z]+_|^%|^\[/.test(text)) return false;
  return /[A-Za-z]{2,}.*\s|\s.*[A-Za-z]{2,}|[A-Za-z]{2,}[!?.…]$/.test(words);
}

function files(at) {
  return fs.readdirSync(at, { withFileTypes: true }).flatMap((e) =>
    e.isDirectory() ? files(path.join(at, e.name)) : e.name.endsWith(".luau") ? [path.join(at, e.name)] : []);
}
// One word on a button or a label: a script cannot tell those from names of instances.
const WORDS = `Shop Company Trucks Crew Goals Settings Dice Jobs Base Goal GOAL JOB Overview Tools Permits Save Build Cargo Speed
Acceleration Brakes Turning YOURS Buy Yours Train Hire Permit Off Music Sounds Help Continue Item Small Medium Large Load Unload
Truck Drive Talk None Standard Free Use Company Dolly Mover Packer Driver Dispatcher Rating Office Yard GOALS SETTINGS item job
box Roll! AND Loading…`.split(/\s+/);
// Written by tools/city and by systems whose other texts are names of places.
const PHRASES = ["your base", "Company menu", "Company base", "Open", "Upgrade", "UPGRADES", "{1} · Level {2}+"];
// Calls that print their text in capitals: Roblox tells capitals from small letters, so both are in the list.
const CAPITALS = /\b(heading|makeCard|showBanner)\([^"`]*$|\bWindow\.create\(|string\.upper\(/;
// Not for players, or only ever a part of another text.
const LEAVE = /^[a-z]+:|:refund$|^Moving Empire|^MOVING EMPIRE|^to protect your|^(rank|Pedestrian)\{|^ |\n|^(NO|no|missing|unknown|the player|truck template|every parking|fell out|moved faster|invalid|player data)\b|ServerStorage|^(Swift Movers|Big Rig Moving|Box Bros|Skyline Vans|Happy Haulers|Metro Relocation)$|^\{1\} \{2\}(es|ves)$|^\{1\} and \{2\}$|'s Moving Co\.$/;

function collect() {
  const texts = new Set([...JSON.parse(fs.readFileSync(path.join(__dirname, "config.json"), "utf8")).filter((t) => !LEAVE.test(t)), ...WORDS, ...PHRASES]);
  for (const file of PLACES.flatMap((p) => files(path.join(ROOT, p)))) {
    if (SKIP_FILE.test(file)) continue;
    for (const s of strings(fs.readFileSync(file, "utf8"))) {
      if (SKIP_LINE.test(s.line) || LEAVE.test(s.text) || !isText(s.text)) continue;
      texts.add(s.text);
      if (CAPITALS.test(s.line) || file.endsWith("FeedbackController.luau")) texts.add(s.text.toUpperCase());
    }
  }
  return [...texts].sort();
}

// Checks of the parts that read code.
assert.deepStrictEqual(strings('f("a b") -- "no"').map((s) => s.text), ["a b"]);
assert.deepStrictEqual(strings("x = `Hi {f(\"in {it}\")} and {2}!`").map((s) => s.text), ["in {it}", "Hi {1} and {2}!"]);
assert.deepStrictEqual(strings("`{if a\nthen 1 else 2} left`").map((s) => s.text), ["{1} left"]);
assert(isText("Drive to {1}.") && !isText("AtProperty") && !isText("{1}/{2}") && !isText("rbxassetid://1 a"));

const cell = (text) => (/[",\n]/.test(text) ? '"' + text.replace(/"/g, '""') + '"' : text);
const texts = collect();
fs.writeFileSync(path.join(__dirname, "texts.csv"), ["Key,Context,Example,Source", ...texts.map((t) => ",,," + cell(t))].join("\n") + "\n");
console.log(texts.length + " texts, " + texts.join("").length + " characters");
