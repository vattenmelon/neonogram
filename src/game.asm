; ============================================================
; game.asm — play loop, rendering, input, win/lose flow
; ============================================================

; ------------------------------------------------------------
; play_game: level loop. Returns when the run ends
; (game_result: 1 timeout, 2 quit)
; ------------------------------------------------------------
!zone play_game
play_game:
        lda #1
        sta level
        lda #0
        sta score
        sta score+1
        sta score+2
.lvl:   jsr level_intro
        jsr gen_puzzle
        jsr draw_all
        jsr play_level
        lda level_done
        beq .over
        jsr level_win
        inc level
        jmp .lvl
.over:  rts

; ------------------------------------------------------------
; play_level: frame loop until solved / timeout / quit
; ------------------------------------------------------------
!zone play_level
play_level:
        lda #0
        sta frame_lo
        sta fire_cnt
        sta joy_prev
        lda #1
        sta VIC_SPRENA
        jsr update_cursor_spr
.loop:  jsr wait_frame
        inc frame_lo
        jsr sfx_update
        jsr cursor_anim
        jsr border_anim
        jsr reveal_update
        jsr timer_update
        jsr input_update
        lda level_done
        bne .win
        lda game_result
        beq .loop
        lda #0                  ; timeout / quit
        sta VIC_SPRENA
        rts
.win:   lda #0
        sta game_result
        sta VIC_SPRENA
        rts

; ------------------------------------------------------------
; level_intro: splash before each level
; ------------------------------------------------------------
!zone level_intro
level_intro:
        lda #0
        sta VIC_SPRENA
        jsr clear_screen
        lda #COL_FILL
        sta txt_color
        lda #14
        sta cur_col
        lda #9
        sta cur_row
        lda #<txt_level
        sta ptr_src
        lda #>txt_level
        sta ptr_src+1
        jsr print_str
        lda #20
        sta cur_col
        lda #9
        sta cur_row
        lda #COL_ACCENT
        sta txt_color
        lda level
        cmp #100
        bcc .lv
        lda #99
.lv:    jsr print_dec2
        ; grid size line
        ldx level
        dex
        cpx #MAXLEVEL
        bcc .it
        ldx #MAXLEVEL-1
.it:    lda size_tab,x
        pha
        lda #COL_HUD
        sta txt_color
        lda #14
        sta cur_col
        lda #12
        sta cur_row
        lda #<txt_grid
        sta ptr_src
        lda #>txt_grid
        sta ptr_src+1
        jsr print_str
        lda #19
        sta cur_col
        pla
        pha
        jsr print_dec2
        lda #$18                ; 'x' screen code
        jsr put_char
        inc cur_col
        pla
        jsr print_dec2
        lda #11
        sta cur_col
        lda #15
        sta cur_row
        lda #$0b
        sta txt_color
        lda #<txt_decode
        sta ptr_src
        lda #>txt_decode
        sta ptr_src+1
        jsr print_str
        lda #SFX_INTRO
        jsr sfx_play
        ldx #110
.wait:  txa
        pha
        jsr wait_frame
        jsr sfx_update
        pla
        tax
        dex
        bne .wait
        rts

; ------------------------------------------------------------
; draw_all: full game screen
; ------------------------------------------------------------
!zone draw_all
draw_all:
        jsr clear_screen
        ; header
        lda #2
        sta cur_col
        lda #0
        sta cur_row
        lda #COL_FILL
        sta txt_color
        lda #<txt_header
        sta ptr_src
        lda #>txt_header
        sta ptr_src+1
        jsr print_str
        ; vertical separator col 24, rows 1..23
        lda #24
        sta cur_col
        lda #1
        sta cur_row
.vl:    lda #$0b
        sta txt_color
        lda #CH_VLINE
        jsr put_char
        inc cur_row
        lda cur_row
        cmp #24
        bne .vl
        ; bottom help line
        lda #0
        sta cur_col
        lda #24
        sta cur_row
        lda #$0b
        sta txt_color
        lda #<txt_help
        sta ptr_src
        lda #>txt_help
        sta ptr_src+1
        jsr print_str
        ; HUD labels
        ldx #0
.hud:   lda hud_rows,x
        sta cur_row
        lda #26
        sta cur_col
        lda #COL_HUD
        sta txt_color
        lda hud_lo,x
        sta ptr_src
        lda hud_hi,x
        sta ptr_src+1
        txa
        pha
        jsr print_str
        pla
        tax
        inx
        cpx #10
        bne .hud
        ; grid cells
        lda #0
        sta gy
.gr:    lda #0
        sta gx
.gc:    jsr draw_cell
        inc gx
        lda gx
        cmp gsize
        bne .gc
        inc gy
        lda gy
        cmp gsize
        bne .gr
        ; clues (index on stack: draw_*_clues clobber zt5/zt6)
        ldx #0
.cl:    txa
        pha
        jsr draw_row_clues
        pla
        pha
        jsr draw_col_clues
        pla
        tax
        inx
        cpx gsize
        bne .cl
        ; HUD values
        jsr draw_level
        jsr draw_score
        jsr draw_time
        jsr draw_timebar
        jsr draw_scans
        jsr draw_lines_hud
        jmp update_cursor_spr

; ------------------------------------------------------------
; draw_cell: cell (gx,gy) — honours active scan reveal
; ------------------------------------------------------------
!zone draw_cell
draw_cell:
        lda grid_top
        clc
        adc gy
        sta cur_row
        lda grid_left
        clc
        adc gx
        sta cur_col
        lda reveal_tim
        beq .normal
        lda gx
        sec
        sbc reveal_x
        clc
        adc #1
        cmp #3
        bcs .normal
        lda gy
        sec
        sbc reveal_y
        clc
        adc #1
        cmp #3
        bcs .normal
        ; ghost of the hidden truth
        ldx gy
        lda yoff15,x
        clc
        adc gx
        tay
        lda target_grid,y
        bne .gf
        lda #COL_GEMPTY
        sta txt_color
        lda #CH_GEMPTY
        jmp .put
.gf:    lda #COL_GFILL
        sta txt_color
        lda #CH_GFILL
        jmp .put
.normal:
        ldx gy
        lda yoff15,x
        clc
        adc gx
        tay
        lda play_grid,y
        beq .e
        cmp #1
        beq .f
        lda #COL_MARK
        sta txt_color
        lda #CH_MARK
        jmp .put
.e:     lda #COL_EMPTY
        sta txt_color
        lda #CH_EMPTY
        jmp .put
.f:     lda #COL_FILL
        sta txt_color
        lda #CH_FILL
.put:   jmp put_char

; ------------------------------------------------------------
; draw_reveal_area: redraw the (clipped) 3x3 scan area
; ------------------------------------------------------------
!zone draw_reveal
draw_reveal_area:
        lda #3
        sta zt5
        lda reveal_y
        sec
        sbc #1
        sta gy
.ry:    lda #3
        sta zt6
        lda reveal_x
        sec
        sbc #1
        sta gx
.rx:    lda gy
        bmi .skip
        cmp gsize
        bcs .skip
        lda gx
        bmi .skip
        cmp gsize
        bcs .skip
        jsr draw_cell
.skip:  inc gx
        dec zt6
        bne .rx
        inc gy
        dec zt5
        bne .ry
        rts

; ------------------------------------------------------------
; draw_row_clues: A = row index
; ------------------------------------------------------------
!zone draw_rowclues
draw_row_clues:
        sta zt5
        lda grid_top
        clc
        adc zt5
        sta cur_row
        ; clear clue strip (cols 0..grid_left-1)
        lda #0
        sta cur_col
        jsr calc_ptr
        lda #$20
        ldy #0
.c:     sta (ptr_dst),y
        iny
        cpy grid_left
        bne .c
        ; colour by solved state
        ldx zt5
        lda row_ok,x
        beq .act
        lda #COL_CLUEOK
        bne .setc
.act:   lda #COL_CLUE
.setc:  sta txt_color
        ldx zt5
        lda row_cl_len,x
        bne .has
        lda grid_left
        sec
        sbc #1
        sta cur_col
        lda #$30                ; '0'
        jmp put_char
.has:   sta zt6                 ; count
        lda grid_left
        sec
        sbc zt6
        sta cur_col
        lda zt5
        asl
        asl
        asl
        tax                     ; index into row_clues
.d:     stx zt4
        lda row_clues,x
        tax
        lda hexdig,x
        jsr put_char
        inc cur_col
        ldx zt4
        inx
        dec zt6
        bne .d
        rts

; ------------------------------------------------------------
; draw_col_clues: A = col index (digits stacked vertically)
; ------------------------------------------------------------
!zone draw_colclues
draw_col_clues:
        sta zt5
        lda grid_left
        clc
        adc zt5
        sta cur_col
        ; clear strip rows 1..grid_top-1
        lda #1
        sta cur_row
.c:     lda cur_row
        cmp grid_top
        beq .cleared
        lda #$20
        jsr put_char
        inc cur_row
        jmp .c
.cleared:
        ldx zt5
        lda col_ok,x
        beq .act
        lda #COL_CLUEOK
        bne .setc
.act:   lda #COL_CLUE
.setc:  sta txt_color
        ldx zt5
        lda col_cl_len,x
        bne .has
        lda grid_top
        sec
        sbc #1
        sta cur_row
        lda #$30
        jmp put_char
.has:   sta zt6
        lda grid_top
        sec
        sbc zt6
        sta cur_row
        lda zt5
        asl
        asl
        asl
        tax
.d:     stx zt4
        lda col_clues,x
        tax
        lda hexdig,x
        jsr put_char
        inc cur_row
        ldx zt4
        inx
        dec zt6
        bne .d
        rts

; ------------------------------------------------------------
; HUD value renderers
; ------------------------------------------------------------
!zone hud_draw
draw_level:
        lda #33
        sta cur_col
        lda #1
        sta cur_row
        lda #COL_ACCENT
        sta txt_color
        lda level
        cmp #100
        bcc .ok
        lda #99
.ok:    jmp print_dec2

!zone z_draw_score
draw_score:
        lda #26
        sta cur_col
        lda #4
        sta cur_row
        lda #COL_ACCENT
        sta txt_color
        lda #<score
        sta ptr_src
        lda #0
        sta ptr_src+1
        jmp print_bcd3

!zone z_draw_time
draw_time:
        lda #32
        sta cur_col
        lda #6
        sta cur_row
        lda #COL_HUD
        ldx time_low
        beq .col
        lda #$02                ; red when low
.col:   sta txt_color
        lda time_sec
        sta zt1
        lda time_sec+1
        sta zt2
        jmp print_dec3

!zone z_draw_timebar
draw_timebar:
        lda #26
        sta cur_col
        lda #7
        sta cur_row
        ldx #0
.b:     stx zt4
        cpx bar_len
        bcs .empty
        lda #CH_BAR
        bne .pick
.empty: lda #CH_BAREMPTY
.pick:  pha
        lda time_low
        beq .green
        lda #$02
        bne .setc
.green: lda #$05
.setc:  sta txt_color
        pla
        jsr put_char
        inc cur_col
        ldx zt4
        inx
        cpx #10
        bne .b
        rts

!zone z_draw_scans
draw_scans:
        lda #26
        sta cur_col
        lda #10
        sta cur_row
        ldx #0
.s:     stx zt4
        cpx scan_energy
        bcs .empty
        lda #COL_FILL
        sta txt_color
        lda #CH_BAR
        bne .go
.empty: lda #$0b
        sta txt_color
        lda #CH_BAREMPTY
.go:    jsr put_char
        inc cur_col
        ldx zt4
        inx
        cpx #SCAN_MAX
        bne .s
        rts

!zone z_draw_lines_hud
draw_lines_hud:
        lda #26
        sta cur_col
        lda #13
        sta cur_row
        lda #COL_HUD
        sta txt_color
        lda lines_ok
        jsr print_dec2
        lda #$2f                ; '/'
        jsr put_char
        inc cur_col
        lda lines_total
        jmp print_dec2

; ------------------------------------------------------------
; cursor sprite
; ------------------------------------------------------------
!zone cursor
update_cursor_spr:
        lda grid_left
        clc
        adc cursor_x
        asl
        asl
        asl
        clc
        adc #24
        sta VIC_SPR0X
        lda grid_top
        clc
        adc cursor_y
        asl
        asl
        asl
        clc
        adc #50
        sta VIC_SPR0Y
        rts

cursor_anim:
        lda frame_lo
        lsr
        lsr
        and #7
        tax
        lda curs_colors,x
        sta VIC_SPR0COL
        rts

curs_colors: !byte $01,$0f,$0c,$0b,$0c,$0f,$01,$07

border_anim:
        lda border_flash
        beq .done
        dec border_flash
        bne .on
        lda #0
        sta VIC_BORDER
        rts
.on:    lda #COL_FILL
        sta VIC_BORDER
.done:  rts

; ------------------------------------------------------------
; timer: 50 frames = 1 second
; ------------------------------------------------------------
!zone timer
timer_update:
        dec sec_frames
        beq .sec
        rts
.sec:   lda #50
        sta sec_frames
        lda time_sec
        ora time_sec+1
        bne .dec
        rts
.dec:   lda time_sec
        sec
        sbc #1
        sta time_sec
        lda time_sec+1
        sbc #0
        sta time_sec+1
        ; bar segment crossing?
        lda bar_len
        beq .nobar
        lda time_sec+1
        cmp bar_thresh+1
        bcc .cross
        bne .nobar
        lda time_sec
        cmp bar_thresh
        bcs .nobar
.cross: dec bar_len
        lda bar_thresh
        sec
        sbc bar_seg
        sta bar_thresh
        lda bar_thresh+1
        sbc bar_seg+1
        sta bar_thresh+1
        jsr draw_timebar
.nobar: ; low-time handling
        lda time_sec+1
        bne .num
        lda time_sec
        cmp #11
        bcs .num
        ldx time_low
        bne .tick
        lda #1
        sta time_low
        jsr draw_timebar
.tick:  lda time_sec
        beq .zero
        lda #SFX_TICK
        jsr sfx_play
        jmp .num
.zero:  lda #1
        sta game_result
.num:   jmp draw_time

; ------------------------------------------------------------
; reveal ghost decay
; ------------------------------------------------------------
!zone reveal
reveal_update:
        lda reveal_tim
        beq .done
        dec reveal_tim
        bne .done
        jmp draw_reveal_area    ; timer just expired -> restore
.done:  rts

; ------------------------------------------------------------
; input: keyboard (GETIN) + joystick port 2
; ------------------------------------------------------------
!zone input
input_update:
        jsr GETIN
        beq .joy
        cmp #$91                ; crsr up
        bne +
        jsr mv_up
        jmp .joy
+       cmp #$11                ; crsr down
        bne +
        jsr mv_down
        jmp .joy
+       cmp #$9d                ; crsr left
        bne +
        jsr mv_left
        jmp .joy
+       cmp #$1d                ; crsr right
        bne +
        jsr mv_right
        jmp .joy
+       cmp #$20                ; space = fill
        bne +
        jsr do_fill
        jmp .joy
+       cmp #$58                ; x = mark
        bne +
        jsr do_mark
        jmp .joy
+       cmp #$53                ; s = pulse scan
        bne +
        jsr do_scan
        jmp .joy
+       cmp #$51                ; q = quit run
        bne +
        lda #2
        sta game_result
        jmp .joy
+       cmp #$03                ; run/stop = quit too
        bne +
        lda #2
        sta game_result
        jmp .joy
+       cmp #$40                ; '@' hidden: auto-solve
        bne +
        jsr cheat_solve
        jmp .joy
+       cmp #$2a                ; '*' hidden: drain timer
        bne .joy
        jsr cheat_time
.joy:
        lda CIA1PRA
        and #$1f
        eor #$1f
        sta zt1                 ; active-high pressed bits
        and #$0f
        beq .nodir
        cmp joy_prev
        beq .held
        sta joy_prev
        lda #REPEAT_DELAY
        sta joy_rep
        jsr joy_move
        jmp .fire
.held:  dec joy_rep
        bne .fire
        lda #REPEAT_RATE
        sta joy_rep
        jsr joy_move
        jmp .fire
.nodir: lda #0
        sta joy_prev
.fire:  lda zt1
        and #$10
        beq .released
        ; fire held
        inc fire_cnt
        lda fire_cnt
        cmp #HOLD_FRAMES
        bne .done
        jsr do_mark             ; long press = mark
        rts
.released:
        lda fire_cnt
        beq .done
        cmp #HOLD_FRAMES
        bcs .clr
        jsr do_fill             ; short tap = fill
.clr:   lda #0
        sta fire_cnt
.done:  rts

joy_move:
        lda joy_prev
        and #1
        beq +
        jsr mv_up
+       lda joy_prev
        and #2
        beq +
        jsr mv_down
+       lda joy_prev
        and #4
        beq +
        jsr mv_left
+       lda joy_prev
        and #8
        beq +
        jsr mv_right
+       rts

; ------------------------------------------------------------
; cursor movement
; ------------------------------------------------------------
!zone moves
mv_up:
        lda cursor_y
        beq .no
        dec cursor_y
        jmp moved
.no:    rts
!zone z_mv_down
mv_down:
        lda cursor_y
        clc
        adc #1
        cmp gsize
        bcs .no
        sta cursor_y
        jmp moved
.no:    rts
!zone z_mv_left
mv_left:
        lda cursor_x
        beq .no
        dec cursor_x
        jmp moved
.no:    rts
!zone z_mv_right
mv_right:
        lda cursor_x
        clc
        adc #1
        cmp gsize
        bcs .no
        sta cursor_x
        jmp moved
.no:    rts
!zone z_moved
moved:
        jsr update_cursor_spr
        lda #SFX_MOVE
        jmp sfx_play

; ------------------------------------------------------------
; cell actions
; ------------------------------------------------------------
!zone actions
do_fill:
        ldx cursor_y
        lda yoff15,x
        clc
        adc cursor_x
        tay
        lda play_grid,y
        cmp #1
        beq .unfill
        lda #1
        sta play_grid,y
        lda #SFX_FILL
        bne .go
.unfill:
        lda #0
        sta play_grid,y
        lda #SFX_CLEAR
.go:    jsr sfx_play
        jmp cell_changed

!zone z_do_mark
do_mark:
        ldx cursor_y
        lda yoff15,x
        clc
        adc cursor_x
        tay
        lda play_grid,y
        cmp #2
        beq .unmark
        lda #2
        sta play_grid,y
        jmp .go
.unmark:
        lda #0
        sta play_grid,y
.go:    lda #SFX_MARK
        jsr sfx_play
        jmp cell_changed

!zone z_cell_changed
cell_changed:
        lda cursor_x
        sta gx
        lda cursor_y
        sta gy
        jsr draw_cell
        lda cursor_y
        jsr check_row
        lda cursor_x
        jsr check_col
        lda lines_ok
        cmp lines_total
        bne .done
        lda #1
        sta level_done
.done:  rts

!zone z_do_scan
do_scan:
        lda scan_energy
        bne .ok
        lda #SFX_ERR
        jmp sfx_play
.ok:    dec scan_energy
        jsr draw_scans
        lda cursor_x
        sta reveal_x
        lda cursor_y
        sta reveal_y
        lda #REVEAL_TIME
        sta reveal_tim
        lda #SFX_SCAN
        jsr sfx_play
        jmp draw_reveal_area

; ------------------------------------------------------------
; hidden debug helpers
; ------------------------------------------------------------
!zone cheats
cheat_solve:
        ldx #0
.cp:    lda target_grid,x
        sta play_grid,x
        inx
        cpx #225
        bne .cp
        jsr check_all_lines     ; loud: chimes, +25/line, recharge
        jsr draw_all
        lda lines_ok
        cmp lines_total
        bne .done
        lda #1
        sta level_done
.done:  rts

cheat_time:
        lda #6
        sta time_sec
        lda #0
        sta time_sec+1
        jmp draw_time

; ------------------------------------------------------------
; level_win: celebration + bonus + tally screen
; ------------------------------------------------------------
!zone level_win
level_win:
        lda #0
        sta VIC_BORDER
        sta border_flash
        lda #SFX_WIN
        jsr sfx_play
        ; flash the solved pattern (counter in zp: recolor_grid
        ; clobbers X)
        ldx #70
.flash: stx zt6
        jsr wait_frame
        jsr sfx_update
        lda zt6
        lsr
        lsr
        and #3
        tay
        lda flash_cols,y
        jsr recolor_grid
        ldx zt6
        dex
        bne .flash
        ; ---- bonuses ----
        ; time bonus = seconds left
        lda time_sec
        sta zt1
        lda time_sec+1
        sta zt2
        jsr bin16_to_bcd
        jsr add_score_bcd3
        ; scan bonus = energy * 50
        ldx scan_energy
        beq .nosb
.sb:    txa
        pha
        lda #$50
        ldx #$00
        jsr add_score
        pla
        tax
        dex
        bne .sb
.nosb:
        ; size bonus = gsize * 10
        ldx gsize
        lda sizebonus_lo-5,x
        pha
        lda sizebonus_hi-5,x
        tax
        pla
        jsr add_score
        ; ---- tally screen ----
        jsr clear_screen
        lda #COL_FILL
        sta txt_color
        lda #13
        sta cur_col
        lda #6
        sta cur_row
        lda #<txt_decoded
        sta ptr_src
        lda #>txt_decoded
        sta ptr_src+1
        jsr print_str
        lda #COL_HUD
        sta txt_color
        lda #11
        sta cur_col
        lda #10
        sta cur_row
        lda #<txt_timebonus
        sta ptr_src
        lda #>txt_timebonus
        sta ptr_src+1
        jsr print_str
        lda #23
        sta cur_col
        lda time_sec
        sta zt1
        lda time_sec+1
        sta zt2
        jsr print_dec3
        lda #11
        sta cur_col
        lda #12
        sta cur_row
        lda #<txt_scanbonus
        sta ptr_src
        lda #>txt_scanbonus
        sta ptr_src+1
        jsr print_str
        lda #23
        sta cur_col
        ldx scan_energy
        lda scanbonus_tab,x
        sta zt1
        lda #0
        sta zt2
        jsr print_dec3
        lda #COL_ACCENT
        sta txt_color
        lda #11
        sta cur_col
        lda #15
        sta cur_row
        lda #<txt_score
        sta ptr_src
        lda #>txt_score
        sta ptr_src+1
        jsr print_str
        lda #23
        sta cur_col
        lda #<score
        sta ptr_src
        lda #0
        sta ptr_src+1
        jsr print_bcd3
        lda #10
        sta cur_col
        lda #20
        sta cur_row
        lda #$0b
        sta txt_color
        lda #<txt_continue
        sta ptr_src
        lda #>txt_continue
        sta ptr_src+1
        jsr print_str
        ; wait for fire/space or ~5s
        lda #0
        sta fire_prev
        ldx #250
.wait:  txa
        pha
        jsr wait_frame
        jsr sfx_update
        jsr GETIN
        cmp #$20
        beq .go
        cmp #$0d
        beq .go
        lda CIA1PRA
        and #$10
        beq .go
        pla
        tax
        dex
        bne .wait
        rts
.go:    pla
        rts

flash_cols: !byte $01,$03,$0e,$06

; recolor all grid cells with colour in A
recolor_grid:
        sta zt3
        lda #0
        sta zt5                 ; row
.r:     lda grid_top
        clc
        adc zt5
        tax
        lda srow_lo,x
        clc
        adc grid_left
        sta ptr_dst
        lda srow_hi,x
        adc #0
        clc
        adc #$d4
        sta ptr_dst+1
        ldy #0
        lda zt3
.c:     sta (ptr_dst),y
        iny
        cpy gsize
        bne .c
        inc zt5
        lda zt5
        cmp gsize
        bne .r
        rts

scanbonus_tab: !byte 0,50,100,150,200,250

; ------------------------------------------------------------
; game over screen
; ------------------------------------------------------------
!zone game_over
game_over_screen:
        jsr clear_screen
        lda #SFX_LOSE
        jsr sfx_play
        lda #$02
        sta txt_color
        lda #14
        sta cur_col
        lda #6
        sta cur_row
        lda game_result
        cmp #2
        beq .quit
        lda #<txt_signallost
        sta ptr_src
        lda #>txt_signallost
        sta ptr_src+1
        jmp .pr
.quit:  lda #<txt_aborted
        sta ptr_src
        lda #>txt_aborted
        sta ptr_src+1
.pr:    jsr print_str
        lda #COL_HUD
        sta txt_color
        lda #11
        sta cur_col
        lda #10
        sta cur_row
        lda #<txt_finalscore
        sta ptr_src
        lda #>txt_finalscore
        sta ptr_src+1
        jsr print_str
        lda #24
        sta cur_col
        lda #COL_ACCENT
        sta txt_color
        lda #<score
        sta ptr_src
        lda #0
        sta ptr_src+1
        jsr print_bcd3
        lda #COL_HUD
        sta txt_color
        lda #11
        sta cur_col
        lda #12
        sta cur_row
        lda #<txt_levelreached
        sta ptr_src
        lda #>txt_levelreached
        sta ptr_src+1
        jsr print_str
        lda #26
        sta cur_col
        lda level
        cmp #100
        bcc .lv
        lda #99
.lv:    jsr print_dec2
        ; red border pulse while the lose sweep plays
        ldx #150
.wait:  txa
        pha
        jsr wait_frame
        jsr sfx_update
        pla
        tax
        txa
        and #8
        beq .b0
        lda #$02
        bne .bs
.b0:    lda #$00
.bs:    sta VIC_BORDER
        dex
        bne .wait
        lda #0
        sta VIC_BORDER
        rts
