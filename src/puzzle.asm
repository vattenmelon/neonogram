; ============================================================
; puzzle.asm — procedural puzzle generation and clue logic
; ============================================================

; ------------------------------------------------------------
; gen_puzzle: builds a random target grid + clues for `level`
; ------------------------------------------------------------
!zone gen_puzzle
gen_puzzle:
        ; size / density from level tables (clamped to MAXLEVEL)
        ldx level
        dex
        cpx #MAXLEVEL
        bcc .intab
        ldx #MAXLEVEL-1
.intab: lda size_tab,x
        sta gsize
        lda dens_tab,x
        sta density
        ; centre the grid in the 15x15 board area
        lda #15
        sec
        sbc gsize
        lsr
        clc
        adc #9
        sta grid_left
        sta grid_top
        ; lines total = 2*size
        lda gsize
        asl
        sta lines_total
        ; clear both grids (full 225 bytes; 224 has bit 7 set so
        ; count upward — a dex/bpl loop would exit immediately)
        ldx #0
        lda #0
.clr:   sta target_grid,x
        sta play_grid,x
        inx
        cpx #225
        bne .clr
        ; fill target: cell = 1 if rand < density
        ldx #0                  ; row
.row:   stx zt5
        lda yoff15,x
        sta zt6                 ; row base index
        ldy #0                  ; col
.col:   sty zt4
        jsr rand
        cmp density
        bcs .skip
        lda zt6
        clc
        adc zt4
        tay
        lda #1
        sta target_grid,y
.skip:  ldy zt4
        iny
        cpy gsize
        bne .col
        ldx zt5
        inx
        cpx gsize
        bne .row
        ; compute clues for all rows and columns
        ldx #0
.rc:    stx zt5
        txa
        jsr calc_row_clues
        ldx zt5
        txa
        jsr calc_col_clues
        ldx zt5
        inx
        cpx gsize
        bne .rc
        ; per-level state
        lda #SCAN_START
        sta scan_energy
        lda #0
        sta reveal_tim
        sta cursor_x
        sta cursor_y
        sta lines_ok
        sta time_low
        sta level_done
        sta game_result
        ; time = 30 + size*size*2 seconds
        lda gsize
        sta zt1
        lda #0
        sta zt2
        ldx gsize               ; multiply: zt1 * gsize -> 16 bit
        dex
        beq .mul_done
.mul:   lda zt1
        clc
        adc gsize
        sta zt1
        bcc .noc
        inc zt2
.noc:   dex
        bne .mul
.mul_done:
        asl zt1                 ; *2
        rol zt2
        lda zt1
        clc
        adc #30
        sta time_sec
        lda zt2
        adc #0
        sta time_sec+1
        ; timer bar: 10 segments, seg = time/10 (roughly)
        lda time_sec+1
        sta zt2
        lda time_sec
        sta zt1
        jsr div16_by10
        lda zt1
        sta bar_seg
        lda zt2
        sta bar_seg+1
        ; first threshold = time - seg
        lda time_sec
        sec
        sbc bar_seg
        sta bar_thresh
        lda time_sec+1
        sbc bar_seg+1
        sta bar_thresh+1
        lda #10
        sta bar_len
        lda #50
        sta sec_frames
        ; initial silent line check (empty lines may already match)
        lda #1
        sta quiet
        jsr check_all_lines
        lda #0
        sta quiet
        rts

; ------------------------------------------------------------
; div16_by10: zt1/zt2 (lo/hi) / 10 -> zt1/zt2 (quick & dirty)
; ------------------------------------------------------------
!zone div16
div16_by10:
        lda #0
        sta zt3                 ; quotient lo
        sta zt4                 ; quotient hi
.l:     lda zt1
        sec
        sbc #10
        tax
        lda zt2
        sbc #0
        bcc .done
        sta zt2
        stx zt1
        inc zt3
        bne .l
        inc zt4
        jmp .l
.done:  lda zt3
        sta zt1
        lda zt4
        sta zt2
        rts

; ------------------------------------------------------------
; compute_line: run-length clues of one line
;  in: ptr_src = grid base, A = start index,
;      cl_stride, cl_count
;  out: tmp_clues[0..], tmp_len
; ------------------------------------------------------------
!zone compute_line
compute_line:
        sta cl_idx
        lda #0
        sta tmp_len
        sta run_len
        ldx cl_count
.loop:  ldy cl_idx
        lda (ptr_src),y
        cmp #1
        beq .fill
        lda run_len
        beq .adv
        jsr .store
        jmp .adv
.fill:  inc run_len
.adv:   lda cl_idx
        clc
        adc cl_stride
        sta cl_idx
        dex
        bne .loop
        lda run_len
        beq .done
        jsr .store
.done:  rts
.store: ldy tmp_len
        lda run_len
        sta tmp_clues,y
        inc tmp_len
        lda #0
        sta run_len
        rts

; ------------------------------------------------------------
; calc_row_clues: A = row -> row_clues[row*8..], row_cl_len
; ------------------------------------------------------------
!zone calc_row_clues
calc_row_clues:
        pha
        lda #<target_grid
        sta ptr_src
        lda #>target_grid
        sta ptr_src+1
        lda #1
        sta cl_stride
        lda gsize
        sta cl_count
        pla
        pha
        tax
        lda yoff15,x
        jsr compute_line
        pla
        tax
        lda tmp_len
        sta row_cl_len,x
        ; copy tmp_clues -> row_clues + row*8
        txa
        asl
        asl
        asl
        tay
        ldx #0
.cp:    cpx tmp_len
        beq .done
        lda tmp_clues,x
        sta row_clues,y
        inx
        iny
        bne .cp
.done:  rts

; ------------------------------------------------------------
; calc_col_clues: A = col -> col_clues[col*8..], col_cl_len
; ------------------------------------------------------------
!zone calc_col_clues
calc_col_clues:
        pha
        lda #<target_grid
        sta ptr_src
        lda #>target_grid
        sta ptr_src+1
        lda #15
        sta cl_stride
        lda gsize
        sta cl_count
        pla
        pha                     ; start index = col
        jsr compute_line
        pla
        tax
        lda tmp_len
        sta col_cl_len,x
        txa
        asl
        asl
        asl
        tay
        ldx #0
.cp:    cpx tmp_len
        beq .done
        lda tmp_clues,x
        sta col_clues,y
        inx
        iny
        bne .cp
.done:  rts

; ------------------------------------------------------------
; check_row: A = row. Recomputes the player's clues for that
; row, compares with target, updates row_ok/lines_ok, redraws
; the clue digits, plays feedback sfx (unless quiet).
; ------------------------------------------------------------
!zone check_row
check_row:
        sta zt3
        lda #<play_grid
        sta ptr_src
        lda #>play_grid
        sta ptr_src+1
        lda #1
        sta cl_stride
        lda gsize
        sta cl_count
        ldx zt3
        lda yoff15,x
        jsr compute_line
        ; compare tmp with row_clues[row]
        ldx zt3
        lda tmp_len
        cmp row_cl_len,x
        bne .fail
        txa
        asl
        asl
        asl
        tay
        ldx #0
.cmp:   cpx tmp_len
        beq .match
        lda tmp_clues,x
        cmp row_clues,y
        bne .fail
        inx
        iny
        bne .cmp
.match: lda #1
        bne .apply
.fail:  lda #0
.apply: ldx zt3
        jsr apply_line_state
        lda quiet
        bne .qq
        lda zt3
        jmp draw_row_clues
.qq:    rts

; ------------------------------------------------------------
; check_col: A = col — same as check_row for columns
; ------------------------------------------------------------
!zone check_col
check_col:
        sta zt3
        lda #<play_grid
        sta ptr_src
        lda #>play_grid
        sta ptr_src+1
        lda #15
        sta cl_stride
        lda gsize
        sta cl_count
        lda zt3
        jsr compute_line
        ldx zt3
        lda tmp_len
        cmp col_cl_len,x
        bne .fail
        txa
        asl
        asl
        asl
        tay
        ldx #0
.cmp:   cpx tmp_len
        beq .match
        lda tmp_clues,x
        cmp col_clues,y
        bne .fail
        inx
        iny
        bne .cmp
.match: lda #1
        bne .apply
.fail:  lda #0
.apply: ldx zt3
        jsr apply_col_state
        lda quiet
        bne .qq
        lda zt3
        jmp draw_col_clues
.qq:    rts

; ------------------------------------------------------------
; apply_line_state / apply_col_state:
;   A = new ok state (0/1), X = line index.
;   Handles transitions: chime + scanner recharge + score on
;   completion, lines_ok bookkeeping.
; ------------------------------------------------------------
!zone apply_state
apply_line_state:
        cmp row_ok,x
        beq .same
        sta row_ok,x
        jmp line_transition
.same:  rts

!zone apply_col
apply_col_state:
        cmp col_ok,x
        beq .same
        sta col_ok,x
        jmp line_transition
.same:  rts

; A = new state (0/1) after a change
line_transition:
        cmp #1
        beq .completed
        dec lines_ok
        lda quiet
        bne .q
        jmp draw_lines_hud
.completed:
        inc lines_ok
        lda quiet
        bne .q
        lda #SFX_CHIME
        jsr sfx_play
        ; +25 points per completed line
        lda #$25
        ldx #$00
        jsr add_score
        jsr draw_score
        ; recharge scanner
        lda scan_energy
        cmp #SCAN_MAX
        bcs .nocharge
        inc scan_energy
        jsr draw_scans
.nocharge:
        lda #8
        sta border_flash        ; border flash timer (game loop decays)
        jmp draw_lines_hud
.q:     rts

; ------------------------------------------------------------
; check_all_lines: silent full recheck (used at level start
; and after the auto-solve cheat). Recounts lines_ok.
; ------------------------------------------------------------
!zone check_all
check_all_lines:
        lda #0
        sta lines_ok
        ldx #0
.clr:   sta row_ok,x
        sta col_ok,x
        inx
        cpx #15
        bne .clr
        ; index kept on the stack: check_row/check_col may call
        ; the clue draw routines, which clobber zt5/zt6
        ldx #0
.loop:  txa
        pha
        jsr check_row
        pla
        pha
        jsr check_col
        pla
        tax
        inx
        cpx gsize
        bne .loop
        rts

border_flash: !byte 0
