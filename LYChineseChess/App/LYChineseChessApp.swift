import SwiftUI

/// 应用导航路由
private enum AppRoute: Hashable {
    case game(difficulty: AIDifficulty, playerSide: PieceColor)
    case stats
}

@main
struct LYChineseChessApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    @StateObject private var ratingStore = RatingStore()
    @State private var navigationPath: [AppRoute] = []
    @State private var selectedDifficulty: AIDifficulty = .medium
    @State private var selectedSide: PieceColor = .red

    var body: some Scene {
        WindowGroup {
            NavigationStack(path: $navigationPath) {
                HomeView(
                    ratingStore: ratingStore,
                    selectedDifficulty: $selectedDifficulty,
                    selectedSide: $selectedSide,
                    onOpenStats: {
                        navigationPath.append(.stats)
                    },
                    onStartGame: {
                        navigationPath.append(.game(difficulty: selectedDifficulty, playerSide: selectedSide))
                    }
                )
                .navigationDestination(for: AppRoute.self) { route in
                    switch route {
                    case .game(let difficulty, let side):
                        GameView(
                            difficulty: difficulty,
                            playerSide: side,
                            ratingStore: ratingStore,
                            onOpenStats: {
                                navigationPath.append(.stats)
                            },
                            onDismissToHome: {
                                navigationPath.removeAll()
                            }
                        )
                    case .stats:
                        StatsView(
                            ratingStore: ratingStore,
                            onBack: {
                                if !navigationPath.isEmpty {
                                    navigationPath.removeLast()
                                }
                            }
                        )
                    }
                }
            }
            // 严格锁死浅色暖宣纸模式，禁止任何深色/黑色主题
            .preferredColorScheme(.light)
            .tint(XiangqiTheme.vermilion)
        }
    }
}
