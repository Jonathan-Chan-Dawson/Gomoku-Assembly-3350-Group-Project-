#include "train.h"
#include "baseline.h"
#include "eval.h"
#include <cmath>
#include <cstdio>
#include <vector>

Weights mutate(const Weights& w, double sigma, std::mt19937& rng){
    std::normal_distribution<double> n(0.0, sigma);
    Weights out = w;
    for (auto& x : out){
        double base = (x == 0) ? 1.0 : static_cast<double>(x);   // revive 0
        long v = std::lround(base * std::exp(n(rng)));
        if (v < 0) v = 0;
        if (v > MAX_WEIGHT) v = MAX_WEIGHT;
        x = static_cast<std::int32_t>(v);
    }
    enforceTactics(out);   // set FIVEs
    return out;
}

static double fitness(const Weights& w, const std::vector<Weights>& pool, const TrainConfig& cfg, std::uint32_t seedBase){
    double total = 0;
    for (const auto& opp : pool)
        total += matchSeededAsP2(weightsPlayer(w, cfg.lookahead), weightsPlayer(opp, cfg.lookahead),
                                 cfg.gamesPerMatch, seedBase, cfg.opening).rate();
    return total / pool.size();
}

Weights train(const Weights& start, const TrainConfig& cfg, std::mt19937& rng){
    std::uint32_t seedBase = rng();                     // fixed openings
    std::vector<Weights> pool{ defaultWeights() };     // 0 = greedy
    Weights best = start;
    double bestFit = fitness(best, pool, cfg, seedBase);
    int accepted = 0;

    for (int i = 1; i <= cfg.iters; i++){
        Weights cand = mutate(best, cfg.sigma, rng);
        double f = fitness(cand, pool, cfg, seedBase);
        if (f > bestFit){
            best = cand;
            accepted++;
            if (static_cast<int>(pool.size()) >= cfg.poolSize) pool.erase(pool.begin() + 1);   // drop oldest
            pool.push_back(best);
            bestFit = fitness(best, pool, cfg, seedBase);       // rescore
        }
        if (cfg.verbose && (i % 25 == 0 || i == cfg.iters))
            std::printf("iter %4d  fitness=%.3f  accepted=%d  pool=%zu\n", i, bestFit, accepted, pool.size());
    }
    return best;
}
