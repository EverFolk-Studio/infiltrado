# BUILD_PLAN.md — Infiltrado

## Estado Actual
MVP + 5 mejoras: hoja de Reglas y Privacidad (`?` en el lobby), modo Impostor a ciegas, editor de mazos propios con persistencia JSON local + espejo opcional en CloudKit privado, revancha en la misma mesa sin repetir pareja (`usedPairIds`) con reinicio de marcador, y sincronización automática de mazos propios por SharePlay (`SharePlayMessage.syncDeck` + `GameEngine.receiveSyncedDeck`).
Verificado con `xcodegen generate`, `xcodebuild test` en `iPhone 18 Pro` (21 tests de Swift Testing en verde) y build Release genérico iOS sin firma (`BUILD SUCCEEDED`). Sitio legal/landing completo en `docs/` (`index.html`, `privacy.html`, `terms.html`, `refunds.html`, `support.html`, `cookies.js`, `robots.txt`, `sitemap.xml`) para `https://everfolkstudio.es/infiltrado/` con contacto `contact@everfolkstudio.es`, DMCA `copyright@everfolkstudio.es`, formulario mailto con consentimiento, preferencias de cookies granulares y enlaces nativos en la app. Secretos protegidos con `.gitignore` + `.env.example`.
Se añadió `## 6. Criterios de Rendimiento, Testing y Escalabilidad` en SPEC.md y `BUILD_PLAN.md`.
Pendiente fuera del MVP: estadísticas en CloudKit privado; pruebas en dos dispositivos físicos con FaceTime.

## Mapa de Archivos Clave
- `project.yml`: XcodeGen (iOS 17, Swift 6, strict concurrency completa, app + tests, scheme, entitlements SharePlay + CloudKit).
- `Local.xcconfig.example`: plantilla de firma local; `Local.xcconfig` está ignorado por git.
- `Resources/PrivacyInfo.xcprivacy`: privacidad (`NSPrivacyTracking = false`, UserDefaults `CA92.1`).
- `Resources/Assets.xcassets/`: `AppIcon` 1024×1024 opaco y `AccentColor`.
- `Sources/App/InfiltradoApp.swift`: entrypoint `@main` → `RootView`.
- `Sources/Models/GameModels.swift`: modelos (`GameMode`, `ConnectionMode`, `ImpostorClueMode`, `Player`, `CouplePair`, `WordPair`, `WordDeck`, `GamePhase`, `RoleAssignment` con `isBlind`, `Vote`, `RoundOutcome`), 4 mazos integrados (10 parejas cada uno) y mesa de ejemplo.
- `Sources/Models/CustomDeckDraft.swift`: borrador validable de mazo propio (título + parejas; mínimo 3 parejas completas).
- `Sources/Services/GameEngine.swift`: fuente de verdad (`@MainActor @Observable`): mesa, parejas, mazos, `impostorClueMode`, `usedPairIds`, reparto, turnos, temporizador de 45 s, votación secuencial, recuento, empates, marcador, `playAgainSameTable()`, `resetScores()`, mazos propios, `receiveSyncedDeck(_:)` (altas/cambios sin duplicados por `id`) y sync SharePlay.
- `Sources/Services/SharePlayService.swift`: `InfiltradoActivity`, `GroupSession`, `GroupSessionMessenger`, `GameAction`/`GameSnapshot` (incluye `impostorClueMode` y `usedPairIds`), `SharePlayMessage` (`.syncDeck`, `.syncRound`, `.action`, `.requestSnapshot`), `broadcastDeck(_:)`, detección de anfitrión y estados de error suaves.
- `docs/index.html`, `docs/privacy.html`, `docs/terms.html`, `docs/refunds.html`, `docs/support.html`: páginas estáticas móviles (crema `#F7F3EB`, tinta `#16161A`, carmesí `#D63826`, verde `#174D38`) de Infiltrado por EverFolk Studio, con contacto `contact@everfolkstudio.es` y DMCA `copyright@everfolkstudio.es`; `docs/robots.txt` y `docs/sitemap.xml` apuntan a `https://everfolkstudio.es/infiltrado/`.
- `docs/cookies.js`: barra inferior de primera visita y modal «Preferencias de Cookies» con toggles granulares (esencial siempre activo, visualización y métricas anónimas desactivadas por defecto), persistencia en `localStorage` (`infiltrado_cookie_prefs`), sin cookies ni rastreadores.
- `docs/support.html`: formulario estático de contacto con validación cliente, checkbox de consentimiento obligatorio sin marcar por defecto y envío vía `mailto:contact@everfolkstudio.es`.
- `.env.example`: plantilla de variables opcionales (`DEVELOPMENT_TEAM`, `PRODUCT_BUNDLE_IDENTIFIER`) sin valores reales; `.gitignore` bloquea `.env` y `.env.*` salvo `.env.example`.
- `docs/icon.png` y `docs/screenshots/`: icono y capturas usados por la landing `docs/index.html`.
- `Sources/Services/CloudKitDeckService.swift`: lee `CommunityDeck.payload` (base pública) y guarda `CustomDeck.payload` en la base privada con fallback silencioso; sin iCloud/simulador/offline devuelve `.unavailable` o `false` sin lanzar error.
- `Sources/Services/CustomDeckStore.swift`: persistencia local de mazos propios en `Application Support/Infiltrado/custom-decks.json`.
- `Sources/Theme/TabletopTheme.swift` y `TabletopComponents.swift`: paleta “Mesa de Juego Táctil”, tipografía, tarjetas, botones táctiles, avatares, tira de turnos y controles.
- `Sources/ViewModels/`: `LobbyViewModel` (`addCustomDeck`/`selectDeck` difunden `.syncDeck` si hay SharePlay activo), `RevealViewModel`, `SpeakingViewModel`, `VotingViewModel`, `ResultViewModel` (`@MainActor @Observable final class`).
- `Sources/Views/`: `RootView`, `LobbyView`, `RevealCardView`, `SpeakingRoundView`, `VotingView`, `ResultView`, `RulesAndPrivacySheet` (reglas, FaceTime + SharePlay, modo local y privacidad) y `CustomDeckEditorSheet` (creador de mazos propios).
- `Tests/InfiltradoTests.swift`: 21 tests de Swift Testing (reparto Clásico 1/2, Pareja Infiltrada, eliminación de pareja, puntuación, voto inválido, impostor a ciegas, revancha y `usedPairIds`, reinicio de marcador, mazos propios, persistencia local, fallback de CloudKit, round-trip de `SharePlayMessage.syncDeck` y `receiveSyncedDeck` sin duplicados).
- `README.md`: puesta en marcha, arquitectura de SharePlay/CloudKit y comandos de verificación.
- `docs/`: landing legal y soporte estáticos para `everfolkstudio.es/infiltrado/` / App Store Connect.

## Notas Técnicas
- **SharePlay:** el anfitrión es el participante con UUID más bajo; publica un `GameSnapshot` tras cada mutación. Los clientes envían `GameAction` y piden snapshot al conectar. El temporizador del cliente se reinicia con el tiempo restante recibido. Si la activación falla (p. ej. Simulador), `SharePlayService` pasa a `.unavailable` y la partida sigue en local.
- **CloudKit:** record type `CommunityDeck`, campo `payload` (String JSON de `WordDeck`), base pública, `resultsLimit: 50`. La app solo lee; los mazos integrados siempre están disponibles.
- **Puntuación:** 2 puntos por victoria (`GameEngine.pointsForWin`). Empate: se elimina la primera opción por orden de mesa y `RoundOutcome.wasTie` queda a `true`.

## Tareas
- [x] Definir concepto, voz (SharePlay/FaceTime) y modos (Clásico + Parejas).
- [x] Crear `SPEC.md` y `BUILD_PLAN.md`.
- [x] Elegir dirección visual (Opción 1: Mesa de Juego Táctil).
- [x] Generar proyecto Xcode base (`project.yml` + `xcodegen generate`) y compilar en Simulator.
- [x] Implementar motor de juego (Clásico + Parejas) y 4 mazos iniciales offline.
- [x] Implementar pantallas del flujo completo (Lobby, Revelar Carta, Turnos, Votación, Resultado).
- [x] Integrar `GroupActivities` (SharePlay) con sincronización por anfitrión y fallback local.
- [x] Integrar lectura de mazos comunitarios con CloudKit y fallback offline.
- [x] Añadir `RulesAndPrivacySheet` y botón `?` accesible en la cabecera del lobby.
- [x] Impostor a ciegas (`ImpostorClueMode.blind`): sin palabra y `isBlind` en el reparto y en la carta.
- [x] Creador de mazos propios con persistencia local, espejo opcional en CloudKit privado y borrado desde el carrusel.
- [x] Revancha en la misma mesa (`playAgainSameTable`) sin repetir pareja y acción “Reiniciar marcador”.
- [x] Sincronizar automáticamente mazos propios por SharePlay (`SharePlayMessage.syncDeck` + `receiveSyncedDeck` sin duplicados).
- [x] Publicar páginas estáticas de privacidad y soporte de EverFolk Studio en `docs/`.
- [x] Completar `docs/` para App Store / TestFlight: landing, términos, privacidad, soporte, `robots.txt`, `sitemap.xml` y enlaces nativos en `RulesAndPrivacySheet`.
- [x] Cumplimiento web: formulario con consentimiento, preferencias de cookies granulares (`docs/cookies.js`), política de devoluciones (`docs/refunds.html`), enlaces en footers y `sitemap.xml`.
- [x] Protección de secretos: `.gitignore` para `.env*` y plantilla `.env.example`; verificado que `docs/` y `Sources/` no contienen claves ni tokens.
- [ ] Prueba manual en dos dispositivos con FaceTime + SharePlay real (incluida recepción de mazo propio en sala).
- [x] Corregido error `#expect(allSatisfy(\.` en Tests/InfiltradoTests.swift (cierre closure syntax).
- [x] Añadida sección `## 6. Criterios de Rendimiento, Testing y Escalabilidad` en SPEC.md y BUILD_PLAN.md.
- [ ] (Post-MVP) Estadísticas en CloudKit privado.
