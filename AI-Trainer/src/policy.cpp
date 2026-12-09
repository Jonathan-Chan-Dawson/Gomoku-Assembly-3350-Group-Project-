#include "policy.h"

static Cell other(Cell p){ return p == Cell::P1 ? Cell::P2 : Cell::P1; }

void enforceTactics(Weights& w){
    std::int32_t maxA = 0, maxD = 0;
    for (int p = OPEN4; p < NUM_PATTERNS; p++){
        if (w[W_ATTACK  + p] > maxA) maxA = w[W_ATTACK  + p];
        if (w[W_DEFENSE + p] > maxD) maxD = w[W_DEFENSE + p];
    }
    std::int32_t bound = 4 * maxA + 4 * maxD + 7 * w[W_CENTER] + w[W_FORK_ATTACK] + w[W_FORK_DEFENSE];
    w[W_DEFENSE + FIVE] = bound + 1;
    w[W_ATTACK  + FIVE] = bound + 4 * w[W_DEFENSE + FIVE] + 1;
}

int classify(int len, int openEnds){
    if (len >= 5) return FIVE;                       // 5+ wins
    if (openEnds == 0) return -1;                    // dead
    switch (len){
        case 4: return openEnds == 2 ? OPEN4 : CLOSED4;
        case 3: return openEnds == 2 ? OPEN3 : CLOSED3;
        case 2: return openEnds == 2 ? OPEN2 : CLOSED2;
        default: return -1;
    }
}

bool isThreat(int p){ return p == OPEN4 || p == CLOSED4 || p == OPEN3; }

int centerScore(int row, int col){
    int dr = row - 7; if (dr < 0) dr = -dr;
    int dc = col - 7; if (dc < 0) dc = -dc;
    return 7 - (dr > dc ? dr : dc);
}

// count stones, open = empty end
static int walk(const Board& b, int row, int col, int dr, int dc, Cell who, int* open){
    int n = 0;
    int r = row + dr, c = col + dc;
    while (Board::inBounds(r, c) && b.at(r, c) == who){
        n++;
        r += dr; c += dc;
    }
    *open = (Board::inBounds(r, c) && b.at(r, c) == Cell::EMPTY) ? 1 : 0;
    return n;
}

// pattern sum + fork if 2+ threats
static int patternScore(const Board& b, int row, int col, Cell who, const Weights& w, int base, int forkIdx){
    static constexpr int AXES[4][2] = { {0, 1}, {1, 0}, {1, 1}, {-1, 1} };   // check_win order
    int total = 0, threats = 0;
    for (const auto& a : AXES){
        int openF, openB;
        int len = 1 + walk(b, row, col,  a[0],  a[1], who, &openF)
                    + walk(b, row, col, -a[0], -a[1], who, &openB);
        int p = classify(len, openF + openB);
        if (p >= 0) total += w[base + p];
        if (isThreat(p)) threats++;
    }
    if (threats >= 2) total += w[forkIdx];
    return total;
}

int attackScore(const Board& b, int row, int col, Cell who, const Weights& w){
    return patternScore(b, row, col, who, w, W_ATTACK, W_FORK_ATTACK);
}

int scoreCell(const Board& b, int row, int col, Cell me, const Weights& w){
    return attackScore(b, row, col, me, w)
         + patternScore(b, row, col, other(me), w, W_DEFENSE, W_FORK_DEFENSE)
         + w[W_CENTER] * centerScore(row, col);
}

// greedy

static Move greedy(const Board& b, Cell me, const Weights& w, int* outScore){
    Move best{-1, -1};
    int bestScore = -1;
    for (int r = 0; r < BOARD_SIZE; r++){
        for (int c = 0; c < BOARD_SIZE; c++){
            if (b.at(r, c) != Cell::EMPTY) continue;
            int s = scoreCell(b, r, c, me, w);
            if (s > bestScore){                      // strict >, MIPS match
                bestScore = s;
                best = {r, c};
            }
        }
    }
    if (outScore) *outScore = bestScore;
    return best;
}

// 2-ply

// opp best reply
static int replyValue(const Board& b, Cell me, const Weights& w){
    Cell opp = other(me);

    // our five spots
    int fives = 0;
    Move forced{-1, -1};
    for (int r = 0; r < BOARD_SIZE && fives < 2; r++){
        for (int c = 0; c < BOARD_SIZE && fives < 2; c++){
            if (b.at(r, c) != Cell::EMPTY) continue;
            if (attackScore(b, r, c, me, w) >= w[W_ATTACK + FIVE]){
                fives++;
                forced = {r, c};
            }
        }
    }
    if (fives >= 2) return -w[W_ATTACK + FIVE];                         // 2 = we win
    if (fives == 1) return attackScore(b, forced.row, forced.col, opp, w); // forced block

    int best = 0;                                                       // free, best atk
    for (int r = 0; r < BOARD_SIZE; r++)
        for (int c = 0; c < BOARD_SIZE; c++)
            if (b.at(r, c) == Cell::EMPTY){
                int s = attackScore(b, r, c, opp, w);
                if (s > best) best = s;
            }
    return best;
}

Move bestMove(const Board& b, Cell me, const Weights& w, int lookahead){
    int topScore;
    Move top = greedy(b, me, w, &topScore);
    if (lookahead <= 0 || top.row < 0) return top;
    if (topScore >= w[W_DEFENSE + FIVE]) return top;     // forced

    if (lookahead > MAX_LOOKAHEAD) lookahead = MAX_LOOKAHEAD;

    // top K, sorted
    Move cand[MAX_LOOKAHEAD];
    int  score[MAX_LOOKAHEAD];
    int  n = 0;
    for (int r = 0; r < BOARD_SIZE; r++){
        for (int c = 0; c < BOARD_SIZE; c++){
            if (b.at(r, c) != Cell::EMPTY) continue;
            int s = scoreCell(b, r, c, me, w);
            if (n == lookahead && s <= score[n - 1]) continue;  // too low
            int i = (n < lookahead) ? n++ : n - 1;              // slot
            while (i > 0 && s > score[i - 1]){                  // bubble up
                cand[i] = cand[i - 1];
                score[i] = score[i - 1];
                i--;
            }
            cand[i] = {r, c};
            score[i] = s;
        }
    }

    // try, score reply, undo
    Board work = b;
    Move best = cand[0];
    long long bestVal = 0;
    for (int i = 0; i < n; i++){
        work.place(cand[i].row, cand[i].col, me);
        long long val = static_cast<long long>(score[i]) - replyValue(work, me, w);
        work.remove(cand[i].row, cand[i].col);
        if (i == 0 || val > bestVal){
            bestVal = val;
            best = cand[i];
        }
    }
    return best;
}
