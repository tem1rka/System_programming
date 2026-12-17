format ELF64
public main
public sum_series
extrn exp
extrn printf

section '.text' executable
main:
    push rbp
    push r12
    push r13
    finit
    mov rdi, heading
    xor eax, eax
    call printf
    xor r12d, r12d
.x:
    xor r13d, r13d
.eps:
    movq xmm0, [arguments+r12*8]
    movq xmm1, [tolerances+r13*8]
    call sum_series
    test rax, rax
    js .error
    mov rsi, rax
    movq xmm0, [argument]
    movq xmm1, [tolerance]
    movq xmm2, [partial]
    movq xmm3, [absolute_error]
    mov rdi, row_format
    mov eax, 4
    call printf
    inc r13
    cmp r13, 3
    jb .eps
    inc r12
    cmp r12, 7
    jb .x
    xor eax, eax
    jmp .return
.error:
    mov eax, 1
.return:
    pop r13
    pop r12
    pop rbp
    ret

; XMM0 = x, XMM1 = eps. XMM0 = сумма, RAX = число членов (включая 1).
; Абсолютная погрешность относительно (1+2*x*x)*exp(x*x).
sum_series:
    sub rsp, 8
    movq [argument], xmm0
    movq [tolerance], xmm1
    fld qword [argument]
    fmul qword [argument]
    fstp qword [square]
    movq xmm0, [square]
    call exp
    movq [reference], xmm0
    fld qword [square]
    fadd st0, st0
    fadd qword [one]
    fmul qword [reference]
    fstp qword [reference]
    mov rax, [one]
    mov [partial], rax
    mov [power_term], rax
    mov r8d, 1
.check:
    fld qword [partial]
    fsub qword [reference]
    fabs
    fstp qword [absolute_error]
    movq xmm0, [absolute_error]
    movq xmm1, [tolerance]
    cmplesd xmm0, xmm1
    movq rax, xmm0
    test rax, rax
    jnz .done
    cmp r8, 1000
    jae .limit
    ; p_n = p_(n-1)*x*x/n; очередное слагаемое = (2*n+1)*p_n.
    mov [index_value], r8
    fld qword [power_term]
    fmul qword [square]
    fidiv dword [index_value]
    fstp qword [power_term]
    mov rax, r8
    add rax, rax
    inc rax
    mov [index_value], rax
    fild qword [index_value]
    fmul qword [power_term]
    fadd qword [partial]
    fstp qword [partial]
    inc r8
    jmp .check
.limit:
    mov r8, -1
.done:
    mov rax, r8
    movq xmm0, [partial]
    add rsp, 8
    ret

section '.data' writable
heading db '     x        eps  terms              sum      abs.error',10,0
row_format db '%6.2f %10.0e %6lu %18.12f %12.3e',10,0
arguments dq -2.0,-1.0,-0.5,0.0,0.5,1.0,2.0
tolerances dq 1.0e-3,1.0e-6,1.0e-9
one dq 1.0
section '.bss' writable
argument rq 1
tolerance rq 1
square rq 1
reference rq 1
partial rq 1
power_term rq 1
absolute_error rq 1
index_value rq 1
