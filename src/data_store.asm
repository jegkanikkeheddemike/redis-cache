
global init_store
global store_value
global get_value
global delete_value
global flush_db

%include "src/resp_headers.asm"

section .data
    not_found db "$-1",13,10,0
    del_one db ":1",13,10,0
    del_zero db ":0",13,10,0
    flush_ok db "+OK",13,10,0

section .bss
    data_buffer resb 1048576
    write_pointer resq 1
    data_count resq 1
    get_response_buffer resb 1048576
    integer_value_buffer resb 32
section .text

; ------------------------------------------------------------
; init_store
; ------------------------------------------------------------

init_store:
    mov qword [rel write_pointer], 0
    mov qword [rel data_count], 0
    ret


; ------------------------------------------------------------
; store_value
; RSI = command RespValue*
;
; Expected command:
; ["SET", key, value]
;
; Entries are stored as:
; [valid byte][key\0][value\0]
; ------------------------------------------------------------

store_value:
    push rbx
    push r12
    push r13
    push r14
    push r15

    ; Get array of RespValue pointers
    mov rax, [rsi + RespValue.data]
    mov rax, [rax + RespArray.values]

    ; Get key
    mov rbx, [rax + 8]
    mov rbx, [rbx + RespValue.data]
    mov r12, [rbx + RespBulkString.data]
    mov r13, [rbx + RespBulkString.len]

    ; Get value
    mov rbx, [rax + 16]
    mov rbx, [rbx + RespValue.data]
    mov r14, [rbx + RespBulkString.data]
    mov r15, [rbx + RespBulkString.len]

    ; Find an existing entry with the same key
    lea rbx, [rel data_buffer]
    mov rcx, [rel write_pointer]

.find_loop:
    test rcx, rcx
    jz .append

    ; RBX points to current entry
    cmp byte [rbx], 1
    jne .next_entry

    ; Compare key bytes
    lea r8, [rbx + 1]
    xor r9, r9

.compare_key:
    cmp r9, r13
    je .check_key_end

    mov al, [r8 + r9]
    cmp al, [r12 + r9]
    jne .next_entry

    inc r9
    jmp .compare_key

.check_key_end:
    cmp byte [r8 + r9], 0
    jne .next_entry

    ; Same key: invalidate old entry
    mov byte [rbx], 0
    dec qword [rel data_count]
    jmp .append

.next_entry:
    ; Move to next entry:
    ; 1 valid byte + key + null + value + null
    lea rdi, [rbx + 1]

.skip_key:
    cmp byte [rdi], 0
    je .skip_value_start
    inc rdi
    jmp .skip_key

.skip_value_start:
    inc rdi

.skip_value:
    cmp byte [rdi], 0
    je .next_entry_done
    inc rdi
    jmp .skip_value

.next_entry_done:
    inc rdi

    mov rax, rdi
    sub rax, rbx
    sub rcx, rax
    mov rbx, rdi
    jmp .find_loop

.append:
    ; Append new entry at write_pointer
    lea rbx, [rel data_buffer]
    add rbx, [rel write_pointer]

    ; Valid byte
    mov byte [rbx], 1
    inc rbx

    ; Copy key
    mov rsi, r12
    mov rdi, rbx
    mov rcx, r13
    rep movsb

    ; Null terminate key
    mov byte [rdi], 0
    inc rdi

    ; Copy value
    mov rsi, r14
    mov rcx, r15
    rep movsb

    ; Null terminate value
    mov byte [rdi], 0
    inc rdi

    ; Update write_pointer
    lea rbx, [rel data_buffer]
    sub rdi, rbx
    mov [rel write_pointer], rdi

    inc qword [rel data_count]

    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret


; ------------------------------------------------------------
; get_value
; RSI = command RespValue*
; RAX = pointer to RESP response
;
; Expected command:
; ["GET", key]
; ------------------------------------------------------------

get_value:
    push rbx
    push r12
    push r13
    push r14
    push r15

    ; Return null if store is empty
    cmp qword [rel data_count], 0
    je .not_found

    ; Get key from command
    mov rax, [rsi + RespValue.data]
    mov rax, [rax + RespArray.values]
    mov rbx, [rax + 8]
    mov rbx, [rbx + RespValue.data]

    mov r12, [rbx + RespBulkString.data]
    mov r13, [rbx + RespBulkString.len]

    ; Iterate over entries
    lea rbx, [rel data_buffer]
    mov r14, [rel write_pointer]

.find_loop:
    test r14, r14
    jz .not_found

    cmp byte [rbx], 1
    jne .next_entry

    ; Compare key
    lea r8, [rbx + 1]
    xor r9, r9

.compare_key:
    cmp r9, r13
    je .check_key_end

    mov al, [r8 + r9]
    cmp al, [r12 + r9]
    jne .next_entry

    inc r9
    jmp .compare_key

.check_key_end:
    cmp byte [r8 + r9], 0
    jne .next_entry

    ; Key matches. Find value.
    lea r15, [r8 + r13 + 1]

    ; Calculate value length
    xor rcx, rcx

.value_length:
    cmp byte [r15 + rcx], 0
    je .found

    inc rcx
    jmp .value_length

.found:
    ; Build RESP bulk string:
    ; $<length>\r\n<value>\r\n

    lea rdi, [rel get_response_buffer]

    mov byte [rdi], '$'
    inc rdi

    mov rax, rcx
    call write_decimal

    mov byte [rdi], 13
    inc rdi
    mov byte [rdi], 10
    inc rdi

    ; Copy value
    mov rsi, r15
    rep movsb

    ; Append CRLF and null terminator
    mov byte [rdi], 13
    inc rdi
    mov byte [rdi], 10
    inc rdi
    mov byte [rdi], 0

    lea rax, [rel get_response_buffer]
    jmp .done

.next_entry:
    ; Skip valid byte, key, and value
    lea rdi, [rbx + 1]

.skip_key:
    cmp byte [rdi], 0
    je .skip_value_start
    inc rdi
    jmp .skip_key

.skip_value_start:
    inc rdi

.skip_value:
    cmp byte [rdi], 0
    je .next_entry_done
    inc rdi
    jmp .skip_value

.next_entry_done:
    inc rdi

    mov rax, rdi
    sub rax, rbx
    sub r14, rax
    mov rbx, rdi
    jmp .find_loop

.not_found:
    lea rax, [rel not_found]

.done:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret


; ------------------------------------------------------------
; write_decimal
; RAX = unsigned integer
; RDI = destination
; Returns RDI pointing after written digits
; ------------------------------------------------------------

write_decimal:
    mov r8, 10
    xor r9, r9

    ; Convert digits in reverse order onto the stack
.convert:
    xor rdx, rdx
    div r8
    push rdx
    inc r9

    test rax, rax
    jnz .convert

    ; Write digits in correct order
.write:
    pop rdx
    add dl, '0'
    mov [rdi], dl
    inc rdi
    dec r9
    jnz .write

    ret



; ------------------------------------------------------------
; delete_value
; RSI = command RespValue*
;
; Expected command:
; ["DEL", key]
;
; Returns:
; :1\r\n if deleted
; :0\r\n if not found
; ------------------------------------------------------------

delete_value:
    push rbx
    push r12
    push r13
    push r14
    push r15

    ; Get key
    mov rax, [rsi + RespValue.data]
    mov rax, [rax + RespArray.values]

    mov rbx, [rax + 8]
    mov rbx, [rbx + RespValue.data]

    mov r12, [rbx + RespBulkString.data]
    mov r13, [rbx + RespBulkString.len]

    ; Start searching
    lea rbx, [rel data_buffer]
    mov r14, [rel write_pointer]

.find_loop:
    test r14, r14
    jz .not_found

    cmp byte [rbx], 1
    jne .next_entry

    ; Compare key
    lea r8, [rbx + 1]
    xor r9, r9

.compare_key:
    cmp r9, r13
    je .check_key_end

    mov al, [r8 + r9]
    cmp al, [r12 + r9]
    jne .next_entry

    inc r9
    jmp .compare_key

.check_key_end:
    cmp byte [r8 + r9], 0
    jne .next_entry

    ; Found: invalidate entry
    mov byte [rbx], 0
    dec qword [rel data_count]

    lea rax, [rel del_one]
    jmp .done

.next_entry:
    ; Skip valid byte, key, and value
    lea rdi, [rbx + 1]

.skip_key:
    cmp byte [rdi], 0
    je .skip_value_start
    inc rdi
    jmp .skip_key

.skip_value_start:
    inc rdi

.skip_value:
    cmp byte [rdi], 0
    je .next_entry_done
    inc rdi
    jmp .skip_value

.next_entry_done:
    inc rdi

    ; Calculate entry size
    mov rax, rdi
    sub rax, rbx

    sub r14, rax
    mov rbx, rdi
    jmp .find_loop

.not_found:
    lea rax, [rel del_zero]

.done:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

flush_db:
    mov qword [rel write_pointer], 0
    mov qword [rel data_count], 0

    lea rax, [rel flush_ok]
    ret
