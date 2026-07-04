; ============================================================
; data.asm — text, level tables, glyphs, sprite, defaults
; ============================================================

; ------------------------------------------------------------
; level tables (50 levels; clamped afterwards = endless)
; ------------------------------------------------------------
size_tab:
!byte 5,5,5,5,5, 6,6,6,6,6, 7,7,7,7,7, 8,8,8,8,8
!byte 9,9,9,9, 10,10,10,10, 11,11,11,11, 12,12,12,12
!byte 13,13,13,13, 14,14,14,14,14, 15,15,15,15,15

; fill probability (x/256): 60% down to ~48% (harder)
dens_tab:
!for i, 0, 49 { !byte 153 - (i*31)/49 }

; size bonus = gsize*10 as BCD (indexed with gsize, offset -5)
sizebonus_lo: !byte $50,$60,$70,$80,$90,$00,$10,$20,$30,$40,$50
sizebonus_hi: !byte $00,$00,$00,$00,$00,$01,$01,$01,$01,$01,$01

mul3: !byte 0,3,6,9,12,15,18,21

; ------------------------------------------------------------
; custom cell glyphs (7 chars from CH_EMPTY)
; ------------------------------------------------------------
cellglyphs:
; CH_EMPTY: faint centre dot
!byte %00000000,%00000000,%00000000,%00011000
!byte %00011000,%00000000,%00000000,%00000000
; CH_FILL: solid with cell separation
!byte %11111110,%11111110,%11111110,%11111110
!byte %11111110,%11111110,%11111110,%00000000
; CH_MARK: bold X
!byte %00000000,%11000110,%01101100,%00111000
!byte %00111000,%01101100,%11000110,%00000000
; CH_GFILL: ghost hollow square (scan: filled)
!byte %00000000,%01111100,%01000100,%01000100
!byte %01000100,%01111100,%00000000,%00000000
; CH_GEMPTY: ghost diamond (scan: empty)
!byte %00000000,%00010000,%00101000,%01000100
!byte %00101000,%00010000,%00000000,%00000000
; CH_BAR: gauge segment
!byte %00000000,%11111100,%11111100,%11111100
!byte %11111100,%11111100,%00000000,%00000000
; CH_BAREMPTY: gauge outline
!byte %00000000,%11111100,%10000100,%10000100
!byte %10000100,%11111100,%00000000,%00000000

; nibble bit-doubling table for the 2x logo
nibdouble:
!byte $00,$03,$0c,$0f,$30,$33,$3c,$3f
!byte $c0,$c3,$cc,$cf,$f0,$f3,$fc,$ff

logo_text: !scr "neonogram"

; ------------------------------------------------------------
; sprite: 8x8 cursor box in the top-left corner
; ------------------------------------------------------------
sprite_cursor:
!byte $ff,0,0
!byte $81,0,0
!byte $81,0,0
!byte $81,0,0
!byte $81,0,0
!byte $81,0,0
!byte $81,0,0
!byte $ff,0,0
!fill 39, 0

; ------------------------------------------------------------
; HUD labels: rows + string pointers (10 entries)
; ------------------------------------------------------------
hud_rows: !byte 1,3,6,9,12,16,17,18,19,20
hud_lo:
!byte <hl_level,<hl_score,<hl_time,<hl_scan,<hl_lines
!byte <hl_ctl0,<hl_ctl1,<hl_ctl2,<hl_ctl3,<hl_ctl4
hud_hi:
!byte >hl_level,>hl_score,>hl_time,>hl_scan,>hl_lines
!byte >hl_ctl0,>hl_ctl1,>hl_ctl2,>hl_ctl3,>hl_ctl4

hl_level: !scr "level"
          !byte $ff
hl_score: !scr "score"
          !byte $ff
hl_time:  !scr "time"
          !byte $ff
hl_scan:  !scr "scan"
          !byte $ff
hl_lines: !scr "lines"
          !byte $ff
hl_ctl0:  !scr "-controls-"
          !byte $ff
hl_ctl1:  !scr "fire/spc fill"
          !byte $ff
hl_ctl2:  !scr "hold/x  mark"
          !byte $ff
hl_ctl3:  !scr "s  pulse scan"
          !byte $ff
hl_ctl4:  !scr "q  abort"
          !byte $ff

; ------------------------------------------------------------
; strings (screen codes, $ff terminated)
; ------------------------------------------------------------
txt_header:       !scr "*** neonogram ***"
                  !byte $ff
txt_help:         !scr "space fill  x mark  s scan  q quit"
                  !byte $ff
txt_level:        !scr "level "
                  !byte $ff
txt_grid:         !scr "grid "
                  !byte $ff
txt_decode:       !scr "decode the pattern"
                  !byte $ff
txt_decoded:      !scr "grid decoded !"
                  !byte $ff
txt_timebonus:    !scr "time bonus"
                  !byte $ff
txt_scanbonus:    !scr "scan bonus"
                  !byte $ff
txt_score:        !scr "total score"
                  !byte $ff
txt_continue:     !scr "press fire or space"
                  !byte $ff
txt_signallost:   !scr "** signal lost **"
                  !byte $ff
txt_aborted:      !scr "** link aborted **"
                  !byte $ff
txt_finalscore:   !scr "final score:"
                  !byte $ff
txt_levelreached: !scr "level reached:"
                  !byte $ff
txt_subtitle:     !scr "cyber puzzle matrix"
                  !byte $ff
txt_topcode:      !scr "top codebreakers"
                  !byte $ff
txt_credit:       !scr "2026 - vattenmelon"
                  !byte $ff
txt_ctl1:         !scr "fire tap fill . hold mark"
                  !byte $ff
txt_ctl2:         !scr "s pulse scan . clues in hex"
                  !byte $ff
txt_press:        !scr "press fire to jack in"
                  !byte $ff
txt_newhs:        !scr "new high score !"
                  !byte $ff
txt_handle:       !scr "handle:"
                  !byte $ff

; ------------------------------------------------------------
; high score persistence
; ------------------------------------------------------------
hsl_name: !text "HISCORES"
hss_name: !text "@0:HISCORES"

hs_default_data:
!byte $4e,$36                   ; magic "N6"
!scr "neoacehexbitramsidcpuc64"
!byte $00,$20,$00               ; 2000
!byte $50,$17,$00               ; 1750
!byte $00,$15,$00               ; 1500
!byte $50,$12,$00               ; 1250
!byte $00,$10,$00               ; 1000
!byte $50,$07,$00               ;  750
!byte $00,$05,$00               ;  500
!byte $50,$02,$00               ;  250

; entry character wheel: a-z 0-9 space
entry_list:
!scr "abcdefghijklmnopqrstuvwxyz0123456789 "
