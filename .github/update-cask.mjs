// Moves Casks/cursorhop.rb to the newest CursorHop release named in the public latest-mac.yml.
// Only the version and the two sha256 lines change. Both disk images are downloaded and must match
// the feed's sha512 and size before anything is written. Never moves backwards.
// Writes changed=true|false and version=<v> to $GITHUB_OUTPUT.
import { createHash } from 'node:crypto';
import { appendFileSync, readFileSync, writeFileSync } from 'node:fs';

const BASE = 'https://dl.cursorhop.com/releases';
const CASK = 'Casks/cursorhop.rb';
const out = (k, v) => {
  if (process.env.GITHUB_OUTPUT) appendFileSync(process.env.GITHUB_OUTPUT, `${k}=${v}\n`);
  console.log(`${k}=${v}`);
};
const done = (version) => { out('changed', 'false'); out('version', version); process.exit(0); };

const res = await fetch(`${BASE}/latest-mac.yml`, { cache: 'no-store' });
if (!res.ok) throw new Error(`latest-mac.yml: HTTP ${res.status}`);
const feed = await res.text();
const version = /^version:\s*'?(\d+\.\d+\.\d+)'?\s*$/m.exec(feed)?.[1];
if (!version) throw new Error('no version in latest-mac.yml');
const files = {};
for (const block of feed.split(/^\s*- url:/m).slice(1)) {
  const name = /^\s*(\S+)/.exec(block)?.[1]?.split('/').pop();
  if (name) files[name] = { sha512: /sha512:\s*(\S+)/.exec(block)?.[1], size: Number(/size:\s*(\d+)/.exec(block)?.[1]) };
}

const cask = readFileSync(CASK, 'utf8');
const current = /^ {2}version "([^"]+)"$/m.exec(cask)?.[1];
const newer = (a, b) => { const x = a.split('.').map(Number), y = b.split('.').map(Number); for (let i = 0; i < 3; i++) if (x[i] !== y[i]) return x[i] > y[i]; return false; };
if (current && !newer(version, current)) { console.log(`cask is on ${current}, feed says ${version}: nothing to do`); done(current); }

async function sha256(name) {
  const want = files[name];
  if (!want?.sha512) throw new Error(`latest-mac.yml does not list ${name}`);
  const r = await fetch(`${BASE}/versions/${version}/${name}`);
  if (r.status === 404) { console.log(`${name} is not online yet: try again next run`); done(current); }
  if (!r.ok) throw new Error(`${name}: HTTP ${r.status}`);
  const a = createHash('sha256'), b = createHash('sha512');
  let size = 0;
  for await (const chunk of r.body) { a.update(chunk); b.update(chunk); size += chunk.length; }
  if (b.digest('base64') !== want.sha512 || size !== want.size) throw new Error(`${name} does not match latest-mac.yml`);
  return a.digest('hex');
}
const arm = await sha256(`CursorHop-${version}.dmg`);
const intel = await sha256(`CursorHop-${version}-intel.dmg`);

const next = cask
  .replace(/^ {2}version "[^"]+"$/m, `  version "${version}"`)
  .replace(/^ {2}sha256 arm: {3}"[0-9a-f]{64}",\n {9}intel: "[0-9a-f]{64}"$/m, `  sha256 arm:   "${arm}",\n         intel: "${intel}"`);
if (!next.includes(`version "${version}"`) || !next.includes(arm) || !next.includes(intel)) throw new Error('could not update the cask');
writeFileSync(CASK, next);
out('changed', 'true');
out('version', version);
