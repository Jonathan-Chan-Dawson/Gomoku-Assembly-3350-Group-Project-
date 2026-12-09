#pragma once

#include <random>
#include "board.h"
#include "policy.h"


Weights defaultWeights();

// random empty cell, {-1,-1} if full
Move randomMove(const Board& b, std::mt19937& rng);

// random center 5x5 cell, varies openings
Move randomCenterMove(const Board& b, std::mt19937& rng);
