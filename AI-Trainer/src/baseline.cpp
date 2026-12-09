#include "baseline.h"
#include <vector>

Weights defaultWeights(){
    //       FIVE  OPEN4  CLOSED4 OPEN3 CLOSED3 OPEN2 CLOSED2
    Weights w{ 0,  10000, 1000,   1000, 100,    100,  10,     // attack
               0,  5000,  500,    500,  50,     50,   5,      // defense
               1,                                            // center
               5000, 2500 };                                 // forks atk, def
    enforceTactics(w);                                       // set FIVEs
    return w;
}

static Move pickFrom(const std::vector<Move>& v, std::mt19937& rng){
    if (v.empty()) return {-1, -1};
    std::uniform_int_distribution<int> d(0, static_cast<int>(v.size()) - 1);
    return v[d(rng)];
}

Move randomMove(const Board& b, std::mt19937& rng){
    std::vector<Move> empties;
    for (int r = 0; r < BOARD_SIZE; r++)
        for (int c = 0; c < BOARD_SIZE; c++)
            if (b.at(r, c) == Cell::EMPTY) empties.push_back({r, c});
    return pickFrom(empties, rng);
}

Move randomCenterMove(const Board& b, std::mt19937& rng){
    std::vector<Move> empties;
    for (int r = 5; r <= 9; r++)
        for (int c = 5; c <= 9; c++)
            if (b.at(r, c) == Cell::EMPTY) empties.push_back({r, c});
    return empties.empty() ? randomMove(b, rng) : pickFrom(empties, rng);
}
