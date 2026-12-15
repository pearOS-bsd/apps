// scenario.js: drives Stickies with keystrokes (System Events) and prints what the accessibility API says after each step; run against the original and ours, the outputs must be equal
const se = Application('System Events'); se.includeStandardAdditions = true;
const p = se.processes.byName('Stickies');
function wins() { return p.windows().map(w => { let t = ''; try { t = w.title() } catch (e) {} ; let sz = w.size(), po = w.position(); return JSON.stringify(t) + ' pos=' + po.join(',') + ' size=' + sz.join(','); }).join('\n   '); }
function step(name) { delay(1.2); return name + ':\n   ' + wins() + '\n'; }
let out = [];
out.push(step('start'));
se.keystroke('n', {using: 'command down'}); out.push(step('after New Note'));
se.keystroke('Hello world\nsecond line'); out.push(step('after typing'));
se.keystroke('m', {using: 'command down'}); out.push(step('after Collapse'));
se.keystroke('m', {using: 'command down'}); out.push(step('after Expand'));
se.keystroke('2', {using: 'command down'}); out.push(step('after Blue'));
se.keystroke('t', {using: ['command down', 'option down']}); out.push(step('after Translucent'));
se.keystroke('t', {using: ['command down', 'option down']});
se.keystroke('m', {using: ['command down', 'shift down']}); out.push(step('after Zoom'));
se.keystroke('m', {using: ['command down', 'shift down']}); out.push(step('after Zoom again'));
se.keystroke('w', {using: 'command down'}); delay(1.5);
let sheets = 0; try { sheets = p.windows().length } catch (e) {}
out.push(step('after Close') + '   sheets/dialogs: ' + (function(){ try { return p.windows().map(w => w.subrole() + '/' + w.role()).join(' ') } catch(e) { return e } })());
out.join('\n');
