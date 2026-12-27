<div align="center">
  <img src="docs/banner-github.png" alt="Infiltrado — EverFolk Studio" width="100%" />
</div>

<div align="center">
  <img src="docs/logo.png" alt="Infiltrado Logo" width="128" height="128" />

  # Infiltrado

  **Juego social de deducción y palabra secreta para amigos y parejas, con voz en vivo mediante SharePlay (FaceTime), mazos en CloudKit y modo Local.**

  [🌐 Web oficial (everfolkstudio.es)](https://everfolkstudio.es/infiltrado/) · [🔒 Privacidad](https://everfolkstudio.es/infiltrado/privacy.html) · [💬 Soporte](https://everfolkstudio.es/infiltrado/support.html)

  ![Swift 6](https://img.shields.io/badge/Swift-6.0-F05138?style=flat-square&logo=swift&logoColor=white)
  ![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-0A84FF?style=flat-square&logo=apple&logoColor=white)
  ![Platforms](https://img.shields.io/badge/iOS-17.0%2B-1C1C1E?style=flat-square)
  ![Multiplayer](https://img.shields.io/badge/SharePlay%20%7C%20CloudKit-174D38?style=flat-square)
  ![Version](https://img.shields.io/badge/Release-v1.0.0-22C55E?style=flat-square)
</div>

---

## Vistas de la aplicación

| Lobby & Mazos | Reparto secreto | Ronda de voz | Voto secreto | Veredicto |
| :---: | :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/lobby.png" alt="Lobby Infiltrado" width="180" /> | <img src="docs/screenshots/reveal.png" alt="Carta secreta" width="180" /> | <img src="docs/screenshots/speaking.png" alt="Ronda de pistas" width="180" /> | <img src="docs/screenshots/voting.png" alt="Votación" width="180" /> | <img src="docs/screenshots/result.png" alt="Resultado" width="180" /> |

---

## Características principales

- **Voz en vivo con SharePlay (`GroupActivities`):** Lanza la partida directamente en una llamada de FaceTime. `GroupSessionMessenger` sincroniza sala, roles, turnos, votos y mazos personalizados en tiempo real sin servidores externos.
- **Dos modos de juego:**
  - **Clásico (3–12 jugadores):** Todos conocen la palabra secreta excepto 1 o 2 infiltrados.
  - **Pareja Infiltrada (2–6 parejas):** Una pareja completa comparte el rol infiltrado y puede cubrirse durante el debate.
- **Palabra parecida o Impostor a ciegas:** Elige si el infiltrado recibe una palabra cercana o improvisa sin pista escuchando al resto.
- **Mazos personalizados + CloudKit:** 4 mazos integrados en español y editor de mazos propios. Cualquier mazo creado o seleccionado se sincroniza automáticamente con toda la sala en SharePlay.
- **Modo Local (pasa el móvil):** Juega en persona sin necesidad de conexión.
- **Estética *Mesa de Juego Táctil*:** Papel crema cálido, cartas físicas con gesto de mantener pulsado para revelar y controles en zona del pulgar.

---

## Seguridad y Privacidad

- **Sin cuentas ni servidores propios:** Toda la comunicación en línea usa exclusivamente **Apple SharePlay (`GroupActivities`)** y **CloudKit**.
- **Cero analíticas ni rastreo:** `NSPrivacyTracking: false` declarado en `Resources/PrivacyInfo.xcprivacy`.
- **Contacto y soporte:** `contact@everfolkstudio.es` · Propiedad intelectual: `copyright@everfolkstudio.es`.

---

## Compilación en local

1. Instala [XcodeGen](https://github.com/yonaskolb/XcodeGen):
   ```bash
   brew install xcodegen
   ```
2. Copia la configuración local opcional:
   ```bash
   cp Local.xcconfig.example Local.xcconfig
   ```
   *(Edita `DEVELOPMENT_TEAM` y `PRODUCT_BUNDLE_IDENTIFIER` en `Local.xcconfig` si vas a firmar en un dispositivo físico con SharePlay y CloudKit).*
3. Genera el proyecto y ejecuta los tests en Simulator:
   ```bash
   xcodegen generate
   xcodebuild test -project Infiltrado.xcodeproj -scheme Infiltrado -destination 'platform=iOS Simulator,name=iPhone 18 Pro'
   ```

---

<div align="center">
  Desarrollado por <strong>EverFolk Studio</strong> · <a href="https://everfolkstudio.es/infiltrado/">everfolkstudio.es/infiltrado</a>
</div>
