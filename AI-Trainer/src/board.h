#pragma once

#include <cstdint>
#include <array>

// GOMOKU_GRID mirror, 5-wide wall border
constexpr int BOARD_SIZE = 15;
constexpr int BORDER     = 5;
constexpr int PADDED     = BOARD_SIZE + 2 * BORDER;   // 25
constexpr int WIN_LEN    = 5;                         // 5+ wins

enum class Cell : std::uint8_t {EMPTY = 0, P1 = 1, P2 = 2, WALL = 3};

class Board{
    public:
        Board();
        void reset();                                   // func_restart_game
        bool place(int row, int col, Cell who);         // insert_piece
        void remove(int row, int col);                  // undo place
        bool checkwin(int row, int col) const;          // check_win + check_axis
        Cell at(int row, int col) const { return cells_[idx(row, col)]; }   // 0..14
        static bool inBounds(int row, int col) { return row >= 0 && row < BOARD_SIZE && col >= 0 && col < BOARD_SIZE; }

    private:
        std::array<Cell, PADDED * PADDED> cells_;
        static int idx(int row, int col) { return (row + BORDER) * PADDED + (col + BORDER); }
        int countDirection(int r, int c, int dr, int dc, Cell who) const;
};
