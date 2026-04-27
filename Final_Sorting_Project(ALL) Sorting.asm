.MODEL SMALL
.STACK 100H


MAXN        EQU 50
K           EQU 16
IMB_LIMIT   EQU 2

.DATA
    
    menuTxt db 13,10,'========== Sorting Menu ==========',13,10
            db '1. Merge Sort',13,10
            db '2. Quick Sort',13,10
            db '3. Insertion Sort',13,10
            db '4. Bubble Sort',13,10
            db '5. Selection Sort',13,10
            db '6. Heap Sort',13,10
            db '7. Radix Sort',13,10
            db '8. MQI Sort',13,10
            db '9. Exit',13,10,'$'

    choiceMsg        db 'Enter your choice: $'
    countMsg         db 13,10,'How many numbers do you want to sort? (1-50): $'
    inputMsg         db 13,10,'Enter each number, then press Enter:',13,10,'$'
    elemMsg          db 'Enter number: $'
    invalidChoiceMsg db 13,10,'Invalid choice. Try again.',13,10,'$'
    invalidCountMsg  db 13,10,'Number of elements must be between 1 and 50.',13,10,'$'
    exitMsg          db 13,10,'Exiting program...',13,10,'$'

    origMsg          db 13,10,'Original array: $'
    sortedMergeMsg   db 13,10,'Sorted by Merge Sort: $'
    sortedQuickMsg   db 13,10,'Sorted by Quick Sort: $'
    sortedInsertMsg  db 13,10,'Sorted by Insertion Sort: $'
    sortedBubbleMsg  db 13,10,'Sorted by Bubble Sort: $'
    sortedSelectMsg  db 13,10,'Sorted by Selection Sort: $'
    sortedHeapMsg    db 13,10,'Sorted by Heap Sort: $'
    sortedRadixMsg   db 13,10,'Sorted by Radix Sort: $'
    sortedMQIMsg     db 13,10,'Sorted by MQI Sort: $'

    crlf             db 13,10,'$'
    minIntMsg        db '-32768$'

    
    arr              dw MAXN dup(?)
    temp             dw MAXN dup(?)
    outputArr        dw MAXN dup(?)
    countArr         db 256 dup(0)

    
    choice           dw ?
    numCount         dw ?
    swapped          db ?
    passVar          db ?
    idxVar           dw ?

    
    ins_i            dw ?
    ins_j            dw ?
    ins_key          dw ?

    
    mg_i             dw ?
    mg_j             dw ?
    mg_k             dw ?

    
    partI            dw ?
    partPos          dw ?
    partPivot        dw ?

    ; ---------- Heapify helpers ----------
    hf_curr          dw ?
    hf_largest       dw ?
    hf_left          dw ?
    hf_right         dw ?

.CODE

; =========================
; Utility Procedures
; =========================

print_string PROC
    mov ah, 09h
    int 21h
    ret
print_string ENDP

print_char PROC
    mov ah, 02h
    int 21h
    ret
print_char ENDP

newline PROC
    push dx
    mov dx, OFFSET crlf
    call print_string
    pop dx
    ret
newline ENDP

; Read signed integer from keyboard
; Return value in AX
read_int PROC
    push bx
    push cx
    push dx
    push si

    xor bx, bx          ; result
    mov cx, 1           ; sign = +1

ri_loop:
    mov ah, 01h
    int 21h

    cmp al, '-'
    jne ri_check_enter
    cmp bx, 0
    jne ri_loop
    mov cx, -1
    jmp ri_loop

ri_check_enter:
    cmp al, 13
    je ri_done

    cmp al, '0'
    jb ri_loop
    cmp al, '9'
    ja ri_loop

    sub al, '0'
    mov ah, 0
    push ax

    mov ax, bx
    mov si, 10
    mul si             ; AX = BX * 10
    mov bx, ax

    pop ax
    add bx, ax
    jmp ri_loop

ri_done:
    mov ax, bx
    cmp cx, 1
    je ri_positive
    neg ax

ri_positive:
    pop si
    pop dx
    pop cx
    pop bx
    ret
read_int ENDP

; Print signed integer in AX
print_int PROC
    push ax
    push bx
    push cx
    push dx

    cmp ax, 8000h
    jne pi_not_min
    mov dx, OFFSET minIntMsg
    call print_string
    jmp pi_done

pi_not_min:
    cmp ax, 0
    jge pi_positive

    mov dl, '-'
    call print_char
    neg ax

pi_positive:
    cmp ax, 0
    jne pi_convert

    mov dl, '0'
    call print_char
    jmp pi_done

pi_convert:
    xor cx, cx
    mov bx, 10

pi_div_loop:
    xor dx, dx
    div bx
    push dx
    inc cx
    cmp ax, 0
    jne pi_div_loop

pi_print_loop:
    pop dx
    add dl, '0'
    call print_char
    loop pi_print_loop

pi_done:
    pop dx
    pop cx
    pop bx
    pop ax
    ret
print_int ENDP

input_array PROC
    push ax
    push cx
    push dx
    push si

    mov cx, numCount
    xor si, si

ia_loop:
    mov dx, OFFSET elemMsg
    call print_string
    call read_int
    mov arr[si], ax
    add si, 2
    loop ia_loop

    pop si
    pop dx
    pop cx
    pop ax
    ret
input_array ENDP

print_array PROC
    push ax
    push cx
    push dx
    push si

    mov cx, numCount
    cmp cx, 0
    je pa_done

    xor si, si

pa_loop:
    mov ax, arr[si]
    call print_int

    mov dl, ' '
    call print_char

    add si, 2
    loop pa_loop

pa_done:
    call newline

    pop si
    pop dx
    pop cx
    pop ax
    ret
print_array ENDP

; AX = n -> AX = floor(log2(n))
log2_ax PROC
    push bx
    xor bx, bx

    cmp ax, 1
    jle lg_done

lg_loop:
    shr ax, 1
    inc bx
    cmp ax, 1
    jg lg_loop

lg_done:
    mov ax, bx
    pop bx
    ret
log2_ax ENDP

; =========================
; Insertion Sort (subarray)
; params: push r, push l
; [bp+4]=l, [bp+6]=r
; =========================
insertion_sort_sub PROC
    push bp
    mov bp, sp
    push ax
    push bx
    push dx

    mov ax, [bp+4]
    inc ax
    mov ins_i, ax

is_outer:
    mov ax, ins_i
    cmp ax, [bp+6]
    jg is_done

    mov bx, ax
    shl bx, 1
    mov ax, arr[bx]
    mov ins_key, ax

    mov ax, ins_i
    dec ax
    mov ins_j, ax

is_inner:
    mov ax, ins_j
    cmp ax, [bp+4]
    jl is_place

    mov bx, ax
    shl bx, 1
    mov ax, arr[bx]
    cmp ax, ins_key
    jle is_place

    add bx, 2
    mov arr[bx], ax

    dec word ptr ins_j
    jmp is_inner

is_place:
    mov ax, ins_j
    inc ax
    shl ax, 1
    mov bx, ax
    mov ax, ins_key
    mov arr[bx], ax

    inc word ptr ins_i
    jmp is_outer

is_done:
    pop dx
    pop bx
    pop ax
    pop bp
    ret
insertion_sort_sub ENDP

insertion_sort_all PROC
    push ax
    mov ax, numCount
    cmp ax, 1
    jle isa_done
    dec ax
    push ax
    xor ax, ax
    push ax
    call insertion_sort_sub
    add sp, 4
isa_done:
    pop ax
    ret
insertion_sort_all ENDP

; =========================
; Bubble Sort
; =========================
bubble_sort PROC
    push ax
    push bx
    push cx
    push dx
    push si
    push di

    mov ax, numCount
    cmp ax, 1
    jle bs_done

    xor bx, bx                 ; pass = 0

bs_outer:
    mov ax, numCount
    dec ax
    cmp bx, ax
    jge bs_done

    mov byte ptr swapped, 0
    xor si, si

    mov cx, numCount
    dec cx
    sub cx, bx
    jle bs_check_swapped

bs_inner:
    mov ax, arr[si]
    mov di, si
    add di, 2

    cmp ax, arr[di]
    jle bs_no_swap

    mov dx, arr[di]
    mov arr[di], ax
    mov arr[si], dx
    mov byte ptr swapped, 1

bs_no_swap:
    add si, 2
    loop bs_inner

bs_check_swapped:
    cmp byte ptr swapped, 0
    je bs_done

    inc bx
    jmp bs_outer

bs_done:
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
bubble_sort ENDP

; =========================
; Selection Sort
; =========================
selection_sort PROC
    push ax
    push bx
    push cx
    push dx
    push si
    push di

    mov ax, numCount
    cmp ax, 1
    jle ss_done

    xor bx, bx                 ; i offset

ss_outer:
    mov dx, numCount
    dec dx
    shl dx, 1                  ; 2*(n-1)
    cmp bx, dx
    jge ss_done

    mov di, bx                 ; min offset = i
    mov si, bx
    add si, 2                  ; j offset = i + 2

ss_inner:
    mov cx, numCount
    shl cx, 1                  ; total bytes
    cmp si, cx
    jge ss_after_inner

    mov ax, arr[si]
    cmp ax, arr[di]
    jge ss_no_change
    mov di, si

ss_no_change:
    add si, 2
    jmp ss_inner

ss_after_inner:
    cmp di, bx
    je ss_next

    mov ax, arr[bx]
    mov dx, arr[di]
    mov arr[bx], dx
    mov arr[di], ax

ss_next:
    add bx, 2
    jmp ss_outer

ss_done:
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
selection_sort ENDP

; =========================
; Merge Sort
; =========================

; params: push r, push l
; [bp+4]=l, [bp+6]=r
merge_sort PROC
    push bp
    mov bp, sp
    push ax
    push bx
    push dx

    mov ax, [bp+4]
    cmp ax, [bp+6]
    jge ms_done

    mov bx, [bp+4]
    add bx, [bp+6]
    shr bx, 1                  ; m

    ; left
    push bx
    mov ax, [bp+4]
    push ax
    call merge_sort
    add sp, 4

    ; right
    mov dx, [bp+6]
    mov ax, bx
    inc ax
    push dx
    push ax
    call merge_sort
    add sp, 4

    ; merge(l, m, r)
    mov dx, [bp+6]
    mov ax, [bp+4]
    push dx
    push bx
    push ax
    call merge_proc
    add sp, 6

ms_done:
    pop dx
    pop bx
    pop ax
    pop bp
    ret
merge_sort ENDP

; params: push r, push m, push l
; [bp+4]=l, [bp+6]=m, [bp+8]=r
merge_proc PROC
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push dx
    push si
    push di

    mov ax, [bp+4]
    mov mg_i, ax

    mov ax, [bp+6]
    inc ax
    mov mg_j, ax

    mov ax, [bp+4]
    mov mg_k, ax

mg_main:
    mov ax, mg_i
    cmp ax, [bp+6]
    jg mg_copy_right

    mov ax, mg_j
    cmp ax, [bp+8]
    jg mg_copy_left

    mov bx, mg_i
    shl bx, 1
    mov ax, arr[bx]

    mov si, mg_j
    shl si, 1
    cmp ax, arr[si]
    jle mg_take_left

    mov di, mg_k
    shl di, 1
    mov dx, arr[si]
    mov temp[di], dx

    inc word ptr mg_j
    inc word ptr mg_k
    jmp mg_main

mg_take_left:
    mov di, mg_k
    shl di, 1
    mov temp[di], ax

    inc word ptr mg_i
    inc word ptr mg_k
    jmp mg_main

mg_copy_left:
    mov ax, mg_i
    cmp ax, [bp+6]
    jg mg_back_copy

    mov bx, mg_i
    shl bx, 1
    mov dx, arr[bx]

    mov di, mg_k
    shl di, 1
    mov temp[di], dx

    inc word ptr mg_i
    inc word ptr mg_k
    jmp mg_copy_left

mg_copy_right:
    mov ax, mg_j
    cmp ax, [bp+8]
    jg mg_back_copy

    mov bx, mg_j
    shl bx, 1
    mov dx, arr[bx]

    mov di, mg_k
    shl di, 1
    mov temp[di], dx

    inc word ptr mg_j
    inc word ptr mg_k
    jmp mg_copy_right

mg_back_copy:
    mov cx, [bp+4]

mg_back_loop:
    cmp cx, [bp+8]
    jg mg_done

    mov bx, cx
    shl bx, 1
    mov ax, temp[bx]
    mov arr[bx], ax

    inc cx
    jmp mg_back_loop

mg_done:
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    ret
merge_proc ENDP

merge_sort_all PROC
    push ax
    mov ax, numCount
    cmp ax, 1
    jle msa_done
    dec ax
    push ax
    xor ax, ax
    push ax
    call merge_sort
    add sp, 4
msa_done:
    pop ax
    ret
merge_sort_all ENDP

; =========================
; Partition for Quick/MQI
; params: push r, push l
; [bp+4]=l, [bp+6]=r
; return p in AX
; =========================
partition_proc PROC
    push bp
    mov bp, sp
    push bx
    push cx
    push dx
    push si

    mov bx, [bp+6]
    shl bx, 1
    mov ax, arr[bx]
    mov partPivot, ax

    mov ax, [bp+4]
    dec ax
    mov partI, ax

    mov cx, [bp+4]             ; j = l

pp_loop:
    mov ax, cx
    cmp ax, [bp+6]
    jge pp_after

    mov si, cx
    shl si, 1
    mov ax, arr[si]
    cmp ax, partPivot
    jg pp_next

    inc word ptr partI
    mov bx, partI
    shl bx, 1

    mov dx, arr[bx]
    mov arr[bx], ax
    mov arr[si], dx

pp_next:
    inc cx
    jmp pp_loop

pp_after:
    mov ax, partI
    inc ax
    mov partPos, ax

    mov bx, ax
    shl bx, 1
    mov si, [bp+6]
    shl si, 1

    mov ax, arr[bx]
    mov dx, arr[si]
    mov arr[bx], dx
    mov arr[si], ax

    mov ax, partPos

    pop si
    pop dx
    pop cx
    pop bx
    pop bp
    ret
partition_proc ENDP

; =========================
; Quick Sort
; params: push r, push l
; =========================
quick_sort PROC
    push bp
    mov bp, sp
    push ax
    push bx

    mov ax, [bp+4]
    cmp ax, [bp+6]
    jge qs_done

    mov ax, [bp+6]
    push ax
    mov ax, [bp+4]
    push ax
    call partition_proc
    add sp, 4

    push ax                    ; save p

    dec ax                     ; p - 1
    push ax
    mov ax, [bp+4]
    push ax
    call quick_sort
    add sp, 4

    pop bx                     ; p

    mov ax, [bp+6]
    push ax
    mov ax, bx
    inc ax                     ; p + 1
    push ax
    call quick_sort
    add sp, 4

qs_done:
    pop bx
    pop ax
    pop bp
    ret
quick_sort ENDP

quick_sort_all PROC
    push ax
    mov ax, numCount
    cmp ax, 1
    jle qsa_done
    dec ax
    push ax
    xor ax, ax
    push ax
    call quick_sort
    add sp, 4
qsa_done:
    pop ax
    ret
quick_sort_all ENDP

; =========================
; Heap Sort
; =========================

; params: push heapSize, push i
; [bp+4]=i, [bp+6]=heapSize
heapify PROC
    push bp
    mov bp, sp
    push ax
    push bx
    push dx
    push di

    mov ax, [bp+4]
    mov hf_curr, ax

hf_loop:
    mov ax, hf_curr
    mov hf_largest, ax

    mov ax, hf_curr
    shl ax, 1
    inc ax
    mov hf_left, ax

    mov ax, hf_left
    inc ax
    mov hf_right, ax

    mov ax, hf_left
    cmp ax, [bp+6]
    jge hf_check_right

    mov bx, hf_left
    shl bx, 1
    mov ax, arr[bx]

    mov di, hf_largest
    shl di, 1
    cmp ax, arr[di]
    jle hf_check_right

    mov ax, hf_left
    mov hf_largest, ax

hf_check_right:
    mov ax, hf_right
    cmp ax, [bp+6]
    jge hf_compare_done

    mov bx, hf_right
    shl bx, 1
    mov ax, arr[bx]

    mov di, hf_largest
    shl di, 1
    cmp ax, arr[di]
    jle hf_compare_done

    mov ax, hf_right
    mov hf_largest, ax

hf_compare_done:
    mov ax, hf_largest
    cmp ax, hf_curr
    je hf_done

    mov bx, hf_curr
    shl bx, 1
    mov di, hf_largest
    shl di, 1

    mov ax, arr[bx]
    mov dx, arr[di]
    mov arr[bx], dx
    mov arr[di], ax

    mov ax, hf_largest
    mov hf_curr, ax
    jmp hf_loop

hf_done:
    pop di
    pop dx
    pop bx
    pop ax
    pop bp
    ret
heapify ENDP

heap_sort PROC
    push ax
    push bx
    push si
    push dx

    mov ax, numCount
    cmp ax, 1
    jle hs_done

    mov bx, ax
    shr bx, 1
    cmp bx, 0
    je hs_extract_phase
    dec bx

hs_build_loop:
    mov ax, numCount
    push ax
    mov ax, bx
    push ax
    call heapify
    add sp, 4

    cmp bx, 0
    je hs_extract_phase
    dec bx
    jmp hs_build_loop

hs_extract_phase:
    mov bx, numCount
    dec bx

hs_extract_loop:
    cmp bx, 0
    jle hs_done

    mov si, bx
    shl si, 1

    mov ax, arr[0]
    mov dx, arr[si]
    mov arr[0], dx
    mov arr[si], ax

    mov ax, bx
    push ax
    xor ax, ax
    push ax
    call heapify
    add sp, 4

    dec bx
    jmp hs_extract_loop

hs_done:
    pop dx
    pop si
    pop bx
    pop ax
    ret
heap_sort ENDP

; =========================
; Radix Sort (signed 16-bit)
; 2 passes: low byte, high byte after XOR 8000h
; =========================
radix_sort PROC
    push ax
    push bx
    push cx
    push dx
    push si
    push di

    mov ax, numCount
    cmp ax, 1
    jle rs_done

    mov byte ptr passVar, 0

rs_pass_loop:
    ; clear countArr[256]
    lea di, countArr
    mov cx, 256
    xor al, al
    rep stosb

    ; count frequencies
    mov cx, numCount
    xor si, si

rs_count_loop:
    mov ax, arr[si]
    xor ax, 8000h

    cmp byte ptr passVar, 0
    jne rs_use_high

    mov bl, al
    jmp rs_have_key

rs_use_high:
    mov bl, ah

rs_have_key:
    xor bh, bh
    inc byte ptr countArr[bx]

    add si, 2
    loop rs_count_loop

    ; prefix sums
    lea si, countArr
    inc si
    mov cx, 255
    mov al, countArr[0]

rs_prefix_loop:
    mov dl, [si]
    add dl, al
    mov [si], dl
    mov al, dl
    inc si
    loop rs_prefix_loop

    ; stable distribute from end
    mov ax, numCount
    dec ax
    mov idxVar, ax

rs_dist_loop:
    mov ax, idxVar
    cmp ax, 0FFFFh
    je rs_copy_back

    mov bx, ax
    shl bx, 1
    mov ax, arr[bx]

    mov cx, ax
    xor cx, 8000h

    cmp byte ptr passVar, 0
    jne rs_dist_high

    mov dl, cl
    jmp rs_dist_key_ok

rs_dist_high:
    mov dl, ch

rs_dist_key_ok:
    xor dh, dh
    mov si, dx

    dec byte ptr countArr[si]
    mov bl, countArr[si]
    xor bh, bh
    shl bx, 1
    mov outputArr[bx], ax

    dec word ptr idxVar
    jmp rs_dist_loop

rs_copy_back:
    mov cx, numCount
    xor si, si

rs_copy_loop:
    mov ax, outputArr[si]
    mov arr[si], ax
    add si, 2
    loop rs_copy_loop

    inc byte ptr passVar
    cmp byte ptr passVar, 2
    jl rs_pass_loop

rs_done:
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
radix_sort ENDP

; =========================
; MQI Sort
; params for recursive proc:
; push imb, push depth, push r, push l
; [bp+4]=l, [bp+6]=r, [bp+8]=depth, [bp+10]=imb
; =========================
mqi_rec PROC
    push bp
    mov bp, sp
    sub sp, 6              ; [bp-2]=p, [bp-4]=nextImb, [bp-6]=depth2
    push ax
    push bx
    push cx
    push dx

    mov ax, [bp+4]
    cmp ax, [bp+6]
    jge mqi_done

    ; size = r - l + 1
    mov ax, [bp+6]
    sub ax, [bp+4]
    inc ax
    cmp ax, K
    jg mqi_check_depth

    ; insertion sort fallback for small subarray
    mov ax, [bp+6]
    push ax
    mov ax, [bp+4]
    push ax
    call insertion_sort_sub
    add sp, 4
    jmp mqi_done

mqi_check_depth:
    mov ax, [bp+8]
    cmp ax, 0
    jle mqi_merge_now

    mov ax, [bp+10]
    cmp ax, IMB_LIMIT
    jl mqi_do_partition

mqi_merge_now:
    mov ax, [bp+6]
    push ax
    mov ax, [bp+4]
    push ax
    call merge_sort
    add sp, 4
    jmp mqi_done

mqi_do_partition:
    mov ax, [bp+6]
    push ax
    mov ax, [bp+4]
    push ax
    call partition_proc
    add sp, 4
    mov [bp-2], ax             ; p

    ; leftSize = p - l
    mov bx, [bp-2]
    sub bx, [bp+4]

    ; rightSize = r - p
    mov cx, [bp+6]
    sub cx, [bp-2]

    ; smaller in AX, larger in DX
    mov ax, bx
    mov dx, cx
    cmp ax, dx
    jle mqi_sizes_ok
    xchg ax, dx

mqi_sizes_ok:
    cmp dx, 0
    je mqi_balanced

    ; if smaller * 5 < larger  => imbalanced
    mov bx, ax
    shl bx, 1
    shl bx, 1
    add bx, ax
    cmp bx, dx
    jl mqi_imbalanced

mqi_balanced:
    mov word ptr [bp-4], 0
    jmp mqi_set_depth

mqi_imbalanced:
    mov ax, [bp+10]
    inc ax
    mov [bp-4], ax

mqi_set_depth:
    mov ax, [bp+8]
    dec ax
    mov [bp-6], ax

    ; left recursion: mqi(l, p-1, depth2, nextImb)
    mov ax, [bp-4]
    push ax
    mov ax, [bp-6]
    push ax
    mov ax, [bp-2]
    dec ax
    push ax
    mov ax, [bp+4]
    push ax
    call mqi_rec
    add sp, 8

    ; right recursion: mqi(p+1, r, depth2, nextImb)
    mov ax, [bp-4]
    push ax
    mov ax, [bp-6]
    push ax
    mov ax, [bp+6]
    push ax
    mov ax, [bp-2]
    inc ax
    push ax
    call mqi_rec
    add sp, 8

mqi_done:
    pop dx
    pop cx
    pop bx
    pop ax
    mov sp, bp
    pop bp
    ret
mqi_rec ENDP

mqi_sort_all PROC
    push ax
    push bx
    push dx

    mov ax, numCount
    cmp ax, 1
    jle mqi_all_done

    mov ax, numCount
    call log2_ax
    shl ax, 1                  ; depthLimit = 2 * floor(log2(n))
    mov dx, ax

    mov ax, numCount
    dec ax                     ; r = n - 1

    xor bx, bx                 ; zero
    push bx                    ; imb = 0
    push dx                    ; depth
    push ax                    ; r
    push bx                    ; l = 0
    call mqi_rec
    add sp, 8

mqi_all_done:
    pop dx
    pop bx
    pop ax
    ret
mqi_sort_all ENDP

; =========================
; MAIN
; =========================
MAIN PROC
    mov ax, @DATA
    mov ds, ax
    mov es, ax

main_menu:
    mov dx, OFFSET menuTxt
    call print_string

    mov dx, OFFSET choiceMsg
    call print_string
    call read_int
    mov choice, ax

    cmp ax, 9
    je exit_program

    cmp ax, 1
    jl invalid_choice
    cmp ax, 9
    jg invalid_choice

    mov dx, OFFSET countMsg
    call print_string
    call read_int
    mov numCount, ax

    cmp ax, 1
    jl invalid_count
    cmp ax, MAXN
    jg invalid_count

    mov dx, OFFSET inputMsg
    call print_string
    call input_array

    mov dx, OFFSET origMsg
    call print_string
    call print_array

    mov ax, choice
    cmp ax, 1
    je do_merge
    cmp ax, 2
    je do_quick
    cmp ax, 3
    je do_insert
    cmp ax, 4
    je do_bubble
    cmp ax, 5
    je do_select
    cmp ax, 6
    je do_heap
    cmp ax, 7
    je do_radix
    cmp ax, 8
    je do_mqi
    jmp main_menu

do_merge:
    call merge_sort_all
    mov dx, OFFSET sortedMergeMsg
    jmp show_sorted

do_quick:
    call quick_sort_all
    mov dx, OFFSET sortedQuickMsg
    jmp show_sorted

do_insert:
    call insertion_sort_all
    mov dx, OFFSET sortedInsertMsg
    jmp show_sorted

do_bubble:
    call bubble_sort
    mov dx, OFFSET sortedBubbleMsg
    jmp show_sorted

do_select:
    call selection_sort
    mov dx, OFFSET sortedSelectMsg
    jmp show_sorted

do_heap:
    call heap_sort
    mov dx, OFFSET sortedHeapMsg
    jmp show_sorted

do_radix:
    call radix_sort
    mov dx, OFFSET sortedRadixMsg
    jmp show_sorted

do_mqi:
    call mqi_sort_all
    mov dx, OFFSET sortedMQIMsg
    jmp show_sorted

show_sorted:
    call print_string
    call print_array
    jmp main_menu

invalid_choice:
    mov dx, OFFSET invalidChoiceMsg
    call print_string
    jmp main_menu

invalid_count:
    mov dx, OFFSET invalidCountMsg
    call print_string
    jmp main_menu

exit_program:
    mov dx, OFFSET exitMsg
    call print_string

    mov ah, 4Ch
    int 21h
MAIN ENDP

END MAIN