#pragma once

#include <random>
#include "policy.h"

struct TrainConfig {
    int    iters         = 300;    // tries
    int    gamesPerMatch = 100;    // per opp, as P2
    int    poolSize      = 4;      // greedy + old champs
    double sigma         = 0.30;   // mutate amount
    int    opening       = 4;      // random start moves, even
    int    lookahead     = 0;      // train K, 0 = greedy
    bool   verbose       = true;
};

// hill climb, beat pool as P2 to keep
Weights train(const Weights& start, const TrainConfig& cfg, std::mt19937& rng);

// for tests
Weights mutate(const Weights& w, double sigma, std::mt19937& rng);
