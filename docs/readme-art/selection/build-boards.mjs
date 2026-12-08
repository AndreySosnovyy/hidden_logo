// Rebuild the static GitHub sheets from the exact standalone picker.
import fs from 'node:fs';
import vm from 'node:vm';
import { resolve, sep } from 'node:path';
import { pathToFileURL } from 'node:url';

const here = process.argv[2]
  ? pathToFileURL(resolve(process.argv[2]) + sep)
  : new URL('./', import.meta.url);
const html = fs.readFileSync(new URL('picker.html', here), 'utf8');
const modelScript = html.match(/<script id="model">([\s\S]*?)<\/script>/)[1];
const model = vm.runInNewContext(modelScript + '\nstudyModel();');
for (const group of model.groups) {
  fs.writeFileSync(new URL(group.id + '.svg', here), model.board(group.id));
}

for (const [file, svg] of Object.entries(model.supplementary?.() ?? {})) {
  fs.writeFileSync(new URL(file, here), svg);
}
