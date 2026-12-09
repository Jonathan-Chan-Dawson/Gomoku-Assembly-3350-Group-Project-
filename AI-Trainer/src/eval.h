#pragma once

#include <functional>
#include <random>
#include "board.h"
#include "policy.h"

// board -> move
using Player = std::function<Move(const Board&, Cell me, std::mt19937&)>;

Player weightsPlayer(const Weights& w, int lookahead = 0);
Player randomPlayer();

// one game, random opening moves first. 1/2 winner, 0 draw
int playGame(const Player& p1, const Player& p2, std::mt19937& rng, int randomOpening);

struct Score {
    int wins = 0, losses = 0, draws = 0;
    int games() const { return wins + losses + draws; }
    double rate() const { return games() ? (wins + 0.5 * draws) / games() : 0.0; }   // draw = half
};

// a vs b, swap colors, a's score
Score match(const Player& a, const Player& b, int games, std::mt19937& rng, int randomOpening);

// fixed seeds, no noise, each opening both colors
Score matchSeeded(const Player& a, const Player& b, int games, std::uint32_t seedBase, int randomOpening);

// a always P2 like CPU, opening even
Score matchSeededAsP2(const Player& a, const Player& b, int games, std::uint32_t seedBase, int randomOpening);
