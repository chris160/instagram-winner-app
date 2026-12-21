import SwiftUI

/// Connects to Instagram and loads everyone who commented on one post.
struct PostPicker: View {
    /// Receives each commenter once.
    let onLoad: ([String]) -> Void

    @Environment(\.dismiss) private var dismiss
    @AppStorage("tokenRefreshedAt") private var tokenRefreshedAt = 0.0
    @State private var token = TokenStore.read()
    @State private var typedToken = ""
    @State private var username = ""
    @State private var posts: [InstagramAPI.Post] = []
    @State private var isLoading = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            Form {
                if let message {
                    Section { Text(message).foregroundStyle(.red) }
                }
                if token == nil {
                    connectSection
                } else {
                    postsSection
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color("Canvas"))
            .disabled(isLoading)
            .overlay { if isLoading { ProgressView() } }
            .navigationTitle("Instagram")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Κλείσιμο") { dismiss() }
                }
            }
            .task(id: token) { await loadPosts() }
        }
    }

    private var connectSection: some View {
        Section {
            SecureField("Access token", text: $typedToken)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Σύνδεση") { connect() }
                .disabled(InstagramAPI.cleanToken(typedToken).isEmpty)
        } footer: {
            Text("Το token βγαίνει από το Meta App Dashboard και μένει μόνο στο Keychain αυτού του iPhone.")
        }
    }

    @ViewBuilder
    private var postsSection: some View {
        Section(username.isEmpty ? "Posts" : "Posts του @\(username)") {
            ForEach(posts) { post in
                Button {
                    Task { await loadCommenters(of: post) }
                } label: {
                    VStack(alignment: .leading) {
                        Text(post.caption ?? "Χωρίς λεζάντα").lineLimit(2)
                        Text("\(post.timestamp.prefix(10)) · \(post.commentsCount ?? 0) σχόλια")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        Section {
            Button("Αποσύνδεση", role: .destructive) { disconnect() }
        }
    }

    private func connect() {
        let newToken = InstagramAPI.cleanToken(typedToken)
        guard !newToken.hasPrefix("EAA") else {
            message = "Αυτό είναι token του Facebook. Χρειάζεται αυτό που βγαίνει στο «API setup with Instagram login»."
            return
        }
        guard TokenStore.save(newToken) else {
            message = "Το token δεν αποθηκεύτηκε. Δοκίμασε ξανά."
            return
        }
        message = nil
        typedToken = ""
        tokenRefreshedAt = Date.now.timeIntervalSince1970
        token = newToken
    }

    private func disconnect() {
        TokenStore.delete()
        token = nil
        posts = []
        username = ""
    }

    private func loadPosts() async {
        guard let token else { return }
        await run {
            let api = InstagramAPI(token: token)
            username = try await api.account().username
            posts = try await api.recentPosts()
            await refreshTokenIfNeeded(api)
        }
    }

    /// Tokens last 60 days, so renew once a week while the app is in use.
    private func refreshTokenIfNeeded(_ api: InstagramAPI) async {
        let week = 7.0 * 24 * 60 * 60
        guard Date.now.timeIntervalSince1970 - tokenRefreshedAt > week,
              let renewed = try? await api.refreshedToken(),
              TokenStore.save(renewed) else { return }
        tokenRefreshedAt = Date.now.timeIntervalSince1970
    }

    private func loadCommenters(of post: InstagramAPI.Post) async {
        guard let token else { return }
        await run {
            let names = try await InstagramAPI(token: token).commenters(postID: post.id)
            let own = username.lowercased()
            let entrants = Draw.entrants(from: names.joined(separator: "\n")).filter { $0 != own }
            guard !entrants.isEmpty else {
                message = (post.commentsCount ?? 0) > 0
                    ? "Το Instagram δεν έδωσε τα σχόλια. Έλεγξε ότι το Meta app είναι Live και ότι το token έχει άδεια για σχόλια."
                    : "Αυτό το post δεν έχει σχόλια."
                return
            }
            onLoad(entrants)
            dismiss()
        }
    }

    private func run(_ work: () async throws -> Void) async {
        isLoading = true
        message = nil
        defer { isLoading = false }
        do {
            try await work()
        } catch is CancellationError {
            // The sheet was closed.
        } catch InstagramAPI.Failure.tokenRejected(let text) {
            disconnect()
            message = "Το Instagram δεν δέχτηκε το token. Απάντησε: \(text)"
        } catch InstagramAPI.Failure.api(let text) {
            message = "Απάντηση του Instagram: \(text)"
        } catch InstagramAPI.Failure.unexpectedResponse {
            message = "Το Instagram έστειλε απάντηση που δεν διαβάζεται, οπότε δεν φορτώθηκε τίποτα."
        } catch {
            message = "Δεν έγινε σύνδεση με το Instagram. Έλεγξε το internet και δοκίμασε ξανά."
        }
    }
}
