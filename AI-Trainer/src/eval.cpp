#include "eval.h"
#include "baseline.h"

Player weightsPlayer(const Weights& w, int lookahead){
    return [w, lookahead](const Board& b, Cell me, std::mt19937&){ return bestMove(b, me, w, lookahead); };
}

Player randomPlayer(){
    return [](const Board& b, Cell, std::mt19937& rng){ return randomMove(b, rng); };
}

int playGame(const Player& p1, const Player& p2, std::mt19937& rng, int randomOpening){
    Board b;
    Cell turn = Cell::P1;
    for (int moveNum = 0; moveNum < BOARD_SIZE * BOARD_SIZE; moveNum++){
        Move m = (moveNum < randomOpening)
                   ? randomCenterMove(b, rng)
                   : (turn == Cell::P1 ? p1 : p2)(b, turn, rng);

        if (!b.place(m.row, m.col, turn)) return turn == Cell::P1 ? 2 : 1;   // illegal = lose
        if (b.checkwin(m.row, m.col))     return turn == Cell::P1 ? 1 : 2;
        turn = (turn == Cell::P1) ? Cell::P2 : Cell::P1;                    // switch_players
    }
    return 0;   // draw
}

static void tally(Score& s, int result, bool aFirst){
    int aSide = aFirst ? 1 : 2;
    if (result == 0)          s.draws++;
    else if (result == aSide) s.wins++;
    else                      s.losses++;
}

Score match(const Player& a, const Player& b, int games, std::mt19937& rng, int randomOpening){
    Score s;
    for (int g = 0; g < games; g++){
        bool aFirst = (g % 2 == 0);
        tally(s, aFirst ? playGame(a, b, rng, randomOpening) : playGame(b, a, rng, randomOpening), aFirst);
    }
    return s;
}

Score matchSeeded(const Player& a, const Player& b, int games, std::uint32_t seedBase, int randomOpening){
    Score s;
    for (int g = 0; g < games; g++){
        bool aFirst = (g % 2 == 0);
        std::mt19937 rng(seedBase + static_cast<std::uint32_t>(g / 2));
        tally(s, aFirst ? playGame(a, b, rng, randomOpening) : playGame(b, a, rng, randomOpening), aFirst);
    }
    return s;
}

Score matchSeededAsP2(const Player& a, const Player& b, int games, std::uint32_t seedBase, int randomOpening){
    Score s;
    for (int g = 0; g < games; g++){
        std::mt19937 rng(seedBase + static_cast<std::uint32_t>(g));
        tally(s, playGame(b, a, rng, randomOpening), false);   // a = P2
    }
    return s;
}
