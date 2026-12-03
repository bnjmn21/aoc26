nasm -f elf64 -g -F dwarf b.asm -o target/b.o
nasm -f elf64 -g -F dwarf shared.asm -o target/shared.o
ld target/b.o target/shared.o -o target/b
chmod +x target/b
./target/b "$@"
