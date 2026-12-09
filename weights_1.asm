 # from AI-Trainer, dont edit
 #   [0] attack FIVE   [7] defense FIVE
 #   [1] attack OPEN4   [8] defense OPEN4
 #   [2] attack CLOSED4   [9] defense CLOSED4
 #   [3] attack OPEN3   [10] defense OPEN3
 #   [4] attack CLOSED3   [11] defense CLOSED3
 #   [5] attack OPEN2   [12] defense OPEN2
 #   [6] attack CLOSED2   [13] defense CLOSED2
 #   [14] center
 #   [15] attack fork
 #   [16] defense fork
 .align 2
 CPU_WEIGHTS: .word 223980, 5257, 1256, 205, 58, 176, 9, 44796, 4996, 401, 567, 81, 200, 8, 1, 3127, 649
 CPU_LOOKAHEAD: .word 5   # K, 0 = greedy
