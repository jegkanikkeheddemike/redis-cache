global malloc
global reset_heap

section .bss
    allocation_buffer resb 1048576 ; 1MB
    allocation_pointer resq 1

section .text

malloc:
    ; rdi = size of allocation
    ; rax = allocated pointer

    mov rax, [rel allocation_pointer]
    lea rax, [rel allocation_buffer + rax]

    add [rel allocation_pointer], rdi

    ret

reset_heap:
    mov qword [rel allocation_pointer], 0
    ret