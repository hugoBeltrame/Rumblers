// Dessine les icônes Phosphor (licence MIT) avec des petits rectangles : Roblox n'a pas d'icônes à lui,
// et une image demanderait un import. Usage : node build_icons.js <dossier @phosphor-icons/core> > src/client/IconShapes.luau
const { chromium } = require("playwright");
const fs = require("fs");
const GRID = 40;
const ICONS = {
	Poing: "hand-fist", Kick: "boot", Esquive: "lightning", Garde: "shield", Glisse: "arrow-fat-down",
	Impact: "arrow-fat-line-down", Training: "target", Groupe: "users", Reglages: "gear-six",
	Victoires: "trophy", KO: "skull", Lobby: "house", Saut: "arrow-fat-up", Fermer: "x-bold", Bot: "robot", Chef: "crown", Commandes: "keyboard",
};
(async () => {
	const browser = await chromium.launch();
	const page = await browser.newPage();
	const lines = [];
	for (const [name, file] of Object.entries(ICONS)) {
		const bold = file.endsWith("-bold");
		const svg = fs.readFileSync(`${process.argv[2]}/assets/${bold ? "bold" : "fill"}/${file}${bold ? "" : "-fill"}.svg`, "utf8");
		const rects = await page.evaluate(async ({ svg, grid }) => {
			const image = new Image();
			image.src = "data:image/svg+xml;base64," + btoa(svg.replace("<svg", `<svg width="${grid}" height="${grid}"`));
			await image.decode();
			const context = new OffscreenCanvas(grid, grid).getContext("2d");
			context.drawImage(image, 0, 0, grid, grid);
			const pixels = context.getImageData(0, 0, grid, grid).data;
			const on = (x, y) => x >= 0 && x < grid && y < grid && pixels[(y * grid + x) * 4 + 3] > 127;
			const covered = new Set();
			const rects = [];
			for (let y = 0; y < grid; y++) for (let x = 0; x < grid; x++) {
				if (!on(x, y) || covered.has(y * grid + x)) continue;
				// Le plus grand rectangle de l'icône qui contient ce carré. Ils se chevauchent exprès :
				// bout à bout, on verrait des traits fins entre eux.
				let best = [0];
				for (let top = y; top >= 0 && on(x, top); top--) {
					let left = 0, right = grid;
					for (let bottom = top; bottom < grid && on(x, bottom); bottom++) {
						let l = x, r = x;
						while (l > left && on(l - 1, bottom)) l--;
						while (r + 1 < right && on(r + 1, bottom)) r++;
						left = l;
						right = r + 1;
						const area = (right - left) * (bottom - top + 1);
						if (bottom >= y && area > best[0]) best = [area, left, top, right - left, bottom - top + 1];
					}
				}
				const [, left, top, width, height] = best;
				for (let j = 0; j < height; j++) for (let i = 0; i < width; i++) covered.add((top + j) * grid + left + i);
				rects.push(best.slice(1).join(" "));
			}
			return rects;
		}, { svg, grid: GRID });
		console.error(name, rects.length);
		lines.push(`\t${name} = "${rects.join(",")}",`);
	}
	await browser.close();
	console.log(`--!strict
-- stylua: ignore start
-- Créé par tools/build_icons.js à partir des icônes Phosphor (licence MIT). Ne pas modifier à la main.
-- Chaque icône est une liste de rectangles « x y largeur hauteur » sur une grille de ${GRID} × ${GRID}.
return {
\tGRID = ${GRID},
${lines.join("\n")}
}`);
})();
