#include "export.h"
#include <fstream>
#include <sstream>

std::string weightsAsm(const Weights& w, int lookahead){
    static const char* names[NUM_PATTERNS] = { "FIVE", "OPEN4", "CLOSED4", "OPEN3", "CLOSED3", "OPEN2", "CLOSED2" };
    std::string s;
    s += " # from AI-Trainer, dont edit\n";
    for (int i = 0; i < NUM_PATTERNS; i++)
        s += " #   [" + std::to_string(W_ATTACK + i) + "] attack " + names[i]
           + "   [" + std::to_string(W_DEFENSE + i) + "] defense " + names[i] + "\n";
    s += " #   [" + std::to_string(W_CENTER) + "] center\n";
    s += " #   [" + std::to_string(W_FORK_ATTACK)  + "] attack fork\n";
    s += " #   [" + std::to_string(W_FORK_DEFENSE) + "] defense fork\n";
    s += " .align 2\n";
    s += " CPU_WEIGHTS: .word ";
    for (int i = 0; i < NUM_WEIGHTS; i++){
        s += std::to_string(w[i]);
        if (i + 1 < NUM_WEIGHTS) s += ", ";
    }
    s += "\n";
    s += " CPU_LOOKAHEAD: .word " + std::to_string(lookahead) + "   # K, 0 = greedy\n";
    return s;
}

bool writeWeightsAsm(const std::string& path, const Weights& w, int lookahead){
    std::ofstream f(path);
    if (!f) return false;
    f << weightsAsm(w, lookahead);
    return static_cast<bool>(f);
}

bool readWeightsAsm(const std::string& path, Weights& w){
    std::ifstream f(path);
    if (!f) return false;
    std::string line;
    while (std::getline(f, line)){
        size_t p = line.find("CPU_WEIGHTS:");
        if (p == std::string::npos) continue;
        p = line.find(".word", p);
        if (p == std::string::npos) return false;
        std::string nums = line.substr(p + 5);
        size_t hash = nums.find('#');                       // drop comment
        if (hash != std::string::npos) nums.resize(hash);
        for (char& ch : nums) if (ch == ',') ch = ' ';
        std::istringstream in(nums);
        long v;
        int n = 0;
        while (in >> v){
            if (n == NUM_WEIGHTS || v < 0) return false;    // too many / bad
            w[n++] = static_cast<std::int32_t>(v > MAX_WEIGHT ? MAX_WEIGHT : v);
        }
        if (n != NUM_WEIGHTS) return false;                 // old 15-weight file
        enforceTactics(w);                                  // redo FIVEs
        return true;
    }
    return false;
}
