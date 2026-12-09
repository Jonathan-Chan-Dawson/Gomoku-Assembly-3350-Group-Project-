#pragma once

#include <array>
#include <cstdint>
#include "board.h"

// pattern eval + 2-ply, int only for MIPS

enum Pattern { FIVE = 0, OPEN4, CLOSED4, OPEN3, CLOSED3, OPEN2, CLOSED2, NUM_PATTERNS };

// order = CPU_WEIGHTS: 0-6 atk, 7-13 def, 14 center, 15-16 fork
constexpr int W_ATTACK       = 0;
constexpr int W_DEFENSE      = NUM_PATTERNS;
constexpr int W_CENTER       = 2 * NUM_PATTERNS;
constexpr int W_FORK_ATTACK  = W_CENTER + 1;
constexpr int W_FORK_DEFENSE = W_CENTER + 2;
constexpr int NUM_WEIGHTS    = W_CENTER + 3;        // 17
constexpr int MAX_WEIGHT     = 1000000;             // fits 32 bit
constexpr int MAX_LOOKAHEAD  = 16;
constexpr int DEFAULT_LOOKAHEAD = 5;

using Weights = std::array<std::int32_t, NUM_WEIGHTS>;

struct Move { int row; int col; };

// set FIVE weights: always win, always block
void enforceTactics(Weights& w);

int  classify(int len, int openEnds);                              // -1 = none
bool isThreat(int pattern);                                        // OPEN3, CLOSED4, OPEN4
int  centerScore(int row, int col);                                // 7 center, 0 edge
int  attackScore(const Board& b, int row, int col, Cell who, const Weights& w);   // attack only
int  scoreCell(const Board& b, int row, int col, Cell me, const Weights& w);      // full score

// 0 = greedy, K = 2-ply top K. {-1,-1} if full
Move bestMove(const Board& b, Cell me, const Weights& w, int lookahead = 0);
