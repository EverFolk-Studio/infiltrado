import SwiftUI

/// Modal guide opened from the `?` button in the lobby header.
/// Explains both game modes, live voice via FaceTime + SharePlay, local pass-the-phone play
/// and how the app handles privacy.
struct RulesAndPrivacySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.requestReview) private var requestReview
    @Environment(\.scenePhase) private var scenePhase
    
    let customDeckStore: CustomDeckStore
    let engine: GameEngine
    
    // Export data state
    @State private var showingExportShareLink = false
    @State private var exportData: Data?
    @State private var showingDeleteConfirmation = false
    
    var body: some View {
        ZStack {
            TabletopBackdrop()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    modesCard
                    liveVoiceCard
                    localCard
                    privacyCard
                    Color.clear.frame(height: 4)
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 16)
            }
            .scrollIndicators(.hidden)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomBar
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(TabletopTheme.paper)
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    EyebrowLabel(text: "Guía rápida", color: TabletopTheme.crimsonText)
                    Text("Reglas y privacidad")
                        .font(.tabletopDisplay(29, weight: .black))
                        .foregroundStyle(TabletopTheme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }
                Spacer(minLength: 8)
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.tabletopLabel(14, weight: .bold))
                        .foregroundStyle(TabletopTheme.inkSoft)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(TabletopTheme.card.opacity(0.82)))
                        .overlay(Circle().strokeBorder(TabletopTheme.hairline, lineWidth: 1))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cerrar reglas y privacidad")
                .accessibilityIdentifier("rules.close")
            }

            Text("Todo lo que necesitas saber antes de repartir cartas.")
                .font(.tabletopBody(15, weight: .medium))
                .foregroundStyle(TabletopTheme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

            EditorialRule()
        }
    }

    // MARK: Modes

    private var modesCard: some View {
        RulesCard(
            eyebrow: "Modos de juego",
            title: "Clásico y Pareja Infiltrada",
            icon: "person.3.fill"
        ) {
            RuleStepRow(
                marker: "01",
                title: "Modo Clásico",
                detail: "De 3 a 12 jugadores. Uno o dos infiltrados reciben una palabra parecida a la real (o ninguna, si juegan a ciegas) mientras el resto comparte la palabra secreta."
            )
            RuleStepRow(
                marker: "02",
                title: "Modo Pareja Infiltrada",
                detail: "De 2 a 6 parejas. Una pareja entera recibe la palabra infiltrada y se cubre mutuamente; las demás parejas comparten la palabra real. Se vota a una pareja completa.",
                markerTint: TabletopTheme.forestText,
                markerBackground: TabletopTheme.forestSoft
            )
            RuleNote(
                text: "Cada ronda, todos dan una pista en voz alta sin decir su palabra y después la mesa vota. Si cae un infiltrado, ganan los inocentes; si cae un inocente, ganan los infiltrados. Cada victoria suma 2 puntos.",
                icon: "checkmark.seal.fill"
            )
        }
    }

    // MARK: Live voice

    private var liveVoiceCard: some View {
        RulesCard(
            eyebrow: "Voz en vivo",
            title: "FaceTime + SharePlay en 3 pasos",
            icon: "phone.connection.fill",
            tint: TabletopTheme.forestText,
            softTint: TabletopTheme.forestSoft
        ) {
            RuleStepRow(
                marker: "1",
                title: "Inicia una llamada de FaceTime",
                detail: "Llamad al grupo por FaceTime. La voz viaja por la llamada; la app solo sincroniza la partida.",
                markerTint: TabletopTheme.forestText,
                markerBackground: TabletopTheme.forestSoft
            )
            RuleStepRow(
                marker: "2",
                title: "Comparte la actividad Infiltrado",
                detail: "En Conexión elige SharePlay y pulsa «Iniciar SharePlay». Acepta la invitación de SharePlay en la llamada.",
                markerTint: TabletopTheme.forestText,
                markerBackground: TabletopTheme.forestSoft
            )
            RuleStepRow(
                marker: "3",
                title: "Reparte y hablad en voz alta",
                detail: "El anfitrión reparte las cartas. Cada persona revela la suya en su móvil y da su pista hablando. Turnos y votos se sincronizan solos.",
                markerTint: TabletopTheme.forestText,
                markerBackground: TabletopTheme.forestSoft
            )
            RuleNote(
                text: "Si SharePlay no está disponible (por ejemplo, en el Simulador), la mesa sigue jugando en modo local.",
                icon: "wifi.exclamationmark"
            )
        }
    }

    // MARK: Local mode

    private var localCard: some View {
        RulesCard(
            eyebrow: "Sin conexión",
            title: "Modo local: pasa el móvil",
            icon: "hand.raised.fill",
            tint: TabletopTheme.goldText,
            softTint: TabletopTheme.goldSoft
        ) {
            RuleStepRow(
                marker: "1",
                title: "Elige Conexión → Local",
                detail: "No hace falta llamada, cuenta ni internet. Los mazos incluidos funcionan siempre.",
                markerTint: TabletopTheme.goldText,
                markerBackground: TabletopTheme.goldSoft
            )
            RuleStepRow(
                marker: "2",
                title: "Revela tu carta y pásala",
                detail: "Cada jugador mantiene pulsada su carta para ver su rol y su palabra. Al soltar se oculta y el móvil pasa a la siguiente persona.",
                markerTint: TabletopTheme.goldText,
                markerBackground: TabletopTheme.goldSoft
            )
            RuleStepRow(
                marker: "3",
                title: "Hablad y votad en la mesa",
                detail: "Las pistas se dicen en voz alta y la votación se registra en el mismo móvil, un jugador detrás de otro.",
                markerTint: TabletopTheme.goldText,
                markerBackground: TabletopTheme.goldSoft
            )
        }
    }

    // MARK: Privacy

    private var privacyCard: some View {
        RulesCard(
            eyebrow: "Privacidad",
            title: "Tus datos son tuyos",
            icon: "lock.shield.fill",
            tint: TabletopTheme.forestText,
            softTint: TabletopTheme.forestSoft
        ) {
            RuleBulletRow(
                icon: "person.crop.circle.badge.xmark",
                title: "Sin cuentas",
                detail: "No hay registro, correo ni perfil. Abres la app y juegas."
            )
            RuleBulletRow(
                icon: "eye.slash.fill",
                title: "Sin rastreo",
                detail: "No hay analítica, publicidad ni SDK de terceros. No vendemos ni compartimos datos."
            )
            RuleBulletRow(
                icon: "icloud.fill",
                title: "Uso de iCloud",
                detail: "Los mazos de la comunidad se leen de la base pública de iCloud. Tus mazos propios se guardan en tu dispositivo y, si iCloud está disponible, se copian a tu cuenta privada. Sin conexión se usan los mazos incluidos."
            )
            RuleBulletRow(
                icon: "phone.connection.fill",
                title: "Uso de SharePlay",
                detail: "FaceTime y SharePlay los gestiona Apple. La app solo comparte con los participantes de la llamada el estado de la partida: nombres, cartas, turnos y votos."
            )
            RuleBulletRow(
                icon: "building.2.fill",
                title: "Editorial",
                detail: "Infiltrado está publicado por EverFolk Studio."
            )
            
            // Export/Delete data section
            HStack(spacing: 6) {
                Image(systemName: "square.and.arrow.down")
                    .font(.tabletopLabel(11, weight: .bold))
                    .foregroundStyle(customDeckStore.decks.isEmpty ? TabletopTheme.inkSoft : TabletopTheme.ink)
                Text("Exportar mazos propios (JSON)")
                    .font(.tabletopBody(13, weight: .medium))
                    .foregroundStyle(customDeckStore.decks.isEmpty ? TabletopTheme.inkSoft : TabletopTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                Spacer()
            }
            .padding(8)
            .background(customDeckStore.decks.isEmpty ? TabletopTheme.cardRaised.opacity(0.5) : TabletopTheme.cardRaised.opacity(0.7))
            .onTapGesture { showingExportShareLink = true }
            .accessibilityLabel("Exportar mazos propios como JSON")
            .accessibilityIdentifier("rules.export-decks")
            
            let hiddenIDs = UserDefaults.standard.stringArray(forKey: LobbyViewModel.hiddenCommunityDeckIdsKey) ?? []
            if !customDeckStore.decks.isEmpty || !hiddenIDs.isEmpty {
                Button(role: .destructive) {
                    showingDeleteConfirmation = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "trash.fill")
                            .font(.tabletopLabel(11, weight: .bold))
                            .foregroundStyle(TabletopTheme.crimsonText)
                        Text("Borrar todos mis datos")
                            .font(.tabletopBody(13, weight: .medium))
                            .foregroundStyle(TabletopTheme.crimsonText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Borrar todos los datos personales")
                .accessibilityIdentifier("rules.delete-all-data")
                .confirmationDialog("¿Borrar todos los datos?", isPresented: $showingDeleteConfirmation) {
                    Button("Borrar todo", role: .destructive) {
                        eraseAllData()
                    }
                    Button("Cancelar", role: .cancel) { }
                } message: {
                    Text("Esto eliminará tus mazos personalizados, los mazos ocultos de la comunidad y tu puntuación. Esta acción no se puede deshacer.")
                }
            }
            
            legalSection
        }
    }

    // MARK: Legal and support links

    private var legalSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Legal y soporte")
                .font(.tabletopLabel(11, weight: .bold))
                .foregroundStyle(TabletopTheme.inkFaint)
                .textCase(.uppercase)
                .tracking(1.2)
                .padding(.top, 2)

            RuleLegalLinkRow(
                icon: "hand.raised.fill",
                title: "Política de Privacidad",
                value: "everfolkstudio.es/infiltrado/privacy.html",
                destination: LegalLinks.privacy,
                accessibilityID: "rules.link.privacy"
            )
            RuleLegalLinkRow(
                icon: "doc.text.fill",
                title: "Términos de Uso",
                value: "everfolkstudio.es/infiltrado/terms.html",
                destination: LegalLinks.terms,
                accessibilityID: "rules.link.terms"
            )
            RuleLegalLinkRow(
                icon: "questionmark.bubble.fill",
                title: "Soporte",
                value: "everfolkstudio.es/infiltrado/support.html",
                destination: LegalLinks.support,
                accessibilityID: "rules.link.support"
            )
            RuleLegalLinkRow(
                icon: "envelope.fill",
                title: "Contacto",
                value: "contact@everfolkstudio.es",
                destination: LegalLinks.contact,
                accessibilityID: "rules.link.contact"
            )

            Text("Infiltrado · EverFolk Studio")
                .font(.tabletopBody(12, weight: .medium))
                .foregroundStyle(TabletopTheme.inkFaint)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 2)
                .accessibilityLabel("Infiltrado, publicado por EverFolk Studio")
        }
    }

    // MARK: Bottom bar

    private var bottomBar: some View {
        VStack(spacing: 0) {
            TabletopPrimaryButton(
                title: "Entendido",
                systemImage: "checkmark",
                tint: TabletopTheme.crimson
            ) {
                dismiss()
            }
            .accessibilityIdentifier("rules.done")
            
            // Delete all data destructive button (visible when there's data to delete)
            let hiddenIDs = UserDefaults.standard.stringArray(forKey: LobbyViewModel.hiddenCommunityDeckIdsKey) ?? []
            if !customDeckStore.decks.isEmpty || !hiddenIDs.isEmpty {
                Button(role: .destructive) {
                    showingDeleteConfirmation = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "trash.fill")
                            .font(.tabletopLabel(11, weight: .bold))
                            .foregroundStyle(TabletopTheme.crimsonText)
                        Text("Borrar todos mis datos")
                            .font(.tabletopBody(13, weight: .medium))
                            .foregroundStyle(TabletopTheme.crimsonText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Borrar todos los datos personales")
                .accessibilityIdentifier("rules.delete-all-data")
                .confirmationDialog("¿Borrar todos los datos?", isPresented: $showingDeleteConfirmation) {
                    Button("Borrar todo", role: .destructive) {
                        eraseAllData()
                    }
                    Button("Cancelar", role: .cancel) { }
                } message: {
                    Text("Esto eliminará tus mazos personalizados, los mazos ocultos de la comunidad y tu puntuación. Esta acción no se puede deshacer.")
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background {
            LinearGradient(
                colors: [
                    TabletopTheme.paper.opacity(0),
                    TabletopTheme.paper.opacity(0.94),
                    TabletopTheme.paper
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        }
    }
    
    // MARK: Erase all data function

    private func eraseAllData() {
        // 1. Erase all user data from GameEngine
        Task { await engine.eraseAllUserData() }
        
        // 2. Dismiss the sheet
        dismiss()
    }
}

// MARK: - Building blocks

private struct RulesCard<Content: View>: View {
    let eyebrow: String
    let title: String
    let icon: String
    var tint: Color = TabletopTheme.crimsonText
    var softTint: Color = TabletopTheme.crimsonSoft
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .center, spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(softTint)
                    Image(systemName: icon)
                        .font(.tabletopBody(17, weight: .bold))
                        .foregroundStyle(tint)
                }
                .frame(width: 40, height: 40)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    EyebrowLabel(text: eyebrow, color: tint)
                    Text(title)
                        .font(.tabletopDisplay(20, weight: .bold))
                        .foregroundStyle(TabletopTheme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                content
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .tactileCard(padding: 16, cornerRadius: 20, elevation: 0.65)
    }
}

private struct RuleStepRow: View {
    let marker: String
    let title: String
    let detail: String
    var markerTint: Color = TabletopTheme.crimsonText
    var markerBackground: Color = TabletopTheme.crimsonSoft

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(marker)
                .font(.tabletopLabel(12, weight: .black))
                .monospacedDigit()
                .foregroundStyle(markerTint)
                .frame(width: 28, height: 28)
                .background(Circle().fill(markerBackground))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.tabletopBody(15, weight: .bold))
                    .foregroundStyle(TabletopTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(detail)
                    .font(.tabletopBody(13.5))
                    .foregroundStyle(TabletopTheme.inkSoft)
                    .lineSpacing(1.5)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct RuleBulletRow: View {
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ZStack {
                Circle().fill(TabletopTheme.forestSoft)
                Image(systemName: icon)
                    .font(.tabletopLabel(12, weight: .bold))
                    .foregroundStyle(TabletopTheme.forestText)
            }
            .frame(width: 28, height: 28)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.tabletopBody(15, weight: .bold))
                    .foregroundStyle(TabletopTheme.ink)
                Text(detail)
                    .font(.tabletopBody(13.5))
                    .foregroundStyle(TabletopTheme.inkSoft)
                    .lineSpacing(1.5)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private enum LegalLinks {
    static let privacy = URL(string: "https://everfolkstudio.es/infiltrado/privacy.html")!
    static let terms = URL(string: "https://everfolkstudio.es/infiltrado/terms.html")!
    static let support = URL(string: "https://everfolkstudio.es/infiltrado/support.html")!
    static let contact = URL(string: "mailto:contact@everfolkstudio.es")!
}

private struct RuleLegalLinkRow: View {
    let icon: String
    let title: String
    let value: String
    let destination: URL
    let accessibilityID: String

    var body: some View {
        Link(destination: destination) {
            HStack(alignment: .center, spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(TabletopTheme.crimsonSoft)
                    Image(systemName: icon)
                        .font(.tabletopLabel(12, weight: .bold))
                        .foregroundStyle(TabletopTheme.crimsonText)
                }
                .frame(width: 32, height: 32)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.tabletopBody(14.5, weight: .bold))
                        .foregroundStyle(TabletopTheme.ink)
                    Text(value)
                        .font(.tabletopBody(12, weight: .medium))
                        .foregroundStyle(TabletopTheme.inkSoft)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }

                Spacer(minLength: 6)

                Image(systemName: "arrow.up.right")
                    .font(.tabletopLabel(11, weight: .bold))
                    .foregroundStyle(TabletopTheme.crimsonText)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(TabletopTheme.cardRaised.opacity(0.7))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(TabletopTheme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title): \(value)")
        .accessibilityIdentifier(accessibilityID)
    }
}

private struct RuleNote: View {
    let text: String
    let icon: String

    var body: some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: icon)
                .font(.tabletopLabel(11, weight: .bold))
                .padding(.top, 1)
            Text(text)
                .font(.tabletopBody(12.5, weight: .medium))
                .lineSpacing(1.5)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(TabletopTheme.goldText)
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(TabletopTheme.goldSoft))
        .accessibilityElement(children: .combine)
    }
}