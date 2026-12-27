# SPEC.md — Infiltrado (MVP)

## 1. Visión del Producto
Juego social de deducción y palabra secreta diseñado para **grupos de amigos y parejas**, optimizado para jugarse **por voz en vivo mediante SharePlay (FaceTime)** y con un **modo Local (pasa el móvil)** para jugar en persona. Utiliza **CloudKit** para almacenar mazos de palabras, categorías temáticas y estadísticas sin servidores externos.

## 2. Modos de Juego (MVP)
- **Modo Clásico (3–12 jugadores):** Todos reciben la misma palabra secreta excepto 1 o 2 impostores (configurable: palabra parecida o sin palabra).
- **Modo Parejas — *Pareja Infiltrada* (2–6 parejas):** Los jugadores se agrupan en parejas en el lobby. Una pareja completa es la infiltrada y recibe la palabra falsa (o rol infiltrado), pudiendo cubrirse mutuamente durante el debate por voz.

## 3. Flujo de Partida
1. **Inicio / Lobby:** Iniciar partida por **SharePlay** (en llamada FaceTime) o **Modo Local**. Elegir modo (Clásico / Parejas), emparejar jugadores, seleccionar categoría/mazo y configurar nº de impostores.
2. **Reparto Secreto:** Pantalla de tarjeta protegida (*"Mantén pulsado para revelar"*). Muestra rol, palabra secreta y, en Modo Parejas, quién es tu pareja.
3. **Ronda de Pistas (Voz en vivo):** Indicador visual del turno actual y orden de palabra mientras los jugadores hablan por FaceTime/SharePlay (con temporizador opcional).
4. **Debate y Votación:** Votación secreta simultánea desde cada dispositivo para expulsar al sospechoso (o pareja sospechosa).
5. **Resolución y Marcador:** Revelación dramática del rol del expulsado, asignación de puntos y opción de nueva ronda.

## 4. Arquitectura Técnica (iOS Nativo)
- **Stack:** Swift 6, SwiftUI, `@Observable` (`Observation`), iOS 17.0+.
- **Multijugador Online con Voz:** `GroupActivities` (**SharePlay**) sobre FaceTime. `GroupSessionMessenger` sincroniza estado de sala, turnos, palabras cifradas/asignadas por participante y votos en tiempo real.
- **Persistencia y Mazos Online:** **CloudKit** (`CKContainer` público para mazos comunitarios/oficiales y privado para mazos propios y estadísticas).
- **Pruebas en Local (Simulator):** Modo *Pass & Play* local + simulador de sesión SharePlay (`MockSessionTransport`) para testear todo el flujo sin necesitar dos dispositivos físicos en desarrollo.

## 5. Mazos Iniciales (Offline-first + CloudKit)
- **Cotidiano y Lugares** (ej. *Playa / Piscina*, *Cine / Teatro*)
- **Parejas y Citas** (ej. *Cena romántica / Picnic*, *Aniversario / San Valentín*)
- **Fiesta y Viajes** (ej. *Festival / Concierto*, *Camping / Hotel*)
- **Comida y Bebida** (ej. *Sushi / Poke*, *Café / Té*)

## 6. Criterios de Rendimiento, Testing y Escalabilidad
- **Testing:** 21 tests de Swift Testing en verde (clásico + parejas, eliminación de pareja, puntuación, voto inválido, impostor a ciegas, revancha, `usedPairIds`, reinicio de marcador, mazos propios, persistencia local, fallback de CloudKit, round-trip de `SharePlayMessage.syncDeck` y `receiveSyncedDeck` sin duplicados). Compilación estricta Swift 6, `@Observable` y concurrencia completa.
- **Rendimiento:** objetivo < 2 s por ronda en simulador iPhone 18 Pro; memoria estable con `@Observable`; SharePlay sincronización O(n) por sesión.
- **Escalabilidad:** CloudKit base pública para mazos comunitarios con `resultsLimit: 50`; persistencia local JSON para mazos propios; soportar hasta 6 parejas (12 jugadores) en modo Parejas.
