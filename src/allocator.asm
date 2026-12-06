global malloc
global reset_heap

section .bss
    align 8
    allocation_buffer resb 1048576 ; 1MB
    allocation_pointer resq 1

section .text

malloc:
    ; rdi = size
    ; rax = allocated pointer

    add rdi, 7
    and rdi, -8

    mov rax, [rel allocation_pointer]
    lea rax, [rel allocation_buffer + rax]

    add [rel allocation_pointer], rdi

    ret
reset_heap:
    mov qword [rel allocation_pointer], 0
    ret