import SwiftUI

struct ContentView: View {
    @AppStorage("entrantsText") private var entrantsText = ""
    @AppStorage("winnerCount") private var winnerCount = 3
    @AppStorage("backupCount") private var backupCount = 3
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
        let needed = winnerCount + backupCount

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
                    Stepper("Αναπληρωτές: \(backupCount)", value: $backupCount, in: 0...50)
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
                        Text("Χρειάζονται τουλάχιστον \(needed) συμμετοχές.")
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
                Text("Ο επόμενος αναπληρωτής θα πάρει τη θέση του @\(winner).")
            }
        }
    }

    @ViewBuilder
    private func results(_ draw: Draw) -> some View {
        Section("Νικητές") {
            ForEach(draw.winners, id: \.self) { winner in
                HStack {
                    Label("@\(winner)", systemImage: "trophy")
                    Spacer()
                    Button("Αντικατάσταση") { winnerToReplace = winner }
                        .buttonStyle(.borderless)
                        .disabled(draw.backups.isEmpty)
                }
            }
        }
        if !draw.backups.isEmpty {
            Section("Αναπληρωτές με σειρά") {
                ForEach(Array(draw.backups.enumerated()), id: \.element) { index, backup in
                    Text("\(index + 1). @\(backup)")
                }
            }
        }
        if !draw.disqualified.isEmpty {
            Section("Εκτός κλήρωσης") {
                ForEach(draw.disqualified, id: \.self) { name in
                    Text("@\(name)")
                        .strikethrough()
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func runDraw(_ entrants: [String]) {
        save(Draw(entrants: entrants, winnerCount: winnerCount, backupCount: backupCount))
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
