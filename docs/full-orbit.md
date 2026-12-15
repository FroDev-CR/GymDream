# Full Orbit · Material para revisión

## Submission draft

**GymDream — First Repair**

A gym simulator already has a natural skill check. Can you get a broken treadmill working again? In GymDream, players can pay for service or repair it themselves. Only the hands-on route unlocks an optional Stellar testnet achievement.

Game developers and community organizers often need to show a milestone outside a game without giving viewers access to a player's save. First Repair lets anyone inspect which issuer recorded the milestone, which public account received it and when it happened. The player's private game state stays off-chain.

The Godot client reports a successful manual repair. A local Node service binds the session to a disposable recipient and submits a sponsored call. The Soroban contract requires the designated issuer's authorization and stores the first ledger for that address. Public readers can call `earned(player)`. Duplicate awards are rejected, and repeated HTTP requests reuse the receipt. This prototype trusts the game client and makes no anti-cheat or wallet ownership claim.

Players can also enter the weekly strategy league from the full game. Each player gets the same budget and schedule. The local server calculates rankings from investment decisions. A passkey can link a persistent profile to a server-managed testnet account. Players can claim a first challenge bonus or a top-five prize after the weekly cutoff. These are native testnet XLM payments with no real-world value. The server determines eligibility.

We developed the management game and repair puzzle earlier in December 2026, before the Full Orbit integration. Our Full Orbit work begins after public baseline `877f511` and covers the weekly league, WebAuthn profiles, native testnet payouts, practice flow, bridge, Rust contract, issuer, tests and public verifier. The local demo requires no production credentials. See **How to run** in the README.

- [Source on main](https://github.com/FroDev-CR/GymDream) · [Full Orbit changes](https://github.com/FroDev-CR/GymDream/compare/877f511...4aa1edf)
- [Testnet contract](https://stellar.expert/explorer/testnet/contract/CBNPT3UMI743HG7T4K3YVGSEPNLHBCTHOTPTFY6QIR7E3MJ7NVEZ36MG)
- [Browser claim](https://stellar.expert/explorer/testnet/tx/6f3ac1d25cb3566a377ec1568cd2008b368134eb1bccfc567a0cac5508e6e0c7)
- [Walkthrough](demo/GymDream-Full-Orbit.mp4) · Scripted play in Godot with a QR link to the separate browser claim.
- [Public evidence](../orbit/receipt.json)

## Guion opcional para presentación en vivo de 60 segundos

| Tiempo | Imagen y acción | Voz |
| --- | --- | --- |
| 0–10 s | Abrir el taller y señalar las dos opciones. | «GymDream es un simulador de gimnasio. Hoy vamos a reparar la caminadora con nuestras manos.» |
| 10–25 s | Elegir reparación manual y seguir las guías verdes. | «Este reto ya existía. Para Full Orbit conectamos su resultado con un logro opcional en Stellar.» |
| 25–35 s | Expandir la cuenta y reclamar. | «La demo usa una cuenta desechable de testnet. El emisor paga la operación. No compartimos el correo ni la partida.» |
| 35–50 s | Abrir la transacción confirmada. | «Godot comunica el resultado. Soroban comprueba quién lo emite y evita repetirlo para esa dirección.» |
| 50–60 s | Mostrar el bloque, la cuenta y la consulta pública del recibo. | «Cualquiera puede comprobar el registro. El juego sigue siendo responsable de evaluar la reparación.» |

Usá el hash de la toma si grabás una partida nueva. El verificador de referencia corresponde a la partida original del 15 de diciembre.

## Checklist de entrega

- [x] Diferenciar el juego previo del código de la competencia y conservar la referencia pública.
- [x] Probar el taller real, un reclamo de navegador, lectura pública, rechazos, concurrencia y reintento.
- [x] Probar arranque limpio con emisor desechable independiente.
- [ ] Revisar elegibilidad, autoría, licencias y condiciones de publicidad con quienes vayan a participar.
- [x] Revisar el diff desde `877f511`, comprobar que no incluye semillas ni configuración privada de producción y repetir `node orbit/verify.mjs`.
- [x] Publicar únicamente la rama sanitizada con autorización y verificar el árbol de archivos en la API pública de GitHub.
- [x] Inscripción individual en Full Orbit confirmada en DoraHacks.
- [ ] Revisar el texto y el video antes de compartirlos.
- [ ] Con aprobación específica, enviar el BUIDL con el enlace público exacto y verificar el estado de entrega. No usar localhost como enlace público.

El [horario de DoraHacks](https://dorahacks.io/hackathon/stellar-hacks-full-orbit/detail) indica del 14 de diciembre de 2026 a las 10 a. m. al 29 de diciembre a las 2 p. m. en Costa Rica (UTC−6). El contador oficial prevalece. Según las [reglas](https://dorahacks.io/hackathon/stellar-hacks-full-orbit/rules), se evalúa el trabajo del período disponible al cierre. Revisá el estado de la convocatoria antes de enviar.
