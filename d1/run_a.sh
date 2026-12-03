nasm -f elf64 -g -F dwarf a.asm -o target/a.o
nasm -f elf64 -g -F dwarf shared.asm -o target/shared.o
ld target/a.o target/shared.o -o target/a
chmod +x target/a
./target/a "$@"
