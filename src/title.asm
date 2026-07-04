; ============================================================
; title.asm — futuristic title screen + attract loop
; ============================================================

!zone title
title_screen:
        lda #0
        sta VIC_SPRENA
        sta VIC_BORDER
        sta VIC_BGCOL
        jsr clear_screen
        ; ---- big 2x logo (chars generated at init) ----
        lda #COL_FILL
        sta txt_color
        lda #11
        sta lg_col
        lda #2
        sta lg_row
        jsr draw_logo
        ; ---- subtitle & deco ----
        lda #10
        sta cur_col
        lda #5
        sta cur_row
        lda #$0b
        sta txt_color
        lda #<txt_subtitle
        sta ptr_src
        lda #>txt_subtitle
        sta ptr_src+1
        jsr print_str
        ; deco lines row 7
        lda #3
        sta cur_col
        lda #7
        sta cur_row
.deco:  lda #$06
        sta txt_color
        lda #CH_HLINE
        jsr put_char
        inc cur_col
        lda cur_col
        cmp #37
        bne .deco
        ; ---- high score table ----
        lda #12
        sta cur_col
        lda #8
        sta cur_row
        lda #COL_ACCENT
        sta txt_color
        lda #<txt_topcode
        sta ptr_src
        lda #>txt_topcode
        sta ptr_src+1
        jsr print_str
        jsr hs_draw_table
        ; ---- credit ----
        lda #11
        sta cur_col
        lda #18
        sta cur_row
        lda #$0b
        sta txt_color
        lda #<txt_credit
        sta ptr_src
        lda #>txt_credit
        sta ptr_src+1
        jsr print_str
        ; ---- controls ----
        lda #7
        sta cur_col
        lda #19
        sta cur_row
        lda #COL_HUD
        sta txt_color
        lda #<txt_ctl1
        sta ptr_src
        lda #>txt_ctl1
        sta ptr_src+1
        jsr print_str
        lda #6
        sta cur_col
        lda #20
        sta cur_row
        lda #<txt_ctl2
        sta ptr_src
        lda #>txt_ctl2
        sta ptr_src+1
        jsr print_str
        lda #9
        sta cur_col
        lda #22
        sta cur_row
        lda #$01
        sta txt_color
        lda #<txt_press
        sta ptr_src
        lda #>txt_press
        sta ptr_src+1
        jsr print_str
        ; wait for fire to be released first (debounce)
.rel:   lda CIA1PRA
        and #$10
        beq .rel
        ; ---- attract loop ----
.loop:  jsr wait_frame
        inc frame_lo
        jsr sfx_update
        jsr rand                ; churn entropy while idling
        jsr title_shimmer
        ; blink prompt
        lda frame_lo
        and #$20
        bne .white
        lda #$0b
        bne .setb
.white: lda #$01
.setb:  ldx #20
.bl:    sta COLRAM+22*40+9,x
        dex
        bpl .bl
        ; start?
        jsr GETIN
        cmp #$20
        beq .start
        cmp #$0d
        beq .start
        lda CIA1PRA
        and #$10
        beq .start
        jmp .loop
.start: ; fold hardware timers into the rng — real entropy
        lda CIA1TAL
        eor rng
        sta rng
        lda CIA1TAH
        eor frame_lo
        eor rng+1
        sta rng+1
        lda rng
        ora rng+1
        bne .ok
        lda #$5a
        sta rng
.ok:    lda #SFX_MOVE
        jsr sfx_play
        rts

; ------------------------------------------------------------
; draw_logo: 18x2 char big logo at (lg_col, lg_row) in
; txt_color. Chars were generated at init by make_logo.
; ------------------------------------------------------------
!zone draw_logo
draw_logo:
        ldx #0
.lg:    stx zt2
        txa
        asl
        clc
        adc lg_col
        sta cur_col
        txa
        asl
        asl
        clc
        adc #CH_LOGO
        sta zt1                 ; top-left char code
        lda lg_row
        sta cur_row
        lda zt1
        jsr put_char
        inc cur_col
        lda zt1
        clc
        adc #1
        jsr put_char
        dec cur_col
        inc cur_row
        lda zt1
        clc
        adc #2
        jsr put_char
        inc cur_col
        lda zt1
        clc
        adc #3
        jsr put_char
        ldx zt2
        inx
        cpx #9
        bne .lg
        rts

; ------------------------------------------------------------
; logo colour shimmer (rows 2-3, cols 11..28)
; ------------------------------------------------------------
!zone shimmer
title_shimmer:
        lda frame_lo
        lsr
        lsr
        sta zt1
        ldx #0
.s:     txa
        clc
        adc zt1
        and #7
        tay
        lda cyc_tab,y
        sta COLRAM+2*40+11,x
        sta COLRAM+3*40+11,x
        inx
        cpx #18
        bne .s
        rts

cyc_tab: !byte $06,$06,$0e,$0e,$03,$01,$03,$0e

; ------------------------------------------------------------
; in-game logo shimmer (rows 0-1, cols 3..20)
; ------------------------------------------------------------
!zone gshimmer
game_shimmer:
        lda frame_lo
        lsr
        lsr
        sta zt1
        ldx #0
.s:     txa
        clc
        adc zt1
        and #7
        tay
        lda cyc_tab,y
        sta COLRAM+3,x
        sta COLRAM+40+3,x
        inx
        cpx #18
        bne .s
        rts
