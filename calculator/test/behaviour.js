// behaviour.js: types key sequences into the Calculator and prints the display after each (run against the original and ours; the outputs must be equal)
const se = Application('System Events'); const p = se.processes.byName('Calculator');
const cases = ['7+5=', '10/3=', '50+10%', '2*3==', '999999999', '1234567890', '1000000*10000=', '5/0=', '.5', '5', '12', '3-9=', '0.1+0.2=', '2*3=+4=', '100%', '8+', '8+2*', '45', '67-', '9.', '1/3='];
let out = [];
function disp() { const t = p.windows[0].splitterGroups ? null : null; return p.windows[0].entireContents().filter(e => { try { return e.role() === 'AXStaticText' } catch (x) { return false } }).map(e => e.value()).join('|'); }
for (const c of cases) {
  se.keyCode(53); delay(0.2); se.keyCode(53); delay(0.2);
  for (const ch of c) { if (ch === '*') se.keystroke('*'); else se.keystroke(ch); delay(0.12); }
  delay(0.4); out.push(JSON.stringify(c) + ' -> ' + disp());
}
out.join('\n');
