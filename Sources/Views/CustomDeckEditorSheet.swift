import SwiftUI

/// Sheet for building a personal word deck: a title plus at least three
/// `WordPair` rows (real word, infiltrator word and an optional hint).
struct CustomDeckEditorSheet: View {
    let onSave: (WordDeck) -> Bool

    @Environment(\.dismiss) private var dismiss
    @State private var draft = CustomDeckDraft()
    @State private var saveErrorMessage: String?

    init(onSave: @escaping (WordDeck) -> Bool) {
        self.onSave = onSave
    }

    var body: some View {
        ZStack {
            TabletopBackdrop()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    titleCard
                    pairsSection
                    validationPanel
                    Color.clear.frame(height: 4)
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 16)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomBar
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(TabletopTheme.paper)
        .onChange(of: draft) { _, _ in
            if saveErrorMessage != nil {
                saveErrorMessage = nil
            }
        }
    }

    // MARK: Derived state

    private var isDraftValid: Bool {
        draft.validationMessage == nil
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    EyebrowLabel(text: "Mazos propios", color: TabletopTheme.crimsonText)
                    Text("Nuevo mazo")
                        .font(.tabletopDisplay(29, weight: .black))
                        .foregroundStyle(TabletopTheme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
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
                .accessibilityLabel("Cerrar editor de mazos")
                .accessibilityIdentifier("deckEditor.close")
            }

            Text("Ponle un título y añade al menos \(CustomDeckDraft.minimumPairs) parejas. Se guardará en este dispositivo y se mostrará junto a los mazos incluidos.")
                .font(.tabletopBody(14))
                .foregroundStyle(TabletopTheme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

            EditorialRule()
        }
    }

    // MARK: Title

    private var titleCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            EyebrowLabel(text: "Título del mazo")
            TextField("Ej. Nuestra oficina", text: $draft.title)
                .font(.tabletopBody(17, weight: .semibold))
                .foregroundStyle(TabletopTheme.ink)
                .textInputAutocapitalization(.sentences)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .padding(.horizontal, 14)
                .frame(minHeight: 50)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(TabletopTheme.paperDeep))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(TabletopTheme.border, lineWidth: 1.5))
                .accessibilityLabel("Título del mazo")
                .accessibilityIdentifier("deckEditor.title")
        }
        .tactileCard(padding: 16, cornerRadius: 20, elevation: 0.65)
    }

    // MARK: Pairs

    private var pairsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .lastTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    EyebrowLabel(text: "Parejas de palabras")
                    Text("Palabra real y palabra infiltrada")
                        .font(.tabletopDisplay(20, weight: .bold))
                        .foregroundStyle(TabletopTheme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 6)
                let enoughPairs = draft.completePairCount >= CustomDeckDraft.minimumPairs
                PaperTag(
                    text: "\(draft.completePairCount) de \(CustomDeckDraft.minimumPairs) mín.",
                    color: enoughPairs ? TabletopTheme.forestText : TabletopTheme.inkSoft,
                    background: enoughPairs ? TabletopTheme.forestSoft : TabletopTheme.paperDeep,
                    icon: enoughPairs ? "checkmark.circle.fill" : nil
                )
                .accessibilityLabel("\(draft.completePairCount) parejas completas, mínimo \(CustomDeckDraft.minimumPairs)")
            }

            ForEach($draft.pairs) { $pair in
                let position = (draft.pairs.firstIndex(where: { $0.id == pair.id }) ?? 0) + 1
                pairEditorCard(
                    position: position,
                    pair: $pair,
                    canRemove: draft.pairs.count > 1,
                    onRemove: { removePair(id: pair.id) }
                )
            }

            addPairButton
        }
    }

    private func pairEditorCard(
        position: Int,
        pair: Binding<CustomDeckDraft.PairRow>,
        canRemove: Bool,
        onRemove: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("PAREJA \(position)")
                    .font(.tabletopLabel(11, weight: .bold))
                    .tracking(1.4)
                    .foregroundStyle(TabletopTheme.inkSoft)
                Spacer(minLength: 4)
                Button(action: onRemove) {
                    Image(systemName: "trash")
                        .font(.tabletopLabel(12, weight: .bold))
                        .foregroundStyle(canRemove ? TabletopTheme.crimsonText : TabletopTheme.inkFaint.opacity(0.4))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!canRemove)
                .accessibilityLabel("Borrar pareja \(position)")
            }
            .padding(.trailing, 4)

            HStack(alignment: .top, spacing: 8) {
                wordField(
                    label: "Palabra real",
                    prompt: "Ej. Playa",
                    text: pair.civilianWord,
                    identifier: "deckEditor.civilian.\(position)"
                )
                wordField(
                    label: "Palabra infiltrada",
                    prompt: "Ej. Piscina",
                    text: pair.impostorWord,
                    identifier: "deckEditor.impostor.\(position)"
                )
            }

            wordField(
                label: "Pista opcional",
                prompt: "Ej. Sol, agua y arena",
                text: pair.hint,
                identifier: "deckEditor.hint.\(position)"
            )
        }
        .tactileCard(padding: 12, cornerRadius: 18, elevation: 0.5)
    }

    private func wordField(
        label: String,
        prompt: String,
        text: Binding<String>,
        identifier: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label.uppercased())
                .font(.tabletopLabel(10, weight: .bold))
                .tracking(1.1)
                .foregroundStyle(TabletopTheme.inkFaint)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            TextField(prompt, text: text)
                .font(.tabletopBody(15, weight: .medium))
                .foregroundStyle(TabletopTheme.ink)
                .textInputAutocapitalization(.sentences)
                .autocorrectionDisabled()
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(TabletopTheme.paperDeep))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(TabletopTheme.border, lineWidth: 1.5))
                .accessibilityLabel(label)
                .accessibilityIdentifier(identifier)
        }
    }

    private var addPairButton: some View {
        Button {
            withAnimation(.snappy(duration: 0.25)) {
                draft.pairs.append(CustomDeckDraft.PairRow())
            }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "plus")
                    .font(.tabletopBody(14, weight: .bold))
                Text("Añadir pareja")
                    .font(.tabletopBody(15, weight: .bold))
            }
            .foregroundStyle(TabletopTheme.crimsonText)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(TabletopTheme.crimsonSoft.opacity(0.6)))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(TabletopTheme.crimson.opacity(0.3), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Añadir pareja de palabras")
        .accessibilityIdentifier("deckEditor.addPair")
    }

    private func removePair(id: UUID) {
        withAnimation(.snappy(duration: 0.25)) {
            draft.pairs.removeAll { $0.id == id }
        }
    }

    // MARK: Validation

    @ViewBuilder
    private var validationPanel: some View {
        if let saveErrorMessage {
            validationBanner(
                text: saveErrorMessage,
                icon: "exclamationmark.triangle.fill",
                tint: TabletopTheme.crimsonText,
                background: TabletopTheme.crimsonSoft.opacity(0.75)
            )
        } else if let message = draft.validationMessage {
            validationBanner(
                text: message,
                icon: "info.circle.fill",
                tint: TabletopTheme.goldText,
                background: TabletopTheme.goldSoft
            )
        }
    }

    private func validationBanner(text: String, icon: String, tint: Color, background: Color) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: icon)
                .font(.tabletopLabel(12, weight: .bold))
                .padding(.top, 1)
            Text(text)
                .font(.tabletopBody(13, weight: .medium))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(tint)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(background))
        .accessibilityIdentifier("deckEditor.validation")
    }

    // MARK: Bottom bar

    private var bottomBar: some View {
        VStack(spacing: 2) {
            TabletopPrimaryButton(
                title: "Guardar mazo",
                systemImage: "tray.and.arrow.down.fill",
                tint: TabletopTheme.crimson,
                isEnabled: isDraftValid
            ) {
                save()
            }
            .accessibilityIdentifier("deckEditor.save")

            Button {
                dismiss()
            } label: {
                Text("Cancelar")
                    .font(.tabletopLabel(12, weight: .semibold))
                    .foregroundStyle(TabletopTheme.inkFaint)
                    .frame(minWidth: 64, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cancelar y cerrar")
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 4)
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

    // MARK: Save

    private func save() {
        switch draft.build() {
        case .success(let deck):
            if onSave(deck) {
                dismiss()
            } else {
                saveErrorMessage = "No se pudo guardar el mazo. Inténtalo de nuevo."
            }
        case .failure(let error):
            saveErrorMessage = error.message
        }
    }
}
