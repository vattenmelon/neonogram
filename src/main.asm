; ============================================================
; NEONOGRAM — a futuristic nonogram puzzle for the Commodore 64
; ------------------------------------------------------------
; Assembler: ACME 0.97+
; Build:     make        (produces build/neonogram.d64)
; Run:       make run
;
; Features:
;   - 50 difficulty-ramped levels (5x5 .. 15x15), endless after 50
;   - procedurally generated, non-deterministic puzzles
;   - PULSE SCAN: rechargeable 3x3 truth scanner (unique feature)
;   - SID sound effects (no music)
;   - big-letter title screen with colour shimmer
;   - disk-savable high score table
; ============================================================

!to "build/neonogram.prg", cbm
!sl "build/labels.txt"

; ------------------------------------------------------------
; KERNAL / hardware
; ------------------------------------------------------------
GETIN    = $ffe4
SETLFS   = $ffba
SETNAM   = $ffbd
LOAD     = $ffd5
SAVE     = $ffd8
SETMSG   = $ff90

SCREEN   = $0400
COLRAM   = $d800
CHARSET  = $3800            ; RAM charset (VIC bank 0)
SPRDATA  = $0340            ; sprite 0 data (cassette buffer)
SPRPTR   = $07f8

VIC_SPR0X   = $d000
VIC_SPR0Y   = $d001
VIC_SPRENA  = $d015
VIC_RASTER  = $d012
VIC_MEMPTR  = $d018
VIC_BORDER  = $d020
VIC_BGCOL   = $d021
VIC_SPR0COL = $d027

SID      = $d400
CIA1PRA  = $dc00
CIA1PRB  = $dc01
CIA1TAL  = $dc04
CIA1TAH  = $dc05

; ------------------------------------------------------------
; custom screen codes (patched into RAM charset)
; ------------------------------------------------------------
CH_EMPTY    = $64           ; unfilled cell (centre dot)
CH_FILL     = $65           ; filled cell
CH_MARK     = $66           ; X marker
CH_GFILL    = $67           ; scan ghost: filled
CH_GEMPTY   = $68           ; scan ghost: empty
CH_BAR      = $69           ; gauge segment full
CH_BAREMPTY = $6a           ; gauge segment empty
CH_HLINE    = $40           ; ROM horizontal line
CH_VLINE    = $42           ; ROM vertical line
CH_LOGO     = $80           ; 36 chars: 9 letters x 4 (2x2 blowup)

; colours
COL_EMPTY   = $0b           ; dark grey
COL_FILL    = $03           ; cyan
COL_MARK    = $08           ; orange
COL_GFILL   = $05           ; green
COL_GEMPTY  = $02           ; red
COL_CLUE    = $0e           ; light blue
COL_CLUEOK  = $0b           ; dark grey (solved line)
COL_HUD     = $0f           ; light grey
COL_ACCENT  = $07           ; yellow

; game tuning
SCAN_START  = 3
SCAN_MAX    = 5
REVEAL_TIME = 130           ; frames the scan ghost stays visible
REPEAT_DELAY= 14
REPEAT_RATE = 4
HOLD_FRAMES = 13            ; joystick fire held >= this => mark, else fill
MAXLEVEL    = 50            ; tables cover 50 levels; endless afterwards

; ------------------------------------------------------------
; zeropage
; ------------------------------------------------------------
zt1        = $02
zt2        = $03
zt3        = $04
zt4        = $05
cur_col    = $06
cur_row    = $07
txt_color  = $08
ptr_src    = $0a            ; /$0b
ptr_dst    = $0c            ; /$0d
rng        = $0e            ; /$0f
cursor_x   = $10
cursor_y   = $11
gsize      = $12
level      = $13
grid_left  = $14
grid_top   = $15
frame_lo   = $16
scan_energy= $17
reveal_tim = $18
reveal_x   = $19
reveal_y   = $1a
joy_prev   = $1b
joy_rep    = $1c
fire_cnt   = $1d
fire_prev  = $1e
level_done = $1f
sec_frames = $20
time_sec   = $21            ; /$22 (16 bit)
score      = $23            ; /$24/$25 (BCD, little endian)
lines_ok   = $26
lines_total= $27
bar_thresh = $28            ; /$29 next bar decrement threshold
bar_len    = $2a
bar_seg    = $2b            ; /$2c seconds per bar segment
cl_stride  = $2d
cl_count   = $2e
cl_idx     = $2f
tmp_len    = $30
tmp_clues  = $31            ; ..$38 (8 bytes)
game_result= $39            ; 0 solved, 1 timeout, 2 quit
blink      = $3a
disk_ok    = $3b
entry_pos  = $3c
entry_chr  = $3d
hs_rank    = $3e
density    = $3f
gx         = $40
gy         = $41
sfx1_ptr   = $42            ; /$43
sfx2_ptr   = $44            ; /$45
sfx3_ptr   = $46            ; /$47
sfx1_on    = $48
sfx2_on    = $49
sfx3_on    = $4a
time_low   = $4b
quiet      = $4c            ; 1 = suppress sfx during line checks
run_len    = $4d
zt5        = $4e
zt6        = $4f
lg_col     = $50            ; draw_logo: start column
lg_row     = $51            ; draw_logo: start row
kern_ptr   = $fb            ; /$fc (safe for KERNAL save)

; ------------------------------------------------------------
; BSS (uninitialised, in RAM at $c000; never part of the PRG)
; ------------------------------------------------------------
target_grid = $c000                 ; 15*15, row-major, stride 15
play_grid   = target_grid+225       ; 0 empty, 1 filled, 2 marked
row_cl_len  = play_grid+225         ; 15
col_cl_len  = row_cl_len+15         ; 15
row_clues   = col_cl_len+15         ; 15*8
col_clues   = row_clues+120         ; 15*8
row_ok      = col_clues+120         ; 15
col_ok      = row_ok+15             ; 15
bcd_out     = col_ok+15             ; 3 bytes (bin16->bcd)
hs_data     = $cf00                 ; 2 magic + 8*3 names + 8*3 scores
hs_names    = hs_data+2
hs_scores   = hs_names+24
hs_end      = hs_scores+24

; ============================================================
; BASIC stub: 10 SYS 2061
; ============================================================
* = $0801
!byte $0b,$08,$0a,$00,$9e
!text "2061"
!byte $00,$00,$00

; ============================================================
; entry
; ============================================================
!zone entry
start:
        jsr init_machine
        jsr hs_load
mainloop:
        jsr title_screen        ; waits for fire, seeds rng
        jsr play_game           ; returns when game over
        jsr game_over_screen
        jsr hs_check            ; entry + save if score qualifies
        jmp mainloop

; ------------------------------------------------------------
; one-time hardware init
; ------------------------------------------------------------
!zone init
init_machine:
        lda #0
        jsr SETMSG              ; no KERNAL load/save messages
        ; trap NMI (RESTORE key) with an RTI
        lda #<nmi_rti
        sta $0318
        lda #>nmi_rti
        sta $0319
        jsr make_charset        ; ROM copy + custom glyphs + logo
        ; VIC setup: screen $0400, charset $3800
        lda #$1e
        sta VIC_MEMPTR
        lda #0
        sta VIC_BORDER
        sta VIC_BGCOL
        sta VIC_SPRENA
        ; sprite 0: cursor box
        ldx #62
.scopy: lda sprite_cursor,x
        sta SPRDATA,x
        dex
        bpl .scopy
        lda #SPRDATA/64
        sta SPRPTR
        ; SID init
        ldx #$18
        lda #0
.sclr:  sta SID,x
        dex
        bpl .sclr
        lda #$0f
        sta SID+$18             ; volume
        ; fixed pulse widths for all voices
        lda #$04
        sta SID+$03
        sta SID+$0a
        sta SID+$11
        lda #0
        sta sfx1_on
        sta sfx2_on
        sta sfx3_on
        ; nonzero rng seed until title mixes in entropy
        lda #$c7
        sta rng
        lda #$1d
        sta rng+1
        rts

nmi_rti:
        rti

; ============================================================
; modules
; ============================================================
!src "src/util.asm"
!src "src/charset.asm"
!src "src/sound.asm"
!src "src/puzzle.asm"
!src "src/title.asm"
!src "src/game.asm"
!src "src/hiscore.asm"
!src "src/data.asm"

!if * > $3700 {
    !error "program too large, collides with charset at $3800"
}
