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
                WordPair(civilianWord: "Museo", impostorWord: "Galería", hint: "Arte para mirar en silencio"),
                WordPair(civilianWord: "Farmacia", impostorWord: "Herbolario", hint: "Remedios y mostrador"),
                WordPair(civilianWord: "Peluquería", impostorWord: "Barbería", hint: "Tijeras, espejo y cita"),
                WordPair(civilianWord: "Panadería", impostorWord: "Pastelería", hint: "Olor a horno recién hecho"),
                WordPair(civilianWord: "Gasolinera", impostorWord: "Lavado de coches", hint: "Parada rápida en carretera"),
                WordPair(civilianWord: "Hospital", impostorWord: "Centro de salud", hint: "Sala de espera y médicos"),
                WordPair(civilianWord: "Banco", impostorWord: "Cajero", hint: "Sacar dinero o hacer gestiones"),
                WordPair(civilianWord: "Correos", impostorWord: "Mensajería", hint: "Paquetes y sobres"),
                WordPair(civilianWord: "Plaza", impostorWord: "Glorieta", hint: "Punto de encuentro en la ciudad"),
                WordPair(civilianWord: "Restaurante", impostorWord: "Cafetería", hint: "Mesas, carta y camarero"),
                WordPair(civilianWord: "Centro comercial", impostorWord: "Outlet", hint: "Tiendas bajo el mismo techo"),
                WordPair(civilianWord: "Spa", impostorWord: "Balneario", hint: "Agua caliente y relax"),
                WordPair(civilianWord: "Zoo", impostorWord: "Acuario", hint: "Animales para visitar"),
                WordPair(civilianWord: "Mirador", impostorWord: "Faro", hint: "Vistas desde lo alto"),
                WordPair(civilianWord: "Mercado", impostorWord: "Bazar", hint: "Puestos y regateo"),
                WordPair(civilianWord: "Aparcamiento", impostorWord: "Garaje", hint: "Dejar el coche")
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
                WordPair(civilianWord: "Celos", impostorWord: "Enfado", hint: "Momento tenso de pareja"),
                WordPair(civilianWord: "Desayuno en la cama", impostorWord: "Brunch juntos", hint: "Plan tranquilo de domingo"),
                WordPair(civilianWord: "Mirada cómplice", impostorWord: "Sonrisa tímida", hint: "Señal sin hablar"),
                WordPair(civilianWord: "Viaje sorpresa", impostorWord: "Fin de semana rural", hint: "Escapada improvisada"),
                WordPair(civilianWord: "Foto juntos", impostorWord: "Selfie", hint: "Recuerdo en la galería"),
                WordPair(civilianWord: "Apodo cariñoso", impostorWord: "Broma privada", hint: "Algo solo vuestro"),
                WordPair(civilianWord: "Baile lento", impostorWord: "Paseo nocturno", hint: "Momento romántico"),
                WordPair(civilianWord: "Peli en casa", impostorWord: "Maratón de serie", hint: "Plan de sofá"),
                WordPair(civilianWord: "Suegros", impostorWord: "Cuñados", hint: "Comida familiar"),
                WordPair(civilianWord: "Anillo", impostorWord: "Colgante", hint: "Joya con significado"),
                WordPair(civilianWord: "Reconciliación", impostorWord: "Perdón", hint: "Después de discutir"),
                WordPair(civilianWord: "Cuenta conjunta", impostorWord: "Hucha compartida", hint: "Ahorrar en pareja"),
                WordPair(civilianWord: "Cita doble", impostorWord: "Cena con amigos", hint: "Salir con otra pareja"),
                WordPair(civilianWord: "Nota en la nevera", impostorWord: "Audio largo", hint: "Recado con cariño"),
                WordPair(civilianWord: "Compartir piso", impostorWord: "Vivir juntos", hint: "Dar el paso de convivencia"),
                WordPair(civilianWord: "Ramo de rosas", impostorWord: "Caja de recuerdos", hint: "Detalle de aniversario")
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
                WordPair(civilianWord: "Disfraz", impostorWord: "Pijama party", hint: "Fiesta con look especial"),
                WordPair(civilianWord: "After", impostorWord: "Chiringuito", hint: "Seguir cuando sale el sol"),
                WordPair(civilianWord: "Pasaporte", impostorWord: "Tarjeta de embarque", hint: "Imprescindible en el aeropuerto"),
                WordPair(civilianWord: "Autocaravana", impostorWord: "Furgoneta camper", hint: "Casa con ruedas"),
                WordPair(civilianWord: "Botellón", impostorWord: "Previa en casa", hint: "Antes de salir de fiesta"),
                WordPair(civilianWord: "Hostel", impostorWord: "Apartamento turístico", hint: "Alojamiento con grupo"),
                WordPair(civilianWord: "Escala", impostorWord: "Retraso", hint: "Esperar en la terminal"),
                WordPair(civilianWord: "Souvenir", impostorWord: "Imán de nevera", hint: "Recuerdo de viaje"),
                WordPair(civilianWord: "Pulsera VIP", impostorWord: "Entrada general", hint: "Acceso al recinto"),
                WordPair(civilianWord: "DJ", impostorWord: "Grupo en directo", hint: "Pone la música de la noche"),
                WordPair(civilianWord: "Jet lag", impostorWord: "Madrugón", hint: "Dormir a deshora"),
                WordPair(civilianWord: "Ferry", impostorWord: "Catamarán", hint: "Cruzar por mar"),
                WordPair(civilianWord: "Carnaval", impostorWord: "Halloween", hint: "Noche de máscaras"),
                WordPair(civilianWord: "Free tour", impostorWord: "Audioguía", hint: "Descubrir una ciudad"),
                WordPair(civilianWord: "Copa", impostorWord: "Chupito", hint: "Brindis en la barra"),
                WordPair(civilianWord: "Mapa", impostorWord: "GPS", hint: "No perderse de ruta")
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
                WordPair(civilianWord: "Tapa", impostorWord: "Ración", hint: "Picoteo en el bar"),
                WordPair(civilianWord: "Croqueta", impostorWord: "Empanadilla", hint: "Crujiente por fuera"),
                WordPair(civilianWord: "Ramen", impostorWord: "Yakisoba", hint: "Fideos asiáticos"),
                WordPair(civilianWord: "Tacos", impostorWord: "Burrito", hint: "Comida mexicana"),
                WordPair(civilianWord: "Vino tinto", impostorWord: "Sangría", hint: "Copa con uva"),
                WordPair(civilianWord: "Churros", impostorWord: "Porras", hint: "Con chocolate caliente"),
                WordPair(civilianWord: "Gazpacho", impostorWord: "Salmorejo", hint: "Tomate frío de verano"),
                WordPair(civilianWord: "Lasaña", impostorWord: "Canelones", hint: "Pasta al horno con bechamel"),
                WordPair(civilianWord: "Jamón", impostorWord: "Queso curado", hint: "Tabla para compartir"),
                WordPair(civilianWord: "Mojito", impostorWord: "Caipiriña", hint: "Cóctel con lima y hielo"),
                WordPair(civilianWord: "Gofre", impostorWord: "Crepe", hint: "Merienda dulce"),
                WordPair(civilianWord: "Ensalada César", impostorWord: "Ensaladilla", hint: "Plato frío con salsa"),
                WordPair(civilianWord: "Kebab", impostorWord: "Dürüm", hint: "Cena rápida nocturna"),
                WordPair(civilianWord: "Tiramisú", impostorWord: "Tarta de queso", hint: "Postre cremoso"),
                WordPair(civilianWord: "Vermut", impostorWord: "Clara", hint: "Aperitivo al sol"),
                WordPair(civilianWord: "Patatas bravas", impostorWord: "Nachos", hint: "Para mojar en salsa")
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
                WordPair(civilianWord: "YouTube", impostorWord: "Twitch", hint: "Vídeos y directos online"),
                WordPair(civilianWord: "Star Wars", impostorWord: "Dune", hint: "Ciencia ficción en el espacio"),
                WordPair(civilianWord: "Friends", impostorWord: "Cómo conocí a vuestra madre", hint: "Comedia de grupo de amigos"),
                WordPair(civilianWord: "Marvel", impostorWord: "DC", hint: "Universo de superhéroes"),
                WordPair(civilianWord: "Spotify", impostorWord: "Apple Music", hint: "Listas de reproducción"),
                WordPair(civilianWord: "Stranger Things", impostorWord: "Dark", hint: "Misterio y viajes raros"),
                WordPair(civilianWord: "Breaking Bad", impostorWord: "Peaky Blinders", hint: "Drama de culto"),
                WordPair(civilianWord: "Eurovisión", impostorWord: "La Voz", hint: "Concurso musical en TV"),
                WordPair(civilianWord: "Tráiler", impostorWord: "Spoiler", hint: "Adelanto de película"),
                WordPair(civilianWord: "Palomitas", impostorWord: "Nachos con queso", hint: "Snack de sala de cine"),
                WordPair(civilianWord: "Anime", impostorWord: "Dibujos animados", hint: "Animación en pantalla"),
                WordPair(civilianWord: "Vinilo", impostorWord: "CD", hint: "Formato físico musical"),
                WordPair(civilianWord: "Reality show", impostorWord: "Documental", hint: "Programa sin actores"),
                WordPair(civilianWord: "Banda sonora", impostorWord: "Videoclip", hint: "Música e imagen"),
                WordPair(civilianWord: "Estreno", impostorWord: "Reestreno", hint: "Llegada a cartelera"),
                WordPair(civilianWord: "Famoso", impostorWord: "Influencer", hint: "Persona muy seguida")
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
                WordPair(civilianWord: "Manta", impostorWord: "Edredón", hint: "Para taparse en invierno"),
                WordPair(civilianWord: "Aspiradora", impostorWord: "Escoba", hint: "Limpiar el suelo"),
                WordPair(civilianWord: "Cafetera", impostorWord: "Tostadora", hint: "En la encimera del desayuno"),
                WordPair(civilianWord: "Llaves", impostorWord: "Mando del garaje", hint: "Sin esto no entras"),
                WordPair(civilianWord: "Vecino", impostorWord: "Portero", hint: "Alguien del edificio"),
                WordPair(civilianWord: "WiFi", impostorWord: "Enchufe", hint: "Sin esto no hay vida moderna"),
                WordPair(civilianWord: "Buzón", impostorWord: "Felpudo", hint: "En la entrada de casa"),
                WordPair(civilianWord: "Ducha", impostorWord: "Bañera", hint: "Agua caliente en el baño"),
                WordPair(civilianWord: "Armario", impostorWord: "Cómoda", hint: "Guardar la ropa"),
                WordPair(civilianWord: "Persiana", impostorWord: "Cortina", hint: "Tapar la luz de la ventana"),
                WordPair(civilianWord: "Microondas", impostorWord: "Horno", hint: "Calentar la comida"),
                WordPair(civilianWord: "Sartén", impostorWord: "Olla", hint: "Cocinar al fuego"),
                WordPair(civilianWord: "Factura de la luz", impostorWord: "Alquiler", hint: "Gasto de cada mes"),
                WordPair(civilianWord: "Basura", impostorWord: "Reciclaje", hint: "Bajarla por la noche"),
                WordPair(civilianWord: "Jardín", impostorWord: "Patio", hint: "Espacio exterior privado"),
                WordPair(civilianWord: "Cojín", impostorWord: "Almohada", hint: "Apoyar la cabeza")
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
                WordPair(civilianWord: "Bombero", impostorWord: "Socorrista", hint: "Emergencias y rescate"),
                WordPair(civilianWord: "Dentista", impostorWord: "Veterinario", hint: "Consulta con cita previa"),
                WordPair(civilianWord: "Actor", impostorWord: "Doblador", hint: "Interpreta un papel"),
                WordPair(civilianWord: "Camarero", impostorWord: "Barista", hint: "Atiende tras la barra"),
                WordPair(civilianWord: "Electricista", impostorWord: "Fontanero", hint: "Arregla averías en casa"),
                WordPair(civilianWord: "Peluquero", impostorWord: "Maquillador", hint: "Imagen y estilo"),
                WordPair(civilianWord: "Programador", impostorWord: "Diseñador UX", hint: "Trabaja creando apps"),
                WordPair(civilianWord: "Psicólogo", impostorWord: "Coach", hint: "Escucha y orienta"),
                WordPair(civilianWord: "Taxista", impostorWord: "Repartidor", hint: "Todo el día al volante"),
                WordPair(civilianWord: "Astrónomo", impostorWord: "Meteorólogo", hint: "Mira al cielo"),
                WordPair(civilianWord: "Jardinero", impostorWord: "Florista", hint: "Trabaja con plantas"),
                WordPair(civilianWord: "Panadero", impostorWord: "Carnicero", hint: "Comercio tradicional"),
                WordPair(civilianWord: "Traductor", impostorWord: "Guía turístico", hint: "Domina varios idiomas"),
                WordPair(civilianWord: "Músico", impostorWord: "DJ", hint: "Vive del ritmo"),
                WordPair(civilianWord: "Contable", impostorWord: "Banquero", hint: "Números y cuentas"),
                WordPair(civilianWord: "Carpintero", impostorWord: "Pintor", hint: "Oficio manual")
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
                WordPair(civilianWord: "Verdad o reto", impostorWord: "Yo nunca", hint: "Juego nocturno con amigos"),
                WordPair(civilianWord: "Flechazo", impostorWord: "Tonteo", hint: "Chispa al instante"),
                WordPair(civilianWord: "Cita secreta", impostorWord: "Escapada", hint: "Sin contarlo al grupo"),
                WordPair(civilianWord: "Mirada fija", impostorWord: "Roce casual", hint: "Tensión en el ambiente"),
                WordPair(civilianWord: "Ghosting", impostorWord: "Visto", hint: "Desaparecer del chat"),
                WordPair(civilianWord: "Mensaje a las 3 AM", impostorWord: "Llamada perdida", hint: "Tentación nocturna"),
                WordPair(civilianWord: "Beso en el cuello", impostorWord: "Mordisco suave", hint: "Caricia cercana"),
                WordPair(civilianWord: "Baño compartido", impostorWord: "Ducha juntos", hint: "Ahorrar agua en pareja"),
                WordPair(civilianWord: "Apuesta picante", impostorWord: "Prenda", hint: "El que pierde cumple"),
                WordPair(civilianWord: "Chupetón", impostorWord: "Arañazo", hint: "Marca del día siguiente"),
                WordPair(civilianWord: "Cotilleo", impostorWord: "Confesión", hint: "Algo jugoso del grupo"),
                WordPair(civilianWord: "Ligoteo", impostorWord: "Coqueteo", hint: "Tirar la caña"),
                WordPair(civilianWord: "Canción lenta", impostorWord: "Luz tenue", hint: "Ambiente íntimo"),
                WordPair(civilianWord: "Cosquillas", impostorWord: "Caricias", hint: "Risas en el sofá"),
                WordPair(civilianWord: "Lista de ex", impostorWord: "Historial", hint: "Mejor no abrirlo"),
                WordPair(civilianWord: "Tinder", impostorWord: "Bumble", hint: "App para conocer gente")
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
                WordPair(civilianWord: "Among Us", impostorWord: "Fall Guys", hint: "Partidas rápidas con amigos"),
                WordPair(civilianWord: "Call of Duty", impostorWord: "Valorant", hint: "Shooter competitivo"),
                WordPair(civilianWord: "League of Legends", impostorWord: "Dota 2", hint: "MOBA por equipos"),
                WordPair(civilianWord: "Super Mario", impostorWord: "Sonic", hint: "Plataformas mítico"),
                WordPair(civilianWord: "The Sims", impostorWord: "Animal Crossing", hint: "Simulador de vida"),
                WordPair(civilianWord: "Resident Evil", impostorWord: "Silent Hill", hint: "Terror y supervivencia"),
                WordPair(civilianWord: "God of War", impostorWord: "The Last of Us", hint: "Historia épica en PlayStation"),
                WordPair(civilianWord: "Rocket League", impostorWord: "Overwatch", hint: "Multijugador por equipos"),
                WordPair(civilianWord: "Tetris", impostorWord: "Pac-Man", hint: "Clásico arcade"),
                WordPair(civilianWord: "Clash Royale", impostorWord: "Brawl Stars", hint: "Juego rápido en el móvil"),
                WordPair(civilianWord: "Counter-Strike", impostorWord: "Rainbow Six", hint: "Táctico por rondas"),
                WordPair(civilianWord: "Hollow Knight", impostorWord: "Celeste", hint: "Indie exigente"),
                WordPair(civilianWord: "Assassin's Creed", impostorWord: "Ghost of Tsushima", hint: "Sigilo e historia"),
                WordPair(civilianWord: "Speedrun", impostorWord: "Modo difícil", hint: "Reto para expertos"),
                WordPair(civilianWord: "Mando", impostorWord: "Teclado y ratón", hint: "Para controlar al personaje"),
                WordPair(civilianWord: "Skin", impostorWord: "Pase de batalla", hint: "Personalización en el juego")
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
                WordPair(civilianWord: "Estadio", impostorWord: "Polideportivo", hint: "Gradas y partidos"),
                WordPair(civilianWord: "Voleibol", impostorWord: "Vóley playa", hint: "Red alta y remate"),
                WordPair(civilianWord: "Boxeo", impostorWord: "Artes marciales", hint: "Combate en ring o tatami"),
                WordPair(civilianWord: "Golf", impostorWord: "Minigolf", hint: "Palo, bola pequeña y hoyo"),
                WordPair(civilianWord: "Esquí", impostorWord: "Snowboard", hint: "Bajar por la nieve"),
                WordPair(civilianWord: "Surf", impostorWord: "Paddle surf", hint: "Tabla sobre el mar"),
                WordPair(civilianWord: "Maratón", impostorWord: "Media maratón", hint: "Correr muchos kilómetros"),
                WordPair(civilianWord: "Juegos Olímpicos", impostorWord: "Eurocopa", hint: "Evento deportivo internacional"),
                WordPair(civilianWord: "VAR", impostorWord: "Fuera de juego", hint: "Polémica en el fútbol"),
                WordPair(civilianWord: "Medalla de oro", impostorWord: "Trofeo", hint: "Premio al campeón"),
                WordPair(civilianWord: "Portero", impostorWord: "Delantero", hint: "Posición clave en el campo"),
                WordPair(civilianWord: "Prórroga", impostorWord: "Tanda de penaltis", hint: "Desempate al final"),
                WordPair(civilianWord: "Escalada", impostorWord: "Senderismo", hint: "Deporte de montaña"),
                WordPair(civilianWord: "CrossFit", impostorWord: "Pilates", hint: "Entrenamiento físico"),
                WordPair(civilianWord: "Béisbol", impostorWord: "Rugby", hint: "Deporte muy popular fuera"),
                WordPair(civilianWord: "Banquillo", impostorWord: "Vestuario", hint: "Zona del equipo")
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
                WordPair(civilianWord: "Parque de atracciones", impostorWord: "Bolera", hint: "Plan de fin de semana"),
                WordPair(civilianWord: "Deberes", impostorWord: "Apuntes", hint: "Tareas de clase"),
                WordPair(civilianWord: "Pizarra", impostorWord: "Proyector", hint: "Al frente del aula"),
                WordPair(civilianWord: "Patinete", impostorWord: "Bicicleta", hint: "Ir sobre ruedas"),
                WordPair(civilianWord: "Chuches", impostorWord: "Palomitas", hint: "Capricho dulce o salado"),
                WordPair(civilianWord: "Piscina de bolas", impostorWord: "Camas elásticas", hint: "Saltar y reír"),
                WordPair(civilianWord: "Grupo de WhatsApp", impostorWord: "Discord", hint: "Hablar con los amigos"),
                WordPair(civilianWord: "Bocadillo", impostorWord: "Batido", hint: "Para el recreo"),
                WordPair(civilianWord: "Vacaciones de verano", impostorWord: "Semana Santa", hint: "Días sin instituto"),
                WordPair(civilianWord: "Disfraz", impostorWord: "Máscara", hint: "Para Carnaval"),
                WordPair(civilianWord: "Pista de hielo", impostorWord: "Cine 3D", hint: "Plan de tarde"),
                WordPair(civilianWord: "Cascos", impostorWord: "Altavoz", hint: "Escuchar música"),
                WordPair(civilianWord: "Zapatillas", impostorWord: "Sudadera", hint: "Ropa favorita"),
                WordPair(civilianWord: "Escape room", impostorWord: "Láser tag", hint: "Juego en equipo"),
                WordPair(civilianWord: "Mascota", impostorWord: "Peluche", hint: "Compañero en la habitación"),
                WordPair(civilianWord: "Nota del examen", impostorWord: "Boletín", hint: "Resultado del trimestre")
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
                WordPair(civilianWord: "Fetiche", impostorWord: "Fantasía", hint: "Deseo secreto que cuesta confesar"),
                WordPair(civilianWord: "Juego de rol", impostorWord: "Disfraz sexy", hint: "Cambiar de personaje en la cama"),
                WordPair(civilianWord: "Beso francés", impostorWord: "Mordisco", hint: "Subir la temperatura"),
                WordPair(civilianWord: "Cama elástica", impostorWord: "Cabecero", hint: "Se mueve demasiado"),
                WordPair(civilianWord: "Strip poker", impostorWord: "Ruleta picante", hint: "Juego de mesa con ropa en juego"),
                WordPair(civilianWord: "Velas", impostorWord: "Hielo", hint: "Jugar con temperatura"),
                WordPair(civilianWord: "Ropa interior", impostorWord: "Sin nada debajo", hint: "Sorpresa bajo la ropa"),
                WordPair(civilianWord: "Coche aparcado", impostorWord: "Ascensor", hint: "Sitio prohibido para un momento rápido"),
                WordPair(civilianWord: "Desayuno sin ropa", impostorWord: "Baño con espuma", hint: "Mañana sin prisas"),
                WordPair(civilianWord: "Susurro al oído", impostorWord: "Gemido", hint: "Sonido muy cercano"),
                WordPair(civilianWord: "Sábana", impostorWord: "Colchón", hint: "Escenario de la noche"),
                WordPair(civilianWord: "Champán", impostorWord: "Fresas con nata", hint: "Clásico de noche romántica"),
                WordPair(civilianWord: "Vendas", impostorWord: "Cuerda suave", hint: "No ver o no moverse"),
                WordPair(civilianWord: "Video privado", impostorWord: "Polaroid", hint: "Recuerdo solo para dos"),
                WordPair(civilianWord: "Segunda ronda", impostorWord: "Maratón nocturno", hint: "No dormirse todavía"),
                WordPair(civilianWord: "Botón desabrochado", impostorWord: "Cremallera", hint: "Quitarse la ropa despacio")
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
