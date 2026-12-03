nasm -f elf64 -g -F dwarf main.asm -o main.o
ld main.o -o main
chmod +x main
./main "$@"
