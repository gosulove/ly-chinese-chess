import SwiftUI

/// 应用导航路由（覆盖 9 个完整页面流程）
private enum AppRoute: Hashable {
    case aiSetup
    case aiGame(difficulty: AIDifficulty, playerSide: PieceColor)
    case stats
    case onlineLobby
    case waitingRoom
    case onlineGame
}

@main
struct LYChineseChessApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase

    @StateObject private var ratingStore: RatingStore
    @StateObject private var onlineVM: OnlineGameViewModel

    @State private var navigationPath: [AppRoute] = []
    @State private var selectedDifficulty: AIDifficulty = .medium
    @State private var selectedSide: PieceColor = .red

    init() {
        let store = RatingStore()
        _ratingStore = StateObject(wrappedValue: store)
        _onlineVM = StateObject(wrappedValue: OnlineGameViewModel(ratingStore: store))
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if !ratingStore.hasConfiguredNickname {
                    NicknameSetupView(ratingStore: ratingStore)
                } else {
                    NavigationStack(path: $navigationPath) {
                        MainHomeView(
                            ratingStore: ratingStore,
                            onOpenStats: {
                                navigationPath.append(.stats)
                            },
                            onOpenAISetup: {
                                navigationPath.append(.aiSetup)
                            },
                            onOpenOnlineLobby: {
                                navigationPath.append(.onlineLobby)
                            }
                        )
                        .navigationDestination(for: AppRoute.self) { route in
                            switch route {
                            case .aiSetup:
                                HomeView(
                                    ratingStore: ratingStore,
                                    selectedDifficulty: $selectedDifficulty,
                                    selectedSide: $selectedSide,
                                    onBack: {
                                        popLastRoute()
                                    },
                                    onOpenStats: {
                                        navigationPath.append(.stats)
                                    },
                                    onStartGame: {
                                        navigationPath.append(.aiGame(difficulty: selectedDifficulty, playerSide: selectedSide))
                                    }
                                )

                            case .aiGame(let difficulty, let side):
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
                                        popLastRoute()
                                    }
                                )

                            case .onlineLobby:
                                OnlineLobbyView(
                                    onlineVM: onlineVM,
                                    onBack: {
                                        onlineVM.disconnectCompletely()
                                        popLastRoute()
                                    }
                                )

                            case .waitingRoom:
                                WaitingRoomView(
                                    onlineVM: onlineVM,
                                    onCancel: {
                                        popLastRoute()
                                    }
                                )

                            case .onlineGame:
                                OnlineGameView(
                                    onlineVM: onlineVM,
                                    onReturnToLobby: {
                                        returnToOnlineLobby()
                                    }
                                )
                            }
                        }
                    }
                    .onAppear {
                        bindOnlineNavigationCallbacks()
                    }
                }
            }
            // 严格锁死浅色暖宣纸模式，禁止任何深色/黑色主题
            .preferredColorScheme(.light)
            .tint(XiangqiTheme.vermilion)
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    onlineVM.handleAppDidBecomeActive()
                }
            }
        }
    }

    private func bindOnlineNavigationCallbacks() {
        onlineVM.onNavigateToWaitingRoom = {
            if navigationPath.last != .waitingRoom {
                navigationPath.append(.waitingRoom)
            }
        }
        onlineVM.onNavigateToOnlineGame = {
            if navigationPath.last == .waitingRoom {
                navigationPath.removeLast()
            }
            if navigationPath.last != .onlineGame {
                navigationPath.append(.onlineGame)
            }
        }
    }

    private func popLastRoute() {
        if !navigationPath.isEmpty {
            navigationPath.removeLast()
        }
    }

    private func returnToOnlineLobby() {
        if let lobbyIdx = navigationPath.firstIndex(of: .onlineLobby) {
            navigationPath = Array(navigationPath.prefix(lobbyIdx + 1))
        } else {
            navigationPath = [.onlineLobby]
        }
    }
}
