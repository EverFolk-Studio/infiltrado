<div align="center">
  <img src="docs/banner-github.png" alt="Infiltrado — EverFolk Studio" width="100%" />
</div>

# Infiltrado

Juego social de deducción y palabra secreta para **amigos y parejas**, diseñado para jugar **por voz en vivo mediante SharePlay (FaceTime)** o en **modo Local (pasa el móvil)**.

- **Web y soporte:** [everfolkstudio.es/infiltrado](https://everfolkstudio.es/infiltrado/)
- **Contacto:** `contact@everfolkstudio.es`

## Modos de juego
- **Clásico (3–12 jugadores):** Todos comparten la palabra secreta excepto 1 o 2 infiltrados (con palabra parecida o *a ciegas*).
- **Pareja Infiltrada (2–6 parejas):** Una pareja entera comparte la palabra falsa y puede cubrirse mutuamente durante el debate por voz.

## Características
- **Voz en vivo con SharePlay (`GroupActivities`):** Sincronización de sala, reparto secreto, turnos, votación y mazos personalizados en tiempo real sobre FaceTime.
- **Mazos personalizados + CloudKit:** 4 mazos integrados en español y editor de mazos propios con sincronización automática para toda la sala.
- **Swift 6 + SwiftUI (`@Observable`):** Arquitectura limpia sin dependencias externas.

## Compilar en local
1. Instala [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).
2. Copia `Local.xcconfig.example` a `Local.xcconfig` y configura tu `DEVELOPMENT_TEAM` y `PRODUCT_BUNDLE_IDENTIFIER` si vas a firmar en dispositivo real.
3. Genera el proyecto y compila:
   ```bash
   xcodegen generate
   xcodebuild test -project Infiltrado.xcodeproj -scheme Infiltrado -destination 'platform=iOS Simulator,name=iPhone 18 Pro'
   ```
