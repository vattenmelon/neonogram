; ============================================================
; util.asm — screen output, rng, bcd helpers, frame sync
; ============================================================

; ------------------------------------------------------------
; wait for start of vertical blank (frame sync)
; ------------------------------------------------------------
!zone wait_frame
wait_frame:
.a:     lda VIC_RASTER
        cmp #$fa
        beq .a
.b:     lda VIC_RASTER
        cmp #$fa
        bne .b
        rts

; ------------------------------------------------------------
; clear screen (spaces) and colour ram (black)
; ------------------------------------------------------------
!zone clear_screen
clear_screen:
        ldx #0
        lda #$20
.l:     sta SCREEN,x
        sta SCREEN+$100,x
        sta SCREEN+$200,x
        sta SCREEN+$2e8,x
        inx
        bne .l
        lda #0
        ldx #0
.c:     sta COLRAM,x
        sta COLRAM+$100,x
        sta COLRAM+$200,x
        sta COLRAM+$2e8,x
        inx
        bne .c
        rts

; ------------------------------------------------------------
; calc_ptr: ptr_dst = SCREEN + cur_row*40 + cur_col
; ------------------------------------------------------------
!zone calc_ptr
calc_ptr:
        ldx cur_row
        lda srow_lo,x
        clc
        adc cur_col
        sta ptr_dst
        lda srow_hi,x
        adc #0
        sta ptr_dst+1
        rts

; ------------------------------------------------------------
; print_str: string at (ptr_src), $ff-terminated screen codes,
; at cur_col/cur_row in txt_color
; ------------------------------------------------------------
!zone print_str
print_str:
        jsr calc_ptr
        ldy #0
.l:     lda (ptr_src),y
        cmp #$ff
        beq .done
        sta (ptr_dst),y
        pha
        lda ptr_dst+1
        clc
        adc #$d4                ; screen -> colour ram
        sta ptr_dst+1
        lda txt_color
        sta (ptr_dst),y
        lda ptr_dst+1
        sec
        sbc #$d4
        sta ptr_dst+1
        pla
        iny
        bne .l
.done:  rts

; ------------------------------------------------------------
; put_char: A = screen code at cur_col/cur_row in txt_color
; ------------------------------------------------------------
!zone put_char
put_char:
        pha
        jsr calc_ptr
        ldy #0
        pla
        sta (ptr_dst),y
        lda ptr_dst+1
        clc
        adc #$d4
        sta ptr_dst+1
        lda txt_color
        sta (ptr_dst),y
        rts

; ------------------------------------------------------------
; rng: 16-bit xorshift (7,9,8). returns A = low byte
; ------------------------------------------------------------
!zone rand
rand:
        lda rng+1
        lsr
        lda rng
        ror
        eor rng+1
        sta rng+1
        ror
        eor rng
        sta rng
        eor rng+1
        sta rng+1
        lda rng
        rts

; ------------------------------------------------------------
; rand_mod: A = n (1..255) -> returns A = rand() % n
; ------------------------------------------------------------
!zone rand_mod
rand_mod:
        sta zt1
        jsr rand
.m:     cmp zt1
        bcc .done
        sec
        sbc zt1
        jmp .m
.done:  rts

; ------------------------------------------------------------
; bin16_to_bcd: time-style 16-bit value in zt1/zt2 (lo/hi)
; -> bcd_out (3 bytes, little endian BCD)
; ------------------------------------------------------------
!zone bin16bcd
bin16_to_bcd:
        lda #0
        sta bcd_out
        sta bcd_out+1
        sta bcd_out+2
        sed
        ldx #16
.l:     asl zt1
        rol zt2
        lda bcd_out
        adc bcd_out
        sta bcd_out
        lda bcd_out+1
        adc bcd_out+1
        sta bcd_out+1
        lda bcd_out+2
        adc bcd_out+2
        sta bcd_out+2
        dex
        bne .l
        cld
        rts

; ------------------------------------------------------------
; add_score: A = BCD low byte, X = BCD mid byte
; ------------------------------------------------------------
!zone add_score
add_score:
        sed
        clc
        adc score
        sta score
        txa
        adc score+1
        sta score+1
        lda score+2
        adc #0
        sta score+2
        cld
        rts

; ------------------------------------------------------------
; add_score_bcd3: adds bcd_out (3 bytes) to score
; ------------------------------------------------------------
!zone add_score_bcd3
add_score_bcd3:
        sed
        clc
        lda score
        adc bcd_out
        sta score
        lda score+1
        adc bcd_out+1
        sta score+1
        lda score+2
        adc bcd_out+2
        sta score+2
        cld
        rts

; ------------------------------------------------------------
; print_bcd3: prints 6-digit BCD number from ptr_src[0..2]
; (little endian) at cur_col/cur_row
; ------------------------------------------------------------
!zone print_bcd3
print_bcd3:
        ldy #2
.l:     sty zt3
        lda (ptr_src),y
        pha
        lsr
        lsr
        lsr
        lsr
        jsr .digit
        pla
        and #$0f
        jsr .digit
        ldy zt3
        dey
        bpl .l
        rts
.digit: ora #$30
        jsr put_char
        inc cur_col
        rts

; ------------------------------------------------------------
; print_dec2: A = binary 0..99 -> two digits at cur_col/cur_row
; ------------------------------------------------------------
!zone print_dec2
print_dec2:
        ldx #0
.tens:  cmp #10
        bcc .out
        sbc #10                 ; carry is set
        inx
        jmp .tens
.out:   pha
        txa
        ora #$30
        jsr put_char
        inc cur_col
        pla
        ora #$30
        jsr put_char
        inc cur_col
        rts

; ------------------------------------------------------------
; print_dec3: zt1/zt2 = 16-bit value 0..999 -> three digits
; ------------------------------------------------------------
!zone print_dec3
print_dec3:
        jsr bin16_to_bcd
        lda bcd_out+1
        and #$0f
        ora #$30
        jsr put_char
        inc cur_col
        lda bcd_out
        lsr
        lsr
        lsr
        lsr
        ora #$30
        jsr put_char
        inc cur_col
        lda bcd_out
        and #$0f
        ora #$30
        jsr put_char
        inc cur_col
        rts

; ------------------------------------------------------------
; screen row address tables
; ------------------------------------------------------------
srow_lo:
!for i, 0, 24 { !byte <(SCREEN + i*40) }
srow_hi:
!for i, 0, 24 { !byte >(SCREEN + i*40) }

; grid row offsets (y*15) — 15x15 grid fits in one byte index
yoff15:
!for i, 0, 14 { !byte i*15 }

; hex digit screen codes: 0-9 then a-f (screen codes 1..6)
hexdig:
!byte $30,$31,$32,$33,$34,$35,$36,$37,$38,$39,$01,$02,$03,$04,$05,$06
