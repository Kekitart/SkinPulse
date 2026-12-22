import SwiftUI
import UserNotifications

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var priceEmpireKey = ""
    @State private var csFolderToken = ""
    @State private var message: String?

    var body: some View {
        Form {
            Section {
                SecureField("Pricempire API key", text: $priceEmpireKey)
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
                Link("Документация Pricempire", destination: URL(string: "https://pricempire.com/docs")!)
            } header: { Text("Pricempire") }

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

            Section {
                if model.state.portfolios.isEmpty {
                    Text("Добавьте портфель, чтобы настроить уведомления отдельно для него.")
                        .foregroundStyle(.secondary)
                }
                ForEach(model.state.portfolios) { portfolio in
                    Toggle(portfolio.name, isOn: Binding(
                        get: { model.notificationsEnabled(for: portfolio.id) },
                        set: { enabled in
                            model.setNotificationsEnabled(enabled, for: portfolio.id)
                            if enabled { Task { await model.requestNotificationPermission() } }
                        }
                    ))
                }
                LabeledContent("Разрешение iOS", value: notificationPermissionText)
                if model.notificationAuthorization == .notDetermined {
                    Button("Разрешить уведомления") {
                        Task { await model.requestNotificationPermission() }
                    }
                } else if model.notificationAuthorization != .authorized
                    && model.notificationAuthorization != .provisional {
                    Button("Открыть настройки уведомлений") { model.openNotificationSettings() }
                }
            } header: {
                Text("Уведомления о росте")
            } footer: {
                Text("Только при росте больше 10% за 24 часа. Одно уведомление на портфель за 60 минут; повторный сигнал возможен после нового пересечения порога. Доставка зависит от разрешения и фоновых запусков iOS.")
            }

            Section {
                Toggle("Liquid Glass", isOn: Binding(
                    get: { model.liquidGlassEnabled },
                    set: { model.setLiquidGlassEnabled($0) }
                ))
            } header: {
                Text("Экспериментальный вид")
            } footer: {
                Text("Включает стеклянные материалы во всём приложении и виджете. На iOS 26 и новее используется нативный Liquid Glass, на более ранних версиях — совместимый material-эффект. После переключения виджет обновляется автоматически.")
            }

            Section("Как добавить виджет") {
                Label("Вернитесь на Home Screen и удерживайте свободное место.", systemImage: "1.circle")
                Label("Нажмите «+», найдите SkinPulse и выберите размер.", systemImage: "2.circle")
                Label("Добавьте виджет. Стрелки переключают портфели, ↻ запрашивает свежие данные.", systemImage: "3.circle")
            }
            .labelStyle(.titleAndIcon)

            Section {
                Button {
                    Task { await model.checkForUpdates(manual: true) }
                } label: {
                    HStack {
                        Text("Проверить сейчас")
                        if model.isCheckingForUpdates {
                            Spacer()
                            ProgressView().controlSize(.small)
                        }
                    }
                }
                .disabled(model.isCheckingForUpdates)

                if let release = model.availableUpdate {
                    Text("Доступна версия \(release.tagName)")
                        .font(.subheadline.bold())
                        .foregroundStyle(.green)
                    if let name = release.name, !name.isEmpty {
                        Text(name).font(.caption)
                    }
                    if let body = release.body, !body.isEmpty {
                        Text(body)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(6)
                    }
                    Link("Открыть релиз", destination: release.htmlURL)
                } else if let message = model.updateStatusMessage {
                    Text(message)
                        .font(.caption)
                        .foregroundColor(model.updateCheckFailed ? .orange : .secondary)
                }
                if let checked = model.lastUpdateCheck {
                    LabeledContent("Последняя проверка", value: checked.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                }
            } header: {
                Text("Обновления")
            } footer: {
                Text("Проверяется только последний опубликованный stable-релиз Kekitart/SkinPulse. Draft и pre-release игнорируются. Автоматическая проверка выполняется не чаще одного раза в 24 часа; установка IPA через Feather выполняется вручную.")
            }

            Section("О данных") {
                Text("Автоматический timeline запрашивается каждые 30 минут, но гарантированный интервал не обещается: iOS учитывает бюджет обновлений, батарею и использование устройства.")
                Text("24H и 7D показываются как «Недоступно», если нет реальных наблюдений или изменился состав портфеля. Случайные значения и сравнение с последним открытием приложения не используются.")
                LabeledContent("App Group", value: AppConfiguration.appGroupID)
                LabeledContent("Версия", value: AppConfiguration.releaseLabel)
                LabeledContent("Минимальная iOS", value: "17.0")
                LabeledContent("Целевое устройство", value: "iPhone 15 Pro · iOS 27.2.1")
            }
            .font(.caption)
        }
        .navigationTitle("Настройки")
        .scrollContentBackground(.hidden)
        .listRowBackground(SkinPulseFormRowBackground())
        .background(SkinPulseSceneBackground())
        .task { await model.refreshNotificationPermission() }
        .alert("Keychain", isPresented: Binding(
            get: { message != nil }, set: { if !$0 { message = nil } }
        )) {
            Button("OK", role: .cancel) { message = nil }
        } message: { Text(message ?? "") }
    }

    private var notificationPermissionText: String {
        switch model.notificationAuthorization {
        case .notDetermined: "Не запрошено"
        case .denied: "Запрещено"
        case .authorized: "Разрешено"
        case .provisional: "Временно разрешено"
        case .ephemeral: "Разрешено"
        @unknown default: "Неизвестно"
        }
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
