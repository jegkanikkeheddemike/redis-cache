global print

section .text

; rsi = buffer address, rdx = number of bytes
print:
    mov rax, 1              ; sys_write
    mov rdi, 1              ; stdout
    syscall
    ret