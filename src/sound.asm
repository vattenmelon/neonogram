; ============================================================
; sound.asm — SID sound effect engine (no music)
; ------------------------------------------------------------
; Each effect is a stream:
;   byte 0: AD          byte 1: SR
;   then pairs (ctrl, freq_hi) — one pair per frame
;   terminator: single $00 in the ctrl slot (voice keeps its
;   last ctrl value so the release phase rings out)
; Effects are bound to fixed voices (see sfx_voice).
; ============================================================

; effect ids
SFX_MOVE  = 0
SFX_FILL  = 1
SFX_CLEAR = 2
SFX_MARK  = 3
SFX_ERR   = 4
SFX_CHIME = 5
SFX_SCAN  = 6
SFX_WIN   = 7
SFX_LOSE  = 8
SFX_TICK  = 9
SFX_INTRO = 10

!zone sfx_play
; A = effect id
sfx_play:
        tax
        lda sfx_voice,x         ; 0 / 7 / 14
        tay                     ; Y = SID register offset
        lda sfx_lo,x
        sta ptr_src
        lda sfx_hi,x
        sta ptr_src+1
        ; write AD/SR
        sty zt1
        ldy #0
        lda (ptr_src),y
        ldy zt1
        sta SID+5,y
        ldy #1
        lda (ptr_src),y
        ldy zt1
        sta SID+6,y
        lda #0
        sta SID,y               ; freq lo = 0 (coarse fx)
        ; gate off first so the new envelope retriggers
        sta SID+4,y
        ; advance stream ptr past header
        lda ptr_src
        clc
        adc #2
        sta ptr_src
        bcc .nc
        inc ptr_src+1
.nc:
        ; store into the voice slot
        lda sfx_slot,x
        tax
        lda ptr_src
        sta sfx1_ptr,x
        lda ptr_src+1
        sta sfx1_ptr+1,x
        txa
        lsr                     ; slot*2 -> slot index 0/1/2
        tax
        lda #1
        sta sfx1_on,x
        rts

; ------------------------------------------------------------
; sfx_update — call once per frame
; ------------------------------------------------------------
!zone sfx_update
sfx_update:
        ldx #0                  ; voice index 0..2
.voice: lda sfx1_on,x
        beq .next
        ; ptr for this voice
        txa
        asl
        tay
        lda sfx1_ptr,y
        sta ptr_src
        lda sfx1_ptr+1,y
        sta ptr_src+1
        ldy #0
        lda (ptr_src),y
        bne .step
        lda #0
        sta sfx1_on,x           ; stream done, leave last ctrl
        jmp .next
.step:  sta zt1                 ; ctrl
        iny
        lda (ptr_src),y         ; freq hi
        sta zt2
        ; SID offset = voice*7
        lda sfxoff,x
        tay
        lda zt2
        sta SID+1,y             ; freq hi
        lda zt1
        sta SID+4,y             ; ctrl
        ; ptr += 2
        txa
        asl
        tay
        lda sfx1_ptr,y
        clc
        adc #2
        sta sfx1_ptr,y
        bcc .next
        lda sfx1_ptr+1,y
        adc #0
        sta sfx1_ptr+1,y
.next:  inx
        cpx #3
        bne .voice
        rts

sfxoff: !byte 0,7,14

; ------------------------------------------------------------
; effect data
; ------------------------------------------------------------
; voice per effect (SID reg offset) and ptr slot (offset into
; sfx1_ptr zeropage block: 0, 2, 4)
sfx_voice: !byte 0,0,0,0,14,7,14,7,14,0,7
sfx_slot:  !byte 0,0,0,0,4, 2, 4, 2, 4, 0,2

sfx_lo:
!byte <sd_move,<sd_fill,<sd_clear,<sd_mark,<sd_err,<sd_chime
!byte <sd_scan,<sd_win,<sd_lose,<sd_tick,<sd_intro
sfx_hi:
!byte >sd_move,>sd_fill,>sd_clear,>sd_mark,>sd_err,>sd_chime
!byte >sd_scan,>sd_win,>sd_lose,>sd_tick,>sd_intro

sd_move:                        ; short cursor blip (pulse)
!byte $00,$92
!byte $41,$3a, $41,$3e, $40,$3e
!byte 0

sd_fill:                        ; low thump
!byte $00,$b8
!byte $41,$16, $41,$12, $41,$0e, $40,$0e
!byte 0

sd_clear:                       ; un-fill, reversed thump
!byte $00,$b8
!byte $41,$0c, $41,$10, $41,$14, $40,$14
!byte 0

sd_mark:                        ; tiny tick
!byte $00,$90
!byte $41,$60, $40,$60
!byte 0

sd_err:                         ; noise buzz (no energy etc)
!byte $00,$a8
!byte $81,$1c, $81,$16, $81,$12, $80,$12
!byte 0

sd_chime:                       ; line complete: two-note ding
!byte $09,$59
!byte $11,$43, $11,$43, $11,$43, $11,$59, $11,$59
!byte $11,$59, $11,$59, $10,$59
!byte 0

sd_scan:                        ; rising saw sweep
!byte $00,$c9
!byte $21,$10, $21,$16, $21,$1e, $21,$28, $21,$34
!byte $21,$42, $21,$52, $21,$64, $20,$64
!byte 0

sd_win:                         ; short fanfare arpeggio C-E-G-C
!byte $08,$a9
!byte $11,$22, $11,$22, $11,$22, $11,$22, $11,$22
!byte $11,$2b, $11,$2b, $11,$2b, $11,$2b, $11,$2b
!byte $11,$33, $11,$33, $11,$33, $11,$33, $11,$33
!byte $11,$44, $11,$44, $11,$44, $11,$44, $11,$44
!byte $11,$44, $11,$44, $11,$44, $11,$44, $10,$44
!byte 0

sd_lose:                        ; falling saw — connection lost
!byte $00,$b9
!byte $21,$40, $21,$40, $21,$3a, $21,$3a, $21,$34, $21,$34
!byte $21,$2e, $21,$2e, $21,$28, $21,$28, $21,$22, $21,$22
!byte $21,$1c, $21,$1c, $21,$16, $21,$16, $21,$10, $21,$10
!byte $21,$0c, $21,$0c, $21,$08, $21,$08, $20,$08
!byte 0

sd_tick:                        ; time-low warning tick
!byte $00,$90
!byte $41,$76, $40,$76
!byte 0

sd_intro:                       ; level intro blip pair
!byte $05,$88
!byte $11,$30, $11,$30, $11,$30, $11,$40, $11,$40
!byte $11,$40, $10,$40
!byte 0
