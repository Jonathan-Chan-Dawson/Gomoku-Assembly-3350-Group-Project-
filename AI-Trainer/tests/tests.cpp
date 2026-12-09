#include <cassert>
#include <cstdio>
#include <random>
#include <string>
#include "board.h"
#include "policy.h"
#include "baseline.h"
#include "eval.h"
#include "train.h"
#include "export.h"

// tests match asm rules

static void line(Board& b, int r, int c, int dr, int dc, int n, Cell who){
    for (int i = 0; i < n; i++) assert(b.place(r + i * dr, c + i * dc, who));
}

static void test_empty_and_reset(){
    Board b;
    for (int r = 0; r < BOARD_SIZE; r++)
        for (int c = 0; c < BOARD_SIZE; c++)
            assert(b.at(r, c) == Cell::EMPTY);
    assert(b.place(7, 7, Cell::P1));
    b.reset();
    assert(b.at(7, 7) == Cell::EMPTY);
}

static void test_place_rules(){
    Board b;
    assert(b.place(0, 0, Cell::P1));
    assert(!b.place(0, 0, Cell::P2));        // occupied
    assert(!b.place(-1, 3, Cell::P1));       // OOB
    assert(!b.place(3, 15, Cell::P1));       // OOB
    assert(!b.place(3, 3, Cell::EMPTY));     // not a player
    assert(!b.place(3, 3, Cell::WALL));
    assert(b.at(0, 0) == Cell::P1);
}

static void test_four_axes(){
    const int dirs[4][2] = { {0, 1}, {1, 0}, {1, 1}, {-1, 1} };
    for (const auto& d : dirs){
        Board b;
        int r = (d[0] == -1) ? 10 : 3;
        line(b, r, 3, d[0], d[1], 5, Cell::P2);
        for (int i = 0; i < 5; i++)          // any stone in run
            assert(b.checkwin(r + i * d[0], 3 + i * d[1]));
    }
}

static void test_four_is_not_win(){
    Board b;
    line(b, 7, 3, 0, 1, 4, Cell::P1);
    assert(!b.checkwin(7, 6));
}

static void test_overline_wins(){            // 6 still wins
    Board b;
    line(b, 2, 2, 0, 1, 6, Cell::P1);
    assert(b.checkwin(2, 4));
}

static void test_gap_and_opponent_block(){
    Board b;
    line(b, 5, 0, 0, 1, 2, Cell::P1);
    assert(b.place(5, 2, Cell::P2));         // opp blocks
    line(b, 5, 3, 0, 1, 3, Cell::P1);
    assert(!b.checkwin(5, 1));
    assert(!b.checkwin(5, 4));

    Board g;
    line(g, 9, 0, 0, 1, 2, Cell::P1);        // gap
    line(g, 9, 3, 0, 1, 2, Cell::P1);
    assert(!g.checkwin(9, 4));
}

static void test_edges_and_corners(){
    Board b;
    line(b, 14, 10, 0, 1, 5, Cell::P1);      // bottom edge
    assert(b.checkwin(14, 14));

    Board c;
    line(c, 0, 0, 1, 1, 5, Cell::P2);        // top-left corner
    assert(c.checkwin(0, 0));

    Board d;
    line(d, 14, 0, -1, 1, 5, Cell::P1);      // bottom-left /
    assert(d.checkwin(10, 4));
}

static void test_wrong_owner_no_win(){
    Board b;
    line(b, 4, 4, 1, 0, 5, Cell::P1);
    assert(!b.checkwin(0, 0));               // empty
}

// policy / trainer

static void test_classify(){
    assert(classify(5, 0) == FIVE);
    assert(classify(6, 0) == FIVE);
    assert(classify(4, 2) == OPEN4);
    assert(classify(4, 1) == CLOSED4);
    assert(classify(4, 0) == -1);
    assert(classify(3, 2) == OPEN3);
    assert(classify(2, 1) == CLOSED2);
    assert(classify(1, 2) == -1);
    assert(centerScore(7, 7) == 7);
    assert(centerScore(0, 14) == 0);
    assert(centerScore(5, 9) == 5);
}

static void test_empty_board_takes_center(){
    Board b;
    Move m = bestMove(b, Cell::P1, defaultWeights());
    assert(m.row == 7 && m.col == 7);
}

static void test_takes_win(){
    Board b;
    line(b, 3, 3, 0, 1, 4, Cell::P2);                 // P2 four
    assert(b.place(3, 2, Cell::P1));                 // blocked left
    Move m = bestMove(b, Cell::P2, defaultWeights());
    assert(m.row == 3 && m.col == 7);
}

static void test_blocks_four(){
    Board b;
    line(b, 10, 2, 1, 1, 4, Cell::P1);               // P1 diag four
    assert(b.place(9, 1, Cell::P2));
    Move m = bestMove(b, Cell::P2, defaultWeights());
    assert(m.row == 14 && m.col == 6);
}

static void test_win_beats_block(){
    Board b;
    line(b, 0, 0, 0, 1, 4, Cell::P1);                // P1 threat
    line(b, 5, 0, 1, 0, 4, Cell::P2);                // P2 can win
    Move m = bestMove(b, Cell::P2, defaultWeights());
    assert(m.col == 0 && (m.row == 4 || m.row == 9));
}

static void test_games_finish(){
    std::mt19937 rng(1);
    for (int i = 0; i < 20; i++){
        int r = playGame(randomPlayer(), randomPlayer(), rng, 0);
        assert(r >= 0 && r <= 2);
    }
    Score s = match(weightsPlayer(defaultWeights()), randomPlayer(), 20, rng, 4);
    assert(s.games() == 20);
    assert(s.rate() > 0.9);                          // beats random
}

static void test_mutate_bounds(){
    std::mt19937 rng(7);
    Weights w = defaultWeights();
    w[0] = MAX_WEIGHT;
    w[1] = 0;
    for (int i = 0; i < 200; i++){
        w = mutate(w, 1.0, rng);
        for (int k = 0; k < NUM_WEIGHTS; k++){
            if (k == W_ATTACK + FIVE || k == W_DEFENSE + FIVE) continue;   // derived
            assert(w[k] >= 0 && w[k] <= MAX_WEIGHT);
        }
    }
}

// maxed weights, order holds, no overflow
static void test_tactics_ordering(){
    Weights w;
    w.fill(MAX_WEIGHT);
    enforceTactics(w);
    long long bound = 4LL * MAX_WEIGHT + 4LL * MAX_WEIGHT + 7LL * MAX_WEIGHT;
    assert(w[W_DEFENSE + FIVE] > bound);
    assert(w[W_ATTACK + FIVE] > bound + 4LL * w[W_DEFENSE + FIVE]);
    long long worstScore = 4LL * w[W_ATTACK + FIVE] + 4LL * w[W_DEFENSE + FIVE] + 7LL * MAX_WEIGHT;
    assert(worstScore < 2147483647LL);
}

// five beats double open four
static void test_five_beats_double_open_four(){
    Weights w = defaultWeights();
    w[W_ATTACK + OPEN4] = MAX_WEIGHT;
    enforceTactics(w);
    Board b;
    line(b, 0, 0, 0, 1, 4, Cell::P2);                // P2 five
    line(b, 7, 4, 0, 1, 3, Cell::P2);                // double four bait
    line(b, 4, 7, 1, 0, 3, Cell::P2);
    Move m = bestMove(b, Cell::P2, w);
    assert(m.row == 0 && m.col == 4);
}

static void test_export_format(){
    std::string s = weightsAsm(defaultWeights(), 5);
    assert(s.find("CPU_WEIGHTS: .word 337540, 10000, 1000,") != std::string::npos);   // derived FIVE
    assert(s.find(", 5000, 2500\n") != std::string::npos);                             // forks last
    assert(s.find("CPU_LOOKAHEAD: .word 5") != std::string::npos);
    std::string weightsLine = s.substr(s.find("CPU_WEIGHTS"));
    weightsLine = weightsLine.substr(0, weightsLine.find('\n'));
    size_t commas = 0;
    for (char ch : weightsLine) commas += (ch == ',');
    assert(commas == NUM_WEIGHTS - 1);
}

// P2, forks, lookahead

static void test_remove(){
    Board b;
    assert(b.place(4, 4, Cell::P1));
    b.remove(4, 4);
    assert(b.at(4, 4) == Cell::EMPTY);
    assert(b.place(4, 4, Cell::P2));
}

// (7,7) = fork
static void test_fork_bonus(){
    Board b;
    assert(b.place(7, 5, Cell::P1)); assert(b.place(7, 6, Cell::P1));
    assert(b.place(5, 7, Cell::P1)); assert(b.place(6, 7, Cell::P1));
    Weights w = defaultWeights();
    Weights noFork = w; noFork[W_FORK_ATTACK] = 0; noFork[W_FORK_DEFENSE] = 0;
    assert(attackScore(b, 7, 7, Cell::P1, w) - attackScore(b, 7, 7, Cell::P1, noFork) == w[W_FORK_ATTACK]);
    assert(scoreCell(b, 7, 7, Cell::P2, w) - scoreCell(b, 7, 7, Cell::P2, noFork) == w[W_FORK_DEFENSE]);
    // one three, no bonus
    assert(attackScore(b, 7, 4, Cell::P1, w) == attackScore(b, 7, 4, Cell::P1, noFork));
    // block fork
    Move m = bestMove(b, Cell::P2, w);
    assert(m.row == 7 && m.col == 7);
}

// K=1 same as greedy
static void test_lookahead_k1_matches_greedy(){
    std::mt19937 rng(99);
    Weights w = defaultWeights();
    for (int game = 0; game < 20; game++){
        Board b;
        Cell turn = Cell::P1;
        for (int i = 0; i < 30; i++){
            Move g = bestMove(b, turn, w, 0);
            Move k = bestMove(b, turn, w, 1);
            assert(g.row == k.row && g.col == k.col);
            Move m = randomCenterMove(b, rng);                   // random pos
            if (!b.place(m.row, m.col, turn) || b.checkwin(m.row, m.col)) break;
            turn = (turn == Cell::P1) ? Cell::P2 : Cell::P1;
        }
    }
}

static void test_lookahead_forced_moves(){
    Weights w = defaultWeights();
    Board b;                                         // P2 wins
    line(b, 3, 3, 0, 1, 4, Cell::P2);
    assert(b.place(3, 2, Cell::P1));
    Move m = bestMove(b, Cell::P2, w, DEFAULT_LOOKAHEAD);
    assert(m.row == 3 && m.col == 7);

    Board c;                                         // must block
    line(c, 10, 2, 1, 1, 4, Cell::P1);
    assert(c.place(9, 1, Cell::P2));
    m = bestMove(c, Cell::P2, w, DEFAULT_LOOKAHEAD);
    assert(m.row == 14 && m.col == 6);
}

static void test_lookahead_legal_and_deterministic(){
    std::mt19937 rng(5);
    Weights w = defaultWeights();
    Board b;
    Cell turn = Cell::P1;
    for (int i = 0; i < 60; i++){
        Move a = bestMove(b, turn, w, DEFAULT_LOOKAHEAD);
        Move a2 = bestMove(b, turn, w, DEFAULT_LOOKAHEAD);
        assert(a.row == a2.row && a.col == a2.col);
        assert(Board::inBounds(a.row, a.col) && b.at(a.row, a.col) == Cell::EMPTY);
        Move m = (i % 3 == 0) ? randomMove(b, rng) : a;
        if (!b.place(m.row, m.col, turn) || b.checkwin(m.row, m.col)) break;
        turn = (turn == Cell::P1) ? Cell::P2 : Cell::P1;
    }
}

static void test_p2_match(){
    Player g = weightsPlayer(defaultWeights(), 0);
    Score s1 = matchSeededAsP2(g, randomPlayer(), 20, 123, 4);
    Score s2 = matchSeededAsP2(g, randomPlayer(), 20, 123, 4);
    assert(s1.wins == s2.wins && s1.losses == s2.losses);   // repeatable
    assert(s1.games() == 20 && s1.rate() > 0.9);
}

static void test_weights_roundtrip(){
    std::mt19937 rng(11);
    Weights w = mutate(defaultWeights(), 0.5, rng);
    assert(writeWeightsAsm("/tmp/rt_weights.asm", w, 5));
    Weights r{};
    assert(readWeightsAsm("/tmp/rt_weights.asm", r));
    assert(r == w);                                      // same back
    assert(!readWeightsAsm("/tmp/no_such_file.asm", r)); // missing
}

int main(){
    test_empty_and_reset();
    test_place_rules();
    test_four_axes();
    test_four_is_not_win();
    test_overline_wins();
    test_gap_and_opponent_block();
    test_edges_and_corners();
    test_wrong_owner_no_win();
    test_classify();
    test_empty_board_takes_center();
    test_takes_win();
    test_blocks_four();
    test_win_beats_block();
    test_games_finish();
    test_mutate_bounds();
    test_tactics_ordering();
    test_five_beats_double_open_four();
    test_export_format();
    test_remove();
    test_fork_bonus();
    test_lookahead_k1_matches_greedy();
    test_lookahead_forced_moves();
    test_lookahead_legal_and_deterministic();
    test_p2_match();
    test_weights_roundtrip();
    std::puts("all tests passed");
}