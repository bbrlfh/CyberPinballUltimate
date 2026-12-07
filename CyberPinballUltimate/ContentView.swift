import SwiftUI

struct ContentView: View {
    enum ScreenRoute {
        case menu
        case garage
        case achievements
        case settings
        case playing
        case gameOver(GameManager.RunResult)
    }

    @StateObject private var gameManager = GameManager.shared
    @State private var selectedMode: GameMode = .classic
    @State private var route: ScreenRoute = .menu
    @State private var gameSessionID = UUID()

    var body: some View {
        Group {
            switch route {
            case .menu:
                MainMenuView(
                    gameManager: gameManager,
                    selectedMode: $selectedMode,
                    onStartGame: {
                        gameSessionID = UUID()
                        withAnimation(.easeInOut(duration: 0.25)) {
                            route = .playing
                        }
                    },
                    onOpenGarage: {
                        withAnimation(.easeInOut(duration: 0.22)) {
                            route = .garage
                        }
                    },
                    onOpenAchievements: {
                        withAnimation(.easeInOut(duration: 0.22)) {
                            route = .achievements
                        }
                    },
                    onOpenSettings: {
                        withAnimation(.easeInOut(duration: 0.22)) {
                            route = .settings
                        }
                    }
                )

            case .garage:
                GarageView(gameManager: gameManager) {
                    withAnimation(.easeInOut(duration: 0.22)) {
                        route = .menu
                    }
                }

            case .achievements:
                AchievementsView(gameManager: gameManager) {
                    withAnimation(.easeInOut(duration: 0.22)) {
                        route = .menu
                    }
                }

            case .settings:
                SettingsView(gameManager: gameManager) {
                    withAnimation(.easeInOut(duration: 0.22)) {
                        route = .menu
                    }
                }

            case .playing:
                GameView(
                    gameManager: gameManager,
                    mode: selectedMode,
                    onFinishRun: { result in
                        withAnimation(.easeInOut(duration: 0.3)) {
                            route = .gameOver(result)
                        }
                    },
                    onExitToMenu: {
                        withAnimation(.easeInOut(duration: 0.22)) {
                            route = .menu
                        }
                    }
                )
                .id(gameSessionID)

            case .gameOver(let result):
                GameOverView(
                    result: result,
                    creditsMultiplier: gameManager.creditsBonusMultiplier,
                    onRestart: {
                        gameSessionID = UUID()
                        withAnimation(.easeInOut(duration: 0.25)) {
                            route = .playing
                        }
                    },
                    onMainMenu: {
                        withAnimation(.easeInOut(duration: 0.22)) {
                            route = .menu
                        }
                    }
                )
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            SynthSoundManager.shared.isSoundEnabled = gameManager.settings.soundEnabled
        }
    }
}
