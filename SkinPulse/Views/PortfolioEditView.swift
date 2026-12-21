import SwiftUI

struct PortfolioEditView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var model: AppModel
    let existing: Portfolio?

    @State private var name: String
    @State private var provider: ProviderKind
    @State private var remoteID: String
    @State private var currency: String
    @State private var marketSource: String
    @State private var notificationsEnabled = true
    @State private var credential = ""
    @State private var remotePortfolios: [RemotePortfolioDescriptor] = []
    @State private var isImporting = false
    @State private var error: String?

    init(portfolio: Portfolio?) {
        existing = portfolio
        _name = State(initialValue: portfolio?.name ?? "")
        _provider = State(initialValue: portfolio?.provider ?? .priceEmpire)
        _remoteID = State(initialValue: portfolio?.remoteID ?? "")
        _currency = State(initialValue: portfolio?.currency ?? "USD")
        _marketSource = State(initialValue: portfolio?.marketSource ?? "buff163")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Портфель") {
                    TextField("Название", text: $name)
                    Picker("Источник", selection: $provider) {
                        ForEach(ProviderKind.allCases) { Text($0.displayName).tag($0) }
                    }
                    TextField(provider == .priceEmpire ? "Slug портфеля" : "ID портфеля", text: $remoteID)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if provider == .priceEmpire {
                        TextField("Валюта, например USD", text: $currency)
                            .textInputAutocapitalization(.characters)
                        TextField("Рынок, например buff163", text: $marketSource)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    } else {
                        LabeledContent("Валюта API", value: "USD")
                    }
                }

                Section {
                    SecureField(provider == .priceEmpire ? "PriceEmpire API key" : "CSFolder personal token", text: $credential)
                        .textContentType(.password)
                    Text(credentialHelp)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Link("Официальная страница API", destination: provider == .priceEmpire
                        ? URL(string: "https://pricempire.com/api")!
                        : URL(string: "https://csfolder.com/data-api")!)
                } header: {
                    Text("Доступ")
                } footer: {
                    Text("Секрет сохраняется в Keychain в общей App Group и доступен расширению виджета. Он не сохраняется в UserDefaults или исходном коде.")
                }

                Section {
                    Toggle("Уведомления о росте больше 10%", isOn: $notificationsEnabled)
                } footer: {
                    Text("Настройка относится только к этому портфелю. Для доставки также нужно системное разрешение на уведомления.")
                }

                Section("Импорт из аккаунта") {
                    Button {
                        Task { await importRemote() }
                    } label: {
                        HStack {
                            if isImporting { ProgressView().controlSize(.small) }
                            Text("Загрузить доступные портфели")
                        }
                    }
                    .disabled(isImporting)
                    ForEach(remotePortfolios) { remote in
                        Button {
                            remoteID = remote.id
                            if name.isEmpty { name = remote.name }
                            currency = remote.currency
                            marketSource = remote.marketSource
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(remote.name).foregroundStyle(.primary)
                                Text("\(remote.id) · \(remote.marketSource)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                if provider == .csFolder {
                    Section("Доступность CSFolder") {
                        Text("Официальная документация CSFolder пока обозначает Data API как development preview. Нужен personal token csf_pat_… с portfolio:read и явно выбранным портфелем. Project key не подойдёт.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .listRowBackground(SkinPulseFormRowBackground())
            .background(SkinPulseSceneBackground())
            .navigationTitle(existing == nil ? "Новый портфель" : "Настройка")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || remoteID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .alert("Не удалось выполнить действие", isPresented: Binding(
                get: { error != nil }, set: { if !$0 { error = nil } }
            )) {
                Button("OK", role: .cancel) { error = nil }
            } message: { Text(error ?? "") }
            .onAppear {
                if let existing { notificationsEnabled = model.notificationsEnabled(for: existing.id) }
            }
            .onChange(of: provider) { _, newValue in
                remotePortfolios = []
                if newValue == .csFolder { currency = "USD" }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var credentialHelp: String {
        if model.hasCredential(provider: provider) {
            return "Ключ уже сохранён. Оставьте поле пустым, чтобы не менять его."
        }
        return provider == .priceEmpire
            ? "Используется официальный Trader API /v4/trader/portfolios."
            : "Токен должен начинаться с csf_pat_ и иметь доступ portfolio:read."
    }

    private func importRemote() async {
        isImporting = true
        error = nil
        defer { isImporting = false }
        do {
            remotePortfolios = try await model.loadRemotePortfolios(provider: provider, credential: credential.isEmpty ? nil : credential)
            if remotePortfolios.isEmpty { error = "API не вернул доступных портфелей." }
        } catch {
            self.error = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    private func save() {
        let portfolio = Portfolio(
            id: existing?.id ?? UUID(),
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            provider: provider,
            remoteID: remoteID.trimmingCharacters(in: .whitespacesAndNewlines),
            currency: provider == .csFolder ? "USD" : currency.uppercased(),
            marketSource: marketSource,
            createdAt: existing?.createdAt ?? Date()
        )
        do {
            try model.save(
                portfolio: portfolio,
                credential: credential.isEmpty ? nil : credential,
                notificationsEnabled: notificationsEnabled
            )
            dismiss()
        } catch {
            self.error = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }
}
