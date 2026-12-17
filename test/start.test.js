// test/start.test.js — runs the server as a real program, to test start-up.
const { test } = require('node:test');
const assert = require('node:assert');
const { spawn } = require('child_process');
const { once } = require('events');
const os = require('os');
const path = require('path');
const { start, shutdown } = require('../tools/server');

const serverFile = path.join(__dirname, '..', 'tools', 'server.js');

function run(env) {
  return spawn(process.execPath, [serverFile], {
    env: { ...process.env, PORT: '0', ...env },
  });
}

test('without a database the program starts and stops cleanly', async () => {
  const child = run({ DB_URL: '' });
  let out = '';
  await new Promise((resolve) => {
    child.stdout.on('data', (d) => {
      out += d;
      if (out.includes('listening')) resolve();
    });
  });
  child.kill('SIGTERM');
  const [code] = await once(child, 'exit');
  assert.strictEqual(code, 0);
});

test('an unreachable database makes the program exit with 1', async () => {
  const child = run({ DB_URL: 'postgres://localhost:1/site' });
  let err = '';
  child.stderr.on('data', (d) => { err += d; });
  const [code] = await once(child, 'close');
  assert.strictEqual(code, 1);
  assert.match(err, /cannot reach the database/);
});

test('shutdown closes the database connections', async () => {
  let ended = false;
  const counter = { end: () => { ended = true; } };
  const s = start({ port: 0, siteDir: os.tmpdir(), appEnv: 'test' }, counter);
  await once(s, 'listening');
  shutdown(s, 'test', counter);
  await once(s, 'close');
  assert.strictEqual(ended, true);
});
