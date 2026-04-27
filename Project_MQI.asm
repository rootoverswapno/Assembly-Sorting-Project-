.MODEL SMALL
.STACK 100H

.DATA
    MAXN      EQU 100
    LINE_MAX  EQU 250

    menuMsg DB 13,10,'========== Sorting Menu ==========',13,10
            DB '1. Merge Sort',13,10
            DB '2. Quick Sort',13,10
            DB '3. Insertion Sort',13,10
            DB '4. MQI Sort',13,10
            DB '5. Bubble Sort',13,10
            DB '6. Selection Sort',13,10
            DB '7. Heap Sort',13,10
            DB '8. Exit',13,10,'$'

    promptChoice   DB 'Enter choice (1-8): $'
    promptCount    DB 13,10,'How many numbers to sort (1-100): $'
    promptInputHdr DB 13,10,'Enter numbers (space separated, multiple lines allowed).',13,10,'$'
    promptRemain   DB 'Remaining values: $'
    promptLine     DB 'Input: $'

    msgOriginal    DB 13,10,'Original array: $'
    msgSorted      DB 13,10,'Sorted array:   $'
    msgOneInt      DB 13,10,'Please enter exactly one integer.',13,10,'$'
    msgMenuRange   DB 13,10,'Please enter a menu choice from 1 to 8.',13,10,'$'
    msgCountRange  DB 13,10,'Please enter a count from 1 to 100.',13,10,'$'
    msgBadLine     DB 13,10,'Invalid line. Use valid 16-bit integers separated by spaces.',13,10,'$'
    msgExit        DB 13,10,'Exiting program...',13,10,'$'
    crlf           DB 13,10,'$'
    minIntStr      DB '-32768$'

    ; DOS buffered input
    lineBuf DB LINE_MAX
            DB 0
            DB LINE_MAX DUP(0)

    array   DW MAXN DUP(0)
    temp    DW MAXN DUP(0)
    lineTmp DW MAXN DUP(0)

    choice      DW 0
    n           DW 0
    askPtr      DW 0
    remaining   DW 0
    storedCount DW 0
    lineParsed  DW 0

    ; parser state
    pCount   DW 0
    pCurrent DW 0
    pNeg     DB 0
    pState   DB 0
    pDigits  DB 0

    ; merge state
    mLeft  DW 0
    mMid   DW 0
    mRight DW 0
    mI     DW 0
    mJ     DW 0
    mK     DW 0

.CODE

; -------------------------
; print string at DS:DX
; -------------------------
print_str PROC
    MOV AH, 09H
    INT 21H
    RET
print_str ENDP

; -------------------------
; print char in DL
; -------------------------
print_char PROC
    MOV AH, 02H
    INT 21H
    RET
print_char ENDP

; -------------------------
; newline
; -------------------------
newline PROC
    LEA DX, crlf
    CALL print_str
    RET
newline ENDP

; -------------------------
; read line using DOS 0Ah
; -------------------------
read_line PROC
    LEA DX, lineBuf
    MOV AH, 0AH
    INT 21H
    RET
read_line ENDP

; -------------------------
; print signed number in AX
; supports -32768 too
; -------------------------
print_num PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX

    CMP AX, 8000H
    JNE PN_NOT_MIN
    LEA DX, minIntStr
    CALL print_str
    JMP PN_DONE

PN_NOT_MIN:
    CMP AX, 0
    JNE PN_NOT_ZERO
    MOV DL, '0'
    CALL print_char
    JMP PN_DONE

PN_NOT_ZERO:
    CMP AX, 0
    JGE PN_POS
    MOV DL, '-'
    CALL print_char
    NEG AX

PN_POS:
    XOR CX, CX
    MOV BX, 10

PN_DIV:
    XOR DX, DX
    DIV BX
    PUSH DX
    INC CX
    CMP AX, 0
    JNE PN_DIV

PN_OUT:
    POP DX
    ADD DL, '0'
    CALL print_char
    LOOP PN_OUT

PN_DONE:
    POP DX
    POP CX
    POP BX
    POP AX
    RET
print_num ENDP

; -------------------------
; swap array[idx1], array[idx2]
; caller: push idx2, push idx1
; [BP+4]=idx1, [BP+6]=idx2
; -------------------------
swap_idx PROC
    PUSH BP
    MOV BP, SP
    PUSH AX
    PUSH BX
    PUSH DX
    PUSH SI

    MOV BX, [BP+4]
    SHL BX, 1

    MOV SI, [BP+6]
    SHL SI, 1

    MOV AX, array[BX]
    MOV DX, array[SI]
    MOV array[BX], DX
    MOV array[SI], AX

    POP SI
    POP DX
    POP BX
    POP AX
    POP BP
    RET
swap_idx ENDP

; -------------------------
; finalize current parsed token
; uses parser state vars
; returns CF=1 on error
; -------------------------
finalize_token PROC
    PUSH AX
    PUSH BX

    MOV BX, pCount
    MOV AX, remaining
    CMP BX, AX
    JAE FT_ERR

    MOV AX, pCurrent
    CMP pNeg, 0
    JE FT_STORE

    CMP AX, 8000H
    JE FT_STORE
    NEG AX

FT_STORE:
    SHL BX, 1
    MOV lineTmp[BX], AX

    MOV BX, pCount
    INC BX
    MOV pCount, BX

    CLC
    JMP FT_DONE

FT_ERR:
    STC

FT_DONE:
    POP BX
    POP AX
    RET
finalize_token ENDP

; -------------------------
; parse lineBuf into lineTmp[]
; delimiters: space, tab, comma
; supports + and -
; remaining = max numbers allowed for this line
; returns:
;   CF=0 success
;   lineParsed = count
;   CF=1 error
; -------------------------
parse_line PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    MOV pCount, 0
    MOV pCurrent, 0
    MOV pNeg, 0
    MOV pState, 0
    MOV pDigits, 0

    LEA SI, lineBuf+2
    XOR CX, CX
    MOV CL, lineBuf[1]

PL_LOOP:
    CMP CX, 0
    JE PL_ENDSCAN

    MOV AL, [SI]

    CMP AL, ' '
    JE PL_DELIM
    CMP AL, 9
    JE PL_DELIM
    CMP AL, ','
    JE PL_DELIM

    CMP AL, '-'
    JE PL_MINUS
    CMP AL, '+'
    JE PL_PLUS

    CMP AL, '0'
    JB PL_ERROR
    CMP AL, '9'
    JA PL_ERROR

    CMP pState, 0
    JNE PL_DIGIT_CONT
    MOV pState, 1
    MOV pNeg, 0
    MOV pDigits, 0
    MOV pCurrent, 0

PL_DIGIT_CONT:
    SUB AL, '0'
    XOR AH, AH
    MOV BX, AX              ; digit

    MOV AX, pCurrent
    MOV DX, 10
    MUL DX                  ; DX:AX = pCurrent * 10
    CMP DX, 0
    JNE PL_ERROR

    ADD AX, BX

    CMP pNeg, 0
    JNE PL_NEGCHK
    CMP AX, 7FFFH
    JA PL_ERROR
    JMP SHORT PL_SAVE

PL_NEGCHK:
    CMP AX, 8000H
    JA PL_ERROR

PL_SAVE:
    MOV pCurrent, AX
    MOV pDigits, 1
    JMP SHORT PL_NEXT

PL_MINUS:
    CMP pState, 0
    JNE PL_ERROR
    MOV pState, 1
    MOV pNeg, 1
    MOV pDigits, 0
    MOV pCurrent, 0
    JMP SHORT PL_NEXT

PL_PLUS:
    CMP pState, 0
    JNE PL_ERROR
    MOV pState, 1
    MOV pNeg, 0
    MOV pDigits, 0
    MOV pCurrent, 0
    JMP SHORT PL_NEXT

PL_DELIM:
    CMP pState, 0
    JE PL_NEXT
    CMP pDigits, 0
    JE PL_ERROR
    CALL finalize_token
    JC PL_ERROR
    MOV pState, 0
    MOV pNeg, 0
    MOV pDigits, 0
    MOV pCurrent, 0

PL_NEXT:
    INC SI
    DEC CX
    JMP PL_LOOP

PL_ENDSCAN:
    CMP pState, 0
    JE PL_SUCCESS
    CMP pDigits, 0
    JE PL_ERROR
    CALL finalize_token
    JC PL_ERROR

PL_SUCCESS:
    MOV AX, pCount
    MOV lineParsed, AX
    CLC
    JMP PL_DONE

PL_ERROR:
    STC

PL_DONE:
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
parse_line ENDP

; -------------------------
; ask for exactly one integer
; input: DX = prompt string addr
; return AX = integer
; -------------------------
ask_one_int PROC
    MOV askPtr, DX

AOI_LOOP:
    MOV DX, askPtr
    CALL print_str
    CALL read_line

    MOV remaining, 1
    CALL parse_line
    JC AOI_BAD

    MOV AX, lineParsed
    CMP AX, 1
    JNE AOI_BAD

    MOV AX, lineTmp[0]
    RET

AOI_BAD:
    LEA DX, msgOneInt
    CALL print_str
    JMP AOI_LOOP
ask_one_int ENDP

; -------------------------
; input array values
; can span multiple lines
; -------------------------
input_array PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    MOV storedCount, 0

    LEA DX, promptInputHdr
    CALL print_str

IA_LOOP:
    MOV AX, storedCount
    CMP AX, n
    JAE IA_DONE

    LEA DX, promptRemain
    CALL print_str
    MOV AX, n
    SUB AX, storedCount
    CALL print_num
    CALL newline

    LEA DX, promptLine
    CALL print_str
    CALL read_line

    MOV AX, n
    SUB AX, storedCount
    MOV remaining, AX

    CALL parse_line
    JC IA_BAD

    MOV AX, lineParsed
    CMP AX, 0
    JE IA_LOOP

    MOV CX, lineParsed
    XOR SI, SI
    MOV BX, storedCount

IA_COPY:
    CMP CX, 0
    JE IA_COPIED

    MOV AX, lineTmp[SI]

    MOV DX, BX
    SHL DX, 1
    MOV array[DX], AX

    ADD SI, 2
    INC BX
    DEC CX
    JMP IA_COPY

IA_COPIED:
    MOV storedCount, BX
    JMP IA_LOOP

IA_BAD:
    LEA DX, msgBadLine
    CALL print_str
    JMP IA_LOOP

IA_DONE:
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
input_array ENDP

; -------------------------
; print whole array
; -------------------------
print_array PROC
    PUSH AX
    PUSH BX
    PUSH SI

    XOR BX, BX

PA_LOOP:
    CMP BX, n
    JAE PA_DONE

    MOV SI, BX
    SHL SI, 1
    MOV AX, array[SI]
    CALL print_num

    MOV DL, ' '
    CALL print_char

    INC BX
    JMP PA_LOOP

PA_DONE:
    CALL newline

    POP SI
    POP BX
    POP AX
    RET
print_array ENDP

; -------------------------
; Insertion Sort
; -------------------------
insertion_sort PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH DI

    MOV CX, 1

IS_OUTER:
    CMP CX, n
    JAE IS_DONE

    MOV BX, CX
    SHL BX, 1
    MOV AX, array[BX]      ; key

    MOV DX, CX
    DEC DX                 ; j = i - 1

IS_INNER:
    CMP DX, 0FFFFH
    JE IS_PLACE

    MOV BX, DX
    SHL BX, 1
    MOV DI, array[BX]

    CMP DI, AX
    JLE IS_PLACE

    MOV array[BX+2], DI
    DEC DX
    JMP IS_INNER

IS_PLACE:
    INC DX
    MOV BX, DX
    SHL BX, 1
    MOV array[BX], AX

    INC CX
    JMP IS_OUTER

IS_DONE:
    POP DI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
insertion_sort ENDP

; -------------------------
; Bubble Sort
; -------------------------
bubble_sort PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    MOV CX, n
    CMP CX, 1
    JBE BS_DONE
    DEC CX

BS_OUTER:
    XOR BX, BX

BS_INNER:
    CMP BX, CX
    JAE BS_NEXT

    MOV SI, BX
    SHL SI, 1
    MOV AX, array[SI]
    MOV DX, array[SI+2]

    CMP AX, DX
    JLE BS_SKIP

    MOV array[SI], DX
    MOV array[SI+2], AX

BS_SKIP:
    INC BX
    JMP BS_INNER

BS_NEXT:
    LOOP BS_OUTER

BS_DONE:
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
bubble_sort ENDP

; -------------------------
; Selection Sort
; -------------------------
selection_sort PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    XOR BX, BX             ; i = 0

SS_OUTER:
    MOV AX, n
    DEC AX
    CMP BX, AX
    JAE SS_DONE

    MOV DX, BX             ; minIndex = i
    MOV CX, BX
    INC CX                 ; j = i + 1

SS_INNER:
    CMP CX, n
    JAE SS_AFTER

    MOV SI, CX
    SHL SI, 1
    MOV AX, array[SI]

    MOV DI, DX
    SHL DI, 1
    CMP AX, array[DI]
    JGE SS_SKIP

    MOV DX, CX

SS_SKIP:
    INC CX
    JMP SS_INNER

SS_AFTER:
    CMP DX, BX
    JE SS_NEXT

    PUSH DX
    PUSH BX
    CALL swap_idx
    ADD SP, 4

SS_NEXT:
    INC BX
    JMP SS_OUTER

SS_DONE:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
selection_sort ENDP

; -------------------------
; Quick Sort partition
; caller: push high, push low
; [BP+4]=low, [BP+6]=high
; returns AX = pivot index
; -------------------------
partition_proc PROC
    PUSH BP
    MOV BP, SP
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    MOV BX, [BP+6]
    SHL BX, 1
    MOV DX, array[BX]      ; pivot = array[high]

    MOV DI, [BP+4]
    DEC DI                 ; i = low - 1

    MOV CX, [BP+4]         ; j = low

PP_LOOP:
    CMP CX, [BP+6]
    JGE PP_AFTER

    MOV BX, CX
    SHL BX, 1
    MOV AX, array[BX]

    CMP AX, DX
    JG PP_NO_SWAP

    INC DI
    PUSH CX
    PUSH DI
    CALL swap_idx
    ADD SP, 4

PP_NO_SWAP:
    INC CX
    JMP PP_LOOP

PP_AFTER:
    INC DI
    MOV AX, DI
    MOV BX, [BP+6]
    PUSH BX
    PUSH AX
    CALL swap_idx
    ADD SP, 4

    MOV AX, DI

    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP BP
    RET
partition_proc ENDP

; -------------------------
; Quick Sort
; caller: push high, push low
; -------------------------
quick_sort PROC
    PUSH BP
    MOV BP, SP
    PUSH AX
    PUSH BX
    PUSH SI

    MOV AX, [BP+4]         ; low
    MOV BX, [BP+6]         ; high
    CMP AX, BX
    JGE QS_DONE

    PUSH BX
    PUSH AX
    CALL partition_proc
    ADD SP, 4

    MOV SI, AX             ; pivot

    ; quick_sort(low, pivot-1)
    MOV AX, SI
    DEC AX
    PUSH AX
    MOV AX, [BP+4]
    PUSH AX
    CALL quick_sort
    ADD SP, 4

    ; quick_sort(pivot+1, high)
    MOV AX, [BP+6]
    PUSH AX
    MOV AX, SI
    INC AX
    PUSH AX
    CALL quick_sort
    ADD SP, 4

QS_DONE:
    POP SI
    POP BX
    POP AX
    POP BP
    RET
quick_sort ENDP

; -------------------------
; merge range [left..mid] and [mid+1..right]
; inputs:
;   BX = left
;   CX = mid
;   DX = right
; -------------------------
merge_range PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    MOV mLeft, BX
    MOV mMid, CX
    MOV mRight, DX

    MOV mI, BX
    MOV AX, CX
    INC AX
    MOV mJ, AX
    MOV mK, BX

MR_MAIN:
    MOV AX, mI
    CMP AX, mMid
    JG MR_COPY_RIGHT

    MOV AX, mJ
    CMP AX, mRight
    JG MR_COPY_LEFT

    MOV BX, mI
    SHL BX, 1
    MOV AX, array[BX]

    MOV SI, mJ
    SHL SI, 1
    MOV DX, array[SI]

    CMP AX, DX
    JLE MR_TAKE_LEFT

    MOV BX, mK
    SHL BX, 1
    MOV temp[BX], DX
    INC mJ
    INC mK
    JMP MR_MAIN

MR_TAKE_LEFT:
    MOV BX, mK
    SHL BX, 1
    MOV temp[BX], AX
    INC mI
    INC mK
    JMP MR_MAIN

MR_COPY_LEFT:
    MOV AX, mI
    CMP AX, mMid
    JG MR_COPYBACK

    MOV BX, mI
    SHL BX, 1
    MOV AX, array[BX]

    MOV BX, mK
    SHL BX, 1
    MOV temp[BX], AX

    INC mI
    INC mK
    JMP MR_COPY_LEFT

MR_COPY_RIGHT:
    MOV AX, mJ
    CMP AX, mRight
    JG MR_COPYBACK

    MOV BX, mJ
    SHL BX, 1
    MOV AX, array[BX]

    MOV BX, mK
    SHL BX, 1
    MOV temp[BX], AX

    INC mJ
    INC mK
    JMP MR_COPY_RIGHT

MR_COPYBACK:
    MOV AX, mLeft
    MOV mI, AX

MR_BACK_LOOP:
    MOV AX, mI
    CMP AX, mRight
    JG MR_DONE

    MOV BX, mI
    SHL BX, 1
    MOV AX, temp[BX]
    MOV array[BX], AX

    INC mI
    JMP MR_BACK_LOOP

MR_DONE:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
merge_range ENDP

; -------------------------
; Iterative Merge Sort
; -------------------------
merge_sort PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    MOV DX, 1              ; width

MS_OUTER:
    MOV AX, DX
    CMP AX, n
    JAE MS_DONE

    XOR BX, BX             ; left = 0

MS_INNER:
    MOV AX, BX
    ADD AX, DX
    CMP AX, n
    JAE MS_NEXT_WIDTH      ; no right half

    MOV CX, BX
    ADD CX, DX
    DEC CX                 ; mid = left + width - 1

    MOV AX, DX
    ADD AX, DX
    ADD AX, BX
    DEC AX                 ; right = left + 2*width - 1

    MOV SI, n
    DEC SI
    CMP AX, SI
    JLE MS_RIGHT_OK
    MOV AX, SI

MS_RIGHT_OK:
    PUSH DX
    MOV DX, AX
    CALL merge_range
    POP DX

    MOV AX, DX
    ADD AX, DX
    ADD BX, AX
    JMP MS_INNER

MS_NEXT_WIDTH:
    SHL DX, 1
    JMP MS_OUTER

MS_DONE:
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
merge_sort ENDP

; -------------------------
; sift_down(start, heapSize)
; caller: push heapSize, push start
; [BP+4]=start, [BP+6]=heapSize
; signed max-heap
; -------------------------
sift_down PROC
    PUSH BP
    MOV BP, SP
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    MOV DX, [BP+4]         ; root

SD_LOOP:
    MOV AX, DX
    SHL AX, 1
    INC AX                 ; child = 2*root + 1

    MOV CX, [BP+6]         ; heapSize
    CMP AX, CX
    JAE SD_DONE

    MOV BX, DX             ; swapIdx = root

    ; if array[swapIdx] < array[child], swapIdx = child
    MOV SI, BX
    SHL SI, 1
    MOV CX, array[SI]

    MOV SI, AX
    SHL SI, 1
    MOV DI, array[SI]

    CMP CX, DI
    JGE SD_CHECK_RIGHT
    MOV BX, AX

SD_CHECK_RIGHT:
    MOV CX, AX
    INC CX                 ; right = child + 1

    MOV DI, [BP+6]
    CMP CX, DI
    JAE SD_SWAP_CHECK

    MOV SI, BX
    SHL SI, 1
    MOV DI, array[SI]      ; array[swapIdx]

    MOV SI, CX
    SHL SI, 1
    MOV AX, array[SI]      ; array[right]

    CMP DI, AX
    JGE SD_SWAP_CHECK
    MOV BX, CX

SD_SWAP_CHECK:
    CMP BX, DX
    JE SD_DONE

    PUSH BX
    PUSH DX
    CALL swap_idx
    ADD SP, 4

    MOV DX, BX
    JMP SD_LOOP

SD_DONE:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    POP BP
    RET
sift_down ENDP

; -------------------------
; Heap Sort
; -------------------------
heap_sort PROC
    PUSH AX
    PUSH BX

    MOV AX, n
    CMP AX, 1
    JBE HS_DONE

    ; build heap
    MOV BX, n
    SHR BX, 1
    CMP BX, 0
    JE HS_EXTRACT
    DEC BX                 ; start = n/2 - 1

HS_BUILD:
    MOV AX, n
    PUSH AX                ; heapSize
    PUSH BX                ; start
    CALL sift_down
    ADD SP, 4

    CMP BX, 0
    JE HS_EXTRACT
    DEC BX
    JMP HS_BUILD

HS_EXTRACT:
    MOV BX, n
    DEC BX                 ; end = n-1

HS_LOOP:
    CMP BX, 0
    JE HS_DONE

    PUSH BX
    XOR AX, AX
    PUSH AX
    CALL swap_idx
    ADD SP, 4

    MOV AX, BX             ; heapSize = end
    PUSH AX
    XOR AX, AX             ; start = 0
    PUSH AX
    CALL sift_down
    ADD SP, 4

    DEC BX
    JMP HS_LOOP

HS_DONE:
    POP BX
    POP AX
    RET
heap_sort ENDP

; -------------------------
; Simplified MQI Sort
; n <= 16  -> Insertion
; n <= 40  -> Quick
; else     -> Merge
; -------------------------
mqi_sort PROC
    PUSH AX

    MOV AX, n
    CMP AX, 16
    JBE MQI_INS

    CMP AX, 40
    JBE MQI_QUICK

    CALL merge_sort
    JMP MQI_DONE

MQI_QUICK:
    MOV AX, n
    DEC AX
    PUSH AX
    XOR AX, AX
    PUSH AX
    CALL quick_sort
    ADD SP, 4
    JMP MQI_DONE

MQI_INS:
    CALL insertion_sort

MQI_DONE:
    POP AX
    RET
mqi_sort ENDP

; -------------------------
; MAIN
; -------------------------
MAIN PROC
    MOV AX, @DATA
    MOV DS, AX

MENU_LOOP:
    LEA DX, menuMsg
    CALL print_str

GET_CHOICE:
    LEA DX, promptChoice
    CALL ask_one_int
    MOV choice, AX

    CMP AX, 1
    JL BAD_MENU
    CMP AX, 8
    JG BAD_MENU
    CMP AX, 8
    JE EXIT_PROGRAM
    JMP GET_COUNT

BAD_MENU:
    LEA DX, msgMenuRange
    CALL print_str
    JMP GET_CHOICE

GET_COUNT:
    LEA DX, promptCount
    CALL ask_one_int
    MOV n, AX

    CMP AX, 1
    JL BAD_COUNT
    CMP AX, MAXN
    JG BAD_COUNT
    JMP INPUT_VALUES

BAD_COUNT:
    LEA DX, msgCountRange
    CALL print_str
    JMP GET_COUNT

INPUT_VALUES:
    CALL input_array

    LEA DX, msgOriginal
    CALL print_str
    CALL print_array

    MOV AX, choice
    CMP AX, 1
    JE DO_MERGE
    CMP AX, 2
    JE DO_QUICK
    CMP AX, 3
    JE DO_INSERTION
    CMP AX, 4
    JE DO_MQI
    CMP AX, 5
    JE DO_BUBBLE
    CMP AX, 6
    JE DO_SELECTION
    CMP AX, 7
    JE DO_HEAP
    JMP MENU_LOOP

DO_MERGE:
    CALL merge_sort
    JMP SHOW_RESULT

DO_QUICK:
    MOV AX, n
    DEC AX
    PUSH AX
    XOR AX, AX
    PUSH AX
    CALL quick_sort
    ADD SP, 4
    JMP SHOW_RESULT

DO_INSERTION:
    CALL insertion_sort
    JMP SHOW_RESULT

DO_MQI:
    CALL mqi_sort
    JMP SHOW_RESULT

DO_BUBBLE:
    CALL bubble_sort
    JMP SHOW_RESULT

DO_SELECTION:
    CALL selection_sort
    JMP SHOW_RESULT

DO_HEAP:
    CALL heap_sort
    JMP SHOW_RESULT

SHOW_RESULT:
    LEA DX, msgSorted
    CALL print_str
    CALL print_array
    JMP MENU_LOOP

EXIT_PROGRAM:
    LEA DX, msgExit
    CALL print_str
    MOV AH, 4CH
    XOR AL, AL
    INT 21H
MAIN ENDP

END MAIN