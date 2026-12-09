#include <cstdint>
#include <cstdio>
#include <fstream>
#include <random>
#include <string>
#include "baseline.h"
#include "eval.h"
#include "export.h"
#include "train.h"
using namespace std;

// cpu as P2, new openings
static void report(const char* label, const Player& cpu, const Player& human, int games, uint32_t seed, int opening){
    Score s = matchSeededAsP2(cpu, human, games, seed, opening);
    printf("  %-34s %5.1f%%  (W %d / L %d / D %d)\n", label, 100 * s.rate(), s.wins, s.losses, s.draws);
}

int main(int argc, char* argv[]){
    TrainConfig cfg;
    uint32_t seed = 42;
    int evalGames = 400;
    int playK = DEFAULT_LOOKAHEAD;   // MARS K
    string out = "weights.asm";
    string init;                     // start weights file

    for (int i = 1; i < argc; i++){
        string arg = argv[i];
        bool hasVal = i + 1 < argc;
        if      (arg == "--iters"       && hasVal) cfg.iters         = stoi(argv[++i]);
        else if (arg == "--games"       && hasVal) cfg.gamesPerMatch = stoi(argv[++i]);
        else if (arg == "--seed"        && hasVal) seed              = stoul(argv[++i]);
        else if (arg == "--eval-games"  && hasVal) evalGames         = stoi(argv[++i]);
        else if (arg == "--train-k"     && hasVal) cfg.lookahead     = stoi(argv[++i]);
        else if (arg == "--play-k"      && hasVal) playK             = stoi(argv[++i]);
        else if (arg == "--out"         && hasVal) out               = argv[++i];
        else if (arg == "--init"        && hasVal) init              = argv[++i];
        else if (arg == "--quiet")                 cfg.verbose       = false;
        else {
            printf("unknown argument: %s\n"
                   "usage: trainer [--iters N] [--games N per opponent] [--seed N] [--eval-games N]\n"
                   "               [--train-k K] [--play-k K] [--init file] [--out file] [--quiet]\n", argv[i]);
            return 1;
        }
    }

    mt19937 rng(seed);
    printf("seed=%u iters=%d games/opp=%d train-k=%d play-k=%d eval-games=%d\n",
           seed, cfg.iters, cfg.gamesPerMatch, cfg.lookahead, playK, evalGames);

    Weights def = defaultWeights();
    Weights start = def;
    if (!init.empty()){
        if (!ifstream(init)){
            printf("--init file not found: %s\n", init.c_str());   // check path
            return 1;
        }
        if (!readWeightsAsm(init, start)){
            printf("bad --init file (need 17 weights): %s\n", init.c_str());
            return 1;
        }
        printf("init from %s\n", init.c_str());
    }
    Weights trained = train(start, cfg, rng);

    uint32_t evalSeed = rng();   // unseen openings
    Player greedyDef  = weightsPlayer(def, 0);
    Player random     = randomPlayer();

    printf("\nCPU as P2 (navy) on held-out openings:\n");
    report("default greedy   vs random",       weightsPlayer(def, 0),         random,    evalGames, evalSeed, cfg.opening);
    report("default greedy   vs greedy",       greedyDef,                     greedyDef, evalGames, evalSeed, cfg.opening);
    report("trained greedy   vs greedy",       weightsPlayer(trained, 0),     greedyDef, evalGames, evalSeed, cfg.opening);
    report("trained 2-ply    vs greedy",       weightsPlayer(trained, playK), greedyDef, evalGames, evalSeed, cfg.opening);
    report("trained 2-ply    vs trained greedy", weightsPlayer(trained, playK), weightsPlayer(trained, 0), evalGames, evalSeed, cfg.opening);
    if (!init.empty())
        report("trained 2-ply    vs init 2-ply", weightsPlayer(trained, playK), weightsPlayer(start, playK), evalGames, evalSeed, cfg.opening);

    printf("\n%s", weightsAsm(trained, playK).c_str());
    if (!writeWeightsAsm(out, trained, playK)){
        printf("failed to write %s\n", out.c_str());
        return 1;
    }
    printf("wrote %s\n", out.c_str());
}
