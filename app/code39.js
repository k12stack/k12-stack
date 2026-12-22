// Code 39, the barcode a time badge prints (0320). Each character is nine bars and spaces, three of them wide; the
// code starts and ends with *. USB scanners read it as if it were typed, with no driver.
export const CODE39 = {
  0: 'nnnwwnwnn', 1: 'wnnwnnnnw', 2: 'nnwwnnnnw', 3: 'wnwwnnnnn', 4: 'nnnwwnnnw', 5: 'wnnwwnnnn', 6: 'nnwwwnnnn', 7: 'nnnwnnwnw', 8: 'wnnwnnwnn', 9: 'nnwwnnwnn',
  A: 'wnnnnwnnw', B: 'nnwnnwnnw', C: 'wnwnnwnnn', D: 'nnnnwwnnw', E: 'wnnnwwnnn', F: 'nnwnwwnnn', G: 'nnnnnwwnw', H: 'wnnnnwwnn', I: 'nnwnnwwnn', J: 'nnnnwwwnn',
  K: 'wnnnnnnww', L: 'nnwnnnnww', M: 'wnwnnnnwn', N: 'nnnnwnnww', O: 'wnnnwnnwn', P: 'nnwnwnnwn', Q: 'nnnnnnwww', R: 'wnnnnnwwn', S: 'nnwnnnwwn', T: 'nnnnwnwwn',
  U: 'wwnnnnnnw', V: 'nwwnnnnnw', W: 'wwwnnnnnn', X: 'nwnnwnnnw', Y: 'wwnnwnnnn', Z: 'nwwnwnnnn', '*': 'nwnnwnwnn',
};

// The barcode as an SVG drawing: narrow = 1 unit, wide = 3, one narrow space between characters, 10 units of white each side.
export function code39Svg(text, { height = 60 } = {}) {
  const chars = [...`*${String(text).toUpperCase()}*`];
  if (chars.some(c => !CODE39[c])) throw new Error('A badge code uses letters and digits only.');
  let x = 10; const bars = [];
  for (const c of chars) {
    [...CODE39[c]].forEach((w, i) => { const n = w === 'w' ? 3 : 1; if (i % 2 === 0) bars.push(`<rect x="${x}" y="0" width="${n}" height="${height}"/>`); x += n; });
    x += 1;
  }
  const width = x - 1 + 10;
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${width} ${height}" width="100%" preserveAspectRatio="none" role="img" aria-label="Badge barcode" style="background:white;fill:black;height:${height}px">${bars.join('')}</svg>`;
}
