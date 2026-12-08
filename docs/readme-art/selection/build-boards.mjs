// Rebuild the static GitHub sheets from the exact standalone picker.
import fs from 'node:fs';
import vm from 'node:vm';

const here = new URL('./', import.meta.url);
const html = fs.readFileSync(new URL('picker.html', here), 'utf8');
const modelScript = html.match(/<script id="model">([\s\S]*?)<\/script>/)[1];
const model = vm.runInNewContext(modelScript + '\nstudyModel();');
for (const group of model.groups) {
  fs.writeFileSync(new URL(group.id + '.svg', here), model.board(group.id));
}
