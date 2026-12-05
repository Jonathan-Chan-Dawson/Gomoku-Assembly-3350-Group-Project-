# Main Setup For Gomoku: Best Assembly Project.
# Team Members: Jonathan Dawson, Bejamin Bruns, Graydon Isom, Caleb Lewis (Gomoku Gangstas)
# Step 1: Make the Background and the Grid
# Step 2: Have Player Be Player 1. Pointer Piece Starts In Middle
# Step 3: Use Move_Loop and li and move to continue moving and implementing
# Step 4: Win Condition is 5 In a Row. Place, Move, Repeat.

# Notes: Use t For Temporary, a For Into-Functions, v for syscalls
 .data
 BOARD_START: .word 0x10040000 # start in top left corner of heap
 imageBuffer: .space 0x80000 # allocate space for 256 x 256 x 4 (each pixel is stored with a word) + 40000 for where our board starts in memory
 BOARD_COLOR: .word 0x00E8D3A8 # light tan
 LINE_COLOR: .word 0x004A3B2A # darker grid line color
 
 # Grid
 GRID_ROWS: .word 15 # Number Rows. Note: Space Lines 8 Pixels Between
 GRID_COLUMNS: .word 15 # Number Columns. Note: Each Pixel is 8 In Between, Space Lines 8 Pixels Between
  
 # Pieces
 PIECE_COLOR_P1: .word 0x00FFA500 # Orange Piece For Player 1
 PIECE_COLOR_P2: .word 0x00000070 # Navy Blue Piece For Player 2 (The Computer AI)
  
 # Array
 .align 2 # Used Since Last Element Was Word
 GOMOKU_GRID: .word 0:225 # 15*15 Array is 225
  
 # Variables
 current_player: .word 1
 current_mode: .word 1 # A Mysterious Mode... (It has its Merits)
 player_col_start: .word 7 # Middle
 player_row_start: .word 7 # Middle
 
 # Endpoint tracking for winning tiles
 WIN_START_COL: .word 0
 WIN_START_ROW: .word 0
 WIN_END_COL: .word 0
 WIN_END_ROW: .word 0
 
 WIN_COLOR: .word 0x0022FF22 # green
  
 .text
 .globl main
 
 main: 

 # GET THE S VALUES
  lw $s0, current_player # Tracks and Saves Current Player
  lw $s1, player_col_start # Saves Player Column
  lw $s2, player_row_start # Saves Player Row
 
  li $s3, 0 # Your Current Pointer Tile Number (Up to 225) Used For Colors Only
  la $s4, GOMOKU_GRID # The 15 * 15 array. 0 = no piece, 1 = P1, 2 = P2

  
  jal drawBoard # <= All Good 
  j game_loop # Enter Game Loop
  
  li $v0, 10
  syscall

 

# DRAW BOARD ------------------------------------------------------------ 
# Fill 512x512 Bitmap display with brown
# Unit width x height is 2 x 2
# Start is at 0x10040000 on the heap
# Draw grid lines from (22, 22) to (232, 232)
# DRAW BOARD ------------------------------------------------------------

 drawBoard:
   lw $t4, BOARD_COLOR
   lw $t7, LINE_COLOR
   lw $t0, BOARD_START
   li $t1, 0 # y = 0

   drawRow:
     bge $t1, 256, drawExit # if y >= 256, then exit
     lw $t0, BOARD_START
     sll $t3, $t1, 10 # y * 1024 bytes per row, (256 pixels * 4 bytes per word)
     add $t0, $t0, $t3 # Row starting address. Board_start + current y

     # Abnormal cases
     li $t8, 0 # $t8 = 1 if row is horizontal grid line
     li $t9, 0 # $t9 = 1 if this row is inside the grid's y range (22-232)
     
     # Early exits
     blt $t1, 22, rowDone # y < 22 outside grid range
     bgt $t1, 232, rowDone # y > 232 outside grid range
     
     li $t9, 1 # If this is reached it's inside range
     addi $t5, $t1, -22
     rem  $t6, $t5, 15
     seq  $t8, $t6, 0 # $t8 is 1 if (y-22) % 15 == 0
     
   rowDone:
     li $t2, 0 # x = 0

     drawCol:
       bge $t2, 256, nextRow # if x >= 256, then nextRow
       
       # Not a grid line
       move $t3, $t4 # BOARD_COLOR
       beq $t9, $zero, paintBoard # y < 22 or y > 232 paint BOARD_COLOR
       blt $t2, 22, paintBoard # x < 22 --> paint BOARD_COLOR
       bgt $t2, 232, paintBoard # x > 232 --> paint BOARD_COLOR
       
       # grid line
       bne $t8, $zero, useLine # if horizontal line row then use grid line color
       addi $t5, $t2, -22
       rem  $t6, $t5, 15
       bne $t6, $zero, paintBoard # keep BOARD_COLOR if column is not a vertical grid line
     useLine:
       move $t3, $t7

     paintBoard:
       sw  $t3, 0($t0) # paint pixel

       addi $t2, $t2, 1 # Increment x
       addi $t0, $t0, 4 # Increment current painting pixel by 1 word
       j drawCol # Loop back to draw the next column

     nextRow:
       addi $t1, $t1, 1 # Increment y
       j drawRow # Loop to the next row

   drawExit:
     jr $ra
  
 # Board Utility: Update Board Pieces.
 # Value = 0: EMPTY
 # Value = 1: P1 (orange)
 # Value = 2: P2 (navy)
 update_board:
  addi $sp, $sp, -16
  sw $ra, 0($sp)
  sw $a0, 4($sp)
  sw $a1, 8($sp)
  sw $a2, 12($sp)
  
  li $a0, 0 # Start Column
  li $a1, 0 # Start Row
  
  check_row_loop:
   # start of loop
   jal update_board_at_pos
   
   lw $t0, GRID_ROWS
       
   addi $a0, $a0, 1
   bge $a0, $t0, next_row
   
   j check_row_loop
   
   next_row:
    lw $t1, GRID_COLUMNS
    
    addi $a1, $a1, 1
    bge $a1, $t1, end_update_board
    li $a0, 0
    j check_row_loop
 
 end_update_board:
  lw $a2, 12($sp)
  lw $a1, 8($sp)
  lw $a0, 4($sp)
  lw $ra, 0($sp) # Loads Respitory Data In the End of the Procedure
  addi $sp, $sp, 16
  jr $ra 
 
 set_tile_number: # Sets the Tile's Color Number From $a0 column # and $a1 row #, and $a2 tile #
  # Calculation For Array: Base + (row * Col #) * 4 (4 Bytes Allocated Per Word)
  # Start The Piece On the Top Right
  lw $t0, GRID_COLUMNS
  mul $t0, $a0, $t0 # $t1 = current column # * row #
  move $t1, $a1 # $t2 = current row #
  add $t2, $t0, $t1 #t2 = total sum

  sll $t2, $t2, 2 # Shift 2 literals. We are Now Smart.
  add $t2, $s4, $t2 # GOMOKU_GRID + offset
 
  sw $a2, 0($t2) # load tile value into $s3
  jr $ra
  
 get_tile_number: # Gets the Tile's Color Number From $a0 column # and $a1 row #
  # Calculation For Array: Base + (row * Col #) * 4 (4 Bytes Allocated Per Word)
  # Start The Piece On the Top Right
  lw $t0, GRID_COLUMNS
  mul $t0, $a0, $t0 # $t1 = current column # * row #
  move $t1, $a1 # $t2 = current row #
  add $t2, $t0, $t1 #t2 = total sum

  sll $t2, $t2, 2 # Shift 2 literals.
  add $t2, $s4, $t2 # GOMOKU_GRID + offset
  lw $s3, 0($t2) # load tile value into $s3
  jr $ra
  

 # Update Board At Pos
 update_board_at_pos: #$a0 is column, $a1 is row
  addi $sp, $sp, -16
  sw $ra, 0($sp)
  sw $a0, 4($sp)
  sw $a1, 8($sp)
  sw $a2, 12($sp)
  
  # start of loop

  lw $t0, PIECE_COLOR_P1
  lw $t1, PIECE_COLOR_P2

  jal get_tile_number #a0 is x, a1 is y, s3 = returned tile number

  # switch to the function: paint or skip drawing piece? <= Calculated.
  li $t2, 0
  li $t3, 1
  li $t4, 2
  beq $s3, $t2, skip_update
  beq $s3, $t3, update_color_p1
  beq $s3, $t4, update_color_p2
  
  j end_update # Fall Back: Don't Update
   
  # update board functions
   
  update_color_p1: #orange
   lw $a2, PIECE_COLOR_P1
   jal paint_piece
   j end_update
  
  update_color_p2: #navy
   lw $a2, PIECE_COLOR_P2
   jal paint_piece
   j end_update
  
  skip_update: # color it back to the grid or skip
   lw $a2, BOARD_COLOR # placeholder: in future it'll redraw grid
   jal draw_empty_piece # placeholder: in future it'll redraw grid
   j end_update
 
  end_update:
   lw $a2, 12($sp)
   lw $a1, 8($sp)
   lw $a0, 4($sp)
   lw $ra, 0($sp) #use lw at end
   addi $sp, $sp, 16
   jr $ra

  sll $t2, $t2, 2 # Shift 2 literals.
  add $t2, $s4, $t2 # GOMOKU_GRID + offset
  lw $s3, 0($t2) # load tile value into $s3
  jr $ra
  

 # Update Board At Pos
 update_board_at_pos: #$a0 is column, $a1 is row
  addi $sp, $sp, -16
  sw $ra, 0($sp)
  sw $a0, 4($sp)
  sw $a1, 8($sp)
  sw $a2, 12($sp)
  
  # start of loop

  lw $t0, PIECE_COLOR_P1
  lw $t1, PIECE_COLOR_P2

  jal get_tile_number #a0 is x, a1 is y, s3 = returned tile number

  # switch to the function: paint or skip drawing piece? <= Calculated.
  li $t2, 0
  li $t3, 1
  li $t4, 2
  beq $s3, $t2, skip_update
  beq $s3, $t3, update_color_p1
  beq $s3, $t4, update_color_p2
  
  j end_update # Fall Back: Don't Update
   
  # update board functions
   
  update_color_p1: #orange
   lw $a2, PIECE_COLOR_P1
   jal paint_piece
   j end_update
  
  update_color_p2: #navy
   lw $a2, PIECE_COLOR_P2
   jal paint_piece
   j end_update
  
  skip_update: # color it back to the grid or skip
   lw $a2, BOARD_COLOR # placeholder: in future it'll redraw grid
   jal draw_empty_piece # placeholder: in future it'll redraw grid
   j end_update
 
  end_update:
   lw $a2, 12($sp)
   lw $a1, 8($sp)
   lw $a0, 4($sp)
   lw $ra, 0($sp) #use lw at end
   addi $sp, $sp, 16
   jr $ra
  
# DRAW PIECE ----------------------------------------------------------------------------
# Draws a circular piece at ($a0, $a1) == (x, y) of diameter 11 (radius 5)
# a2 holds the piece color
# a3 is 1 for border
# DRAW PIECE ----------------------------------------------------------------------------

paint_piece:
  li $t7, 15 # Space between each grid space
  mul $t0, $a0, $t7
  addi $t0, $t0, 22 # ux = 15*col + 22
  mul $t1, $a1, $t7
  addi $t1, $t1, 22 # uy = 15*row + 22

  # Place t0 and t1 at top left corner
  subi $t0, $t0, 5
  subi $t1, $t1, 5
  
  lw $t2, BOARD_START
  sll $t3, $t1, 10 # uy * 1024 (256 pixels * 4 bytes per row)
  sll $t4, $t0, 2 # ux * 4 (4 bytes per pixel)
  addu $t2, $t2, $t3 # Board start + y pixel
  addu $t2, $t2, $t4 # Memory address of top left corner
  
  li $t5, 0 # y = 0
  
  pieceRow:
    bgt $t5, 10, endDrawPiece
    move $t6, $t2 # Set memory to start of row
    li $t7, 0 # x = 0
    
    pieceCol:
      bgt $t7, 10, endPieceCol
      
      # Calculate squared distance from center (5, 5): d^2 = (x - 5)^2 + (y - 5)^2
      subi $t8, $t7, 5 # dx = x - 5
      mul  $t8, $t8, $t8 # dx^2
      subi $t9, $t5, 5 # dy = y - 5
      mul $t9, $t9, $t9 # dy^2
      add  $t8, $t8, $t9 # d^2 = dx^2 + dy^2
      
      bgt  $t8, 20, nextPixel # Outside circle (r^2 > 25), skip pixel
      
      bne  $a3, 1, drawFill # If a3 != 1, draw normal fill color
      blt  $t8, 16, drawFill # Inside inner radius (r^2 < 16), draw fill color
      
      # Draw border pixel (16 <= d^2 <= 25)
      li $t9, 0x00000000  # Black border (change if needs)
      sw $t9, 0($t6)
      j nextPixel
      
    drawFill:
      sw $a2, 0($t6) # Draw piece color
      
    nextPixel:
      addi $t6, $t6, 4 # Increment memory address
      addi $t7, $t7, 1 # x += 1
      j pieceCol
    
    endPieceCol:
      addi $t2, $t2, 1024 # Next row from left edge
      addi $t5, $t5, 1 # y += 1
      j pieceRow
  
  endDrawPiece:
    jr $ra

 
 # DRAW EMPTY PIECE ------------------------------------------
 # a0 holds x
 # a1 holds y
 # Needs to draw a 5x5 board-colored piece with grid lines over the top to replace moving pieces
 # -----------------------------------------------------------------
 
 draw_empty_piece:
   li $t7, 15 # grid spacing
   lw $t9, LINE_COLOR # line color
   lw $t8, BOARD_COLOR # board color
   mul  $t0, $a0, $t7
   addi $t0, $t0, 22 # ux = 15*col + 22
   mul  $t1, $a1, $t7
   addi $t1, $t1, 22 # uy = 15*row + 22
   
   #Circle Fomula: (x starts at xc - r, xc is r)
   
   subi $t0, $t0, 5
   subi $t1, $t1, 5
   
   lw $t2, BOARD_START
   sll $t3, $t1, 10 # uy * 1024 (256 * 4 bytes per row)
   sll $t4, $t0, 2 # ux * 4 (4 bytes per pixel)
   addu $t2, $t2, $t3 # Board start + y pixel
   addu $t2, $t2, $t4 # finds top-left corner of piece
   
   li $t5, 0 # y = 0
   
   emptyPieceRow:
     bgt $t5, 10, endDrawEmptyPiece
     move $t6, $t2 
     li $t7, 0
     
     emptyPieceCol:
       bgt $t7, 10, endEmptyPieceRow

       # current pixel x = startX + col
       add $t3, $t0, $t7

       # current pixel y = startY + row
       add $t4, $t1, $t5

       # skip if outside board bounds [22,232]
       blt $t3, 22, skipPixel
       blt $t4, 22, skipPixel
       bgt $t3, 232, skipPixel
       bgt $t4, 232, skipPixel

       beq $t7, 5, gridColor
       beq $t5, 5, gridColor

       sw $a2, 0($t6)
       j endEmptyPieceCol

     skipPixel:
       sw $t8, 0($t6)
       j endEmptyPieceCol
       
     endEmptyPieceCol:
       addi $t6, $t6, 4
       addi $t7, $t7, 1 # Loop invariant
       j emptyPieceCol
     
     endEmptyPieceRow:
       addi $t2, $t2, 1024 # Next row from left edge
       addi $t5, $t5, 1 # Add to row count
       j emptyPieceRow
       
     gridColor:
       sw $t9, 0($t6)
       j endEmptyPieceCol
       
     backColor:
       sw $t8, 0($t6)
       j endEmptyPieceCol
   
   endDrawEmptyPiece:
     jr $ra
 
 
 # Game Loop + Insert Piece Functions. 
 # Game Loop
 # 1) Checks For Keyboard Input
 # 2) If Keyboard Moves WASD, Move the Piece Pointer (Update The Pointer)
 # 3) If Keyboard Presses Space, Insert a Piece at a Position
 # 4) Inserting a Piece Updates the Array and Grid
 # 5) It Will Check For a Win, Switch Players, Then  Go Back to Game Loop to Reset Start Piece
 # 6) On Win, Press 'r' To Reset (Loop) and Then Show Player Won and End
 
 game_loop:
  # Start at middle
  lw $s1, player_col_start
  lw $s2, player_row_start
  
  move $a0, $s1
  move $a1, $s2
  
  jal get_tile_number
  
  beqz $s3, startFound
  
  findStart:
    addi $s1, $s1, 1
    
    # Check start posoition if row is still valid
    blt $s1, 15, checkStart
    
    # Loop to next row
    addi $s2, $s2, 1
    li $s1, 0
    
    # Check start position if column is still valid
    blt $s2, 15, checkStart
    
    # Reset to row 0
    li $s2, 0
    
  checkStart:
    move $a0, $s1
    move $a1, $s2
    jal get_tile_number
    bnez $s3, findStart
  
  startFound:
    jal update_board_at_pos
    j update_pointer_piece

 wait_for_keyboard: 
  lui $t0, 0xFFFF     # Base MMIO Address
  lw $t1, 0($t0)      # Loads Control
  andi $t1, $t1, 1    # Checks If Bit Is Ready
  beq $t1, $zero, wait_for_keyboard # IF NOT READY (zero), repeat
  
 read_key:
  lb $t2, 4($t0)  # Get the character code from data register
  
 check_up: #Check Up Key
  li $t3, 'w'
  bne $t2, $t3, check_down
  ble $s2, $zero, jump_to_keyboard
  move $a0, $s2
  
  # Store old piece position
  move $s5, $s1
  move $s6, $s2
  
  # Collision checking
   find_up_spot:
    ble $s2, $zero, restore_position # If row goes out of bounds don't do it
    addi $s2, $s2, -1 # row -= 1
    
    move $a0, $s1 # column
    move $a1, $s2 # row
    jal get_tile_number
    
    lw $t5, current_mode    
    bne $s3, $zero, find_up_spot
    
    addi $a0, $s1, 0 # column
    addi $a1, $s2, 1 # row
    jal update_board_at_pos # updates board at the last position

    # Erase old piece position
    move $a0, $s5
    move $a1, $s6
    jal update_board_at_pos
  
    j update_pointer_piece
 
 check_down:
  li $t3, 's'
  bne $t2, $t3, check_left
  lw $t4, GRID_COLUMNS
  
  addi $t4, $t4, -1
  
  # Store old piece position
  move $s5, $s1
  move $s6, $s2
   
  find_down_spot:
    bge $s2, $t4, restore_position # If row goes out of bounds don't do it
    addi $s2, $s2, 1 # row += 1
    
    move $a0, $s1      # column
    move $a1, $s2      # row
    jal get_tile_number
    
  
    lw $t5, current_mode
    bne $s3, $zero, find_down_spot
    
    addi $a0, $s1, 0 # column
    addi $a1, $s2, -1 # row
    jal update_board_at_pos
  
    # Erase old piece position
    move $a0, $s5
    move $a1, $s6
    jal update_board_at_pos
  
    j update_pointer_piece
 
 check_left:
  li $t3, 'a'
  bne $t2, $t3, check_right
  
  # Store old piece position
  move $s5, $s1
  move $s6, $s2
  
  find_left_spot:
    ble $s1, $zero, restore_position # If col goes out of bounds don't do it
    addi $s1, $s1, -1 # col -= 1
    
    move $a0, $s1 # column
    move $a1, $s2 # row
    jal get_tile_number
    
    lw $t5, current_mode
    bne $s3, $zero, find_left_spot
    
   addi $a0, $s1, 1 # column
   addi $a1, $s2, 0 # row
   jal update_board_at_pos
  
   # Erase old piece position
   move $a0, $s5
   move $a1, $s6
   jal update_board_at_pos
  
   j update_pointer_piece
  
  
 check_right:
  li $t3, 'd'
  bne $t2, $t3, check_space
  lw $t4, GRID_ROWS
  addi $t4, $t4, -1
  bge $s1, $t4, jump_to_keyboard
  
  # Store old piece position
  move $s5, $s1
  move $s6, $s2
  
  find_right_spot:
    bge $s1, $t4, restore_position # If col goes out of bounds move it back
    addi $s1, $s1, 1 # col += 1
    
    move $a0, $s1 # column
    move $a1, $s2 # row
    jal get_tile_number
    
    lw $t5, current_mode
    bne $s3, $zero, find_right_spot
    
    addi $a0, $s1, -1 # column
    addi $a1, $s2, 0 # row
    jal update_board_at_pos
  
    # Erase old piece position
    move $a0, $s5
    move $a1, $s6
    jal update_board_at_pos
  
    li $a1, 0
    j update_pointer_piece 
  
  restore_position:
    move $s1, $s5
    move $s2, $s6

    j jump_to_keyboard
      
 check_space: # Move to Insert Piece
  li $t3, ' '
  bne $t2, $t3, check_restart
  j insert_piece #s1 is col, s2 is row 
 
 check_restart: # For the function I'll have it jump to restart
  li $t3, 'r'
  bne $t2, $t3, check_change_mode
  j func_restart_game
 
 check_change_mode:
  li $t3, 'm'
  bne $t2, $t3, jump_to_keyboard
  
  lw $t5, current_mode
  beq $t5, 0, change_collisions_one
  beq $t5, 1, change_collisions_zero
  j end_change_collisions
  
  change_collisions_zero: # Crimson Tide
    li $t5, 0
    sw $t5, current_mode

    li $t5, 0x00828A8F
    sw $t5, BOARD_COLOR
    li $t5, 0x009E1B32
    sw $t5, PIECE_COLOR_P1
    li $t5, 0x00FFFFFF
    sw $t5, PIECE_COLOR_P2
    j end_change_collisions

  change_collisions_one: #Auburn Colors
    li $t5, 1
    sw $t5, current_mode
    
    li $t5, 0x00E8D3A8
    sw $t5, BOARD_COLOR
    li $t5, 0x00FFA500
    sw $t5, PIECE_COLOR_P1
    li $t5, 0x00000080
    sw $t5, PIECE_COLOR_P2
    j end_change_collisions
  
  end_change_collisions:
   jal drawBoard
   jal update_board
   j update_pointer_piece
  
 
 # Just a Bit: Draw The Pointer Piece After Updating Board
 # $a0 and $a1 updates the piece
 # It draws...a piece
 update_pointer_piece: 
  move $a0, $s1
  move $a1, $s2
  
  beq $s0, 1, get_color_p1
  beq $s0, 2, get_color_p2
  
  get_color_p1: # Calculated!
   lw $a2, PIECE_COLOR_P1
   j update_piece_paint
  get_color_p2: # Brilliantly...
   lw $a2, PIECE_COLOR_P2
   j update_piece_paint
  
  update_piece_paint:
   li $a3, 1
   jal paint_piece
   li $a3, 0
  
  j wait_for_keyboard # Wait for keyboard after update pointer.
  
 # Use $a0, $a1 for position
 # Will Update the Last Piece
 insert_piece: # Inserts Piece
  # Insert Mode Activated: place piece in array!
  # Update Position
  move $a0, $s1 # Set Col Position to Current
  move $a1, $s2 # Set Row Position to Current
  move $a2, $s0 # Set Player # To the Current One
  jal get_tile_number # Sets s3 to the tile number.
  bne, $s3, 0, jump_to_keyboard # don't set tile if not empty
  
  jal set_tile_number
  jal update_board_at_pos
  
  #-----------------------------------------------------------------
  # after a peice is placed check win runs, It checks to see if the 
  # 4 vertices that runs through the peice has 5 of the same touching
  # if the counter ever reaches 5 it declares 
  #-------------------------------------------------------------------
 
 # CHECK WIN
 check_win:
  # (dcol, drow) for each axis. $s1 = col, $s2 = row of the piece just placed
  li $a2, 1          # horizontal
  li $a3, 0
  jal check_axis
  beq $v0, 1, player_wins

  li $a2, 0          # vertical
  li $a3, 1
  jal check_axis
  beq $v0, 1, player_wins

  li $a2, 1          # diagonal \
  li $a3, 1
  jal check_axis
  beq $v0, 1, player_wins

  li $a2, 1          # diagonal /
  li $a3, -1
  jal check_axis
  beq $v0, 1, player_wins
  j switch_players # no win: fall into switch_players

# check_axis: $a2 = dcol, $a3 = drow. Returns $v0 = 1 if 5+ in a row on this axis
 check_axis:
  addi $sp, $sp, -16
  sw $ra, 0($sp)
  sw $s5, 4($sp)
  sw $s6, 8($sp)
  sw $s7, 12($sp)
  li $t8, 1                  # count starts at 1: the piece we just placed
  
  move $s5, $s1 # Winning start col
  move $s6, $s2 # Winning start row
  
  move $s7, $s1 # Winning end col
  move $t9, $s2 # Winning end row

  # walk in the + direction
  move $t3, $s1              # col
  move $t4, $s2              # row
 walk_forward:
  add $t3, $t3, $a2
  add $t4, $t4, $a3
  blt $t3, 0, walk_back_start     # out of bounds: stop this direction
  blt $t4, 0, walk_back_start
  bge $t3, 15, walk_back_start
  bge $t4, 15, walk_back_start
  move $a0, $t3
  move $a1, $t4
  jal get_tile_number    # tile -> $s3
  bne $s3, $s0, walk_back_start   # empty or opponent: stop this direction
  addi $t8, $t8, 1
  
  # Update end piece positions
  move $s7, $t3 
  move $t9, $t4
  
  j walk_forward

  # walk in the - direction
 walk_back_start:
  move $t3, $s1
  move $t4, $s2
 walk_backward:
  sub $t3, $t3, $a2
  sub $t4, $t4, $a3
  blt $t3, 0, count_done
  blt $t4, 0, count_done
  bge $t3, 15, count_done
  bge $t4, 15, count_done
  move $a0, $t3
  move $a1, $t4
  jal get_tile_number
  bne $s3, $s0, count_done
  addi $t8, $t8, 1
  
  # Update end piece positions
  move $s5, $t3
  move $s6, $t4
  
  j walk_backward

 count_done:
  li $v0, 0
  blt $t8, 5, axis_return
  li $v0, 1
  
  # Store the positions
  
  # Ensure start_col <= end_col

  ble $s5, $s7, endpoints_ok

  # swap columns
  move $t0, $s5
  move $s5, $s7
  move $s7, $t0

  # swap rows
  move $t0, $s6
  move $s6, $t9
  move $t9, $t0
  endpoints_ok:
    sw $s5, WIN_START_COL
    sw $s6, WIN_START_ROW
    sw $s7, WIN_END_COL
    sw $t9, WIN_END_ROW
  
 axis_return:
  lw $ra, 0($sp)
  lw $s5, 4($sp)
  lw $s6, 8($sp)
  lw $s7, 12($sp)
  addi $sp, $sp, 16
  jr $ra # Check For Win. Check Vertical, Horizontal, Right-Left Diagonals, and Left-Right Diagonals
 
 switch_players: # Switch Players After Check Win, Then End Turn. Think a Speed-Bump
  li $t0, 1 # <= 1
  li $t1, 2 # <= 2
  beq $s0, $t0, set_to_p2 #If Player is not 1, Switch To P2, Else Switch To P1
  beq $s0, $t1, set_to_p1 #If Player is not 1, Switch To P2, Else Switch To P1
  
  j jump_to_game_loop # reset
  
  set_to_p1:
   #li $s0, 1
   #la $t0, current_player
   #sw $s0, 0($t0) # Tutorial on switching to current_player to 0($t0)
   li $s0, 1
   j jump_to_game_loop
 
  set_to_p2:
   li $s0, 2
   j jump_to_game_loop
 
 jump_to_game_loop:
  j game_loop
 
 jump_to_keyboard:
  j wait_for_keyboard
 
 # Win Functions
 # When Won, Will Show Text You Won In Bottom, and Cannot Place More Pieces.
 # Steps:
 # 1) Get Current Piece
 # 2) Check Horizontal, Diagonal, and Vertical Both Directions in 4 Functions.
 #    If Any Have >= 5 In a Row, Game Is Won For That Player.
 player_wins:
  jal draw_win_line
 wait_for_keyboard_after_win:
  lui $t0, 0xFFFF
  lw $t1, 0($t0)
  andi $t1, $t1, 1
  beq $t1, $zero, wait_for_keyboard_after_win
  lb $t2, 4($t0)
  li $t3, 'r'
  beq $t2, $t3, func_restart_game   
  j wait_for_keyboard_after_win
  
  # draw_win_line ----------------------------------------------------------------------
  # Draws winning line in bright green from (win_start_row, win_start_col) to (win_end_row, win_end_col)
  # ------------------------------------------------------------------------------------
  
  draw_win_line:
    lw $t0, WIN_START_COL
    lw $t1, WIN_START_ROW
    lw $t2, WIN_END_COL
    lw $t3, WIN_END_ROW
    
    # Find 256x256 coordinates of each instead of 15x15 (col*15 + 22)
    li $t8, 15
    multu $t0, $t8
    mflo $t4
    addi $t4, $t4, 22
    
    mult $t1, $t8
    mflo $t5
    addi $t5, $t5, 22
    
    mult $t2, $t8
    mflo $t6
    addi $t6, $t6, 22
    
    mult $t3, $t8
    mflo $t7
    addi $t7, $t7, 22
    
    # Horizontal (rows are eq)
    beq $t5, $t7, drawHorizontal
    
    # Vertical (cols are eq)
    beq $t4, $t6, drawVertical
    
    # Diagonal TL --> BR \
    sub $t0, $t6, $t4
    sub $t1, $t7, $t5
    beq $t0, $t1, drawDiagonalTLBR
    
    # Else Diagonal BL --> TR /
    j drawDiagonalBLTR
    
    drawHorizontal:
      bgt $t4, $t6, drawDone
      lw $t9, WIN_COLOR
      lw $t0, BOARD_START
      sll $t1, $t5, 10 # row
      sll $t2, $t4, 2 # col
      
      addu $t0, $t0, $t1
      addu $t0, $t0, $t2
      
      sw $t9, -1024($t0)
      sw $t9, 0($t0)
      sw $t9, 1024($t0)
      
      addi $t4, $t4, 1 # increment right
      j drawHorizontal
      
    drawVertical:
      bgt $t5, $t7, drawDone
      lw $t9, WIN_COLOR
      lw $t0, BOARD_START
      sll $t1, $t5, 10 # row
      sll $t2, $t4, 2 # col
      
      addu $t0, $t0, $t1
      addu $t0, $t0, $t2
      
      sw $t9, -4($t0)
      sw $t9, 0($t0)
      sw $t9, 4($t0)
      
      addi $t5, $t5, 1 # increment down
      j drawVertical
      
    drawDiagonalTLBR:
      bgt $t4, $t6, drawDone
      lw $t9, WIN_COLOR
      lw $t0, BOARD_START
      sll $t1, $t5, 10 # row
      sll $t2, $t4, 2 # col
      
      addu $t0, $t0, $t1
      addu $t0, $t0, $t2
      
      sw $t9, 0($t0)
      sw $t9, 4($t0)
      sw $t9, 1024($t0)
      sw $t9, 1028($t0)
      
      addi $t4, $t4, 1 # increment down
      addi $t5, $t5, 1 # increment right
      j drawDiagonalTLBR
      
    drawDiagonalBLTR:
      bgt $t4, $t6, drawDone
      lw $t9, WIN_COLOR
      lw $t0, BOARD_START
      sll $t1, $t5, 10 # row
      sll $t2, $t4, 2 # col
      
      addu $t0, $t0, $t1
      addu $t0, $t0, $t2
      
      sw $t9, 0($t0)
      sw $t9, -1024($t0)
      sw $t9, 4($t0)
      sw $t9, -1020($t0)
      
      addi $t4, $t4, 1 # increment up
      addi $t5, $t5, -1 # increment right
      j drawDiagonalBLTR
      
    drawDone:
      jr $ra
 
 # Restart Function, Press 'r'
 func_restart_game: 
  li $t0, 0
  move $t1, $s4
 
  clear_loop: 
   bge $t0, 225, clear_done # Crisis Averted
   sw $zero, 0($t1)
   addi $t0, $t0, 1 
   addi $t1, $t1, 4 
   j clear_loop
   
  clear_done:
   jal update_board
   j main
 
 # Ends The Program, Right Timeline.
 end_program: 
  li $v0, 10 
  syscall # A Force of Nature

  # End of Assembly Project! 