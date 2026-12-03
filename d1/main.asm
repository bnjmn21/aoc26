section .data
	str_append_char_err_msg db "Unable to append char, ran out of string capacity", 10
	str_append_char_err_len equ $ - str_append_char_err_msg
	no_file_provided_err_msg db "No file name provided", 10
	no_file_provided_err_len equ $ - no_file_provided_err_msg
	file_not_found_msg db "File not found", 10
	file_not_found_len equ $ - file_not_found_msg
	file_read_err_msg db "Failed to read file", 10
	file_read_err_len equ $ - file_read_err_msg
	file_close_err_msg db "Failed to close file", 10
	file_close_err_len equ $ - file_close_err_msg
	out_of_mem_msg db "Out of memory", 10
	out_of_mem_len equ $ - out_of_mem_msg
	bytevec_free_err_msg db "Error occurred while unmapping memory", 10
	bytevec_free_err_len equ $ - bytevec_free_err_msg
	str_parse_u64_err_msg db "Failed to parse u64", 10
	str_parse_u64_err_len equ $ - str_parse_u64_err_msg

section .text
	global _start

; == ABI ==
; Return: RAX
; Args: RDI, RSI, RDX, RCX, R8, R9
; Caller-saved: R10, R11
; Callee-saved: RBX, RBP, R12..R15

; == CONVENTIONS ==
; strings are not null-termined.
; instead the length is always in a seperate register.



; Prints a string to stdout.
; RDI: in str ptr
; RSI: in str len
str_print:
	mov rdx, rsi
	mov rsi, rdi
str_print_loop:
	push rdx
	push rsi
	mov rax, 1
	mov rdi, 1
	syscall
	cmp rax, -1
	jz str_print_err
	pop rsi
	pop rdx
	cmp rsi, rax
	jle str_print_end
	add rdi, rax
	sub rsi, rax
str_print_end:
	ret
str_print_err:
	mov rdi, 2
	call exit

; Appends a formatted u64 to the end of a string.
; Modifies RSI to the new length.
; Panics if `str len` would exceed `str cap`.
; RDI: in str ptr
; RSI: io str len
; RDX: in str cap
; RCX: in value to print
;
; if we get 0, we just print that.
; we print the digits to a temporary location first in reverse order,
; then we reverse and copy it to the actual string.
str_append_u64:
	cmp rcx, 0
	jz str_append_u64_zero
	sub rsp, 24 ; temp string
	xor r11, r11
	mov r10, rdx
	mov rax, rcx
str_append_u64_main_loop:
	cmp rax, 0
	jz str_append_u64_main_end
	xor rdx, rdx
	mov rcx, 10
	div rcx
	add rdx, 48
	mov [rsp + r11], rdx
	inc r11
	jmp str_append_u64_main_loop
str_append_u64_main_end:
	mov rdx, r10
	dec r11
str_append_u64_rev_loop:
	mov rcx, [rsp + r11]
	call str_append_char
	cmp r11, 0
	jz str_append_u64_end
	dec r11
	jmp str_append_u64_rev_loop
str_append_u64_end:
	add rsp, 24 ; dealloc temp string
	ret
str_append_u64_zero:
	mov rcx, 48 ; "0"
	call str_append_char
	ret

; Appends a char to a string.
; Modifies RSI to the new length.
; Panics if `str len` would exceed `str cap`
; RDI: in str ptr
; RSI: io str len
; RDX: in str cap
; CL : in char
str_append_char:
	cmp rdx, rsi
	jle str_append_char_err
	mov byte [rdi + rsi], cl
	inc rsi
	ret
str_append_char_err:
	mov rdi, str_append_char_err_msg
	mov rsi, str_append_char_err_len
	call panic

; Searches for a char in a string.
; RDI: in str ptr
; RSI: in str len
; DL : in char
; RAX: out first matching index, or -1 if char wasn't found
str_find_char:
	xor rax, rax
str_find_char_loop:
	cmp byte [rdi], dl
	jz str_find_char_end
	cmp rsi, rax
	jle str_find_char_notfound
	inc rax
	inc rdi
	jmp str_find_char_loop
str_find_char_end:
	ret
str_find_char_notfound:
	mov rax, -1
	ret

; Attempts to parse a u64 from the given string.
; RDI: in str ptr
; RSI: in str len
; RDX: out 1 if it failed to parse, else 0
; RAX: out number
str_try_parse_u64:
	xor rax, rax
	xor rdx, rdx
	cmp rsi, 0
	jz str_try_parse_u64_err
str_try_parse_u64_loop:
	cmp rsi, 0
	jz str_try_parse_u64_end
	mov rcx, 10
	mul rcx
	cmp rdx, 0
	jnz str_try_parse_u64_err
	mov cl, [rdi]
	sub cl, 48
	cmp cl, 10
	jge str_try_parse_u64_err
	add rax, rcx
	inc rdi
	dec rsi
	jmp str_try_parse_u64_loop
str_try_parse_u64_end:
	xor rdx, rdx
	ret
str_try_parse_u64_err:
	mov rdx, 1
	ret

; Attempts to parse a u64 from the given string.
; Panics if the provided string couldn't be parsed.
; RDI: in str ptr
; RSI: in str len
; RAX: out number
str_parse_u64:
	call str_try_parse_u64
	cmp rdx, 1
	jz str_parse_u64_err
	ret
str_parse_u64_err:
	mov rdi, str_parse_u64_err_msg
	mov rsi, str_parse_u64_err_len
	call panic

; Gets the length of a c string (null terminated string).
; RDI: in cstr ptr
; RAX: out str len
cstr_len:
	xor rax, rax
cstr_len_loop:
	cmp byte [rdi], 0
	jz cstr_len_end
	inc rax
	inc rdi
	jmp cstr_len_loop
cstr_len_end:
	ret

; Exits the program.
; RDI: in error code
exit:
	mov rax, 60
	syscall

; Prints an error then exits with error code 1.
; RDI: in str ptr of panic message
; RSI: in str len of panic message
panic:
	call str_print
	mov rdi, 1
	call exit

; Copies some memory
; RDI: in dst addr
; RSI: in src addr
; RDX: in len
memcpy:
	xor rcx, rcx
memcpy_loop:
	cmp rcx, rdx
	jz memcpy_end
	mov r8, [rsi + rcx]
	mov [rdi + rcx], r8
	inc rcx
	jmp memcpy_loop
memcpy_end:
	ret

; Fills some memory with zeros
; RDI: in addr
; RSI: in len
memzero:
	xor rdx, rdx
memzero_loop:
	cmp rdx, rsi
	jz memzero_end
	mov byte [rdi + rdx], 0
	inc rdx
	jmp memzero_loop
memzero_end:
	ret

; Opens a file as readonly.
; RDI: in filename c string
; RAX: out file descriptor
file_open_read:
	mov rax, 2
	xor rsi, rsi
	xor rdx, rdx
	mov rax, 2
	syscall
	cmp rax, -1
	jz file_open_read_err
	ret
file_open_read_err:
	mov rdi, file_not_found_msg
	mov rsi, file_not_found_len
	call panic

; Reads some number of bytes of a file descriptor to some buffer.
; RDI: in file descriptor
; RSI: in buffer ptr
; RDX: in count
; RAX: out number of bytes read
file_read:
	xor rax, rax
	syscall
	cmp rax, -1
	jz file_read_err
	ret
file_read_err:
	mov rdi, file_read_err_msg
	mov rsi, file_read_err_len
	call panic

; Closes a file descriptor.
; RDI: in file descriptor
file_close:
	mov rax, 3
	syscall
	cmp rax, -1
	jz file_close_err
	ret
file_close_err:
	mov rdi, file_close_err_msg
	mov rsi, file_close_err_len
	call panic

; Creates a new dynamic array of bytes, filled with zeros.
; Must be deallocated later with `bytevec_free`.
; RDI: in initial capacity, must be nonzero
; RAX: out bytevec ptr
bytevec_new:
	push rdi
	sub rsp, 8
	mov r10, rdi
	mov rax, 9
	mov rdi, 0
	lea rsi, [r10 + 16]
	mov rdx, 3
	mov r10, 34
	mov r8 , -1
	mov r9 , 0
	syscall
	cmp rax, -1
	jz bytevec_new_err
	add rsp, 8
	pop rdi
	mov [rax], 0
	mov [rax + 8], rdi
	add rax, 16
	ret
bytevec_new_err:
	mov rdi, out_of_mem_msg
	mov rsi, out_of_mem_len
	call panic

; Adds some bytes to a bytevec
; RDI: in bytevec ptr
; RSI: in data ptr
; RDX: in data len
; RAX: out new bytevec ptr
bytevec_extend:
	mov rcx, [rdi - 16]
	add rcx, rdx
bytevec_extend_loop:
	cmp [rdi - 8], rcx
	jge bytevec_extend_end
	push rdi
	push rsi
	push rdx
	push rcx
	call bytevec_grow
	pop rcx
	pop rdx
	pop rsi
	pop rdi
	mov rdi, rax
	jmp bytevec_extend_loop
bytevec_extend_end:
	push rdi
	push rdx
	mov rcx, [rdi - 16]
	add rcx, rdi
	mov rdi, rcx
	call memcpy
	pop rdx
	pop rax
	add [rax - 16], rdx
	ret

; Resizes the vector to a larger size than before.
; New bytes are filled with zeros. If the bytevec is already
; `target size` or larger, nothing happens.
; RDI: in bytevec ptr
; RSI: in target size
; RAX: out new bytevec ptr
bytevec_resize_larger:
	cmp [rdi - 16], rsi
	jge bytevec_resize_larger_already
bytevec_resize_larger_grow_loop:
	cmp [rdi - 8], rsi
	jge bytevec_resize_larger_grow_end
	push rdi
	push rsi
	call bytevec_grow
	pop rsi
	pop rdi
	mov rdi, rax
	jmp bytevec_resize_larger_grow_loop
bytevec_resize_larger_grow_end:
	push rdi
	push rsi
	sub rsi, [rdi - 16]
	add rdi, [rdi - 16]
	call memzero
	pop rsi
	pop rdi
	mov [rdi - 16], rsi
	mov rax, rdi
	ret
bytevec_resize_larger_already:
	mov rax, rdi
	ret

; Grows a bytevec to the next capacity
; RDI: in bytevec ptr
; RAX: out new bytevec ptr
bytevec_grow:
	push rdi
	sub rsp, 8
	mov rdi, [rdi - 8]
	shl rdi, 1
	call bytevec_new
	add rsp, 8
	pop rdi
	push rax
	push rdi
	mov rsi, rdi
	mov rdx, [rdi - 16]
	mov rdi, rax
	call memcpy
	pop rdi
	pop rax
	mov rdx, [rdi - 16]
	mov [rax - 16], rdx
	push rax
	push rdi
	call bytevec_free
	pop rdi
	pop rax
	ret

; Frees a bytevec
; RDI: in bytevec ptr
bytevec_free:
	sub rdi, 16
	mov rax, 11
	mov rsi, [rdi + 8]
	syscall
	cmp rax, -1
	je bytevec_free_err
	ret
bytevec_free_err:
	mov rdi, bytevec_free_err_msg
	mov rdi, bytevec_free_err_len
	call panic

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
_start_output_loop:
	cmp [r13 - 16], r14
	jle _start_output_end
	sub rsp, 24
	mov rdi, rsp
	xor rsi, rsi
	mov rdx, 24
	mov rcx, [r13 + r14]
	call str_append_u64
	mov rdi, rsp
	mov rdx, 24
	mov rcx, 10
	call str_append_char
	mov rdi, rsp
	call str_print
	add rsp, 24
	add r14, 8
	jmp _start_output_loop

_start_output_end:
	add rsp, 1024 ; file dealloc data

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
