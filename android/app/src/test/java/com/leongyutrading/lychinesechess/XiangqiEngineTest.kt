package com.leongyutrading.lychinesechess

import com.leongyutrading.lychinesechess.core.engine.EvaluationProfile
import com.leongyutrading.lychinesechess.core.engine.OpeningBook
import com.leongyutrading.lychinesechess.core.engine.XiangqiAI
import com.leongyutrading.lychinesechess.core.engine.XiangqiBoard
import com.leongyutrading.lychinesechess.core.engine.XiangqiEvaluator
import com.leongyutrading.lychinesechess.core.engine.XiangqiRules
import com.leongyutrading.lychinesechess.core.model.AIDifficulty
import com.leongyutrading.lychinesechess.core.model.BoardPos
import com.leongyutrading.lychinesechess.core.model.ChessMove
import com.leongyutrading.lychinesechess.core.model.GameEndReason
import com.leongyutrading.lychinesechess.core.model.GameStatus
import com.leongyutrading.lychinesechess.core.model.PieceColor
import com.leongyutrading.lychinesechess.core.model.PlayerMatchResult
import com.leongyutrading.lychinesechess.core.model.RankTier
import com.leongyutrading.lychinesechess.core.service.RatingStore
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test

class XiangqiEngineTest {

    @Test
    fun initialBoardHas44LegalMoves() {
        val board = XiangqiBoard()
        assertEquals(XiangqiBoard.INITIAL_FEN, board.toFen())
        assertEquals(32, board.totalPieceCount)
        assertEquals(44, XiangqiRules.generateLegalMoves(PieceColor.RED, board).size)
    }

    @Test
    fun horseLegAndElephantEyeAndFlyingGeneralRulesWork() {
        val horseBoard = XiangqiBoard.fromFen("4k4/9/9/9/4P4/4N4/9/9/9/4K4 w - - 0 1")!!
        val horseTargets = XiangqiRules.legalMovesFrom(BoardPos(5, 4), horseBoard).map { it.to }.toSet()
        assertFalse(horseTargets.contains(BoardPos(3, 3)))
        assertFalse(horseTargets.contains(BoardPos(3, 5)))
        assertTrue(horseTargets.contains(BoardPos(4, 6)))

        val elephantBoard = XiangqiBoard.fromFen("4k4/9/9/9/9/4B4/5P3/9/9/5K3 w - - 0 1")!!
        val eleTargets = XiangqiRules.legalMovesFrom(BoardPos(5, 4), elephantBoard).map { it.to }.toSet()
        assertFalse(eleTargets.contains(BoardPos(3, 2)))
        assertFalse(eleTargets.contains(BoardPos(7, 6)))
        assertTrue(eleTargets.contains(BoardPos(7, 2)))

        val flyingBoard = XiangqiBoard.fromFen("4k4/9/9/9/9/4R4/9/9/9/4K4 w - - 0 1")!!
        val rookTargets = XiangqiRules.legalMovesFrom(BoardPos(5, 4), flyingBoard).map { it.to }.toSet()
        assertFalse(rookTargets.contains(BoardPos(5, 3)))
        assertTrue(rookTargets.contains(BoardPos(4, 4)))
    }

    @Test
    fun checkmateAndThreefoldRepetitionDetected() {
        val mateBoard = XiangqiBoard.fromFen("3Rk4/3R5/9/9/9/9/9/9/9/4K4 b - - 0 1")!!
        assertEquals(GameStatus.Finished(PieceColor.RED, GameEndReason.CHECKMATE), XiangqiRules.evaluateStatus(mateBoard))

        val repBoard = XiangqiBoard()
        val cycle = listOf("a0a1" to "a9a8", "a1a0" to "a8a9", "a0a1" to "a9a8", "a1a0" to "a8a9")
        for ((r, b) in cycle) {
            val rm = ChessMove.fromUcci(r)!!
            repBoard.makeMove(XiangqiRules.validateMove(rm.from, rm.to, repBoard)!!)
            val bm = ChessMove.fromUcci(b)!!
            repBoard.makeMove(XiangqiRules.validateMove(bm.from, bm.to, repBoard)!!)
        }
        assertEquals(GameStatus.Finished(null, GameEndReason.REPETITION_DRAW), XiangqiRules.evaluateStatus(repBoard))
    }

    @Test
    fun aiAllTiersAndImmediateMateWork() = runTest {
        val ai = XiangqiAI()
        val initial = XiangqiBoard()
        for (diff in AIDifficulty.entries) {
            val res = ai.findBestMove(initial, diff)
            assertNotNull(res)
            assertNotNull(XiangqiRules.validateMove(res!!.move.from, res.move.to, initial))
        }

        val mateIn1 = XiangqiBoard.fromFen("4k4/3R5/2R6/9/9/9/9/9/9/5K3 w - - 0 1")!!
        val hardRes = ai.findBestMove(mateIn1, AIDifficulty.HARD)!!
        val after = mateIn1.copy().apply { makeMove(hardRes.move) }
        assertEquals(GameStatus.Finished(PieceColor.RED, GameEndReason.CHECKMATE), XiangqiRules.evaluateStatus(after))
    }

    @Test
    fun eloDeltasAndRankTiersMatchSpec() {
        assertEquals(10, RatingStore.eloDelta(AIDifficulty.EASY, PlayerMatchResult.WIN))
        assertEquals(-25, RatingStore.eloDelta(AIDifficulty.EASY, PlayerMatchResult.LOSS))
        assertEquals(25, RatingStore.eloDelta(AIDifficulty.MEDIUM, PlayerMatchResult.WIN))
        assertEquals(-15, RatingStore.eloDelta(AIDifficulty.MEDIUM, PlayerMatchResult.LOSS))
        assertEquals(45, RatingStore.eloDelta(AIDifficulty.HARD, PlayerMatchResult.WIN))
        assertEquals(-5, RatingStore.eloDelta(AIDifficulty.HARD, PlayerMatchResult.LOSS))
        assertEquals(65, RatingStore.eloDelta(AIDifficulty.MASTER, PlayerMatchResult.WIN))
        assertEquals(-2, RatingStore.eloDelta(AIDifficulty.MASTER, PlayerMatchResult.LOSS))

        assertEquals("新手入门", RankTier.forElo(1149).title)
        assertEquals("业余初级", RankTier.forElo(1150).title)
        assertEquals("业余中级", RankTier.forElo(1350).title)
        assertEquals("业余高手", RankTier.forElo(1550).title)
        assertEquals("棋坛名家", RankTier.forElo(1750).title)
    }

    @Test
    fun openingBookCoverageAndMasterSearchWork() = runTest {
        assertTrue(OpeningBook.positionCount >= 120)
        val board = XiangqiBoard()
        val redMove = OpeningBook.lookup(board, maxPly = 14, preferTop = true)
        assertNotNull(redMove)
        assertNotNull(XiangqiRules.validateMove(redMove!!.from, redMove.to, board))
        board.makeMove(redMove)
        val blackMove = OpeningBook.lookup(board, maxPly = 14, preferTop = true)
        assertNotNull(blackMove)

        val mateIn1 = XiangqiBoard.fromFen("4k4/3R5/2R6/9/9/9/9/9/9/5K3 w - - 0 1")!!
        val ai = XiangqiAI()
        val masterRes = ai.findBestMove(mateIn1, AIDifficulty.MASTER)!!
        val after = mateIn1.copy().apply { makeMove(masterRes.move) }
        assertEquals(GameStatus.Finished(PieceColor.RED, GameEndReason.CHECKMATE), XiangqiRules.evaluateStatus(after))
    }

    @Test
    fun evaluatorRewardsKingSafetyAndGuardStructure() {
        val safeBoard = XiangqiBoard.fromFen("4k4/9/9/9/9/9/9/4r4/9/2BAKAB2 w - - 0 1")!!
        val exposedBoard = XiangqiBoard.fromFen("4k4/9/9/9/9/9/9/4r4/9/4K4 w - - 0 1")!!
        val safeScore = XiangqiEvaluator.evaluateRedPerspective(safeBoard, EvaluationProfile.FULL_TACTICAL)
        val exposedScore = XiangqiEvaluator.evaluateRedPerspective(exposedBoard, EvaluationProfile.FULL_TACTICAL)
        assertTrue("Safe king score ($safeScore) should exceed exposed king ($exposedScore) by > 100", safeScore > exposedScore + 100)
    }

    @Test
    fun perpetualCheckIsLossNotDraw() {
        val board = XiangqiBoard.fromFen("4k4/9/9/9/9/3R5/9/9/9/3K5 w - - 0 1")!!
        val moves = listOf(
            "d4e4", "e9f9",
            "e4f4", "f9e9",
            "f4e4", "e9f9",
            "e4f4", "f9e9",
            "f4e4"
        )
        for (ucci in moves) {
            val m = ChessMove.fromUcci(ucci)!!
            val legal = XiangqiRules.validateMove(m.from, m.to, board)!!
            board.makeMove(legal)
        }
        assertEquals(3, board.currentPositionRepetitionCount())
        assertEquals(
            GameStatus.Finished(PieceColor.BLACK, GameEndReason.PERPETUAL_CHECK_LOSS),
            XiangqiRules.evaluateStatus(board)
        )
    }

    @Test
    fun deadPositionAndSixtyMoveNaturalLimitDraw() {
        val deadBoard = XiangqiBoard.fromFen("3aka3/9/4b4/9/9/9/4P4/4B4/9/3AKA3 w - - 0 1")!!
        assertEquals(0, deadBoard.attackingPieceCount)
        assertEquals(
            GameStatus.Finished(null, GameEndReason.INSUFFICIENT_MATERIAL_DRAW),
            XiangqiRules.evaluateStatus(deadBoard)
        )

        val sixtyBoard = XiangqiBoard.fromFen("4k4/9/9/9/9/4R4/9/9/9/3K5 w - - 120 65")!!
        assertEquals(
            GameStatus.Finished(null, GameEndReason.SIXTY_MOVE_DRAW),
            XiangqiRules.evaluateStatus(sixtyBoard)
        )
    }

    @Test
    fun aiAvoidsPerpetualCheckViolation() = runTest {
        val board = XiangqiBoard.fromFen("rc2k4/9/9/9/9/3R5/9/9/9/3K5 w - - 0 1")!!
        val setupMoves = listOf(
            "d4e4", "e9f9",
            "e4f4", "f9e9",
            "f4e4", "e9f9",
            "e4f4", "f9e9"
        )
        for (ucci in setupMoves) {
            val m = ChessMove.fromUcci(ucci)!!
            board.makeMove(XiangqiRules.validateMove(m.from, m.to, board)!!)
        }
        val ai = XiangqiAI()
        val chosen = ai.findBestMove(board, AIDifficulty.MEDIUM)
        assertNotNull(chosen)
        val after = board.copy().apply { makeMove(chosen!!.move) }
        assertTrue(
            XiangqiRules.evaluateStatus(after) !=
                GameStatus.Finished(PieceColor.BLACK, GameEndReason.PERPETUAL_CHECK_LOSS)
        )
    }
}
