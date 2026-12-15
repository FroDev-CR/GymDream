# GymDream · Primera reparación

Fix the treadmill in a Godot gym, then optionally claim one public achievement on Stellar testnet. The workshop runs without a wallet, production login or personal data.

## How to run

Use a clean checkout of the Full Orbit branch on Windows 10/11 x64 with PowerShell, tar.exe, Node.js 26 with npm, internet access and a WebGL 2 browser. From the repository root run

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/orbit.ps1
```

The first run downloads Godot 4.7.2 and web templates, builds the game, installs locked dependencies and deploys the bundled contract with a new disposable testnet issuer. Wait for the local URL. Subsequent runs reuse the deployment. No environment variables are required. [ORBIT_PORT](orbit/.env.example) defaults to 8787.

1. Visit [the local workshop](http://127.0.0.1:8787/). Choose **Abrir taller** and **Reparar manualmente**. Paying or closing returns to practice without an achievement.
2. Hold and drag the belt to follow the moving green guides for three rounds. Expand **Cuenta de prueba** to see the session address.
3. Choose **Reclamar en Stellar** or skip. After confirmation, open **Ver transacción** and compare the account and ledger. Retry network errors in the same tab.

## Public evidence

The recorded browser run used [contract CBNPT3UMI743HG7T4K3YVGSEPNLHBCTHOTPTFY6QIR7E3MJ7NVEZ36MG](https://stellar.expert/explorer/testnet/contract/CBNPT3UMI743HG7T4K3YVGSEPNLHBCTHOTPTFY6QIR7E3MJ7NVEZ36MG). [Deployment](https://stellar.expert/explorer/testnet/tx/16055d5f4da29a933cadd27e0dad57ec1167d55df5d01c8c359ce18e1edb4eb6) · [Award at ledger 6265819](https://stellar.expert/explorer/testnet/tx/6f3ac1d25cb3566a377ec1568cd2008b368134eb1bccfc567a0cac5508e6e0c7) · [Receipt](orbit/receipt.json).

Run `npm --prefix orbit ci --ignore-scripts` and `node orbit/verify.mjs` to verify that evidence without a signing key. Each fresh installation creates its own contract so the original signing key can stay private. Use the explorer link in the game for your own claim.

## Scope and limits

[Baseline 877f511](https://github.com/FroDev-CR/GymDream/commit/877f511c2c034c2555b43b4fb8135a874080fe27) contains the pre-existing gym, repair minigame, controls, guest saves and Clerk/Supabase integration. Its publication date does not represent when the game was built. Full Orbit adds the [Soroban contract](contract/src/lib.rs), isolated practice mode, manual completion signal, web bridge, session issuer, verification and tests. Compare with `git diff 877f511..HEAD`.

Godot reports completion. The contract verifies issuer authorization and uniqueness per address. A modified client could report completion. This is a demo of issuer attestation. The disposable recipient key is discarded, so the player cannot recover the account. Sessions expire in 30 minutes or on restart. Testnet data may expire or reset. No tradable asset, production access, mainnet or real funds are involved.

[Testing and reproducibility](docs/full-orbit-tests.md) · [Submission draft, demo and checklist](docs/full-orbit.md) · [Game assets and licenses](game/assets/CREDITS.md) · [Optional accounts for the regular game](docs/cuentas-setup.md)

Godot uses MIT. Stellar JS SDK and Soroban SDK use Apache-2.0. See [npm dependencies](orbit/package-lock.json) and [Rust dependencies](contract/Cargo.lock). Third-party assets retain their individual licenses. No additional license is granted for the game code.
