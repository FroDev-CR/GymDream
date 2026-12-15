# First Repair · Reproduction and checks

## What runs

The jury server binds to 127.0.0.1 only. It serves a fixed list of Godot export files and substitutes the isolated bridge for Clerk and Supabase scripts. Opening the regular export through `node scripts/serve.mjs` keeps the standard guest and optional account paths. The [league](league.md) runs inside the full game at `/jugar` or directly at `/liga`. The home page at `/` links to all routes. The short workshop at `/taller` skips loading or writing the player save and pauses the simulation.

On opening the workshop, the service creates a random session token and picks a fresh public address. It discards the recipient seed. Only a successful manual repair of the starter treadmill triggers the completion signal in Godot. The bridge reports this signal with the session and account. The service requires a started, completed session with that same address. A modified browser can forge the report. The token is held in page memory and the server keeps state in memory for 30 minutes. A page refresh starts a different session.

Only a claim requests funding for the disposable recipient from Friendbot. The local issuer submits the award and pays testnet fees. A single queue protects its transaction sequence. An outstanding request is shared and a completed one returns the same receipt. If a network response is lost, the server retains the transaction hash and checks it before retrying. A pending transaction can require a later retry. This single-process demo trusts the game client. Its ephemeral workshop is intended for testing only. Never attach real funds.

The constructor sets an immutable issuer. The `award` function calls `require_auth` for that issuer, checks persistent storage and writes the ledger number once per address. No transfer method exists. `issuer()` and `earned(player)` are public. Zero means absent. The contract stores no session token or personal data. Only the testnet address and ledger are needed for the achievement.

## Tests from the repository root

Run the [setup command](../README.md#how-to-run) first, then use a second PowerShell window.

```powershell
.tools/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path game --script res://tests/smoke.gd
.tools/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path game --script res://tests/orbit.gd
node --test game/tests/web/gym-auth.test.mjs orbit/*.test.mjs
node orbit/verify.mjs
node orbit/verify.mjs --horizon
node orbit/testnet.mjs
```

The Godot regression suite passed 1,121 checks. The workshop suite passed eight checks using the actual puzzle with a local stand-in for the browser. The isolated league entry and career checks passed nine assertions. The web suite also exercises account and league flows. Session tests include a synthetic lost response. The independent verifier checked the live contract hash, constructor, issuer, player, function and ledger against the [browser receipt](../orbit/receipt.json). The live test uses RPC simulation with authorization enforcement for an unauthorized source, simulates an already awarded address and recovers the existing receipt. Those rejection probes do not spend funds or write another award.

For an additional HTTP integration run on a disposable deployment, execute `node orbit/http-testnet.mjs` while the local server runs. Match `ORBIT_PORT` to the server if using a custom port. This test deliberately sends a synthetic completion report and writes an actual testnet record to test concurrency and replay. Its hash is separate from the recorded gameplay claim.

## Building the contract from source

The demo bundles the 1,022-byte [Wasm](../contract/first_repair.wasm) built from [Rust source](../contract/src/lib.rs) with Rust 1.100.1, Soroban SDK 30.0.0, Stellar CLI 30.0.1 and the checked-in Cargo lockfile.

```powershell
rustup target add wasm32v1-none
stellar contract build --manifest-path contract/Cargo.toml
Get-FileHash contract/target/wasm32v1-none/release/first_repair.wasm
```

Compare SHA-256 against the `wasm` field of the receipt. The deployment script checks the bundled binary against this digest. The public verifier fetches the deployed code and checks the same digest.

## Recovery and privacy

- The only local issuer seed lives in the ignored `.orbit/testnet.json`. Keep that file local. The jury server does not expose the repository or accept a seed from the page.
- For a temporary RPC or Friendbot outage, retry in the same tab. If setup fails, rerun the setup command. If testnet resets, start from a fresh checkout to deploy independently. Preserve historical evidence and clearly identify any new run.
- RPC transaction history can roll off. The verifier also checks the transaction envelopes with Horizon if necessary. Exit code 2 indicates missing history. If the contract or account has disappeared, verification fails explicitly.
- The recorded browser session used the real workshop. Paying left the achievement locked. Completing three manual rounds and opting in returned ledger 6265819. The independent clean-install HTTP test used a different contract.
- The regular export was checked for its original account scripts over HTTP. Account regression tests use local substitutes. No production account, production save or real funds are needed.

## Isolated HTTPS preview

Use a separate export and a new disposable issuer. Run `node orbit/deploy.mjs` once on the demo host with a private, persistent `.orbit` volume and the checked-in contract. Keep the volume and its backups outside the source tree on the host. Mount it only in the demo container. Serve the export exclusively through `node orbit/server.mjs`. Never serve the project directory as static files.

Leave `ORBIT_PUBLIC_ORIGIN` unset for local development. Set it only **inside an isolated container** to the exact HTTPS origin (for example `https://demo.example.org`, without a trailing slash). This enables a container listener on all interfaces. Publish its port only to host loopback or a private tunnel network. Forward the original Host and Origin through a trusted TLS proxy. Use one process. The server pins the WebAuthn origin, enables secure session cookies and limits anonymous POST traffic. Changing hostnames separates guest storage and passkey profiles.

The demo allows at most 6 new issuance attempts per minute and 120 per UTC day across both modes. Daily counts persist in the league database. A retry can consume allowance if an attempt failed. A confirmed repeat returns the existing receipt. The limits reduce testnet resource use. They do not establish player uniqueness or prove that anyone completed the puzzle. Use a stable hostname before submitting a public link.
