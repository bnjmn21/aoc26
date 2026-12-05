"""
A Brainfuck interpreter.

- Cells have values 0-255 (wrapping).
- There are 100.000 cells.
- Moving the pointer out of bounds causes an error
- `#` prints the pointer and the value at the pointer.
"""

import sys


MAX_CELLS = 100_000


def error(code: bytes, ip: int, filename: str, message: str) -> None:
    line = code[:ip].count(b"\n") + 1
    newline = code[:ip][::-1].find(b"\n")
    line_start = newline if newline != -1 else 0
    column = ip - line_start
    raise SystemExit(f"Error at {filename}:{line}:{column}\n{message}")


def skip_ahead(code: bytes, ip: int, filename: str) -> int:
    depth = 0
    start_ip = ip
    while ip < len(code):
        if code[ip] == ord("["):
            depth += 1
        elif code[ip] == ord("]"):
            depth -= 1
            if depth == 0:
                return ip
        ip += 1
    error(code, start_ip, filename, "Unmatched `[`")
    return ip


def skip_back(code: bytes, ip: int, filename: str) -> int:
    depth = 0
    start_ip = ip
    while ip > 0:
        if code[ip] == ord("]"):
            depth += 1
        elif code[ip] == ord("["):
            depth -= 1
            if depth == 0:
                return ip
        ip -= 1
    error(code, start_ip, filename, "Unmatched `]`")
    return ip


def interpret(code: bytes, filename: str) -> None:
    cells = bytearray(MAX_CELLS)
    ip = 0
    dp = 0
    stdin = sys.stdin.buffer
    stdout = sys.stdout.buffer

    while ip < len(code):
        instruction = code[ip]
        if instruction == ord("+"):
            cells[dp] = (cells[dp] + 1) & 0xFF
        elif instruction == ord("-"):
            cells[dp] = (cells[dp] - 1) & 0xFF
        elif instruction == ord(">"):
            if dp == MAX_CELLS - 1:
                error(code, ip, filename, "Pointer out of bounds")
            dp += 1
        elif instruction == ord("<"):
            if dp == 0:
                error(code, ip, filename, "Pointer out of bounds")
            dp -= 1
        elif instruction == ord("[") and cells[dp] == 0:
            ip = skip_ahead(code, ip, filename)
        elif instruction == ord("]") and cells[dp] != 0:
            ip = skip_back(code, ip, filename)
        elif instruction == ord("."):
            stdout.write(bytes((cells[dp],)))
        elif instruction == ord(","):
            value = stdin.read(1)
            if value:
                cells[dp] = value[0]
        elif instruction == ord("#"):
            stdout.write(f"[{dp}] {cells[dp]}\n".encode())
        ip += 1


def main() -> None:
    if len(sys.argv) < 2:
        raise SystemExit("Specify a file name")

    filename = sys.argv[1]
    with open(filename, "rb") as file:
        code = file.read()
    interpret(code, filename)


if __name__ == "__main__":
    main()
