; Bad Apple player for SHARP MZ-700  (40x25, one display code only, black background)
; stream format v2 (group skip), see badapple.py.  Loads and starts at $1200.
        DEVICE NOSLOT64K
PIXCODE EQU 0x48            ; display code used for every lit cell
VRAM    EQU 0xD000
ATTR    EQU 0xD800
VBLK    EQU 0xE002          ; bit7 toggles once per frame

BUF     EQU 0xC600          ; 27 rows x 84: per row [42 bytes current/M plane][42 bytes old/P plane]
FL      EQU 0xCF00          ; 27 rows x 6 group cells (act | mix<<1), 1 cell border
V_BREG  EQU 0xCFB0
V_SPTR  EQU 0xCFB2
V_LASTV EQU 0xCFB4
V_EDGES EQU 0xCFB5
V_FRCNT EQU 0xCFB6
V_ROWC  EQU 0xCFB8
V_GRPC  EQU 0xCFB9

        ORG 0x1200
START:  DI
        LD SP,0x10F0
        LD HL,BUF               ; clear work area
        LD DE,BUF+1
        LD BC,0x09FF
        LD (HL),0
        LDIR
        LD HL,ATTR              ; white on black
        LD DE,ATTR+1
        LD BC,999
        LD (HL),0x70
        LDIR
        LD HL,VRAM              ; blank screen
        LD DE,VRAM+1
        LD BC,999
        LD (HL),0
        LDIR
        LD HL,(FRAMES)
        LD (V_FRCNT),HL
        LD HL,(PAYLOAD)         ; V = first 16 bits (big endian), R = $FFFF, B' = 0
        LD A,H
        LD H,L
        LD L,A
        LD DE,0xFFFF
        LD BC,0
        EXX                     ; alternate set: HL'=V  DE'=R  BC'=split (B' stays 0)
        LD HL,PAYLOAD+2
        LD (V_SPTR),HL
        LD A,0x80
        LD (V_BREG),A

FRAME:  LD IX,BUF+85            ; M(0,0)
        LD IY,FL+7              ; group cell (0,0)
        LD A,25
        LD (V_ROWC),A
ROW:    CALL POLL
        LD A,4
        LD (V_GRPC),A
GRP:    LD A,(IY+6)             ; ---- flag context (9 bit)
        ADD A,A
        ADD A,A
        OR (IY+1)
        ADD A,A
        ADD A,A
        OR (IY+0)
        ADD A,A
        LD E,A
        LD A,(IY-5)
        AND 1
        OR E
        ADD A,A
        LD E,A
        LD A,(IY-6)
        AND 1
        OR E
        LD E,A
        LD A,(IY-1)
        AND 1
        ADD A,FTABH
        LD D,A
        LD A,(DE)
        CALL DECBIT
        OR A
        JR NZ,ACTIVE
        LD A,(IY+0)             ; quiet group: keep mix bit, clear act
        AND 2
        LD (IY+0),A
        LD DE,10
        ADD IX,DE
        INC IY
GNEXT:  LD HL,V_GRPC
        DEC (HL)
        JP NZ,GRP
        LD DE,44
        ADD IX,DE
        INC IY
        INC IY
        LD HL,V_ROWC
        DEC (HL)
        JP NZ,ROW
DECEND: JP WAITF

ACTIVE: CALL POLL
        LD A,(IY-6)             ; group above quiet -> its old plane row is stale: copy M -> P
        AND 1
        JR NZ,ABOK
        PUSH IX
        POP HL
        LD DE,-84
        ADD HL,DE
        LD D,H
        LD E,L
        LD BC,42
        EX DE,HL
        ADD HL,BC
        EX DE,HL
        LD BC,10
        LDIR
ABOK:   LD A,(IY-1)             ; group to the left quiet -> copy one cell
        AND 1
        JR NZ,LFOK
        LD A,(IX-1)
        LD (IX+41),A
LFOK:   LD H,0                  ; H = sum of the 10 new cells
        LD L,2                  ; two halves of 5 cells (poll between them)
        LD B,5
PIXEL:  LD A,(IX-83)            ; ---- 9 bit pixel context
        ADD A,PTABH
        LD D,A
        LD A,(IX-84)
        ADD A,A
        OR (IX-85)
        ADD A,A
        OR (IX-1)
        ADD A,A
        OR (IX-42)
        ADD A,A
        OR (IX+41)
        ADD A,A
        OR (IX+84)
        ADD A,A
        OR (IX+1)
        ADD A,A
        OR (IX+0)
        LD E,A
        LD A,(DE)
        CALL DECBIT
        LD C,A
        LD A,(IX+0)             ; old value -> P plane
        LD (IX+42),A
        LD A,C
        LD (IX+0),A             ; new value
        ADD A,H
        LD H,A
        INC IX
        DJNZ PIXEL
        DEC L
        JR Z,GDONE
        CALL POLL
        LD B,5
        JP PIXEL
GDONE:  LD A,H
        OR A
        JR Z,NOMIX
        CP 10
        JR Z,NOMIX
        LD A,3
        JR SETC
NOMIX:  LD A,1
SETC:   LD (IY+0),A
        INC IY
        JP GNEXT

WAITF:  CALL POLL
        LD A,(V_EDGES)
        LD B,A
        LD A,(VB)
        CP B
        JR Z,WDONE
        JR C,WDONE
        JR WAITF
WDONE:  XOR A
        LD (V_EDGES),A
        LD IY,FL+7              ; blit active groups: 0/1 -> $00/$48
        LD HL,BUF+85
        LD DE,VRAM
        LD A,25
        LD (V_ROWC),A
BROW:   CALL POLL
        LD B,4
BGRP:   LD A,(IY+0)
        AND 1
        JR Z,BSKIP
        LD A,(HL)
        NEG
        AND PIXCODE
        LD (DE),A
        INC HL
        INC DE
        LD A,(HL)
        NEG
        AND PIXCODE
        LD (DE),A
        INC HL
        INC DE
        LD A,(HL)
        NEG
        AND PIXCODE
        LD (DE),A
        INC HL
        INC DE
        LD A,(HL)
        NEG
        AND PIXCODE
        LD (DE),A
        INC HL
        INC DE
        LD A,(HL)
        NEG
        AND PIXCODE
        LD (DE),A
        INC HL
        INC DE
        LD A,(HL)
        NEG
        AND PIXCODE
        LD (DE),A
        INC HL
        INC DE
        LD A,(HL)
        NEG
        AND PIXCODE
        LD (DE),A
        INC HL
        INC DE
        LD A,(HL)
        NEG
        AND PIXCODE
        LD (DE),A
        INC HL
        INC DE
        LD A,(HL)
        NEG
        AND PIXCODE
        LD (DE),A
        INC HL
        INC DE
        LD A,(HL)
        NEG
        AND PIXCODE
        LD (DE),A
        INC HL
        INC DE
        JR BNXT
BSKIP:  PUSH BC
        LD BC,10
        ADD HL,BC
        EX DE,HL
        ADD HL,BC
        EX DE,HL
        POP BC
BNXT:   INC IY
        DJNZ BGRP
        LD BC,44
        ADD HL,BC
        INC IY
        INC IY
        LD A,(V_ROWC)
        DEC A
        LD (V_ROWC),A
        JR NZ,BROW
BLITEND:LD HL,(V_FRCNT)
        DEC HL
        LD (V_FRCNT),HL
        LD A,H
        OR L
        JP NZ,FRAME
FINISH: LD B,60                 ; hold last frame ~ 1s, then back to the monitor
FWAIT:  CALL POLL
        LD A,(V_EDGES)
        CP 1
        JR C,FWAIT
        XOR A
        LD (V_EDGES),A
        DJNZ FWAIT
        JP 0

; count one edge per video frame (direction independent of polarity: counts transitions to 0)
POLL:   PUSH AF
        PUSH HL
        LD A,(VBLK)
        AND 0x80
        LD HL,V_LASTV
        CP (HL)
        JR Z,PDONE
        LD (HL),A
        OR A
        JR NZ,PDONE
        LD HL,V_EDGES
        INC (HL)
PDONE:  POP HL
        POP AF
        RET

; ---- binary decoder.  in: A = table entry (bit7 MPS, bits3..0 k)   out: A = bit
;      uses alternate set: HL'=V DE'=R BC'=split (B'=0 between calls); main: A,C only
DECBIT: LD C,A
        AND 0x0F
        EXX
        CP 8
        JR C,SMALLK
        SUB 8                   ; k>=8: split = (R>>8) >> (k-8)
        LD C,D
        JR Z,SPLOK
SHF8:   SRL C
        DEC A
        JR NZ,SHF8
SPLOK:  OR A
        SBC HL,BC               ; V -= split
        JR C,LPS
        LD A,E                  ; MPS: R -= split
        SUB C
        LD E,A
        LD A,D
        SBC A,B
        LD D,A
        JP P,MRN                ; R<$8000 -> renormalize
BACK:   EXX
        LD A,C                  ; bit = MPS value
        RLCA
        AND 1
        RET
MRN:    CALL NEXTBIT            ; renormalize: V=(V<<1)|bit, R<<=1 until R>=$8000
        ADC HL,HL
        SLA E
        RL D
        BIT 7,D
        JR Z,MRN
        JP BACK
SMALLK: CP 7                    ; k<8: split = R_hi << (8-k)  (16 bit); pick the shorter shift direction
        JR Z,K7
        CP 5
        JR NC,KLEFT
        LD B,D                  ; k=1..4: shift (R_hi<<8) right k times
        LD C,0
SK1:    SRL B
        RR C
        DEC A
        JR NZ,SK1
        JR SKJ
KLEFT:  NEG                     ; k=5,6: shift R_hi left 8-k times
        ADD A,8
        LD B,0
        LD C,D
SK2:    SLA C
        RL B
        DEC A
        JR NZ,SK2
        JR SKJ
K7:     LD B,1                  ; k=7 (most frequent): split = R_hi*2 = $100 | (R_hi<<1 & $FF)
        LD A,D
        ADD A,A
        LD C,A
SKJ:    OR A
        SBC HL,BC
        JR C,LPS
        LD A,E
        SUB C
        LD E,A
        LD A,D
        SBC A,B
        LD D,A
        LD B,0                  ; keep invariant B'=0
        JP P,MRN
        JP BACK
LPS:    ADD HL,BC               ; LPS: undo V-=split, R=split
        LD D,B
        LD E,C
        LD B,0
        BIT 7,D
        JR NZ,LPD
LPL:    CALL NEXTBIT
        ADC HL,HL
        SLA E
        RL D
        BIT 7,D
        JR Z,LPL
LPD:    EXX
        LD A,C
        RLCA
        AND 1
        XOR 1                   ; bit = !MPS
        RET

; carry = next bit of the stream.  Preserves all but A
NEXTBIT:LD A,(V_BREG)
        ADD A,A
        JR Z,NBRLD
        LD (V_BREG),A
        RET
NBRLD:  PUSH HL
        LD HL,(V_SPTR)
        LD A,(HL)
        INC HL
        LD (V_SPTR),HL
        POP HL
        SCF
        RLA
        LD (V_BREG),A
        RET
CODEEND:
        INCLUDE "stream.inc"     ; FRAMES, VB, FTAB, PTAB (page aligned), PAYLOAD
FTABH   EQU FTAB>>8
PTABH   EQU PTAB>>8
