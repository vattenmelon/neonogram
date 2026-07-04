; ============================================================
; hiscore.asm — high score table, entry UI, disk load/save
; ============================================================

; ------------------------------------------------------------
; hs_defaults: restore the built-in table
; ------------------------------------------------------------
!zone hs_defaults
hs_defaults:
        ldx #49
.l:     lda hs_default_data,x
        sta hs_data,x
        dex
        bpl .l
        rts

; ------------------------------------------------------------
; hs_load: try to load "HISCORES" from drive 8
; ------------------------------------------------------------
!zone hs_load
hs_load:
        jsr hs_defaults
        lda #8
        ldx #<hsl_name
        ldy #>hsl_name
        jsr SETNAM
        lda #1
        ldx #8
        ldy #1                  ; secondary 1: honour file address
        jsr SETLFS
        lda #0                  ; load, not verify
        jsr LOAD
        bcs .bad
        lda hs_data
        cmp #$4e                ; magic "N6"
        bne .bad
        lda hs_data+1
        cmp #$36
        bne .bad
        rts
.bad:   jmp hs_defaults

; ------------------------------------------------------------
; hs_save: save table to drive 8 (ignore errors — no drive is
; fine, the table just stays in memory)
; ------------------------------------------------------------
!zone hs_save
hs_save:
        lda #11
        ldx #<hss_name
        ldy #>hss_name
        jsr SETNAM
        lda #1
        ldx #8
        ldy #1
        jsr SETLFS
        lda #<hs_data
        sta kern_ptr
        lda #>hs_data
        sta kern_ptr+1
        lda #kern_ptr
        ldx #<hs_end
        ldy #>hs_end
        jsr SAVE
        rts

; ------------------------------------------------------------
; hs_draw_table: 8 entries at rows 10..17 (title screen)
; ------------------------------------------------------------
!zone hs_table
hs_draw_table:
        ldx #0
.e:     stx zt5
        txa
        clc
        adc #10
        sta cur_row
        lda #13
        sta cur_col
        lda #COL_HUD
        sta txt_color
        lda zt5
        clc
        adc #$31                ; rank '1'..'8'
        jsr put_char
        inc cur_col
        lda #$2e                ; '.'
        jsr put_char
        inc cur_col
        inc cur_col
        ; name (3 screen codes)
        ldx zt5
        lda mul3,x
        tax
        lda #3
        sta zt6
.n:     stx zt4
        lda hs_names,x
        jsr put_char
        inc cur_col
        ldx zt4
        inx
        dec zt6
        bne .n
        inc cur_col
        inc cur_col
        ; score
        ldx zt5
        lda mul3,x
        clc
        adc #<hs_scores
        sta ptr_src
        lda #>hs_scores
        adc #0
        sta ptr_src+1
        lda #COL_ACCENT
        sta txt_color
        jsr print_bcd3
        ldx zt5
        inx
        cpx #8
        bne .e
        rts

; ------------------------------------------------------------
; hs_check: called after game over screen. If the score ranks,
; run the initials entry UI and save to disk.
; ------------------------------------------------------------
!zone hs_check
hs_check:
        ldx #0
        ldy #0
.find:  lda score+2
        cmp hs_scores+2,y
        bcc .next
        bne .insert
        lda score+1
        cmp hs_scores+1,y
        bcc .next
        bne .insert
        lda score
        cmp hs_scores,y
        bcc .next
        bne .insert
.next:  iny
        iny
        iny
        inx
        cpx #8
        bne .find
        rts                     ; did not qualify
.insert:
        stx hs_rank
        ; shift lower entries down
        ldx #7
.shift: cpx hs_rank
        beq .place
        lda mul3,x
        tay
        lda hs_names-3,y
        sta hs_names,y
        iny
        lda hs_names-3,y
        sta hs_names,y
        iny
        lda hs_names-3,y
        sta hs_names,y
        dey
        dey
        lda hs_scores-3,y
        sta hs_scores,y
        iny
        lda hs_scores-3,y
        sta hs_scores,y
        iny
        lda hs_scores-3,y
        sta hs_scores,y
        dex
        jmp .shift
.place: ldx hs_rank
        lda mul3,x
        tay
        lda score
        sta hs_scores,y
        lda score+1
        sta hs_scores+1,y
        lda score+2
        sta hs_scores+2,y
        lda #$01                ; "aaa"
        sta hs_names,y
        sta hs_names+1,y
        sta hs_names+2,y
        jsr hs_entry_ui
        jmp hs_save

; ------------------------------------------------------------
; hs_entry_ui: 3-letter handle entry on the game over screen.
; Keyboard: letters/digits/space type, DEL back, RETURN done.
; Joystick: up/down cycle, fire next.
; ------------------------------------------------------------
!zone hs_entry
hs_entry_ui:
        lda #12
        sta cur_col
        lda #15
        sta cur_row
        lda #COL_ACCENT
        sta txt_color
        lda #<txt_newhs
        sta ptr_src
        lda #>txt_newhs
        sta ptr_src+1
        jsr print_str
        lda #12
        sta cur_col
        lda #17
        sta cur_row
        lda #COL_HUD
        sta txt_color
        lda #<txt_handle
        sta ptr_src
        lda #>txt_handle
        sta ptr_src+1
        jsr print_str
        lda #0
        sta entry_pos
        sta entry_chr
        sta fire_prev
        sta frame_lo
        ; name base offset for this rank
        ldx hs_rank
        lda mul3,x
        sta zt3                 ; base into hs_names
.loop:  jsr wait_frame
        inc frame_lo
        jsr sfx_update
        jsr .draw_slots
        ; ---- keyboard ----
        jsr GETIN
        beq .joy
        cmp #$0d                ; return = done
        bne +
        jmp .done
+       cmp #$14                ; del = back
        bne +
        lda entry_pos
        beq .joy
        dec entry_pos
        lda #0
        sta entry_chr
        jmp .joy
+       cmp #$20                ; space
        bne +
        lda #$20
        jmp .set
+       cmp #$30                ; digits
        bcc .joy
        cmp #$3a
        bcs +
        jmp .set
+       cmp #$41                ; letters a-z (petscii $41-$5a)
        bcc .joy
        cmp #$5b
        bcs .joy
        sec
        sbc #$40                ; -> screen code 1..26
        jmp .set
.set:   ; store char at current slot, advance
        pha
        lda zt3
        clc
        adc entry_pos
        tax
        pla
        sta hs_names,x
        lda #SFX_MARK
        jsr sfx_play
        inc entry_pos
        lda #0
        sta entry_chr
        lda entry_pos
        cmp #3
        bcc .joy
        jmp .done
.joy:   ; ---- joystick (edge triggered) ----
        lda CIA1PRA
        and #$1f
        eor #$1f                ; new state, active high
        sta zt5
        eor fire_prev           ; changed bits
        and zt5                 ; newly pressed only
        sta zt4
        lda zt5
        sta fire_prev
        lda zt4
        and #1                  ; up edge: next char
        beq +
        jsr .cyc_up
+       lda zt4
        and #2                  ; down edge: prev char
        beq +
        jsr .cyc_down
+       lda zt4
        and #$10                ; fire edge: lock slot
        beq +
        lda #SFX_MARK
        jsr sfx_play
        inc entry_pos
        lda #0
        sta entry_chr
        lda entry_pos
        cmp #3
        bcs .done
+       jmp .loop

.done:  ; redraw slots one last time (all grey) and return
        lda #3
        sta entry_pos
        jsr .draw_slots
        lda #SFX_CHIME
        jmp sfx_play

.cyc_up:
        inc entry_chr
        lda entry_chr
        cmp #37
        bcc +
        lda #0
        sta entry_chr
+       jmp .apply
.cyc_down:
        dec entry_chr
        bpl .apply
        lda #36
        sta entry_chr
.apply: ldx entry_chr
        lda entry_list,x
        pha
        lda zt3
        clc
        adc entry_pos
        tax
        pla
        sta hs_names,x
        lda #SFX_MOVE
        jmp sfx_play

.draw_slots:
        ldx #0
.ds:    stx zt6
        txa
        asl
        clc
        adc #20
        sta cur_col
        lda #17
        sta cur_row
        ; colour: active slot blinks white, others grey
        ldx zt6
        cpx entry_pos
        bne .grey
        lda frame_lo
        and #$10
        beq .grey
        lda #$01
        bne .sc
.grey:  lda #COL_HUD
.sc:    sta txt_color
        lda zt3
        clc
        adc zt6
        tax
        lda hs_names,x
        jsr put_char
        ldx zt6
        inx
        cpx #3
        bne .ds
        rts
