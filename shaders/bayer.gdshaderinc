int bayer(ivec2 cell, int level) {
	int v = 0;
	for (int i = 0; i < level; i++) {
		int x = (cell.x >> i) & 1;
		int y = (cell.y >> i) & 1;
		v = (v << 2) | ((x ^ y) << 1) | y;
	}
	return v;
}

float bayer_threshold(vec2 frag_coord, int cell_px, int level) {
	ivec2 cell = ivec2(frag_coord) / max(cell_px, 1);
	return (float(bayer(cell, level)) + 0.5) / float(1 << (2 * level));
}
