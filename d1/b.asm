global _start
extern bytevec_new
extern bytevec_free
extern bytevec_resize_larger
extern exit
extern file_close
extern file_open_read
extern file_read
extern insert_sorted_ascending
extern memcpy
extern panic
extern str_append_char
extern str_append_u64
extern str_find_char
extern str_parse_u64
extern str_print

section .data
	no_file_provided_err_msg db "No file name provided", 10
	no_file_provided_err_len equ $ - no_file_provided_err_msg

section .text

_start:
	; load argc
	mov rdi, [rsp]
	cmp rdi, 1
	jle no_file_provided

	; open file
	mov rdi, [rsp + 16]
	call file_open_read
	mov r12, rax

	; alloc counts
	mov rdi, 128
	call bytevec_new
	mov r13, rax

	sub rsp, 1024 ; file data

	xor r15, r15 ; file read offset
	
	; REGISTERS:
	; R12: file descriptor
	; R13: count bytevec
	; RSP: file read buffer (1024)
	; R14: current number offset
	; R15: file read offset

_start_fileread_loop:
	xor r14, r14

	; read file
	mov rdi, r12
	lea rsi, [rsp, r15]
	mov rdx, 1024
	sub rdx, r15
	call file_read
	add r15, rax
	cmp r15, 0
	jz _start_fileread_loop_end
	; R15: file amount read

_start_number_loop:
	cmp r14, r15
	jz _start_number_loop_end

	lea rdi, [rsp + r14]
	mov rsi, r15
	sub rsi, r14
	mov rdx, 10
	call str_find_char
	cmp rax, -1
	jz _start_number_loop_end
	mov rbx, rax ; RBX: current line length
	push rbx
	sub rsp, 8

	lea rdi, [rsp + r14 + 16]
	mov rsi, rax
	call str_parse_u64
	mov rbx, rax ; RBX: parsed number
	
	mov rdi, r13
	lea rsi, [rbx * 8 + 8]
	call bytevec_resize_larger
	mov r13, rax

	inc qword [r13 + rbx * 8]

	add rsp, 8
	pop rbx ; RBX: current line length
	add r14, rbx
	cmp r14, r15
	jz _start_number_loop_end
	inc r14
	jmp _start_number_loop

_start_number_loop_end:
	mov rdx, r15
	sub rdx, r14
	mov r15, rdx ; R15: file read offset
	mov rdi, rsp
	lea rsi, [rsp + r14]
	call memcpy
	jmp _start_fileread_loop

_start_fileread_loop_end:
	xor r14, r14 ; R14: iteration index
	sub rsp, 48 ; max array
	mov qword [rsp], 0
	mov qword [rsp + 8], 999999
	mov qword [rsp + 16], 0
	mov qword [rsp + 24], 999999
	mov qword [rsp + 32], 0
	mov qword [rsp + 40], 999999
_start_max_loop:
	lea rax, [r14 * 8]
	cmp [r13 - 16], rax
	jle _start_max_end
	cmp qword [r13 + r14 * 8], 0
	jz _start_num_skip
	mov rdi, rsp
	mov rsi, 3
	mov rdx, r14
	mov rcx, [r13 + r14 * 8]
	call insert_sorted_ascending
_start_num_skip:
	inc r14
	jmp _start_max_loop

_start_max_end:
	mov rax, [rsp] ; RAX: result
	mul qword [rsp + 16]
	mul qword [rsp + 32]
	sub rsp, 32 ; print buffer
	mov rdi, rsp
	xor rsi, rsi
	mov rdx, 32
	mov rcx, rax
	call str_append_u64
	mov rdi, rsp
	mov rdx, 32
	mov rcx, 10
	call str_append_char
	mov rdi, rsp
	call str_print

	add rsp, 32 ; print buffer
	add rsp, 48 ; max array
	add rsp, 1024 ; file data
	mov rdi, r13
	call bytevec_free
	mov rdi, r12
	call file_close

	xor rdi, rdi
	call exit

no_file_provided:
	mov rdi, no_file_provided_err_msg
	mov rsi, no_file_provided_err_len
	call panic
