import {address, award, fund, read, server, waitFor} from './stellar.mjs';

export function issuer({signer, contract}) {
  return async function issue(s) {
    const earned = () => read(signer.publicKey(),contract,'earned',address(s.player));
    if (s.hash) {
      // Do not re-sign on a dropped HTTP reply. Resolve ambiguous submissions.
      const seen = await server.getTransaction(s.hash);
      if (seen.status === 'FAILED' ||
          (seen.status === 'NOT_FOUND' && Date.now() - s.sentAt > 110_000 && !(await earned()))) {
        s.hash = undefined;
      } else if (seen.status === 'NOT_FOUND') {
        await waitFor(s.hash);
      }
    }
    if (!s.hash) {
      await fund(s.player);
      await award(signer,contract,s.player,hash => {
        s.sentAt = Date.now();
        s.hash = hash;
      });
    }
    const ledger = await earned();
    if (!ledger) throw Error('Not confirmed');
    return {hash:s.hash, player:s.player, contract, ledger};
  };
}
