 # cpu_move.asm - CPU player (P2), mirrors AI-Trainer policy.cpp
 # needs: .include "weights.asm" in .data of main_setup.asm (CPU_WEIGHTS, CPU_LOOKAHEAD)
 # needs: .include "cpu_move.asm" at END of main_setup.asm
 # hook:  set_to_p2 -> j cpu_turn
 # grid:  GOMOKU_GRID via $s4, index = col*15 + row, 0 empty 1 P1 2 P2
 # keeps: $s0-$s7 (saves what it uses)

 .data
 .align 2
 CPU_AXES:    .word 0, 1, 1, 0, 1, 1, -1, 1   # (drow, dcol), check_win order
 CPU_CAND_R:  .space 64                       # top K rows   (K max 16)
 CPU_CAND_C:  .space 64                       # top K cols
 CPU_CAND_S:  .space 64                       # top K scores
 CPU_N:       .word 0                         # candidates kept
 CPU_K:       .word 0                         # K this move
 CPU_BEST_V:  .word 0                         # best 2-ply value
 CPU_BEST_I:  .word 0                         # best candidate index
 CPU_FR:      .word 0                         # forced reply row
 CPU_FC:      .word 0                         # forced reply col

 .text

 # ---------------------------------------------------------------
 # cpu_turn: game flow entry. P2 just became current player.
 # pick move -> $s1 col, $s2 row -> insert_piece (same path as human)
 # board full -> draw, wait for 'r'
 # ---------------------------------------------------------------
 cpu_turn:
  li $v0, 32
  li $a0, 250                 # small pause, looks like thinking
  syscall

  jal cpu_move                # $v0 row, $v1 col, -1 if full
  bltz $v0, cpu_draw

  move $s2, $v0               # row
  move $s1, $v1               # col
  j insert_piece              # place, draw, check_win, switch

 cpu_draw:
  j wait_for_keyboard_after_win   # 'r' restarts

 # ---------------------------------------------------------------
 # cpu_move: $s0 = me. returns $v0 row, $v1 col (-1,-1 if full)
 # 1) score all empty cells, keep top K (sorted, strict >)
 # 2) top score >= def FIVE -> forced, play it
 # 3) each candidate: place, value = score - reply, undo. best wins
 # ---------------------------------------------------------------
 cpu_move:
  addi $sp, $sp, -16
  sw $ra, 0($sp)
  sw $s5, 4($sp)
  sw $s6, 8($sp)
  sw $s7, 12($sp)

  # K = clamp(CPU_LOOKAHEAD, 1, 16). K 0 or 1 = greedy
  lw $t0, CPU_LOOKAHEAD
  bge $t0, 1, cm_k_lo
  li $t0, 1
 cm_k_lo:
  ble $t0, 16, cm_k_hi
  li $t0, 16
 cm_k_hi:
  sw $t0, CPU_K
  sw $zero, CPU_N

  # pass 1: row-major scan, top K
  li $s5, 0                   # row
 cm_row:
  li $s6, 0                   # col
 cm_col:
  move $a0, $s5
  move $a1, $s6
  jal cpu_cell                # $v0 = tile
  bnez $v0, cm_next

  move $a0, $s5
  move $a1, $s6
  move $a2, $s0
  jal cpu_score_cell          # $v0 = score
  jal cpu_topk_insert

 cm_next:
  addi $s6, $s6, 1
  blt $s6, 15, cm_col
  addi $s5, $s5, 1
  blt $s5, 15, cm_row

  # empty board check
  lw $t0, CPU_N
  bnez $t0, cm_have
  li $v0, -1
  li $v1, -1
  j cm_ret

 cm_have:
  # forced or greedy -> candidate 0
  lw $t1, CPU_CAND_S          # score[0]
  la $t2, CPU_WEIGHTS
  lw $t2, 28($t2)             # w[7] def FIVE
  bge $t1, $t2, cm_pick0
  lw $t3, CPU_K
  ble $t3, 1, cm_pick0

  # pass 2: 2-ply
  li $s7, 0                   # i
 cm_try:
  sll $t0, $s7, 2
  lw $a0, CPU_CAND_R($t0)
  lw $a1, CPU_CAND_C($t0)
  move $a2, $s0
  jal cpu_set_cell            # place me

  jal cpu_reply_value         # $v0 = opp reply
  sll $t0, $s7, 2
  lw $t1, CPU_CAND_S($t0)
  sub $t1, $t1, $v0           # value = score - reply

  beqz $s7, cm_take           # first always taken
  lw $t2, CPU_BEST_V
  ble $t1, $t2, cm_undo       # strict >
 cm_take:
  sw $t1, CPU_BEST_V
  sw $s7, CPU_BEST_I

 cm_undo:
  sll $t0, $s7, 2
  lw $a0, CPU_CAND_R($t0)
  lw $a1, CPU_CAND_C($t0)
  li $a2, 0
  jal cpu_set_cell            # take back

  addi $s7, $s7, 1
  lw $t0, CPU_N
  blt $s7, $t0, cm_try

  lw $t0, CPU_BEST_I
  sll $t0, $t0, 2
  lw $v0, CPU_CAND_R($t0)
  lw $v1, CPU_CAND_C($t0)
  j cm_ret

 cm_pick0:
  lw $v0, CPU_CAND_R
  lw $v1, CPU_CAND_C

 cm_ret:
  lw $ra, 0($sp)
  lw $s5, 4($sp)
  lw $s6, 8($sp)
  lw $s7, 12($sp)
  addi $sp, $sp, 16
  jr $ra

 # ---------------------------------------------------------------
 # cpu_topk_insert: $v0 score, $s5 row, $s6 col. leaf
 # ---------------------------------------------------------------
 cpu_topk_insert:
  lw $t0, CPU_N
  lw $t1, CPU_K
  blt $t0, $t1, tk_append

  addi $t5, $t0, -1           # full: beat worst?
  sll $t3, $t5, 2
  lw $t4, CPU_CAND_S($t3)
  ble $v0, $t4, tk_done
  j tk_bubble

 tk_append:
  move $t5, $t0               # slot = n
  addi $t0, $t0, 1
  sw $t0, CPU_N

 tk_bubble:                   # while i>0 && s > score[i-1]
  blez $t5, tk_place
  addi $t6, $t5, -1
  sll $t7, $t6, 2
  lw $t8, CPU_CAND_S($t7)
  ble $v0, $t8, tk_place
  sll $t9, $t5, 2             # shift i-1 -> i
  sw $t8, CPU_CAND_S($t9)
  lw $t8, CPU_CAND_R($t7)
  sw $t8, CPU_CAND_R($t9)
  lw $t8, CPU_CAND_C($t7)
  sw $t8, CPU_CAND_C($t9)
  move $t5, $t6
  j tk_bubble

 tk_place:
  sll $t9, $t5, 2
  sw $v0, CPU_CAND_S($t9)
  sw $s5, CPU_CAND_R($t9)
  sw $s6, CPU_CAND_C($t9)
 tk_done:
  jr $ra

 # ---------------------------------------------------------------
 # cpu_reply_value: board has my stone. $s0 = me. returns $v0
 #  2+ cells where I make five -> -w[0] (I win next)
 #  1 cell -> opp forced there, their attack score
 #  0 -> opp best attack anywhere
 # ---------------------------------------------------------------
 cpu_reply_value:
  addi $sp, $sp, -16
  sw $ra, 0($sp)
  sw $s5, 4($sp)
  sw $s6, 8($sp)
  sw $s7, 12($sp)

  li $s7, 0                   # fives
  li $s5, 0
 rv_row1:
  li $s6, 0
 rv_col1:
  move $a0, $s5
  move $a1, $s6
  jal cpu_cell
  bnez $v0, rv_next1
  move $a0, $s5
  move $a1, $s6
  move $a2, $s0
  li $a3, 0
  jal cpu_pattern_score       # my attack
  la $t0, CPU_WEIGHTS
  lw $t0, 0($t0)              # w[0] atk FIVE
  blt $v0, $t0, rv_next1
  addi $s7, $s7, 1
  sw $s5, CPU_FR
  sw $s6, CPU_FC
  bge $s7, 2, rv_two
 rv_next1:
  addi $s6, $s6, 1
  blt $s6, 15, rv_col1
  addi $s5, $s5, 1
  blt $s5, 15, rv_row1

  beqz $s7, rv_free

  # one: forced block
  lw $a0, CPU_FR
  lw $a1, CPU_FC
  li $t0, 3
  sub $a2, $t0, $s0           # opp
  li $a3, 0
  jal cpu_pattern_score
  j rv_ret

 rv_two:
  la $t0, CPU_WEIGHTS
  lw $v0, 0($t0)
  sub $v0, $zero, $v0         # -w[0]
  j rv_ret

 rv_free:
  li $s7, 0                   # best
  li $s5, 0
 rv_row2:
  li $s6, 0
 rv_col2:
  move $a0, $s5
  move $a1, $s6
  jal cpu_cell
  bnez $v0, rv_next2
  move $a0, $s5
  move $a1, $s6
  li $t0, 3
  sub $a2, $t0, $s0           # opp
  li $a3, 0
  jal cpu_pattern_score
  ble $v0, $s7, rv_next2
  move $s7, $v0
 rv_next2:
  addi $s6, $s6, 1
  blt $s6, 15, rv_col2
  addi $s5, $s5, 1
  blt $s5, 15, rv_row2
  move $v0, $s7

 rv_ret:
  lw $ra, 0($sp)
  lw $s5, 4($sp)
  lw $s6, 8($sp)
  lw $s7, 12($sp)
  addi $sp, $sp, 16
  jr $ra

 # ---------------------------------------------------------------
 # cpu_score_cell: $a0 row, $a1 col, $a2 me -> $v0
 # my attack + opp (defense) + center
 # ---------------------------------------------------------------
 cpu_score_cell:
  addi $sp, $sp, -20
  sw $ra, 0($sp)
  sw $a0, 4($sp)
  sw $a1, 8($sp)
  sw $a2, 12($sp)

  li $a3, 0                   # attack, base 0
  jal cpu_pattern_score
  sw $v0, 16($sp)

  lw $a0, 4($sp)
  lw $a1, 8($sp)
  lw $t0, 12($sp)
  li $t1, 3
  sub $a2, $t1, $t0           # opp
  li $a3, 7                   # defense, base 7
  jal cpu_pattern_score
  lw $t0, 16($sp)
  add $v0, $v0, $t0

  lw $a0, 4($sp)              # center = 7 - max(|r-7|, |c-7|)
  lw $a1, 8($sp)
  addi $t1, $a0, -7
  abs $t1, $t1
  addi $t2, $a1, -7
  abs $t2, $t2
  bge $t1, $t2, sc_max
  move $t1, $t2
 sc_max:
  li $t3, 7
  sub $t3, $t3, $t1
  la $t4, CPU_WEIGHTS
  lw $t4, 56($t4)             # w[14]
  mul $t3, $t3, $t4
  add $v0, $v0, $t3

  lw $ra, 0($sp)
  lw $a2, 12($sp)
  addi $sp, $sp, 20
  jr $ra

 # ---------------------------------------------------------------
 # cpu_pattern_score: $a0 row, $a1 col, $a2 who, $a3 base (0 atk / 7 def)
 # -> $v0 pattern weights + fork. leaf, $t and $v only
 # ---------------------------------------------------------------
 cpu_pattern_score:
  li $v0, 0                   # total
  li $v1, 0                   # threats
  la $t9, CPU_AXES
  li $t8, 0                   # axis

 ps_axis:
  lw $t6, 0($t9)              # dr
  lw $t7, 4($t9)              # dc
  li $t0, 1                   # len, new stone

  move $t1, $a0               # + walk
  move $t2, $a1
 ps_fwd:
  add $t1, $t1, $t6
  add $t2, $t2, $t7
  bltz $t1, ps_fwd_wall
  bltz $t2, ps_fwd_wall
  bge $t1, 15, ps_fwd_wall
  bge $t2, 15, ps_fwd_wall
  mul $t3, $t2, 15            # col*15 + row
  add $t3, $t3, $t1
  sll $t3, $t3, 2
  add $t3, $t3, $s4
  lw $t3, 0($t3)
  bne $t3, $a2, ps_fwd_stop
  addi $t0, $t0, 1
  j ps_fwd
 ps_fwd_stop:
  seq $t4, $t3, $zero         # open if empty
  j ps_back_start
 ps_fwd_wall:
  li $t4, 0

 ps_back_start:               # - walk
  move $t1, $a0
  move $t2, $a1
 ps_back:
  sub $t1, $t1, $t6
  sub $t2, $t2, $t7
  bltz $t1, ps_back_wall
  bltz $t2, ps_back_wall
  bge $t1, 15, ps_back_wall
  bge $t2, 15, ps_back_wall
  mul $t3, $t2, 15
  add $t3, $t3, $t1
  sll $t3, $t3, 2
  add $t3, $t3, $s4
  lw $t3, 0($t3)
  bne $t3, $a2, ps_back_stop
  addi $t0, $t0, 1
  j ps_back
 ps_back_stop:
  seq $t5, $t3, $zero
  j ps_classify
 ps_back_wall:
  li $t5, 0

 ps_classify:                 # $t0 len, $t4+$t5 open ends
  add $t4, $t4, $t5
  bge $t0, 5, ps_five
  beqz $t4, ps_next           # dead
  blt $t0, 2, ps_next         # lone stone
  li $t1, 4                   # p = (4-len)*2 + 1 + (open==1)
  sub $t1, $t1, $t0
  sll $t1, $t1, 1
  addi $t1, $t1, 1
  seq $t2, $t4, 1
  add $t1, $t1, $t2
  ble $t1, 3, ps_threat       # OPEN4 CLOSED4 OPEN3
  j ps_add
 ps_threat:
  addi $v1, $v1, 1
  j ps_add
 ps_five:
  li $t1, 0
 ps_add:                      # total += w[base + p]
  add $t1, $t1, $a3
  sll $t1, $t1, 2
  la $t2, CPU_WEIGHTS
  add $t2, $t2, $t1
  lw $t2, 0($t2)
  add $v0, $v0, $t2

 ps_next:
  addi $t9, $t9, 8
  addi $t8, $t8, 1
  blt $t8, 4, ps_axis

  blt $v1, 2, ps_done         # fork: 2+ threats
  sltu $t1, $zero, $a3        # 0 atk, 1 def
  addi $t1, $t1, 15           # w[15] / w[16]
  sll $t1, $t1, 2
  la $t2, CPU_WEIGHTS
  add $t2, $t2, $t1
  lw $t2, 0($t2)
  add $v0, $v0, $t2
 ps_done:
  jr $ra

 # ---------------------------------------------------------------
 # cpu_cell: $a0 row, $a1 col -> $v0 tile. leaf
 # cpu_set_cell: $a0 row, $a1 col, $a2 value. leaf
 # ---------------------------------------------------------------
 cpu_cell:
  mul $t0, $a1, 15
  add $t0, $t0, $a0
  sll $t0, $t0, 2
  add $t0, $t0, $s4
  lw $v0, 0($t0)
  jr $ra

 cpu_set_cell:
  mul $t0, $a1, 15
  add $t0, $t0, $a0
  sll $t0, $t0, 2
  add $t0, $t0, $s4
  sw $a2, 0($t0)
  jr $ra
