// Range les scripts modifiés depuis le dernier commit dans un seul fichier .rbxmx, à importer dans Studio.
// node tools/studio/livraison.js <sortie.rbxmx> [fichiers...]
const fs = require("fs");
const { execSync } = require("child_process");
const [out, ...only] = process.argv.slice(2);
const changed = only.length
	? only
	: execSync("git status --porcelain -uall src", { encoding: "utf8" }).split("\n").filter(Boolean).map((l) => l.slice(3).trim());
const items = changed.filter((f) => f.endsWith(".luau")).map((file, i) => {
	const name = file.replace(/^src\//, "").replace(/\.luau$/, "");
	const source = fs.readFileSync(file, "utf8").replace(/\r\n/g, "\n").replace(/\]\]>/g, "]]]]><![CDATA[>");
	return `<Item class="ModuleScript" referent="M${i}"><Properties><string name="Name">${name}</string><ProtectedString name="Source"><![CDATA[${source}]]></ProtectedString></Properties></Item>`;
});
fs.writeFileSync(out, `<roblox version="4"><Item class="Model" referent="R"><Properties><string name="Name">Livraison</string></Properties>${items.join("")}</Item></roblox>`);
console.log(items.length + " scripts, " + fs.statSync(out).size + " octets");
