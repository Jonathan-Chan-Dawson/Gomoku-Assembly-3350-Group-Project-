#pragma once

#include <string>
#include "policy.h"

// weights -> asm, include in .data
bool writeWeightsAsm(const std::string& path, const Weights& w, int lookahead);
std::string weightsAsm(const Weights& w, int lookahead);
bool readWeightsAsm(const std::string& path, Weights& w);   // load old weights   // same, as string
