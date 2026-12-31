import Design
import Kit
import SwiftUI
import Texts

/// The language of the app: as in the system, one of those it came with, or one made by people on the translation site.
struct LanguageSettings: View {
    @State private var speech = Speech.shared
    @State private var trouble: Speech.Trouble?
    @Environment(\.openURL) private var openURL

    var body: some View {
        Grouped {
            if let lang = speech.looking {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Label(T.languageLooking, .eye).font(.headline)
                        Text(T.languageLookingText(language: Speech.name(lang))).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Button(T.languageLeave) { Haptics.tap(); speech.leave() }
                }
            }
            Section {
                row(nil, T.languageSystem)
                ForEach(Lexicon.builtIn, id: \.self) { row($0, Speech.name($0)) }
                Button { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } } label: {
                    HStack { Text(T.languageSettings); Spacer(); Image(icon: .externalLink).font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).accessibilityHidden(true) }
                }
            }
            Part(T.languagePeople, footer: T.languagePeopleText) {
                ForEach(others) { offer in row(offer.lang, Speech.name(offer.lang), offer.share < 1 && offer.of > 0 ? T.languageShare(percent: offer.share.formatted(.percent.precision(.fractionLength(0)).rounded(rule: .down).locale(T.locale))) : nil) }
                if let trouble, speech.offers == nil || trouble != .silent {
                    HStack {
                        Label(trouble.words, .alertTriangle).foregroundStyle(Theme.warn)
                        if speech.offers == nil { Spacer(minLength: 8); Button(T.commonRetry) { Task { await list() } }.softButton(.small) }
                    }
                } else if speech.offers == nil { ProgressView().frame(maxWidth: .infinity) } else if others.isEmpty { Text(T.languageNone).foregroundStyle(.secondary) }
                Link(destination: speech.help) { HStack { Text(T.languageHelp); Spacer(); Image(icon: .externalLink).font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).accessibilityHidden(true) } }
            }
            if let names = speech.pack?.credits, !names.isEmpty { Section { Text(T.languageBy(names: names.formatted(.list(type: .and).locale(T.locale)))).font(.subheadline).foregroundStyle(.secondary) } }
        }
        .task { await list() }
        .refreshable { await list() }
    }

    /// The chosen one is in the list even while the site is silent.
    private var others: [Speech.Offer] {
        let offers = speech.offers ?? []
        guard let pack = speech.pack, !offers.contains(where: { $0.lang == pack.lang }) else { return offers }
        return offers + [Speech.Offer(pack)]
    }

    private func row(_ lang: String?, _ name: String, _ under: String? = nil) -> some View {
        let mine = speech.chosen == lang && speech.looking == nil
        return Button {
            guard !mine, speech.coming == nil else { return }
            Haptics.tap()
            Task { do throws(Speech.Trouble) { trouble = nil; try await speech.choose(lang) } catch { trouble = error } }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(name)
                    if let under { Text(under).font(.footnote).foregroundStyle(.secondary) }
                }
                Spacer(minLength: 8)
                if let lang, speech.coming == lang { ProgressView() } else if mine { Image(icon: .check).fontWeight(.semibold).foregroundStyle(Theme.accent) } else if let lang, !speech.isHere(lang) { Image(icon: .download).foregroundStyle(Theme.accent).accessibilityHidden(true) }
            }
            .contentShape(.rect)
        }
        .foregroundStyle(.primary)
        .accessibilityAddTraits(mine ? .isSelected : [])
    }

    private func list() async { do throws(Speech.Trouble) { try await speech.list(); trouble = nil } catch { trouble = error } }
}
