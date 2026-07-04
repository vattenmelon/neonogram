; ============================================================
; charset.asm — RAM charset: ROM copy + custom glyphs + logo
; ============================================================

!zone make_charset
make_charset:
        sei
        lda $01
        pha
        lda #$33                ; char ROM visible, no I/O
        sta $01
        ; copy 2KB uppercase/graphics set $d000 -> $3800
        lda #$00
        sta ptr_src
        sta ptr_dst
        lda #$d0
        sta ptr_src+1
        lda #>CHARSET
        sta ptr_dst+1
        ldx #8                  ; 8 pages
        ldy #0
.copy:  lda (ptr_src),y
        sta (ptr_dst),y
        iny
        bne .copy
        inc ptr_src+1
        inc ptr_dst+1
        dex
        bne .copy
        pla
        sta $01
        cli
        ; patch custom cell glyphs at CH_EMPTY..CH_BAREMPTY
        ldx #0
.patch: lda cellglyphs,x
        sta CHARSET + CH_EMPTY*8,x
        inx
        cpx #7*8
        bne .patch
        jmp make_logo

; ------------------------------------------------------------
; make_logo: blow up the letters of "neonogram" 2x into
; chars CH_LOGO.. — 4 chars per letter (TL TR BL BR)
; ------------------------------------------------------------
!zone make_logo
make_logo:
        lda #<(CHARSET + CH_LOGO*8)
        sta ptr_dst
        lda #>(CHARSET + CH_LOGO*8)
        sta ptr_dst+1
        ldx #0                  ; letter index
.letter:
        stx zt4
        ; ptr_src = CHARSET + code*8  (codes are 1..26, no carry)
        lda logo_text,x
        asl
        asl
        asl
        sta ptr_src
        lda #>CHARSET
        sta ptr_src+1
        ldy #0                  ; top half: source rows 0..3
        jsr logo_half           ; -> TL/TR, ptr_dst += 16
        ldy #4                  ; bottom half: source rows 4..7
        jsr logo_half           ; -> BL/BR
        ldx zt4
        inx
        cpx #9
        bne .letter
        rts

; ------------------------------------------------------------
; logo_half: expand 4 source glyph rows (start row in Y) into
; two 8-byte chars at ptr_dst: left char = doubled high
; nibbles, right char = doubled low nibbles, rows doubled.
; ------------------------------------------------------------
!zone logo_half
logo_half:
        sty zt1                 ; current source row
        ldx #0                  ; dest row offset (0,2,4,6)
.row:
        ldy zt1
        lda (ptr_src),y
        pha
        lsr
        lsr
        lsr
        lsr
        tay
        lda nibdouble,y
        sta zt2
        txa
        tay
        lda zt2
        sta (ptr_dst),y         ; left char, doubled rows
        iny
        sta (ptr_dst),y
        pla
        and #$0f
        tay
        lda nibdouble,y
        sta zt2
        txa
        clc
        adc #8
        tay
        lda zt2
        sta (ptr_dst),y         ; right char, doubled rows
        iny
        sta (ptr_dst),y
        inc zt1
        inx
        inx
        cpx #8
        bne .row
        ; ptr_dst += 16 (the two chars just written)
        lda ptr_dst
        clc
        adc #16
        sta ptr_dst
        bcc .done
        inc ptr_dst+1
.done:  rts
