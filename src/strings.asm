global str_len
global print_len
global print_null
global read_int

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