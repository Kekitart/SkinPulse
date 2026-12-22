import SwiftUI

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showingAdd = false
    @State private var editing: Portfolio?
    @State private var deleting: Portfolio?

    var body: some View {
        NavigationStack {
            ZStack {
                SkinPulseSceneBackground()
                ScrollView {
                    LazyVStack(spacing: 18) {
                        if let selected = model.state.selectedPortfolio {
                            HeroPortfolioCard(
                                portfolio: selected,
                                cache: model.state.cache(for: selected.id),
                                isRefreshing: model.isRefreshing || model.state.isRefreshing(selected.id)
                            )
                            portfolioList
                        } else {
                            emptyState
                        }
                        informationCard
                    }
                    .padding()
                }
                .refreshable { await model.refreshSelected(manual: true) }
            }
            .navigationTitle("SkinPulse")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink(destination: SettingsView()) {
                        Image(systemName: "gearshape")
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if !model.state.portfolios.isEmpty {
                        Button {
                            Task { await model.refreshAll() }
                        } label: {
                            if model.isRefreshing { ProgressView() } else { Image(systemName: "arrow.clockwise") }
                        }
                        .disabled(model.isRefreshing)
                        .accessibilityLabel("Обновить все портфели")
                    }
                    Button { showingAdd = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel("Добавить портфель")
                }
            }
            .sheet(isPresented: $showingAdd) { PortfolioEditView(portfolio: nil) }
            .sheet(item: $editing) { PortfolioEditView(portfolio: $0) }
            .alert("Удалить портфель?", isPresented: Binding(
                get: { deleting != nil },
                set: { if !$0 { deleting = nil } }
            )) {
                Button("Удалить", role: .destructive) {
                    if let deleting { model.delete(deleting) }
                    deleting = nil
                }
                Button("Отмена", role: .cancel) { deleting = nil }
            } message: {
                Text("Удаляется только локальная ссылка и кэш. Портфель у провайдера останется без изменений.")
            }
            .alert("Ошибка обновления", isPresented: Binding(
                get: { model.errorMessage != nil },
                set: { if !$0 { model.errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { model.errorMessage = nil }
            } message: { Text(model.errorMessage ?? "") }
            .task { await model.refreshSelected(manual: false) }
            .task { await model.checkForUpdates(manual: false) }
            .onOpenURL { model.select(url: $0) }
        }
        .environment(\.skinPulseLiquidGlass, model.liquidGlassEnabled)
    }

    private var portfolioList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ПОРТФЕЛИ")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            ForEach(model.state.portfolios) { portfolio in
                PortfolioRow(
                    portfolio: portfolio,
                    cache: model.state.cache(for: portfolio.id),
                    selected: portfolio.id == model.state.selectedPortfolio?.id
                )
                .contentShape(Rectangle())
                .onTapGesture { model.select(portfolio.id) }
                .swipeActions(edge: .trailing) {
                    Button("Удалить", role: .destructive) { deleting = portfolio }
                    Button("Изменить") { editing = portfolio }.tint(.blue)
                }
                .contextMenu {
                    Button { editing = portfolio } label: { Label("Изменить", systemImage: "pencil") }
                    Button(role: .destructive) { deleting = portfolio } label: { Label("Удалить", systemImage: "trash") }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: 42, weight: .light))
                .foregroundStyle(Color(hex: 0x5DE4A8))
            Text("Добавьте первый портфель")
                .font(.title2.bold())
            Text("Подключите портфель Pricempire или CSFolder. SkinPulse не создаёт демонстрационные значения и показывает только реальные ответы API.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("Добавить портфель") { showingAdd = true }
                .buttonStyle(.borderedProminent)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .skinPulseGlassCard(cornerRadius: 24, baseOpacity: 0.04)
        .padding(.top, 40)
    }

    private var informationCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Обновления без открытия приложения", systemImage: "arrow.triangle.2.circlepath")
                .font(.subheadline.bold())
            Text("Виджет запрашивает новый timeline каждые 30 минут, но iOS сама управляет частотой фоновых запусков. Кнопка ↻ выполняет отдельный ручной сетевой запрос.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .skinPulseGlassCard()
    }
}
