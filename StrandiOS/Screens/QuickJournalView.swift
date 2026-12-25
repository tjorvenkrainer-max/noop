import SwiftUI
import StrandDesign
import WhoopStore

/// The short journal: tap what applied to the night, at most five things. The full journal is one tap away.
struct QuickJournalView: View {
    @EnvironmentObject private var repo: Repository
    /// The morning the night leads into: 0 = today's, 1 = tomorrow's.
    @State private var daysAhead = QuickJournal.daysAhead()
    /// The chosen day's answers. Empty means the day has none yet.
    @State private var answers: [String: Bool] = [:]
    @State private var effects: [QuickJournal: QuickJournal.Effect] = [:]

    var body: some View {
        ScreenScaffold(title: "Journal", subtitle: "Tap what was true for this night.",
                       topBackground: liquidScaffoldSky()) {
            VStack(alignment: .leading, spacing: NoopMetrics.sectionGap) {
                logCard
                effectCard
                NavigationLink {
                    InsightsView()
                        .background(StrandPalette.surfaceBase.ignoresSafeArea())
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbarBackground(.hidden, for: .navigationBar)
                } label: {
                    Text("Open the full journal")
                }
                .buttonStyle(NoopButtonStyle(.secondary, fullWidth: true))
            }
        }
        .task(id: dayKey) { await load() }
        .onAppear(perform: nameQuestions)
    }

    // MARK: Logging

    private var logCard: some View {
        NoopCard(tint: StrandPalette.restColor) {
            VStack(alignment: .leading, spacing: NoopMetrics.space4) {
                if QuickJournal.daysAhead() == 1 {
                    Picker("Night", selection: $daysAhead) {
                        Text("Last night").tag(0)
                        Text("Tonight").tag(1)
                    }
                    .pickerStyle(.segmented)
                }
                ForEach(QuickJournal.allCases) { item in button(item) }
                HStack {
                    Text(answers.isEmpty ? "Nothing saved for this night yet." : "Saved.")
                        .font(StrandFont.footnote)
                        .foregroundStyle(StrandPalette.textSecondary)
                    Spacer(minLength: NoopMetrics.space3)
                    if answers.isEmpty {
                        Button("None of these") { save(Dictionary(uniqueKeysWithValues: QuickJournal.allCases.map { ($0.question, false) })) }
                            .font(StrandFont.subhead)
                            .foregroundStyle(StrandPalette.accent)
                    }
                }
            }
        }
    }

    private func button(_ item: QuickJournal) -> some View {
        let on = answers[item.question] == true
        return Button { toggle(item) } label: {
            HStack(spacing: NoopMetrics.space3) {
                Image(systemName: item.icon)
                    .foregroundStyle(on ? StrandPalette.accent : StrandPalette.textSecondary)
                    .frame(width: NoopMetrics.space6)
                Text(item.title)
                    .font(StrandFont.body)
                    .foregroundStyle(StrandPalette.textPrimary)
                Spacer(minLength: 0)
                Image(systemName: on ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(on ? StrandPalette.accent : StrandPalette.textTertiary)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// One tap answers the whole night: what is not marked was not true. The comparison needs those days too.
    private func toggle(_ item: QuickJournal) {
        var next = Dictionary(uniqueKeysWithValues: QuickJournal.allCases.map { ($0.question, answers[$0.question] ?? false) })
        next[item.question] = !(answers[item.question] ?? false)
        save(next)
    }

    private func save(_ next: [String: Bool]) {
        answers = next
        let key = dayKey
        Task {
            for (question, yes) in next { await repo.saveJournalAnswer(day: key, question: question, answeredYes: yes) }
            await loadEffects()
        }
    }

    // MARK: Effects

    private var effectCard: some View {
        NoopCard {
            VStack(alignment: .leading, spacing: NoopMetrics.space3) {
                Text("What it does to your Charge")
                    .font(StrandFont.headline)
                    .foregroundStyle(StrandPalette.textPrimary)
                ForEach(QuickJournal.allCases) { item in
                    HStack(alignment: .firstTextBaseline) {
                        Text(item.title)
                            .foregroundStyle(StrandPalette.textPrimary)
                        Spacer(minLength: NoopMetrics.space3)
                        Text(describe(effects[item]))
                            .foregroundStyle(StrandPalette.textSecondary)
                            .multilineTextAlignment(.trailing)
                    }
                    .font(StrandFont.subhead)
                    .accessibilityElement(children: .combine)
                }
                Text("The average on nights with it against nights without it. Other things can play a part.")
                    .font(StrandFont.footnote)
                    .foregroundStyle(StrandPalette.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func describe(_ effect: QuickJournal.Effect?) -> String {
        guard let effect, let difference = effect.difference else {
            return String(localized: "\(min(effect?.withDays ?? 0, QuickJournal.minDays)) of \(QuickJournal.minDays) nights with, \(min(effect?.withoutDays ?? 0, QuickJournal.minDays)) of \(QuickJournal.minDays) without")
        }
        if difference == 0 { return String(localized: "no difference") }
        return difference > 0 ? String(localized: "\(difference) points higher")
                              : String(localized: "\(-difference) points lower")
    }

    // MARK: Data

    private var dayKey: String {
        Repository.localDayKey(Calendar.current.date(byAdding: .day, value: daysAhead, to: Date()) ?? Date())
    }

    private func load() async {
        let stored = await repo.nativeJournalAnswers(day: dayKey)
        let known = Set(QuickJournal.allCases.map(\.question))
        answers = stored.filter { known.contains($0.key) }
        await loadEffects()
    }

    private func loadEffects() async {
        let entries = await repo.journalEntries()
        let charge = Dictionary(repo.days.compactMap { d in d.recovery.map { (d.day, $0) } }, uniquingKeysWith: { $1 })
        var out: [QuickJournal: QuickJournal.Effect] = [:]
        for item in QuickJournal.allCases {
            let given = Dictionary(entries.filter { $0.question == item.question }.map { ($0.day, $0.answeredYes) },
                                   uniquingKeysWith: { $1 })
            out[item] = QuickJournal.effect(answers: given, charge: charge)
        }
        effects = out
    }

    /// Give the five questions their short names in the full journal too, unless they were renamed there.
    private func nameQuestions() {
        let catalog = JournalCatalogStore()
        for item in QuickJournal.allCases {
            if !JournalCatalogStore.starterQuestions.contains(item.question) {
                catalog.addCustom(item.question, group: .lifestyle)
            }
            if catalog.item(for: item.question)?.displayName == nil { catalog.rename(item.question, to: item.title) }
        }
    }
}
