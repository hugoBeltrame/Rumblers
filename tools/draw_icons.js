// Dessine les icônes des coups (bonshommes) sur la même grille que build_icons.js.
// Usage : node tools/draw_icons.js > src/client/ActionIcons.luau   (« --voir » les affiche en texte)
const GRID = 40;
const dot = (x, y, r) => (px, py) => Math.hypot(px - x, py - y) <= r;
const limb = (x1, y1, x2, y2, w) => (px, py) => {
	const dx = x2 - x1, dy = y2 - y1;
	const t = Math.max(0, Math.min(1, ((px - x1) * dx + (py - y1) * dy) / (dx * dx + dy * dy)));
	return Math.hypot(px - x1 - t * dx, py - y1 - t * dy) <= w / 2;
};
const path = (w, ...p) => p.slice(1).map((q, i) => limb(p[i][0], p[i][1], q[0], q[1], w));
const ICONS = {
	// En l'air, une jambe tendue vers le sol, l'autre repliée, l'impact dessous
	PiedSol: [
		dot(20, 5, 4.4), limb(20, 12, 20, 19, 7), ...path(3.6, [18, 12], [11, 9], [8, 3]), ...path(3.6, [22, 12], [29, 9], [32, 3]),
		...path(4.6, [21.5, 20], [21.5, 32], [25, 32]), ...path(4.6, [18.5, 20], [11, 20], [11, 26]),
		limb(9, 38, 33, 38, 2.6), limb(10, 34, 6, 31, 2.4), limb(32, 34, 36, 31, 2.4),
	],
	// Penché en avant, en pleine course, avec les traits de vitesse derrière
	Dash: [
		dot(31, 8, 4.6), limb(26, 14, 20, 22, 7), ...path(3.6, [26, 13], [33, 18], [38, 14]), ...path(3.6, [24, 13], [16, 12], [12, 17]),
		...path(4.6, [21, 23], [29, 26], [27, 35], [31, 35]), ...path(4.6, [19, 23], [14, 30], [5, 31]),
		limb(2, 8, 17, 8, 2.4), limb(2, 14, 8, 14, 2.4), limb(2, 21, 11, 21, 2.4),
	],
	// Juste un pied : la semelle que l'ennemi voit arriver
	PiedAvant: [
		...path(13, [18, 17], [21, 25]), limb(21, 25, 21, 33, 9.5), limb(15, 16, 23, 17, 13),
		dot(10.5, 6, 3.9), dot(18.2, 4.6, 2.7), dot(24, 5.8, 2.4), dot(29, 8.6, 2.2), dot(32.4, 12.8, 2),
	],
};
const see = process.argv.includes("--voir");
const lines = Object.entries(ICONS).map(([name, shapes]) => {
	const on = (x, y) => x >= 0 && y >= 0 && x < GRID && y < GRID && shapes.some((s) => s(x + 0.5, y + 0.5));
	if (see) {
		console.log(name);
		for (let y = 0; y < GRID; y++) console.log([...Array(GRID).keys()].map((x) => (on(x, y) ? "██" : "  ")).join(""));
	}
	// Des rectangles qui se chevauchent : bout à bout, on verrait des traits fins entre eux.
	const covered = new Set(), rects = [];
	for (let y = 0; y < GRID; y++) for (let x = 0; x < GRID; x++) {
		if (!on(x, y) || covered.has(y * GRID + x)) continue;
		let best = [0];
		for (let top = y; on(x, top); top--) {
			let left = 0, right = GRID;
			for (let bottom = top; on(x, bottom); bottom++) {
				let l = x, r = x + 1;
				while (l > left && on(l - 1, bottom)) l--;
				while (r < right && on(r, bottom)) r++;
				[left, right] = [l, r];
				const area = (r - l) * (bottom - top + 1);
				if (bottom >= y && area > best[0]) best = [area, l, top, r - l, bottom - top + 1];
			}
		}
		const [, l, t, w, h] = best;
		for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) covered.add((t + j) * GRID + l + i);
		rects.push(best.slice(1).join(" "));
	}
	return `\t${name} = "${rects.join(",")}",`;
});
if (!see) console.log(`--!strict
-- stylua: ignore start
-- Créé par tools/draw_icons.js. Ne pas modifier à la main. Même format que IconShapes.
return {
${lines.join("\n")}
}`);
