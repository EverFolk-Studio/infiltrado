import Foundation

// MARK: - Configuration

enum GameMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case classic
    case couples

    var id: String { rawValue }

    var title: String {
        switch self {
        case .classic: "Clásico"
        case .couples: "Pareja Infiltrada"
        }
    }

    var eyebrow: String {
        switch self {
        case .classic: "MODO 01 · CLÁSICO"
        case .couples: "MODO 02 · PAREJAS"
        }
    }

    var tagline: String {
        switch self {
        case .classic: "Todos comparten la palabra. Uno o dos mienten."
        case .couples: "Una pareja entera recibe la palabra falsa y se cubre."
        }
    }

    var playerRangeText: String {
        switch self {
        case .classic: "3–12 jugadores"
        case .couples: "2–6 parejas"
        }
    }

    var ruleText: String {
        switch self {
        case .classic: "1 o 2 infiltrados"
        case .couples: "1 pareja infiltrada"
        }
    }

    var iconName: String {
        switch self {
        case .classic: "person.3.fill"
        case .couples: "heart.circle.fill"
        }
    }

    var accent: ModeAccent {
        switch self {
        case .classic: .crimson
        case .couples: .forest
        }
    }
}

enum ModeAccent: Sendable {
    case crimson
    case forest
}

enum ConnectionMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case sharePlay
    case local

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sharePlay: "SharePlay • En llamada"
        case .local: "Local"
        }
    }

    var shortTitle: String {
        switch self {
        case .sharePlay: "SharePlay"
        case .local: "Local"
        }
    }

    var iconName: String {
        switch self {
        case .sharePlay: "phone.connection.fill"
        case .local: "hand.raised.fill"
        }
    }
}

enum ImpostorClueMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case similarWord
    case blind

    var id: String { rawValue }

    var title: String {
        switch self {
        case .similarWord: "Palabra parecida"
        case .blind: "Impostor a ciegas"
        }
    }

    var iconName: String {
        switch self {
        case .similarWord: "text.bubble.fill"
        case .blind: "eye.slash.fill"
        }
    }

    var detail: String {
        switch self {
        case .similarWord: "Los infiltrados reciben una palabra parecida a la real y deben disimular."
        case .blind: "Los infiltrados juegan sin palabra: solo escuchan a los demás e improvisan."
        }
    }
}

// MARK: - People

struct Player: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var name: String
    var coupleId: UUID?
    var score: Int

    init(id: UUID = UUID(), name: String, coupleId: UUID? = nil, score: Int = 0) {
        self.id = id
        self.name = name
        self.coupleId = coupleId
        self.score = score
    }

    var initials: String {
        let parts = name.split(separator: " ").prefix(2)
        let letters = parts.compactMap { $0.first }.map(String.init).joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }
}

struct CouplePair: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var name: String
    var playerAId: UUID
    var playerBId: UUID

    init(id: UUID = UUID(), name: String, playerAId: UUID, playerBId: UUID) {
        self.id = id
        self.name = name
        self.playerAId = playerAId
        self.playerBId = playerBId
    }

    func contains(_ playerId: UUID) -> Bool {
        playerAId == playerId || playerBId == playerId
    }

    func partnerId(of playerId: UUID) -> UUID? {
        if playerAId == playerId { return playerBId }
        if playerBId == playerId { return playerAId }
        return nil
    }
}

// MARK: - Words

struct WordPair: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    let civilianWord: String
    let impostorWord: String
    let hint: String

    init(id: UUID = UUID(), civilianWord: String, impostorWord: String, hint: String) {
        self.id = id
        self.civilianWord = civilianWord
        self.impostorWord = impostorWord
        self.hint = hint
    }
}

struct WordDeck: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let title: String
    let subtitle: String
    let iconName: String
    let pairs: [WordPair]

    init(id: String, title: String, subtitle: String, iconName: String, pairs: [WordPair]) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.iconName = iconName
        self.pairs = pairs
    }

    static let customIDPrefix = "custom."

    var isCustom: Bool { id.hasPrefix(Self.customIDPrefix) }
    var isBuiltIn: Bool { Self.builtInDecks.contains { $0.id == id } }
}

// MARK: - Round state

enum GamePhase: String, Codable, Sendable {
    case lobby
    case reveal
    case speaking
    case voting
    case result
}

struct RoleAssignment: Identifiable, Codable, Hashable, Sendable {
    let playerId: UUID
    let isImpostor: Bool
    let isBlind: Bool
    let word: String
    let partnerName: String?

    var id: UUID { playerId }

    init(playerId: UUID, isImpostor: Bool, word: String, partnerName: String?, isBlind: Bool = false) {
        self.playerId = playerId
        self.isImpostor = isImpostor
        self.isBlind = isBlind
        self.word = word
        self.partnerName = partnerName
    }

    private enum CodingKeys: String, CodingKey {
        case playerId, isImpostor, isBlind, word, partnerName
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        playerId = try container.decode(UUID.self, forKey: .playerId)
        isImpostor = try container.decode(Bool.self, forKey: .isImpostor)
        isBlind = try container.decodeIfPresent(Bool.self, forKey: .isBlind) ?? false
        word = try container.decode(String.self, forKey: .word)
        partnerName = try container.decodeIfPresent(String.self, forKey: .partnerName)
    }
}

struct Vote: Codable, Hashable, Sendable {
    let voterId: UUID
    let targetId: UUID
}

struct VoteTally: Identifiable, Codable, Hashable, Sendable {
    let targetId: UUID
    let targetName: String
    let votes: Int

    var id: UUID { targetId }
}

enum GameFaction: String, Codable, Sendable {
    case infiltrators
    case innocents
}

struct RoundOutcome: Codable, Hashable, Sendable {
    let eliminatedTargetId: UUID
    let eliminatedPlayerIds: [UUID]
    let targetWasInfiltrator: Bool
    let winner: GameFaction
    let pointsAwarded: Int
    let scoringPlayerIds: [UUID]
    let tallies: [VoteTally]
    let wasTie: Bool
}

/// A valid target for the current voter. In Classic it is a player; in Couples it is a whole couple.
struct VoteTarget: Identifiable, Hashable, Sendable {
    let id: UUID
    let title: String
    let memberIds: [UUID]
    let memberNames: [String]
    let isCouple: Bool
}

// MARK: - Built-in decks (offline-first)

extension WordDeck {
    static let builtInDecks: [WordDeck] = [
        WordDeck(
            id: "builtin.cotidiano",
            title: "Cotidiano y Lugares",
            subtitle: "Escenarios de todos los días",
            iconName: "building.2.fill",
            pairs: [
                WordPair(civilianWord: "Playa", impostorWord: "Piscina", hint: "Sol, agua y arena"),
                WordPair(civilianWord: "Cine", impostorWord: "Teatro", hint: "Butacas frente a una pantalla o un telón"),
                WordPair(civilianWord: "Metro", impostorWord: "Autobús", hint: "Transporte urbano con paradas"),
                WordPair(civilianWord: "Hotel", impostorWord: "Hostal", hint: "Donde duermes fuera de casa"),
                WordPair(civilianWord: "Parque", impostorWord: "Jardín", hint: "Zona verde para pasear"),
                WordPair(civilianWord: "Supermercado", impostorWord: "Mercadillo", hint: "Carrito, cestas y compra"),
                WordPair(civilianWord: "Biblioteca", impostorWord: "Librería", hint: "Libros por todas partes"),
                WordPair(civilianWord: "Gimnasio", impostorWord: "Polideportivo", hint: "Sudar y entrenar"),
                WordPair(civilianWord: "Aeropuerto", impostorWord: "Estación", hint: "Maletas, paneles y salidas"),
                WordPair(civilianWord: "Museo", impostorWord: "Galería", hint: "Arte para mirar en silencio")
            ]
        ),
        WordDeck(
            id: "builtin.parejas",
            title: "Parejas y Citas",
            subtitle: "Amor, planes y pequeños roces",
            iconName: "heart.fill",
            pairs: [
                WordPair(civilianWord: "Cena romántica", impostorWord: "Picnic", hint: "Dos con mantel"),
                WordPair(civilianWord: "Aniversario", impostorWord: "San Valentín", hint: "Fecha para celebrar el amor"),
                WordPair(civilianWord: "Luna de miel", impostorWord: "Escapada", hint: "Viaje para dos"),
                WordPair(civilianWord: "Primera cita", impostorWord: "Cita a ciegas", hint: "Conocer a alguien"),
                WordPair(civilianWord: "Flores", impostorWord: "Bombones", hint: "Regalo clásico"),
                WordPair(civilianWord: "Beso", impostorWord: "Abrazo", hint: "Contacto cariñoso"),
                WordPair(civilianWord: "Boda", impostorWord: "Pedida de mano", hint: "Compromiso"),
                WordPair(civilianWord: "Carta de amor", impostorWord: "Mensaje de buenas noches", hint: "Palabras para el otro"),
                WordPair(civilianWord: "Sofá y manta", impostorWord: "Paseo al atardecer", hint: "Plan ideal juntos"),
                WordPair(civilianWord: "Celos", impostorWord: "Enfado", hint: "Momento tenso de pareja")
            ]
        ),
        WordDeck(
            id: "builtin.fiesta",
            title: "Fiesta y Viajes",
            subtitle: "Maletas, música y resaca",
            iconName: "airplane",
            pairs: [
                WordPair(civilianWord: "Festival", impostorWord: "Concierto", hint: "Música en directo"),
                WordPair(civilianWord: "Camping", impostorWord: "Hotel", hint: "Dormir de viaje"),
                WordPair(civilianWord: "Playa todo incluido", impostorWord: "Crucero", hint: "Vacaciones con agua"),
                WordPair(civilianWord: "Nochevieja", impostorWord: "Cumpleaños", hint: "Fiesta con campanadas o tarta"),
                WordPair(civilianWord: "Karaoke", impostorWord: "Discoteca", hint: "Cantar o bailar"),
                WordPair(civilianWord: "Mochila", impostorWord: "Maleta", hint: "Equipaje"),
                WordPair(civilianWord: "Tren", impostorWord: "Avión", hint: "Viajar mirando por la ventana"),
                WordPair(civilianWord: "Resaca", impostorWord: "Agotamiento", hint: "El día después"),
                WordPair(civilianWord: "Interrail", impostorWord: "Road trip", hint: "Ruta con amigos"),
                WordPair(civilianWord: "Disfraz", impostorWord: "Pijama party", hint: "Fiesta con look especial")
            ]
        ),
        WordDeck(
            id: "builtin.comida",
            title: "Comida y Bebida",
            subtitle: "Sabores, barras y sobremesas",
            iconName: "fork.knife",
            pairs: [
                WordPair(civilianWord: "Sushi", impostorWord: "Poke", hint: "Arroz y pescado"),
                WordPair(civilianWord: "Café", impostorWord: "Té", hint: "Bebida caliente"),
                WordPair(civilianWord: "Pizza", impostorWord: "Calzone", hint: "Masa y queso"),
                WordPair(civilianWord: "Hamburguesa", impostorWord: "Bocadillo", hint: "Comida entre panes"),
                WordPair(civilianWord: "Paella", impostorWord: "Arroz negro", hint: "Arroz en sartén"),
                WordPair(civilianWord: "Tortilla", impostorWord: "Revuelto", hint: "Huevo batido"),
                WordPair(civilianWord: "Helado", impostorWord: "Granizado", hint: "Frío y dulce"),
                WordPair(civilianWord: "Cerveza", impostorWord: "Sidra", hint: "Bebida espumosa"),
                WordPair(civilianWord: "Brunch", impostorWord: "Desayuno", hint: "Comida a media mañana"),
                WordPair(civilianWord: "Tapa", impostorWord: "Ración", hint: "Picoteo en el bar")
            ]
        ),
        WordDeck(
            id: "builtin.culturapop",
            title: "Cine y Cultura Pop",
            subtitle: "Series, música y pantallas",
            iconName: "tv.fill",
            pairs: [
                WordPair(civilianWord: "Netflix", impostorWord: "HBO", hint: "Plataforma para maratonear"),
                WordPair(civilianWord: "Batman", impostorWord: "Spider-Man", hint: "Superhéroe con máscara"),
                WordPair(civilianWord: "Harry Potter", impostorWord: "El Señor de los Anillos", hint: "Saga de fantasía y magia"),
                WordPair(civilianWord: "Óscar", impostorWord: "Goya", hint: "Estatuilla de premio de cine"),
                WordPair(civilianWord: "Concierto", impostorWord: "Musical", hint: "Música en directo con público"),
                WordPair(civilianWord: "Disney", impostorWord: "Pixar", hint: "Películas de animación"),
                WordPair(civilianWord: "Reguetón", impostorWord: "Pop", hint: "Género musical muy bailable"),
                WordPair(civilianWord: "Videojuego", impostorWord: "Juego de mesa", hint: "Partida con amigos"),
                WordPair(civilianWord: "Podcast", impostorWord: "Radio", hint: "Audio para escuchar de camino"),
                WordPair(civilianWord: "YouTube", impostorWord: "Twitch", hint: "Vídeos y directos online")
            ]
        ),
        WordDeck(
            id: "builtin.casa",
            title: "Casa y Convivencia",
            subtitle: "Rutinas bajo el mismo techo",
            iconName: "house.fill",
            pairs: [
                WordPair(civilianWord: "Sofá", impostorWord: "Sillón", hint: "Donde te tiras en el salón"),
                WordPair(civilianWord: "Lavadora", impostorWord: "Lavavajillas", hint: "Electrodoméstico que limpia"),
                WordPair(civilianWord: "IKEA", impostorWord: "Leroy Merlin", hint: "Montar cosas en casa"),
                WordPair(civilianWord: "Pijama", impostorWord: "Chándal", hint: "Ropa cómoda de estar por casa"),
                WordPair(civilianWord: "Mudanza", impostorWord: "Reforma", hint: "Cajas, polvo y cambios"),
                WordPair(civilianWord: "Planta", impostorWord: "Mascota", hint: "Hay que cuidarla en casa"),
                WordPair(civilianWord: "Tupper", impostorWord: "Fiambrera", hint: "Comida guardada para otro día"),
                WordPair(civilianWord: "Alarma", impostorWord: "Siesta", hint: "Reloj y descanso"),
                WordPair(civilianWord: "Balcón", impostorWord: "Terraza", hint: "Salir al aire sin salir de casa"),
                WordPair(civilianWord: "Manta", impostorWord: "Edredón", hint: "Para taparse en invierno")
            ]
        ),
        WordDeck(
            id: "builtin.profesiones",
            title: "Profesiones",
            subtitle: "Oficios y vocaciones",
            iconName: "briefcase.fill",
            pairs: [
                WordPair(civilianWord: "Médico", impostorWord: "Enfermero", hint: "Bata blanca en el hospital"),
                WordPair(civilianWord: "Piloto", impostorWord: "Astronauta", hint: "Mandos y alturas"),
                WordPair(civilianWord: "Chef", impostorWord: "Pastelero", hint: "Delantal en la cocina"),
                WordPair(civilianWord: "Detective", impostorWord: "Policía", hint: "Pistas e investigación"),
                WordPair(civilianWord: "Arquitecto", impostorWord: "Ingeniero", hint: "Planos y estructuras"),
                WordPair(civilianWord: "Abogado", impostorWord: "Juez", hint: "Juicio y leyes"),
                WordPair(civilianWord: "Periodista", impostorWord: "Fotógrafo", hint: "Noticias y actualidad"),
                WordPair(civilianWord: "Profesor", impostorWord: "Entrenador", hint: "Enseñar y guiar"),
                WordPair(civilianWord: "Mago", impostorWord: "Ilusionista", hint: "Trucos en el escenario"),
                WordPair(civilianWord: "Bombero", impostorWord: "Socorrista", hint: "Emergencias y rescate")
            ]
        ),
        WordDeck(
            id: "builtin.confesiones",
            title: "Picante Suave",
            subtitle: "Secretos, citas y confesiones",
            iconName: "flame.fill",
            pairs: [
                WordPair(civilianWord: "Beso robado", impostorWord: "Guiño", hint: "Coqueteo sin palabras"),
                WordPair(civilianWord: "Ex", impostorWord: "Crush", hint: "Alguien que marca una historia"),
                WordPair(civilianWord: "Celos", impostorWord: "Envidia", hint: "Sentimiento que cuesta admitir"),
                WordPair(civilianWord: "Secreto", impostorWord: "Rumor", hint: "Algo que se cuenta en voz baja"),
                WordPair(civilianWord: "Despedida", impostorWord: "Boda", hint: "Fiesta antes o durante el sí quiero"),
                WordPair(civilianWord: "Match", impostorWord: "Like", hint: "Señal de interés en una app"),
                WordPair(civilianWord: "Mentira piadosa", impostorWord: "Excusa", hint: "Para salir del paso"),
                WordPair(civilianWord: "Regalo sorpresa", impostorWord: "Carta de amor", hint: "Detalle especial"),
                WordPair(civilianWord: "Masaje", impostorWord: "Abrazo", hint: "Contacto para relajarse"),
                WordPair(civilianWord: "Verdad o reto", impostorWord: "Yo nunca", hint: "Juego nocturno con amigos")
            ]
        ),
        WordDeck(
            id: "builtin.videojuegos",
            title: "Videojuegos",
            subtitle: "Consolas, sagas y partidas",
            iconName: "gamecontroller.fill",
            pairs: [
                WordPair(civilianWord: "Fortnite", impostorWord: "Apex Legends", hint: "Battle royale con disparos y escuadrones"),
                WordPair(civilianWord: "Minecraft", impostorWord: "Roblox", hint: "Mundos de bloques y minijuegos"),
                WordPair(civilianWord: "FIFA", impostorWord: "eFootball", hint: "Fútbol en consola"),
                WordPair(civilianWord: "Mario Kart", impostorWord: "Crash Team Racing", hint: "Carreras con objetos y derrapes"),
                WordPair(civilianWord: "Zelda", impostorWord: "Elden Ring", hint: "Aventura en mundo abierto"),
                WordPair(civilianWord: "PlayStation", impostorWord: "Xbox", hint: "Consola de sobremesa"),
                WordPair(civilianWord: "Nintendo Switch", impostorWord: "Steam Deck", hint: "Consola portátil para jugar donde sea"),
                WordPair(civilianWord: "Pokémon", impostorWord: "Digimon", hint: "Criaturas que evolucionan y combaten"),
                WordPair(civilianWord: "GTA", impostorWord: "Red Dead", hint: "Mundo abierto de acción"),
                WordPair(civilianWord: "Among Us", impostorWord: "Fall Guys", hint: "Partidas rápidas con amigos")
            ]
        ),
        WordDeck(
            id: "builtin.deportes",
            title: "Deportes",
            subtitle: "Estadios, equipos y competiciones",
            iconName: "sportscourt.fill",
            pairs: [
                WordPair(civilianWord: "Fútbol", impostorWord: "Fútbol sala", hint: "Balón, porterías y goles"),
                WordPair(civilianWord: "Baloncesto", impostorWord: "Balonmano", hint: "Botar el balón y encestar o marcar"),
                WordPair(civilianWord: "Tenis", impostorWord: "Pádel", hint: "Raqueta o pala y red en medio"),
                WordPair(civilianWord: "Fórmula 1", impostorWord: "MotoGP", hint: "Velocidad, circuito y podios"),
                WordPair(civilianWord: "Natación", impostorWord: "Waterpolo", hint: "Piscina, gorro y gafas"),
                WordPair(civilianWord: "Ciclismo", impostorWord: "Triatlón", hint: "Resistencia sobre dos ruedas"),
                WordPair(civilianWord: "Champions", impostorWord: "Mundial", hint: "Gran torneo de fútbol"),
                WordPair(civilianWord: "Árbitro", impostorWord: "Entrenador", hint: "Dirige desde el campo o la banda"),
                WordPair(civilianWord: "Penalti", impostorWord: "Falta", hint: "Infracción y lanzamiento"),
                WordPair(civilianWord: "Estadio", impostorWord: "Polideportivo", hint: "Gradas y partidos")
            ]
        ),
        WordDeck(
            id: "builtin.juvenil",
            title: "Juvenil (12–13 años)",
            subtitle: "Instituto, retos y planes con amigos",
            iconName: "sparkles",
            pairs: [
                WordPair(civilianWord: "Instituto", impostorWord: "Colegio", hint: "Clases, pasillos y taquillas"),
                WordPair(civilianWord: "Mochila", impostorWord: "Estuche", hint: "Lleva libros o lápices"),
                WordPair(civilianWord: "Excursión", impostorWord: "Campamento", hint: "Salida con el grupo y monitores"),
                WordPair(civilianWord: "TikTok", impostorWord: "YouTube Shorts", hint: "Vídeos cortos y retos"),
                WordPair(civilianWord: "Patinaje", impostorWord: "Skate", hint: "Ruedas y equilibrio"),
                WordPair(civilianWord: "Cumpleaños", impostorWord: "Fiesta de pijama", hint: "Tarta, música y amigos"),
                WordPair(civilianWord: "Examen", impostorWord: "Trabajo en grupo", hint: "Nota del trimestre"),
                WordPair(civilianWord: "Recreo", impostorWord: "Extraescolar", hint: "Descanso o actividad fuera de clase"),
                WordPair(civilianWord: "Cómic", impostorWord: "Manga", hint: "Viñetas e historias ilustradas"),
                WordPair(civilianWord: "Parque de atracciones", impostorWord: "Bolera", hint: "Plan de fin de semana")
            ]
        ),
        WordDeck(
            id: "builtin.picanteduro",
            title: "Picante +18",
            subtitle: "Solo adultos, parejas y sin filtro",
            iconName: "flame.circle.fill",
            pairs: [
                WordPair(civilianWord: "Lencería", impostorWord: "Ligueros", hint: "Prenda íntima para una noche especial"),
                WordPair(civilianWord: "Vibrador", impostorWord: "Juguete erótico", hint: "Accesorio de placer en pareja"),
                WordPair(civilianWord: "Trío", impostorWord: "Intercambio", hint: "Fantasía compartida con más gente"),
                WordPair(civilianWord: "Motel", impostorWord: "Suite con jacuzzi", hint: "Escapada nocturna para dos"),
                WordPair(civilianWord: "Striptease", impostorWord: "Baile privado", hint: "Quitarse la ropa al ritmo de la música"),
                WordPair(civilianWord: "Esposas", impostorWord: "Antifaz", hint: "Accesorio para jugar en la cama"),
                WordPair(civilianWord: "Noche de pasión", impostorWord: "Mañanero", hint: "Momento íntimo en pareja"),
                WordPair(civilianWord: "Foto picante", impostorWord: "Sexting", hint: "Mensaje subido de tono por móvil"),
                WordPair(civilianWord: "Lubricante", impostorWord: "Aceite de masaje", hint: "Para deslizar mejor las manos"),
                WordPair(civilianWord: "Fetiche", impostorWord: "Fantasía", hint: "Deseo secreto que cuesta confesar")
            ]
        )
    ]
}

// MARK: - Sample table for instant local testing

enum SampleTable {
    static func makeRoster() -> (players: [Player], couples: [CouplePair]) {
        let first = CouplePair(name: "Ana & Luis", playerAId: UUID(), playerBId: UUID())
        let second = CouplePair(name: "Marta & Carlos", playerAId: UUID(), playerBId: UUID())
        let third = CouplePair(name: "Sofía & Diego", playerAId: UUID(), playerBId: UUID())

        var players: [Player] = []
        let entries: [(CouplePair, String, String)] = [
            (first, "Ana", "Luis"),
            (second, "Marta", "Carlos"),
            (third, "Sofía", "Diego")
        ]
        for (couple, nameA, nameB) in entries {
            players.append(Player(id: couple.playerAId, name: nameA, coupleId: couple.id))
            players.append(Player(id: couple.playerBId, name: nameB, coupleId: couple.id))
        }
        return (players, [first, second, third])
    }
}
