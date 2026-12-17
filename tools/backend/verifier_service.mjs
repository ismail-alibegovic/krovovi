import { createServer } from 'node:http';
import { execFile } from 'node:child_process';
import { timingSafeEqual } from 'node:crypto';
import { mkdtemp, writeFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { promisify } from 'node:util';

const run = promisify(execFile);
const secret = process.env.KROVOVI_VERIFIER_SECRET;
if (!secret || secret.length < 32) throw new Error('Set a local verifier secret of at least 32 characters.');
const bind = process.env.BIND_HOST || '127.0.0.1';
const port = Number(process.env.PORT || 8784);
const project = resolve(process.env.KROVOVI_GAME_PATH || '.');
let concurrent = 0;

function reply(res, code, body) {
  res.writeHead(code, { 'content-type': 'application/json', 'cache-control': 'no-store' });
  res.end(JSON.stringify(body));
}
createServer({ requestTimeout: 10000, headersTimeout: 5000, keepAliveTimeout: 3500 }, async (req, res) => {
  if (req.method === 'GET' && req.url === '/health') return reply(res, 200, { ok: true });
  if (req.method !== 'POST' || req.url !== '/v1/verify') return reply(res, 404, { error: 'not_found' });
  const received = Buffer.from(String(req.headers.authorization || ''));
  const expected = Buffer.from(`Bearer ${secret}`);
  if (received.length !== expected.length || !timingSafeEqual(received, expected)) return reply(res, 401, { error: 'unauthorized' });
  if (+req.headers['content-length'] > 16384) return reply(res, 413, { error: 'size' });
  if (concurrent >= Number(process.env.MAX_WORKERS || 4)) return reply(res, 503, { error: 'busy' });
  concurrent++;
  let dir;
  try {
    let raw = '';
    for await (const chunk of req) {
      raw += chunk.toString('utf8');
      if (Buffer.byteLength(raw) > 16384) return reply(res, 413, { error: 'size' });
    }
    const msg = JSON.parse(raw);
    if (!msg || !Array.isArray(msg.inputs) || msg.inputs.length > 512 || !msg.ticket) return reply(res, 400, { error: 'schema' });
    dir = await mkdtemp(join(tmpdir(), 'krovovi-replay-'));
    const input = join(dir, 'request.json');
    await writeFile(input, JSON.stringify(msg), { mode: 0o600 });
    const { stdout } = await run(process.env.GODOT_BIN || 'godot', [
      '--headless', '--path', project, '--script', 'res://tools/backend/verify_replay.gd', '--', input,
    ], { timeout: 6000, maxBuffer: 65536 });
    const line = stdout.split('\n').find((l) => l.startsWith('K4_RESULT:'));
    if (!line) return reply(res, 503, { error: 'verifier_unavailable' });
    return reply(res, 200, JSON.parse(line.slice(10)));
  } catch (err) {
    return reply(res, err instanceof SyntaxError ? 400 : 503, { error: 'verification_unavailable' });
  } finally {
    if (dir) await rm(dir, { recursive: true, force: true }).catch(() => {});
    concurrent--;
  }
}).listen(port, bind, () => console.log('KROVOVI verifier ready'));
