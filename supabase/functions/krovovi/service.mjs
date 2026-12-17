const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const MODES = ['endless', 'daily', 'weekly'];
const CITIES = ['sarajevo', 'istanbul', 'paris'];
const BOARDS = ['endless_all', 'endless_week', 'daily', 'weekly', 'endless_city'];
const ACTIONS = ['config', 'ticket', 'submit', 'board', 'backup', 'profile', 'inventory'];
const now = () => Date.now();
const whole = (v, lo, hi) => Number.isInteger(v) && v >= lo && v <= hi;
const object = v => !!v && typeof v === 'object' && !Array.isArray(v);
const hex = data => Array.from(new Uint8Array(data), b => b.toString(16).padStart(2, '0')).join('');
const canonical = value => Array.isArray(value) ? value.map(canonical) : object(value)
  ? Object.fromEntries(Object.keys(value).sort().map(k => [k,canonical(value[k])])) : value;
const hash = async obj => hex(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(JSON.stringify(canonical(obj)))));
const keys = (input, allowed) => Object.keys(input).every(k => allowed.includes(k));

async function boundedJson(req) {
  if (!req.body || !req.headers.get('content-type')?.toLowerCase().startsWith('application/json')) throw new SyntaxError();
  const reader = req.body.getReader();
  const decoder = new TextDecoder('utf-8', { fatal: true });
  let count = 0;
  let str = '';
  try {
    for (;;) {
      const { value, done } = await reader.read();
      if (done) break;
      count += value.byteLength;
      if (count > 50000) throw new RangeError();
      str += decoder.decode(value, { stream: true });
    }
    return JSON.parse(str + decoder.decode());
  } finally {
    await reader.cancel().catch(() => {});
  }
}

const codeOf = err => ({
  disabled: 403, not_found: 404, expired_or_time: 410, idempotency_conflict: 409, revision_conflict: 409,
  city_locked: 403, not_enough_coins: 409,
}[err] || 400);

function backupShape(snapshot) {
  // Opaque offline progress. Explicit top-level keys and size; never credits server wallet.
  return object(snapshot) && keys(snapshot, ['format', 'collection', 'scores']) && snapshot.format === 1 &&
    object(snapshot.collection) && object(snapshot.scores) && JSON.stringify(snapshot).length <= 31000;
}

/** @param {{ origins?: string[], authenticate: (token: string) => Promise<string | null> | string | null, rpc: (name: string, args: any) => Promise<any>, verify: (payload: any) => Promise<any>, clock?: () => number }} deps */
export function createHandler({ origins = [], authenticate, rpc, verify, clock = now }) {
  return async req => {
    const origin = req.headers.get('origin');
    const cors = { 'Content-Type': 'application/json', 'Cache-Control': 'no-store', Vary: 'Origin' };
    if (origin && origins.includes(origin)) cors['Access-Control-Allow-Origin'] = origin;
    const send = (status, data) => new Response(JSON.stringify(data), { status, headers: cors });
    if (origin && !origins.includes(origin)) return send(403, { error: 'origin' });
    if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: {
      ...cors, 'Access-Control-Allow-Headers': 'authorization, apikey, content-type', 'Access-Control-Allow-Methods': 'POST, OPTIONS',
      'Access-Control-Max-Age': '600',
    }});
    if (req.method !== 'POST') return send(405, { error: 'method' });
    const action = new URL(req.url).pathname.split('/').filter(Boolean).at(-1);
    if (!ACTIONS.includes(action)) return send(404, { error: 'route' });
    const auth = req.headers.get('authorization') || '';
    if (!/^Bearer [A-Za-z0-9._-]{20,4096}$/.test(auth)) return send(401, { error: 'authentication' });
    try {
      const user = await authenticate(auth.slice(7));
      if (typeof user !== 'string' || !UUID.test(user)) return send(401, { error: 'authentication' });
      if (+req.headers.get('content-length') > 50000) return send(413, { error: 'size' });
      const body = await boundedJson(req);
      if (!object(body)) return send(400, { error: 'body' });
      if (action !== 'config' && !await rpc('k4_rate', { p_user: user, p_action: action })) return send(429, { error: 'rate_limited' });
      let result;
      switch (action) {
        case 'config':
          result = await rpc('k4_config', {}); break;
        case 'ticket':
          if (!keys(body, ['request_id','mode','city']) || typeof body.request_id !== 'string' || !UUID.test(body.request_id) || !MODES.includes(body.mode) || !CITIES.includes(body.city)) return send(400, { error: 'ticket_input' });
          result = await rpc('k4_ticket', { p_user:user,p_request:body.request_id,p_mode:body.mode,p_city:body.city }); break;
        case 'submit': {
          if (!keys(body, ['ticket','ruleset','inputs']) || typeof body.ticket !== 'string' || !UUID.test(body.ticket) || body.ruleset !== 1 || !Array.isArray(body.inputs) || body.inputs.length < 1 || body.inputs.length > 512 ||
              !body.inputs.every(x => Array.isArray(x) && x.length === 2 && x.every(v => whole(v,0,1500000)))) return send(400, { error: 'replay_input' });
          const ticket = await rpc('k4_read_ticket', { p_user:user,p_ticket:body.ticket });
          if (!ticket) return send(404, { error: 'ticket' });
          const digest = await hash(body.inputs);
          if (ticket.receipt) return ticket.receipt.digest === digest ? send(200, ticket.receipt) : send(409, {error:'idempotency_conflict'});
          if (ticket.ruleset !== body.ruleset || clock() >= Date.parse(ticket.expires_at)) return send(410, { error: 'ticket_expired' });
          const elapsed = Math.max(0, Math.min(1501000, clock() - Date.parse(ticket.issued_at)));
          const proof = await verify({ ticket:{seed:ticket.seed,target:ticket.target,ruleset:ticket.ruleset}, inputs:body.inputs, elapsed });
          if (!proof?.ok) return send(422, { error:'replay_rejected',reason:proof?.error || 'invalid' });
          result = await rpc('k4_commit', { p_user:user,p_ticket:body.ticket,p_digest:digest,
            p_points:proof.points,p_roofs:proof.roofs,p_perfects:proof.perfects,p_complete:proof.complete,p_last_ms:proof.last_ms });
          break;
        }
        case 'board': {
          if (!BOARDS.includes(body.board) || !whole(body.period,0,100000) || !['all', ...CITIES].includes(body.city) || (body.board === 'endless_city') === (body.city === 'all')) return send(400, { error:'board_input' });
          const cursor = body.cursor ?? null;
          if (cursor !== null && (!Array.isArray(cursor) || cursor.length !== 2 || !whole(cursor[0],0,1600) || typeof cursor[1] !== 'string' || !UUID.test(cursor[1]))) return send(400,{error:'cursor'});
          result = await rpc('k4_board',{ p_user:user,p_board:body.board,p_period:body.period,p_city:body.city,
            p_limit:whole(body.limit,1,50)?body.limit:20,p_after_points:cursor?.[0]??null,p_after_owner:cursor?.[1]??null }); break;
        }
        case 'backup': {
          const payload = body.payload ?? null;
          if (payload !== null && (!backupShape(payload) || !whole(body.revision,0,1e9))) return send(400, { error:'backup_input' });
          result = await rpc('k4_backup',{p_user:user,p_revision:body.revision??0,p_payload:payload,p_digest:payload?await hash(payload):null}); break;
        }
        case 'profile': {
          if (body.alias != null && (typeof body.alias !== 'string' || !/^[A-Za-z0-9 _-]{3,24}$/.test(body.alias))) return send(400,{error:'alias'});
          result = await rpc('k4_profile',{p_user:user,p_alias:body.alias??null}); break;
        }
        case 'inventory': {
          const item = body.item ?? null;
          if (item !== null && (typeof item !== 'string' || !/^(city|cat|scarf):[a-z_]{3,20}$/.test(item))) return send(400,{error:'item'});
          result = await rpc('k4_inventory',{p_user:user,p_item:item}); break;
        }
      }
      return result?.error ? send(codeOf(result.error), result) : send(200, result);
    } catch (e) {
      if (e instanceof RangeError) return send(413, { error:'size' });
      if (e instanceof SyntaxError || e instanceof TypeError && e.message.includes('UTF-8')) return send(400, { error:'json' });
      return send(503, { error:'temporarily_unavailable' });
    }
  };
}
