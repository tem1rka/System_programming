; Вариант 11: 716 чисел, 4 потока clone, массив и стеки в куче brk.
format ELF64
public _start
N = 716
BYTES = N*4
STACK_SIZE = 16384
HEAP_SIZE = BYTES*2+STACK_SIZE*4
; CLONE_VM|FS|FILES|SIGHAND|THREAD|SYSVSEM|PARENT_SETTID|CHILD_CLEARTID
FLAGS = 350F00h
section '.data' writable
names dq name5, nameprime, namedigit, namemedian
name5 db 'multiples_of_5 = ',0
nameprime db 'prime_count = ',0
namedigit db 'most_frequent_digit = ',0
namemedian db 'median_rounded = ',0
finished db 'all_threads_finished',10
finished_len = $-finished
message db 'workers: allocation, random input or I/O error',10
message_len = $-message
section '.bss' writable
base rq 1
sorted rq 1
tids rd 4
frequency rq 10
section '.text' executable
_start:
    cmp qword [rsp], 2
    ja fatal
    xor edi, edi
    mov eax, 12
    syscall
    mov [base], rax
    lea rdi, [rax+HEAP_SIZE]
    mov eax, 12
    syscall
    cmp rax, rdi
    jne fatal
    mov rax, [base]
    add rax, BYTES
    mov [sorted], rax

    mov rsi, [base]
    mov edx, BYTES
.random:
    mov eax, 318               ; getrandom
    mov rdi, rsi              ; буфер
    mov rsi, rdx              ; сколько осталось
    xor edx, edx
    syscall
    cmp rax, -4
    je .restore_random
    test rax, rax
    jle fatal
    add rdi, rax
    sub rsi, rax
    jz .normalize
.restore_random:
    mov rdx, rsi
    mov rsi, rdi
    jmp .random
.normalize:
    mov rsi, [base]
    xor ecx, ecx
    mov ebx, 10000
.number:
    mov eax, [rsi+rcx*4]
    xor edx, edx
    div ebx
    mov [rsi+rcx*4], edx        ; значения 0..9999
    inc ecx
    cmp ecx, N
    jb .number

    ; Необязательный новый файл — копия исходного массива для проверки.
    cmp qword [rsp], 2
    jne .spawn_begin
    mov rdi, [rsp+16]
    mov esi, 193               ; O_WRONLY|O_CREAT|O_EXCL
    mov edx, 644o
    mov eax, 2
    syscall
    test rax, rax
    js fatal
    mov rdi, rax
    mov rsi, [base]
    mov edx, BYTES
.dump:
    mov eax, 1
    syscall
    cmp rax, -4
    je .dump
    test rax, rax
    jle fatal
    add rsi, rax
    sub rdx, rax
    jnz .dump
    mov eax, 3
    syscall
    test rax, rax
    js fatal
.spawn_begin:
    xor r12d, r12d             ; каждый поток получает свой номер
.spawn:
    mov edi, FLAGS
    mov rsi, r12
    inc rsi
    imul rsi, STACK_SIZE
    add rsi, [base]
    add rsi, BYTES*2           ; отдельный стек в куче
    lea rdx, [tids+r12*4]
    mov r10, rdx              ; ядро обнулит TID и разбудит futex при выходе
    xor r8d, r8d
    mov eax, 56               ; raw clone, не библиотечная обёртка
    syscall
    test rax, rax
    js fatal
    jz thread_entry
    inc r12
    cmp r12, 4
    jb .spawn

    xor r12d, r12d
.join:
    lea rdi, [tids+r12*4]
    mov edx, [rdi]
    test edx, edx
    jz .next_join
    mov eax, 202              ; FUTEX_WAIT: спим, пока поток не завершится
    xor esi, esi
    xor r10d, r10d
    syscall
    cmp rax, -11              ; значение уже изменилось
    je .join
    cmp rax, -4
    je .join
    test rax, rax
    js fatal
    jmp .join
.next_join:
    inc r12
    cmp r12, 4
    jb .join
    mov rdi, [base]
    mov eax, 12               ; освобождаем кучу после завершения всех потоков
    syscall
    mov eax, 1
    mov edi, 1
    mov rsi, finished
    mov edx, finished_len
    syscall
    xor edi, edi
    mov eax, 231
    syscall

thread_entry:
    mov r13, [base]
    cmp r12, 0
    je count5
    cmp r12, 1
    je primes
    cmp r12, 2
    je common_digit
    jmp median

count5:
    xor r14d, r14d
    xor r15d, r15d
    mov ebx, 5
.loop:
    mov eax, [r13+r14*4]
    xor edx, edx
    div ebx
    test edx, edx
    jnz .next
    inc r15
.next:
    inc r14
    cmp r14, N
    jb .loop
    mov rax, r15
    jmp report

primes:
    xor r14d, r14d
    xor r15d, r15d
.loop:
    mov r8d, [r13+r14*4]
    cmp r8d, 2
    jb .next
    mov ebx, 2
.divisor:
    mov eax, ebx
    imul eax, ebx
    cmp eax, r8d
    ja .prime
    mov eax, r8d
    xor edx, edx
    div ebx
    test edx, edx
    jz .next
    inc ebx
    jmp .divisor
.prime:
    inc r15
.next:
    inc r14
    cmp r14, N
    jb .loop
    mov rax, r15
    jmp report

common_digit:
    xor r14d, r14d
    mov ebx, 10
.number:
    mov eax, [r13+r14*4]
.digit:
    xor edx, edx
    div ebx
    inc qword [frequency+rdx*8]
    test eax, eax
    jnz .digit
    inc r14
    cmp r14, N
    jb .number
    xor eax, eax
    mov edx, 1
.maximum:
    mov rcx, [frequency+rdx*8]
    cmp rcx, [frequency+rax*8]
    jbe .next
    mov eax, edx
.next:
    inc edx
    cmp edx, 10
    jb .maximum
    jmp report               ; при равенстве частот — меньшая цифра

median:
    mov rdi, [sorted]
    xor ecx, ecx
.copy:
    mov eax, [r13+rcx*4]
    mov [rdi+rcx*4], eax
    inc ecx
    cmp ecx, N
    jb .copy
    mov r8d, N-1
.pass:
    xor ecx, ecx
.pair:
    mov eax, [rdi+rcx*4]
    mov edx, [rdi+rcx*4+4]
    cmp eax, edx
    jbe .next
    mov [rdi+rcx*4], edx
    mov [rdi+rcx*4+4], eax
.next:
    inc ecx
    cmp ecx, r8d
    jb .pair
    dec r8d
    jnz .pass
    mov eax, [rdi+(N/2-1)*4]
    add eax, [rdi+(N/2)*4]
    inc eax
    shr eax, 1              ; среднее двух центральных; половины округляем вверх

report:
    mov rsi, [names+r12*8]
    call print_result
    xor edi, edi
    mov eax, 60             ; завершить только текущий поток
    syscall

; Весь текст строки формируется на отдельном стеке потока.
print_result:
    sub rsp, 128
    mov rdi, rsp
.prefix:
    mov dl, [rsi]
    test dl, dl
    jz .convert
    mov [rdi], dl
    inc rsi
    inc rdi
    jmp .prefix
.convert:
    xor ecx, ecx
    mov r8d, 10
.digit:
    xor edx, edx
    div r8
    add dl, '0'
    push rdx
    inc ecx
    test rax, rax
    jnz .digit
.pop:
    pop rdx
    mov [rdi], dl
    inc rdi
    dec ecx
    jnz .pop
    mov byte [rdi], 10
    inc rdi
    mov rdx, rdi
    sub rdx, rsp
    mov rsi, rsp
    mov edi, 1
.write:
    mov eax, 1
    syscall
    cmp rax, -4
    je .write
    cmp rax, rdx
    jne fatal
    add rsp, 128
    ret

fatal:
    mov eax, 1
    mov edi, 2
    mov rsi, message
    mov edx, message_len
    syscall
    mov eax, 231            ; при ошибке остановить всю группу потоков
    mov edi, 1
    syscall
