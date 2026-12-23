// Range les scripts modifiés depuis le dernier commit dans un seul fichier .rbxmx, à importer dans Studio.
// Les maps données en plus (maps/*.model.json) y sont en texte, en morceaux : pose_maps.luau les construit.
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
const PIECE = 100000; // Studio refuse les textes trop longs
for (const file of only.filter((f) => f.endsWith(".model.json"))) {
	const name = file.replace(/^.*\//, "").replace(".model.json", "");
	const text = JSON.stringify(JSON.parse(fs.readFileSync(file, "utf8")));
	const pieces = [];
	for (let i = 0; i < text.length; i += PIECE) {
		pieces.push(`<Item class="StringValue" referent="${name}${i}"><Properties><string name="Name">${pieces.length + 1}</string><string name="Value"><![CDATA[${text.slice(i, i + PIECE)}]]></string></Properties></Item>`);
	}
	items.push(`<Item class="Folder" referent="F${name}"><Properties><string name="Name">${name}</string></Properties>${pieces.join("")}</Item>`);
}
fs.writeFileSync(out, `<roblox version="4"><Item class="Model" referent="R"><Properties><string name="Name">Livraison</string></Properties>${items.join("")}</Item></roblox>`);
console.log(items.length + " éléments, " + fs.statSync(out).size + " octets");
