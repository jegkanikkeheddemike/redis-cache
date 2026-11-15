global str_starts_with
global str_len
global print_len
global print_null

section .text

; rsi = buffer address, rdx = number of bytes
print_len:
    mov rax, 1              ; sys_write
    mov rdi, 1              ; stdout
    syscall
    ret

print_null:
    ; rsi = string address
    mov rdi, rsi
    call str_len
    mov rdx, rax
    call print_len
    ret

str_starts_with:
    ; rdi = pointer to first string
    ; rsi = pointer to second string, which is allowed to be shorter
    ; returns 0 if equal, 1 if not equal

    mov r8, 0 ;index

    .cmp_loop:
        mov r9b , [rdi, r8] ; load byte from first string
        mov r10b, [rsi, r8] ; load byte from second string
        add r8, 1 ; increment index

        cmp r10b, 0 ; check for null terminator on the string allowed to be shorter
        je .end_of_string


        cmp r9b, r10b
        jne .not_equal

        cmp r9b, 0 ; check for null terminator on the first string
        jne .cmp_loop
        
        
        mov rax, 0
        ret

        .not_equal:
            mov rax, 1
            ret

        .end_of_string:
            mov rax, 0
            ret


str_len:
    ; rdi = pointer to string
    ; returns length of string in rax

    mov rax, 0 ; length counter

    .len_loop:
        mov r8b, [rdi + rax] ; load byte from string
        cmp r8b, 0 ; check for null terminator
        je .done

        add rax, 1 ; increment length counter
        jmp .len_loop

    .done:
        ret