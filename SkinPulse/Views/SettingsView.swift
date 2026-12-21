import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var priceEmpireKey = ""
    @State private var csFolderToken = ""
    @State private var message: String?

    var body: some View {
        Form {
            Section {
                SecureField("PriceEmpire API key", text: $priceEmpireKey)
                HStack {
                    Text(model.hasCredential(provider: .priceEmpire) ? "Сохранён в Keychain" : "Не настроен")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Сохранить") { save(.priceEmpire, value: priceEmpireKey) }
                        .disabled(priceEmpireKey.isEmpty)
                }
                if model.hasCredential(provider: .priceEmpire) {
                    Button("Удалить ключ", role: .destructive) { remove(.priceEmpire) }
                }
                Link("Документация PriceEmpire", destination: URL(string: "https://pricempire.com/docs")!)
            } header: { Text("PriceEmpire") }

            Section {
                SecureField("CSFolder personal token", text: $csFolderToken)
                HStack {
                    Text(model.hasCredential(provider: .csFolder) ? "Сохранён в Keychain" : "Не настроен")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Сохранить") { save(.csFolder, value: csFolderToken) }
                        .disabled(csFolderToken.isEmpty)
                }
                if model.hasCredential(provider: .csFolder) {
                    Button("Удалить токен", role: .destructive) { remove(.csFolder) }
                }
                Link("Документация CSFolder", destination: URL(string: "https://docs.csfolder.com/en/portfolios/")!)
            } header: { Text("CSFolder") } footer: {
                Text("Нужен personal token с portfolio:read. Доступ CSFolder API пока имеет статус development preview.")
            }

            Section("Как добавить виджет") {
                Label("Вернитесь на Home Screen и удерживайте свободное место.", systemImage: "1.circle")
                Label("Нажмите «+», найдите SkinPulse и выберите размер.", systemImage: "2.circle")
                Label("Добавьте виджет. Стрелки переключают портфели, ↻ запрашивает свежие данные.", systemImage: "3.circle")
            }
            .labelStyle(.titleAndIcon)

            Section("О данных") {
                Text("Автоматический timeline запрашивается каждые 30 минут, но гарантированный интервал не обещается: iOS учитывает бюджет обновлений, батарею и использование устройства.")
                Text("24H и 7D показываются как «Недоступно», если нет реальных наблюдений или изменился состав портфеля. Случайные значения и сравнение с последним открытием приложения не используются.")
                LabeledContent("App Group", value: AppConfiguration.appGroupID)
                LabeledContent("Минимальная iOS", value: "17.0")
                LabeledContent("Целевое устройство", value: "iPhone 15 Pro · iOS 27.2.1")
            }
            .font(.caption)
        }
        .navigationTitle("Настройки")
        .scrollContentBackground(.hidden)
        .background(Color(hex: 0x080D16))
        .alert("Keychain", isPresented: Binding(
            get: { message != nil }, set: { if !$0 { message = nil } }
        )) {
            Button("OK", role: .cancel) { message = nil }
        } message: { Text(message ?? "") }
    }

    private func save(_ provider: ProviderKind, value: String) {
        do {
            try model.saveCredential(value, provider: provider)
            priceEmpireKey = provider == .priceEmpire ? "" : priceEmpireKey
            csFolderToken = provider == .csFolder ? "" : csFolderToken
            message = "Секрет сохранён в общем Keychain."
        } catch {
            message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    private func remove(_ provider: ProviderKind) {
        do { try model.deleteCredential(provider: provider) }
        catch { message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription }
    }
}
