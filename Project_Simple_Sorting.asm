.MODEL SMALL
.STACK 100H

.DATA
    MAXN EQU 100

    menuMsg DB 13,10,'========== Sorting Menu ==========',13,10
            DB '1. Merge Sort',13,10
            DB '2. Quick Sort',13,10
            DB '3. Insertion Sort',13,10
            DB '4. MQI Sort',13,10
            DB '5. Exit',13,10,'$'

    promptChoice DB 'Enter choice: $'
    promptCount  DB 13,10,'How many numbers to sort (1-100): $'
    promptInput  DB 13,10,'Enter values one by one:',13,10,'$'
    promptVal    DB 'Value: $'
    msgSorted    DB 13,10,'Sorted array: $'
    msgInvalidCh DB 13,10,'Invalid choice! Try again.',13,10,'$'
    msgInvalidN  DB 13,10,'Invalid number of elements!',13,10,'$'
    msgExit      DB 13,10,'Exiting program...',13,10,'$'
    crlf         DB 13,10,'$'

    choice   DW ?
    n        DW ?
    signFlag DB 0

    mLeft    DW ?
    mMid     DW ?
    mRight   DW ?

    array    DW MAXN DUP(0)
    temp     DW MAXN DUP(0)

.CODE

; ----------------------------
; Print string at DS:DX
; ----------------------------
print_str PROC
    MOV AH, 09H
    INT 21H
    RET
print_str ENDP

; ----------------------------
; Print newline
; ----------------------------
newline PROC
    LEA DX, crlf
    CALL print_str
    RET
newline ENDP

; ----------------------------
; Read signed integer from keyboard
; Result in AX
; ----------------------------
read_num PROC
    PUSH BX
    PUSH CX
    PUSH DX

    XOR BX, BX
    MOV signFlag, 0

RN_FIRST:
    MOV AH, 01H
    INT 21H

    CMP AL, '-'
    JNE RN_CHECK_FIRST
    MOV signFlag, 1
    JMP RN_LOOP

RN_CHECK_FIRST:
    CMP AL, 13
    JE RN_FINISH

    CMP AL, '0'
    JB RN_FIRST
    CMP AL, '9'
    JA RN_FIRST

    SUB AL, '0'
    XOR AH, AH
    MOV BX, AX

RN_LOOP:
    MOV AH, 01H
    INT 21H

    CMP AL, 13
    JE RN_FINISH

    CMP AL, '0'
    JB RN_LOOP
    CMP AL, '9'
    JA RN_LOOP

    SUB AL, '0'
    XOR AH, AH
    MOV CX, AX          ; digit

    MOV AX, BX
    MOV DX, 10
    MUL DX              ; AX = BX * 10
    ADD AX, CX
    MOV BX, AX
    JMP RN_LOOP

RN_FINISH:
    MOV AX, BX
    CMP signFlag, 0
    JE RN_DONE
    NEG AX

RN_DONE:
    POP DX
    POP CX
    POP BX
    RET
read_num ENDP

; ----------------------------
; Print signed integer in AX
; ----------------------------
print_num PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX

    CMP AX, 0
    JNE PN_NOT_ZERO
    MOV DL, '0'
    MOV AH, 02H
    INT 21H
    JMP PN_DONE

PN_NOT_ZERO:
    CMP AX, 0
    JGE PN_POSITIVE
    MOV DL, '-'
    MOV AH, 02H
    INT 21H
    NEG AX

PN_POSITIVE:
    XOR CX, CX
    MOV BX, 10

PN_DIVIDE:
    XOR DX, DX
    DIV BX
    PUSH DX
    INC CX
    CMP AX, 0
    JNE PN_DIVIDE

PN_PRINT:
    POP DX
    ADD DL, '0'
    MOV AH, 02H
    INT 21H
    LOOP PN_PRINT

PN_DONE:
    POP DX
    POP CX
    POP BX
    POP AX
    RET
print_num ENDP

; ----------------------------
; Input array values
; ----------------------------
input_array PROC
    PUSH AX
    PUSH BX
    PUSH SI

    LEA DX, promptInput
    CALL print_str

    XOR BX, BX

IA_LOOP:
    MOV AX, n
    CMP BX, AX
    JAE IA_DONE

    LEA DX, promptVal
    CALL print_str
    CALL read_num

    MOV SI, BX
    SHL SI, 1
    MOV array[SI], AX

    INC BX
    JMP IA_LOOP

IA_DONE:
    POP SI
    POP BX
    POP AX
    RET
input_array ENDP

; ----------------------------
; Print array
; ----------------------------
print_array PROC
    PUSH AX
    PUSH BX
    PUSH SI

    XOR BX, BX

PA_LOOP:
    MOV AX, n
    CMP BX, AX
    JAE PA_DONE

    MOV SI, BX
    SHL SI, 1
    MOV AX, array[SI]
    CALL print_num

    MOV DL, ' '
    MOV AH, 02H
    INT 21H

    INC BX
    JMP PA_LOOP

PA_DONE:
    CALL newline

    POP SI
    POP BX
    POP AX
    RET
print_array ENDP

; ----------------------------
; Swap array[idx1] and array[idx2]
; caller pushes idx2 then idx1
; [BP+4] = idx1, [BP+6] = idx2
; ----------------------------
swap_by_index PROC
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
swap_by_index ENDP

; ----------------------------
; Insertion Sort (whole array)
; ----------------------------
insertion_sort PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH DI

    MOV CX, 1

IS_OUTER:
    MOV AX, n
    CMP CX, AX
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

; ----------------------------
; Partition for Quick Sort
; caller pushes high then low
; [BP+4] = low, [BP+6] = high
; returns pivot index in AX
; ----------------------------
partition_proc PROC
    PUSH BP
    MOV BP, SP
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    MOV SI, [BP+4]         ; low
    MOV DI, [BP+6]         ; high

    MOV BX, DI
    SHL BX, 1
    MOV DX, array[BX]      ; pivot = array[high]

    MOV AX, SI
    DEC AX                 ; i = low - 1

    MOV CX, SI             ; j = low

PP_LOOP:
    CMP CX, DI
    JGE PP_AFTER

    MOV BX, CX
    SHL BX, 1
    MOV SI, array[BX]

    CMP SI, DX
    JG PP_NO_SWAP

    INC AX
    PUSH CX                ; idx2 = j
    PUSH AX                ; idx1 = i
    CALL swap_by_index
    ADD SP, 4

PP_NO_SWAP:
    INC CX
    JMP PP_LOOP

PP_AFTER:
    INC AX
    PUSH DI                ; idx2 = high
    PUSH AX                ; idx1 = i+1
    CALL swap_by_index
    ADD SP, 4

    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP BP
    RET
partition_proc ENDP

; ----------------------------
; Quick Sort (recursive)
; caller pushes high then low
; [BP+4] = low, [BP+6] = high
; ----------------------------
quick_sort PROC
    PUSH BP
    MOV BP, SP
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    MOV AX, [BP+4]         ; low
    MOV DX, [BP+6]         ; high
    CMP AX, DX
    JGE QS_DONE

    PUSH DX                ; high
    PUSH AX                ; low
    CALL partition_proc
    ADD SP, 4

    MOV SI, AX             ; pivot

    ; quick_sort(low, pivot-1)
    MOV CX, SI
    DEC CX
    PUSH CX                ; high = pivot-1
    MOV AX, [BP+4]         ; low
    PUSH AX
    CALL quick_sort
    ADD SP, 4

    ; quick_sort(pivot+1, high)
    MOV AX, [BP+6]         ; high
    MOV CX, SI
    INC CX                 ; low = pivot+1
    PUSH AX
    PUSH CX
    CALL quick_sort
    ADD SP, 4

QS_DONE:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    POP BP
    RET
quick_sort ENDP

; ----------------------------
; Merge a range [left..mid] and [mid+1..right]
; Inputs:
; BX = left, CX = mid, DI = right
; ----------------------------
merge_range PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI
    PUSH BP

    MOV mLeft, BX
    MOV mMid, CX
    MOV mRight, DI

    MOV SI, BX             ; i = left
    MOV BP, CX
    INC BP                 ; j = mid + 1
    MOV DX, BX             ; k = left

MR_MAIN:
    MOV AX, mMid
    CMP SI, AX
    JG MR_COPY_RIGHT

    MOV AX, mRight
    CMP BP, AX
    JG MR_COPY_LEFT

    MOV BX, SI
    SHL BX, 1
    MOV AX, array[BX]      ; left value

    MOV BX, BP
    SHL BX, 1
    CMP AX, array[BX]
    JLE MR_TAKE_LEFT

    ; take right
    MOV AX, array[BX]
    MOV BX, DX
    SHL BX, 1
    MOV temp[BX], AX
    INC BP
    INC DX
    JMP MR_MAIN

MR_TAKE_LEFT:
    MOV BX, DX
    SHL BX, 1
    MOV temp[BX], AX
    INC SI
    INC DX
    JMP MR_MAIN

MR_COPY_LEFT:
    MOV AX, mMid
    CMP SI, AX
    JG MR_COPYBACK

    MOV BX, SI
    SHL BX, 1
    MOV AX, array[BX]

    MOV BX, DX
    SHL BX, 1
    MOV temp[BX], AX

    INC SI
    INC DX
    JMP MR_COPY_LEFT

MR_COPY_RIGHT:
    MOV AX, mRight
    CMP BP, AX
    JG MR_COPYBACK

    MOV BX, BP
    SHL BX, 1
    MOV AX, array[BX]

    MOV BX, DX
    SHL BX, 1
    MOV temp[BX], AX

    INC BP
    INC DX
    JMP MR_COPY_RIGHT

MR_COPYBACK:
    MOV SI, mLeft

MR_CB_LOOP:
    MOV AX, mRight
    CMP SI, AX
    JG MR_DONE

    MOV BX, SI
    SHL BX, 1
    MOV AX, temp[BX]
    MOV array[BX], AX

    INC SI
    JMP MR_CB_LOOP

MR_DONE:
    POP BP
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
merge_range ENDP

; ----------------------------
; Iterative Merge Sort
; ----------------------------
merge_sort PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    MOV DX, 1              ; width = 1

MS_OUTER:
    MOV AX, n
    CMP DX, AX
    JAE MS_DONE

    XOR SI, SI             ; i = 0

MS_INNER:
    MOV AX, n
    CMP SI, AX
    JAE MS_NEXT_WIDTH

    MOV AX, SI
    ADD AX, DX
    CMP AX, n
    JAE MS_NEXT_WIDTH      ; no second half

    MOV BX, SI             ; left = i

    MOV CX, SI
    ADD CX, DX
    DEC CX                 ; mid = i + width - 1

    MOV DI, SI
    MOV AX, DX
    ADD DI, AX
    ADD DI, AX
    DEC DI                 ; right = i + 2*width - 1

    MOV AX, n
    DEC AX
    CMP DI, AX
    JLE MS_RIGHT_OK
    MOV DI, AX

MS_RIGHT_OK:
    CALL merge_range

    MOV AX, DX
    ADD AX, DX
    ADD SI, AX             ; i += 2*width
    JMP MS_INNER

MS_NEXT_WIDTH:
    SHL DX, 1              ; width *= 2
    JMP MS_OUTER

MS_DONE:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
merge_sort ENDP

; ----------------------------
; Simplified MQI Sort
; small  -> insertion
; medium -> quick
; large  -> merge
; ----------------------------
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
    PUSH AX                ; high
    XOR AX, AX
    PUSH AX                ; low = 0
    CALL quick_sort
    ADD SP, 4
    JMP MQI_DONE

MQI_INS:
    CALL insertion_sort

MQI_DONE:
    POP AX
    RET
mqi_sort ENDP

; ----------------------------
; MAIN
; ----------------------------
MAIN PROC
    MOV AX, @DATA
    MOV DS, AX

MENU_LOOP:
    LEA DX, menuMsg
    CALL print_str

    LEA DX, promptChoice
    CALL print_str
    CALL read_num
    MOV choice, AX

    CMP AX, 1
    JL INVALID_CHOICE
    CMP AX, 5
    JG INVALID_CHOICE
    CMP AX, 5
    JE EXIT_PROGRAM

    LEA DX, promptCount
    CALL print_str
    CALL read_num
    MOV n, AX

    CMP AX, 1
    JL INVALID_N
    CMP AX, MAXN
    JG INVALID_N

    CALL input_array

    MOV AX, choice
    CMP AX, 1
    JE DO_MERGE
    CMP AX, 2
    JE DO_QUICK
    CMP AX, 3
    JE DO_INSERTION
    CMP AX, 4
    JE DO_MQI
    JMP MENU_LOOP

DO_MERGE:
    CALL merge_sort
    JMP SHOW_RESULT

DO_QUICK:
    MOV AX, n
    DEC AX
    PUSH AX                ; high
    XOR AX, AX
    PUSH AX                ; low
    CALL quick_sort
    ADD SP, 4
    JMP SHOW_RESULT

DO_INSERTION:
    CALL insertion_sort
    JMP SHOW_RESULT

DO_MQI:
    CALL mqi_sort
    JMP SHOW_RESULT

SHOW_RESULT:
    LEA DX, msgSorted
    CALL print_str
    CALL print_array
    JMP MENU_LOOP

INVALID_CHOICE:
    LEA DX, msgInvalidCh
    CALL print_str
    JMP MENU_LOOP

INVALID_N:
    LEA DX, msgInvalidN
    CALL print_str
    JMP MENU_LOOP

EXIT_PROGRAM:
    LEA DX, msgExit
    CALL print_str

    MOV AH, 4CH
    MOV AL, 00H
    INT 21H
MAIN ENDP

END MAIN