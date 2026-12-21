import SwiftUI

struct ContentView: View {
    @AppStorage("entrantsText") private var entrantsText = ""
    @AppStorage("winnerCount") private var winnerCount = 3
    /// Saved so that closing the app does not lose the winners.
    @AppStorage("draw") private var savedDraw = Data()

    @State private var isChoosingPost = false
    @State private var isTestMode = false
    /// What was typed for each place in test mode, counted from 0.
    @State private var presetTexts: [Int: String] = [:]
    @State private var isConfirmingRedraw = false
    @State private var winnerToReplace: String?
    /// Goes up with every draw, to scroll to the winners.
    @State private var drawCount = 0
    @FocusState private var isEditing: Bool

    private var draw: Draw? {
        try? JSONDecoder().decode(Draw.self, from: savedDraw)
    }

    /// The places set by hand in test mode. Empty fields stay random.
    private var presets: [Int: String] {
        presetTexts
            .filter { $0.key < winnerCount }
            .compactMapValues { Draw.entrants(from: $0).first }
    }

    var body: some View {
        let entrants = Draw.entrants(from: entrantsText)
        let needed = Draw.entrantsNeeded(winnerCount: winnerCount)
        let presetsAreValid = !isTestMode || arePresetsValid(in: entrants)

        NavigationStack {
            ScrollViewReader { scroll in
                Form {
                    Section {
                        Button("Φόρτωση σχολίων από Instagram", systemImage: "square.and.arrow.down") {
                            isEditing = false
                            isChoosingPost = true
                        }
                        TextEditor(text: $entrantsText)
                            .frame(minHeight: 120)
                            .focused($isEditing)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .accessibilityLabel("Συμμετοχές")
                    } header: {
                        Text("Συμμετοχές: \(entrants.count)")
                    } footer: {
                        Text("Ένα username σε κάθε γραμμή. Κάθε άτομο μετράει μία φορά.")
                    }

                    Section {
                        Stepper("Νικητές: \(winnerCount)", value: $winnerCount, in: 1...50)
                        Toggle("Λειτουργία δοκιμής", isOn: $isTestMode)
                        if isTestMode {
                            ForEach(0..<winnerCount, id: \.self) { index in
                                LabeledContent("Θέση \(index + 1)") {
                                    TextField("Τυχαία", text: presetBinding(index))
                                        .multilineTextAlignment(.trailing)
                                        .focused($isEditing)
                                        .textInputAutocapitalization(.never)
                                        .autocorrectionDisabled()
                                }
                            }
                        }
                    } footer: {
                        if entrants.count < needed {
                            Text("Χρειάζονται τουλάχιστον \(needed) συμμετοχές: κάθε νικητής έχει \(Draw.backupsPerWinner) αναπληρωτές.")
                        } else if !presetsAreValid {
                            Text("Κάθε username που ορίζεις πρέπει να είναι στις συμμετοχές και σε μία μόνο θέση.")
                        } else if isTestMode {
                            Text("Όσες θέσεις αφήσεις κενές βγαίνουν τυχαία. Τα αποτελέσματα γράφουν πάντα «ΔΟΚΙΜΗ».")
                        } else {
                            Text("Κάθε νικητής έχει \(Draw.backupsPerWinner) αναπληρωτές.")
                        }
                    }

                    Section {
                        drawButton(entrants, isEnabled: entrants.count >= needed && presetsAreValid)
                    }

                    if let draw {
                        results(draw)
                    }
                }
                .scrollContentBackground(.hidden)
                .background(Color("Canvas"))
                .sensoryFeedback(.success, trigger: drawCount)
                .onChange(of: drawCount) {
                    withAnimation { scroll.scrollTo(Self.firstWinnerID, anchor: .top) }
                }
            }
            .navigationTitle("Κλήρωση")
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Τέλος") { isEditing = false }
                }
            }
            .sheet(isPresented: $isChoosingPost) {
                PostPicker { entrantsText = $0.joined(separator: "\n") }
            }
            .alert("Νέα κλήρωση;", isPresented: $isConfirmingRedraw) {
                Button("Νέα κλήρωση", role: .destructive) { runDraw(entrants) }
                Button("Άκυρο", role: .cancel) {}
            } message: {
                Text("Οι τωρινοί νικητές θα χαθούν.")
            }
            .alert(
                "Αντικατάσταση νικητή;",
                isPresented: Binding(
                    get: { winnerToReplace != nil },
                    set: { if !$0 { winnerToReplace = nil } }
                ),
                presenting: winnerToReplace
            ) { winner in
                Button("Αντικατάσταση", role: .destructive) { replace(winner) }
                Button("Άκυρο", role: .cancel) {}
            } message: { winner in
                Text("Ο επόμενος αναπληρωτής του @\(winner) θα πάρει τη θέση του.")
            }
        }
    }

    private static let firstWinnerID = "winner-0"

    private func drawButton(_ entrants: [String], isEnabled: Bool) -> some View {
        Button {
            isEditing = false
            if draw == nil {
                runDraw(entrants)
            } else {
                isConfirmingRedraw = true
            }
        } label: {
            Label(isTestMode ? "Δοκιμαστική κλήρωση" : "Κλήρωση", systemImage: "ticket")
                .font(.system(.title3, design: .rounded, weight: .bold))
                .foregroundStyle(isEnabled ? Color("OnAccent") : .secondary)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(!isEnabled)
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
    }

    private func results(_ draw: Draw) -> some View {
        ForEach(Array(draw.places.enumerated()), id: \.offset) { index, place in
            Section(draw.isTest ? "ΔΟΚΙΜΗ: Νικητής \(index + 1)" : "Νικητής \(index + 1)") {
                Ticket(number: index + 1, isTest: draw.isTest) {
                    VStack(alignment: .leading, spacing: 8) {
                        if draw.isTest {
                            Text("ΔΟΚΙΜΗ")
                                .font(.caption.bold())
                                .foregroundStyle(.red)
                        }
                        profileLink(place.winner)
                            .font(.system(.title3, design: .rounded, weight: .bold))
                        Button("Αντικατάσταση") { winnerToReplace = place.winner }
                            .font(.subheadline)
                            .buttonStyle(.borderless)
                            .disabled(place.backups.isEmpty)
                    }
                }
                .id(index == 0 ? Self.firstWinnerID : "winner-\(index)")
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                ForEach(Array(place.backups.enumerated()), id: \.element) { index, backup in
                    LabeledContent("Αναπληρωτής \(index + 1)") { profileLink(backup) }
                }
                ForEach(place.disqualified, id: \.self) { name in
                    Text("@\(name)")
                        .strikethrough()
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Εκτός: @\(name)")
                }
            }
        }
    }

    /// Opens the person's Instagram profile, for checking them by hand.
    @ViewBuilder
    private func profileLink(_ username: String) -> some View {
        if let url = URL(string: "https://www.instagram.com/\(username)/") {
            Link("@\(username)", destination: url)
                .buttonStyle(.borderless)
        } else {
            Text("@\(username)")
        }
    }

    private func runDraw(_ entrants: [String]) {
        if isTestMode {
            save(Draw.test(entrants: entrants, winnerCount: winnerCount, presets: presets))
        } else {
            save(Draw(entrants: entrants, winnerCount: winnerCount))
        }
        drawCount += 1
    }

    private func arePresetsValid(in entrants: [String]) -> Bool {
        let names = Set(presets.values)
        return names.count == presets.count && names.isSubset(of: entrants)
    }

    private func presetBinding(_ index: Int) -> Binding<String> {
        Binding(
            get: { presetTexts[index, default: ""] },
            set: { presetTexts[index] = $0 }
        )
    }

    private func replace(_ winner: String) {
        var updated = draw
        updated?.disqualify(winner)
        save(updated)
    }

    private func save(_ draw: Draw?) {
        guard let draw, let data = try? JSONEncoder().encode(draw) else { return }
        savedDraw = data
    }
}

#Preview {
    ContentView()
}
