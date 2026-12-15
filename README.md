# GymDream · Liga semanal y Primera reparación

Play the full Godot gym simulator as a guest. Compete with a common weekly budget, repair equipment and optionally claim an achievement and testnet XLM. No production login or external wallet is needed.

[Watch the 31-second walkthrough](docs/demo/GymDream-Full-Orbit.mp4) · [Open a verified testnet receipt](https://stellar.expert/explorer/testnet/tx/6f3ac1d25cb3566a377ec1568cd2008b368134eb1bccfc567a0cac5508e6e0c7)

![The workshop with two customers training in GymDream](docs/screens/guided-gym.png)

## How to run

Use a clean checkout of the main branch on Windows 10/11 x64 with PowerShell, tar.exe, Node.js 26 with npm, internet access and a WebGL 2 browser. From the repository root run

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/orbit.ps1
```

The first run downloads Godot 4.7.2 and web templates, builds the game, installs locked dependencies and deploys the bundled contract with a new disposable testnet issuer. Wait for the local URL. Subsequent runs reuse the deployment. No environment variables are required. [ORBIT_PORT](orbit/.env.example) defaults to 8787.

### Start here

Open the home page printed by the server, normally [localhost:8787](http://localhost:8787/). The three paths run the same game export.

| Path | What to expect |
| --- | --- |
| [Demo guiada](http://localhost:8787/taller) | Two customers are training and the treadmill needs repair. Try the real puzzle and claim in about two minutes, without a passkey. |
| [Juego completo](http://localhost:8787/jugar) | Create or resume your local career, then open the league from the HUD. |
| [Probar la liga](http://localhost:8787/liga) | Open the weekly competition directly. Uses the same league profile as the full game. Leaves career saves untouched. |

The silent video uses scripted inputs in Godot. Its final QR code points to the separate browser transaction documented below.

### Play and compete

1. Open [GymDream](http://localhost:8787/jugar) in a recent Chrome or Edge browser. Set up the gym. Choose **Liga semanal** under **Entrenador**.
2. Allocate 20 credits for the same seven-day schedule as other players on this server. Submit a plan and open **Top 5**. A useful first plan is 2 treadmills, 2 bikes and 2 weight stations, with both service sliders at 0.
3. In **Mis premios**, practice a manual repair. Link a passkey to register the achievement and claim a one-time 1 XLM test bonus after scoring at least 500. The top five can claim 10, 6, 4, 3 and 2 test XLM after Monday at 00:00 in Costa Rica. No real money or withdrawals.
4. Use **Recuperar mi perfil** with the same passkey on this server to access league history from another browser. The guest career is local to its browser. Read [league rules and trust model](docs/league.md).

### Short workshop without a passkey

1. Visit [the local workshop](http://localhost:8787/taller). Choose **Abrir taller** and **Reparar manualmente**. Paying or closing returns to practice without an achievement.
2. Hold and drag the belt to follow the moving green guides for three rounds. Expand **Cuenta de prueba** to see the session address.
3. Choose **Reclamar en Stellar** or skip. After confirmation, open **Ver transacción** and compare the account and ledger. Retry network errors in the same tab.

## Public evidence

The recorded browser run used [contract CBNPT3UMI743HG7T4K3YVGSEPNLHBCTHOTPTFY6QIR7E3MJ7NVEZ36MG](https://stellar.expert/explorer/testnet/contract/CBNPT3UMI743HG7T4K3YVGSEPNLHBCTHOTPTFY6QIR7E3MJ7NVEZ36MG). [Deployment](https://stellar.expert/explorer/testnet/tx/16055d5f4da29a933cadd27e0dad57ec1167d55df5d01c8c359ce18e1edb4eb6) · [Award at ledger 6265819](https://stellar.expert/explorer/testnet/tx/6f3ac1d25cb3566a377ec1568cd2008b368134eb1bccfc567a0cac5508e6e0c7) · [Receipt](orbit/receipt.json).

Run `npm --prefix orbit ci --ignore-scripts` and `node orbit/verify.mjs` to verify that evidence without a signing key. Each fresh installation creates its own contract so the original signing key can stay private. Use the explorer link in the game for your own claim.

## Scope and limits

[Baseline 877f511](https://github.com/FroDev-CR/GymDream/commit/877f511c2c034c2555b43b4fb8135a874080fe27) captures the gym, repair minigame, controls, guest saves and Clerk/Supabase integration developed earlier in December 2026. We published that snapshot on December 15. The [16 Full Orbit commits](https://github.com/FroDev-CR/GymDream/compare/877f511...4aa1edf), also dated December 15, add the [Soroban contract](contract/src/lib.rs), isolated practice mode, manual completion signal, web bridge, session issuer, verification tests, weekly strategy competition, WebAuthn profiles and testnet payouts. Compare with `git diff 877f511..HEAD`.

Godot reports completion. The contract verifies issuer authorization and uniqueness per address. A modified client could report completion. This is a demo of issuer attestation. In the short workshop the disposable recipient key is discarded, so the player cannot recover the account. Short workshop sessions expire in 30 minutes or on restart. League profiles use a separate local database and server-managed testnet accounts. Testnet data may expire or reset. No tradable asset, production access, mainnet or real funds are involved.

[Testing and reproducibility](docs/full-orbit-tests.md) · [Submission draft, demo and checklist](docs/full-orbit.md) · [Game assets and licenses](game/assets/CREDITS.md) · [Optional accounts for the regular game](docs/cuentas-setup.md)

Godot, SimpleWebAuthn and jsdom use MIT. Stellar JS SDK and Soroban SDK use Apache-2.0. See [npm dependencies](orbit/package-lock.json) and [Rust dependencies](contract/Cargo.lock). Third-party assets retain their individual licenses. No additional license is granted for the game code.
