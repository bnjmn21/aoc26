//! A Brainfuck interpreter.
//!
//! # Implementation details
//!
//! - [`MAX_CELLS`] amount of cells.
//! - moving the pointer out of bounds is an error.
//! - '+' and '-' use arithmetic modulo 256.

use std::io::{self, ErrorKind, Read, Write};

const MAX_CELLS: usize = 100000;
type Cell = u8;

fn main() {
    let name = std::env::args().nth(1).expect("Specify a file name");
    let f = std::fs::read_to_string(&name).unwrap();
    interpret(f.as_bytes(), &name);
}

fn interpret(code: &[u8], filename: &str) {
    let mut cells: [Cell; MAX_CELLS] = [0; MAX_CELLS];
    let mut ip: usize = 0;
    let mut dp: usize = 0;
    while ip < code.len() {
        match code[ip] {
            b'+' => cells[dp] = cells[dp].wrapping_add(1),
            b'-' => cells[dp] = cells[dp].wrapping_sub(1),
            b'>' => {
                if dp == MAX_CELLS - 1 {
                    error(code, ip, filename, "Pointer out of bounds")
                }
                dp += 1
            }
            b'<' => {
                if dp == 0 {
                    error(code, ip, filename, "Pointer out of bounds")
                }
                dp -= 1
            }
            b'[' if cells[dp] == 0 => skip_ahead(code, &mut ip, filename),
            b']' if cells[dp] != 0 => {
                skip_back(code, &mut ip, filename);
            }
            b'.' => io::stdout().write_all(&[cells[dp]]).unwrap(),
            b',' => {
                let mut buf = [0];
                let res = io::stdin().read_exact(&mut buf);
                if res
                    .as_ref()
                    .is_err_and(|e| e.kind() == ErrorKind::UnexpectedEof)
                {
                } else if res.is_err() {
                    res.unwrap();
                } else {
                    cells[dp] = buf[0];
                }
            }
            b'#' => {
                println!("[{}] {}", dp, cells[dp])
            }
            _ => {}
        }
        ip += 1;
    }
}

fn skip_ahead(code: &[u8], ip: &mut usize, filename: &str) {
    let mut depth: usize = 0;
    let start_ip = *ip;
    while *ip < code.len() {
        if code[*ip] == b'[' {
            depth += 1;
        } else if code[*ip] == b']' {
            depth -= 1;
            if depth == 0 {
                return;
            }
        }
        *ip += 1;
    }
    error(code, start_ip, filename, "Unmatched `[`");
}

fn skip_back(code: &[u8], ip: &mut usize, filename: &str) {
    let mut depth: usize = 0;
    let start_ip = *ip;
    while *ip > 0 {
        if code[*ip] == b']' {
            depth += 1;
        } else if code[*ip] == b'[' {
            depth -= 1;
            if depth == 0 {
                return;
            }
        }
        *ip -= 1;
    }
    error(code, start_ip, filename, "Unmatched `]`");
}

fn error(code: &[u8], ip: usize, filename: &str, msg: &str) {
    let line = code[..ip].split(|c| *c == b'\n').count() + 1;
    let line_start = code[..ip]
        .iter()
        .rev()
        .enumerate()
        .find(|(_, c)| **c == b'\n')
        .unwrap_or((0, &0))
        .0;
    let col = ip - line_start;
    panic!("Error at {filename}:{line}:{col}\n{msg}");
}
