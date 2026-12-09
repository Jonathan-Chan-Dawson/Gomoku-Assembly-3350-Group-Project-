#include "board.h"

Board::Board(){
    reset();
}

// func_restart_game
void Board::reset(){
    cells_.fill(Cell::WALL);
    for (int r = 0; r < BOARD_SIZE; r++)
        for (int c = 0; c < BOARD_SIZE; c++)
            cells_[idx(r, c)] = Cell::EMPTY;
}

// insert_piece, empty only
bool Board::place(int row, int col, Cell who){
    if (!inBounds(row, col)) return false;
    if (who != Cell::P1 && who != Cell::P2) return false;
    if (cells_[idx(row, col)] != Cell::EMPTY) return false;
    cells_[idx(row, col)] = who;
    return true;
}

void Board::remove(int row, int col){
    if (inBounds(row, col)) cells_[idx(row, col)] = Cell::EMPTY;
}

// walk_forward/back, wall stops
int Board::countDirection(int r, int c, int dr, int dc, Cell who) const{
    int n = 0;
    r += dr; c += dc;
    while (cells_[(r + BORDER) * PADDED + (c + BORDER)] == who){
        n++;
        r += dr; c += dc;
    }
    return n;
}

// check_win, 4 axes, 5+ wins
bool Board::checkwin(int row, int col) const{
    if (!inBounds(row, col)) return false;
    Cell who = at(row, col);
    if (who != Cell::P1 && who != Cell::P2) return false;

    static constexpr int AXES[4][2] = { {0, 1}, {1, 0}, {1, 1}, {-1, 1} };  // {drow, dcol}
    for (const auto& a : AXES){
        int count = 1 + countDirection(row, col,  a[0],  a[1], who)
                      + countDirection(row, col, -a[0], -a[1], who);
        if (count >= WIN_LEN) return true;
    }
    return false;
}
