import {randomBytes} from 'node:crypto';
import {Keypair} from '@stellar/stellar-sdk';

export class Problem extends Error {
  constructor(status, code) { super(code); this.status = status; }
}

// One local process, one transaction source. Queue across sessions to avoid
// consuming the same Stellar sequence number in two simultaneous requests.
export function sessions(issue, now = Date.now) {
  const active = new Map();
  let tail = Promise.resolve();
  return async function handle(action, token, player) {
    for (const [id, value] of active) {
      if (!value.pending && value.until <= now()) active.delete(id);
    }
    if (action === 'session') {
      if (active.size >= 100) throw new Problem(429, 'capacity');
      // This demo account only receives a record. Never export or keep its seed.
      const account = Keypair.random().publicKey();
      const id = randomBytes(32).toString('hex');
      active.set(id, {player:account, until:now()+30*60_000, state:'new'});
      return {token:id, player:account};
    }
    const s = active.get(token);
    if (!s || player !== s.player) throw new Problem(403,'session');
    if (action === 'start') {
      if (s.state === 'new') s.state = 'playing';
      return {state:s.state};
    }
    if (action === 'complete') {
      if (s.state === 'new') throw new Problem(409,'not_started');
      s.state = 'completed';
      return {state:s.state};
    }
    if (action !== 'claim') throw new Problem(404,'unknown');
    if (s.state !== 'completed') throw new Problem(409,'not_repaired');
    if (s.receipt) return s.receipt;
    if (!s.pending) {
      s.pending = tail.then(() => issue(s)).then(result => {
        s.receipt = result;
        return result;
      }).finally(() => { s.pending = null; });
      tail = s.pending.catch(() => {});
    }
    return s.pending;
  };
}
