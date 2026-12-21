import SwiftUI

struct ContentView: View {
    @AppStorage("entrantsText") private var entrantsText = ""
    @AppStorage("winnerCount") private var winnerCount = 3
    /// Saved so that closing the app does not lose the winners.
    @AppStorage("draw") private var savedDraw = Data()

    @State private var isConfirmingRedraw = false
    @State private var winnerToReplace: String?
    @FocusState private var isEditing: Bool

    private var draw: Draw? {
        try? JSONDecoder().decode(Draw.self, from: savedDraw)
    }

    var body: some View {
        let entrants = Draw.entrants(from: entrantsText)
        let needed = Draw.entrantsNeeded(winnerCount: winnerCount)

        NavigationStack {
            Form {
                Section {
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
                    Button("Κλήρωση") {
                        isEditing = false
                        if draw == nil {
                            runDraw(entrants)
                        } else {
                            isConfirmingRedraw = true
                        }
                    }
                    .disabled(entrants.count < needed)
                } footer: {
                    if entrants.count < needed {
                        Text("Χρειάζονται τουλάχιστον \(needed) συμμετοχές: κάθε νικητής έχει \(Draw.backupsPerWinner) αναπληρωτές.")
                    } else {
                        Text("Κάθε νικητής έχει \(Draw.backupsPerWinner) αναπληρωτές.")
                    }
                }

                if let draw {
                    results(draw)
                }
            }
            .navigationTitle("Κλήρωση")
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Τέλος") { isEditing = false }
                }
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

    private func results(_ draw: Draw) -> some View {
        ForEach(Array(draw.places.enumerated()), id: \.offset) { index, place in
            Section("Νικητής \(index + 1)") {
                HStack {
                    Image(systemName: "trophy")
                    profileLink(place.winner)
                    Spacer()
                    Button("Αντικατάσταση") { winnerToReplace = place.winner }
                        .buttonStyle(.borderless)
                        .disabled(place.backups.isEmpty)
                }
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
        save(Draw(entrants: entrants, winnerCount: winnerCount))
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
