package com.leongyutrading.lychinesechess

import android.content.pm.ActivityInfo
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalContext
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.LifecycleOwner
import com.leongyutrading.lychinesechess.core.model.AIDifficulty
import com.leongyutrading.lychinesechess.core.model.PieceColor
import com.leongyutrading.lychinesechess.core.service.RatingStore
import com.leongyutrading.lychinesechess.core.service.SoundHapticManager
import com.leongyutrading.lychinesechess.ui.screens.AIGameScreen
import com.leongyutrading.lychinesechess.ui.screens.AISetupScreen
import com.leongyutrading.lychinesechess.ui.screens.MainHomeScreen
import com.leongyutrading.lychinesechess.ui.screens.NicknameSetupScreen
import com.leongyutrading.lychinesechess.ui.screens.OnlineGameScreen
import com.leongyutrading.lychinesechess.ui.screens.OnlineLobbyScreen
import com.leongyutrading.lychinesechess.ui.screens.StatsScreen
import com.leongyutrading.lychinesechess.ui.screens.WaitingRoomScreen
import com.leongyutrading.lychinesechess.ui.theme.LYChineseChessTheme
import com.leongyutrading.lychinesechess.ui.theme.XiangqiColors
import com.leongyutrading.lychinesechess.viewmodel.AIGameController
import com.leongyutrading.lychinesechess.viewmodel.OnlineGameController

private enum class ScreenRoute {
    MAIN_HOME,
    AI_SETUP,
    AI_GAME,
    STATS,
    ONLINE_LOBBY,
    WAITING_ROOM,
    ONLINE_GAME
}

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_PORTRAIT

        val lightBarColor = XiangqiColors.PaperBg.toArgb()
        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.light(lightBarColor, lightBarColor),
            navigationBarStyle = SystemBarStyle.light(lightBarColor, lightBarColor)
        )

        val ratingStore = RatingStore(applicationContext)
        val soundHaptic = SoundHapticManager(applicationContext)

        setContent {
            LYChineseChessTheme {
                XiangqiAppRoot(ratingStore = ratingStore, soundHaptic = soundHaptic)
            }
        }
    }
}

@Composable
private fun XiangqiAppRoot(
    ratingStore: RatingStore,
    soundHaptic: SoundHapticManager
) {
    val profile by ratingStore.state.collectAsState()
    val aiController = remember { AIGameController(ratingStore, soundHaptic) }
    val onlineController = remember { OnlineGameController(ratingStore, soundHaptic) }
    val lifecycleOwner = LocalContext.current as? LifecycleOwner

    DisposableEffect(lifecycleOwner) {
        val observer = LifecycleEventObserver { _, event ->
            if (event == Lifecycle.Event.ON_RESUME) {
                onlineController.handleAppResumed()
            }
        }
        lifecycleOwner?.lifecycle?.addObserver(observer)
        onDispose {
            lifecycleOwner?.lifecycle?.removeObserver(observer)
        }
    }

    DisposableEffect(Unit) {
        onDispose {
            aiController.dispose()
            onlineController.dispose()
        }
    }

    if (!profile.hasConfiguredNickname) {
        NicknameSetupScreen(onSaveNickname = { name ->
            soundHaptic.play(SoundHapticManager.Effect.MOVE, profile.soundEnabled, profile.hapticsEnabled)
            ratingStore.saveInitialNickname(name)
        })
        return
    }

    val backStack = remember { mutableStateListOf(ScreenRoute.MAIN_HOME) }
    var selectedDifficulty by remember { mutableStateOf(AIDifficulty.MEDIUM) }
    var selectedSide by remember { mutableStateOf(PieceColor.RED) }

    // 绑定联机自动页面流转
    onlineController.onNavigateToWaitingRoom = {
        if (backStack.lastOrNull() != ScreenRoute.WAITING_ROOM) {
            backStack.add(ScreenRoute.WAITING_ROOM)
        }
    }
    onlineController.onNavigateToOnlineGame = {
        if (backStack.lastOrNull() == ScreenRoute.WAITING_ROOM) {
            backStack.removeAt(backStack.lastIndex)
        }
        if (backStack.lastOrNull() != ScreenRoute.ONLINE_GAME) {
            backStack.add(ScreenRoute.ONLINE_GAME)
        }
    }

    fun pop() {
        if (backStack.size > 1) {
            backStack.removeAt(backStack.lastIndex)
        }
    }

    fun returnToLobby() {
        val idx = backStack.indexOf(ScreenRoute.ONLINE_LOBBY)
        if (idx >= 0) {
            while (backStack.size > idx + 1) backStack.removeAt(backStack.lastIndex)
        } else {
            backStack.clear()
            backStack.add(ScreenRoute.MAIN_HOME)
            backStack.add(ScreenRoute.ONLINE_LOBBY)
        }
    }

    val currentRoute = backStack.lastOrNull() ?: ScreenRoute.MAIN_HOME

    BackHandler(enabled = backStack.size > 1) {
        when (currentRoute) {
            ScreenRoute.WAITING_ROOM -> {
                onlineController.cancelWaitingAndLeave()
                pop()
            }
            ScreenRoute.ONLINE_LOBBY -> {
                onlineController.disconnectCompletely()
                pop()
            }
            ScreenRoute.ONLINE_GAME -> {
                onlineController.leaveMatchToLobby()
                returnToLobby()
            }
            ScreenRoute.AI_GAME -> {
                aiController.stop()
                pop()
            }
            else -> pop()
        }
    }

    when (currentRoute) {
        ScreenRoute.MAIN_HOME -> {
            MainHomeScreen(
                profile = profile,
                onOpenStats = { backStack.add(ScreenRoute.STATS) },
                onOpenAISetup = { backStack.add(ScreenRoute.AI_SETUP) },
                onOpenOnlineLobby = { backStack.add(ScreenRoute.ONLINE_LOBBY) }
            )
        }

        ScreenRoute.AI_SETUP -> {
            AISetupScreen(
                profile = profile,
                selectedDifficulty = selectedDifficulty,
                selectedSide = selectedSide,
                onSelectDifficulty = {
                    selectedDifficulty = it
                    soundHaptic.play(SoundHapticManager.Effect.SELECT, profile.soundEnabled, profile.hapticsEnabled)
                },
                onSelectSide = {
                    selectedSide = it
                    soundHaptic.play(SoundHapticManager.Effect.SELECT, profile.soundEnabled, profile.hapticsEnabled)
                },
                onBack = { pop() },
                onOpenStats = { backStack.add(ScreenRoute.STATS) },
                onStartGame = {
                    aiController.startNewGame(selectedDifficulty, selectedSide)
                    backStack.add(ScreenRoute.AI_GAME)
                }
            )
        }

        ScreenRoute.AI_GAME -> {
            val aiState by aiController.uiState.collectAsState()
            AIGameScreen(
                uiState = aiState,
                profile = profile,
                controller = aiController,
                onToggleSound = { ratingStore.toggleSound() },
                onOpenStats = { backStack.add(ScreenRoute.STATS) },
                onBackHome = {
                    backStack.clear()
                    backStack.add(ScreenRoute.MAIN_HOME)
                }
            )
        }

        ScreenRoute.STATS -> {
            StatsScreen(profile = profile, onBack = { pop() })
        }

        ScreenRoute.ONLINE_LOBBY -> {
            val onlineState by onlineController.uiState.collectAsState()
            OnlineLobbyScreen(
                uiState = onlineState,
                controller = onlineController,
                onBack = { pop() }
            )
        }

        ScreenRoute.WAITING_ROOM -> {
            val onlineState by onlineController.uiState.collectAsState()
            WaitingRoomScreen(
                uiState = onlineState,
                controller = onlineController,
                onCancel = { pop() }
            )
        }

        ScreenRoute.ONLINE_GAME -> {
            val onlineState by onlineController.uiState.collectAsState()
            OnlineGameScreen(
                uiState = onlineState,
                controller = onlineController,
                onReturnToLobby = { returnToLobby() }
            )
        }
    }
}
