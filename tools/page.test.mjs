// The page's script still gives the recorded answers: for every folder of fixtures, answers() on its inputs deep-equals
// its expected.json. When this fails after a change to the page's logic, make the answers again (app plan, Task 1 Step 6).
import test from 'node:test'; import assert from 'node:assert/strict'; import fs from 'node:fs';
import { fileURLToPath } from 'node:url';
import { answers } from './page-answers.mjs';
const at = p => fileURLToPath(new URL(`../app/RainsusCore/${p}`, import.meta.url));
const F = at('Tests/RainsusCoreTests/Fixtures'), SAMPLE = at('Sources/RainsusCore/Data/sample');
for (const name of fs.readdirSync(F)) {
  test(name, async () => {
    const expected = JSON.parse(fs.readFileSync(`${F}/${name}/expected.json`, 'utf8'));
    assert.deepStrictEqual(await answers(name === 'sample' ? SAMPLE : `${F}/${name}`), expected);
  });
}
