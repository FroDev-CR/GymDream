# GymDream · Weekly league

**Local testnet prototype.** Open [the full game](http://localhost:8787/jugar) after following [How to run](../README.md#how-to-run). Use [direct entry](http://localhost:8787/liga) to skip career setup. The profile and ranking live on the local server. Separate installations have separate leagues. The optional [short workshop](http://localhost:8787/taller) still works with disposable accounts. Its awards do not carry over to league profiles.

## Play

- Start a guest career. Build and run the gym normally. Open **Liga semanal** to pause the simulation. Closing the panel restores the previous pause state.
- **Mi estrategia** is a separate management challenge. Each week starts Monday at midnight in Costa Rica. Everyone on this installation gets the same 20 credits, limited to three upgrades per category. Each treadmill, bike or weight station covers two daily visits in its discipline. Cleaning and attention improve satisfaction. The seven-day demand is derived from the Monday date. Career money, simulated game speed and debug settings never enter the formula.
- The server accepts only the five investment quantities and the current week ID. It recomputes visits served and daily satisfaction, then divides total satisfaction points by total demand and multiplies by ten. Unserved visits contribute zero. Only the highest attempt counts. Earlier best scores win ties. The five top scores at the cutoff earn the right to claim 10, 6, 4, 3 and 2 test XLM respectively. A single participant can win a one-player league.
- **Mis premios** lets guests practice using the actual treadmill minigame. A successful manual repair in the regular gym also qualifies. The spare belt exercise does not affect the career. The one-time welcome bonus requires a linked profile, a manual repair and a league result of at least 500 points. Claiming the Soroban achievement is optional and separate.
- **Crear llave de acceso** registers a discoverable WebAuthn credential. Use a browser supporting WebAuthn JSON methods and a compatible authenticator. **Recuperar mi perfil** signs a fresh challenge to restore a league profile from a guest browser on this same installation. Only the current guest plan and repair flag can merge. Register before clearing browser data. The guest career save remains browser-local.

## Boundaries

The profile uses an HttpOnly session cookie valid for 30 days. WebAuthn verifies user presence and local user verification on registration and recovery. It is not an identity check or a user-controlled Stellar smart wallet. The demo server derives a custodial test account from its own disposable signing key and the random profile identifier. The client never receives a seed. The server pays fees and, when needed, creates a recipient account with a separate 2 test XLM starting balance before paying the prize. The prize transfer is a native payment. The contract still records only the achievement.

League results and payout receipts are kept in the ignored SQLite database under `.orbit/`. One local issuer process serializes all writes to Stellar. Each payout has a unique profile and reward key. The signed envelope is stored before broadcast so retries can recover the same hash. An expired ambiguous transaction is held for review to avoid double payment. If the testnet is reset, use a fresh local deployment.

The server trusts Godot for the repair report. Multiple guest sessions, multiple passkeys and automated strategies are possible. Guest accounts can occupy places on the leaderboard. Neither the score nor the winner list is independently attested on-chain. This prototype has no real funds, cashout, proof of unique person or public multi-server competition. Local runs use loopback. For a single isolated HTTPS preview see [the deployment notes](full-orbit-tests.md#isolated-https-preview).

## Checks

Run the setup command first. The HTTP test uses a separate ephemeral server on port 18787, the local testnet issuer configuration and an in-memory league database. It never attempts an eligible payment.

```powershell
npm --prefix orbit test
node --test game/tests/web/gym-auth.test.mjs
.tools/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path game --script res://tests/league.gd
```

For the separate live payment test, stop the local server before running `node orbit/league-live.mjs` so there is one writer for the issuer. It uses an in-memory league, simulated eligibility and a simulated week boundary. Its [achievement](https://stellar.expert/explorer/testnet/tx/8654aa75e553e1ff7f0268fe06617dd220138a1dbf4a2c3f1547a19a2c77de44), [bonus](https://stellar.expert/explorer/testnet/tx/bdcefad0d1b002172505d5e6baf79c587ca16cb86828a80ed202be78a3604cc4) and [weekly prize](https://stellar.expert/explorer/testnet/tx/71a214956dcf4a6fefd0b71c0e07c7992408dd149ce483e4986ba459af7ef0de) were confirmed on testnet. Those transaction links are integration evidence only. See the [original browser claim](../orbit/receipt.json) for the real workshop run.

The full-game HUD was captured in Godot. The web panel was tested with jsdom and the registration/recovery ceremonies used a software ES256 authenticator. A physical passkey and the combined league flow in a browser still need manual verification.
