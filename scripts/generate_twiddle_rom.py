from __future__ import annotations

import argparse
import math
from pathlib import Path


def quantize_q(value: float, frac: int, width: int) -> int:
    """Convert a float value to signed fixed-point integer."""
    scale = 1 << frac
    raw = int(round(value * scale))
    min_value = -(1 << (width - 1))
    max_value = (1 << (width - 1)) - 1
    return max(min(raw, max_value), min_value)


def verilog_signed(value: int, width: int) -> str:
    if value < 0:
        return f"-{width}'sd{abs(value)}"
    return f"{width}'sd{value}"


def generate_rom(n: int, width: int, frac: int, module_name: str) -> str:
    index_width = max(1, math.ceil(math.log2(n)))
    lines: list[str] = [
        "`timescale 1ns / 1ps",
        "",
        f"// {n} 点 FFT 的 twiddle factor ROM。",
        f"// W_{n}^k = exp(-j*2*pi*k/{n}) = cos(2*pi*k/{n}) - j*sin(2*pi*k/{n})。",
        f"// 常量格式为 Q{width - frac}.{frac}，真实值 = signed_integer / 2^{frac}。",
        "// 本文件由 scripts/generate_twiddle_rom.py 自动生成。",
        f"module {module_name} #(",
        f"    parameter WIDTH = {width},",
        f"    parameter FRAC  = {frac}",
        ") (",
        f"    input  [{index_width - 1}:0] index,",
        "    output reg signed [WIDTH-1:0] w_re,",
        "    output reg signed [WIDTH-1:0] w_im",
        ");",
        "",
        "    always @(*) begin",
        "        case (index)",
    ]

    for k in range(n):
        angle = 2.0 * math.pi * k / n
        real = math.cos(angle)
        imag = -math.sin(angle)
        real_q = quantize_q(real, frac, width)
        imag_q = quantize_q(imag, frac, width)
        lines.extend(
            [
                f"            {index_width}'d{k}: begin",
                f"                w_re = {verilog_signed(real_q, width)};",
                f"                w_im = {verilog_signed(imag_q, width)};",
                "            end",
            ]
        )

    lines.extend(
        [
            "            default: begin",
            f"                w_re = {width}'sd0;",
            f"                w_im = {width}'sd0;",
            "            end",
            "        endcase",
            "    end",
            "",
            "endmodule",
            "",
        ]
    )
    return "\n".join(lines)


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate a Verilog twiddle ROM.")
    parser.add_argument("--n", type=int, default=240, help="FFT length")
    parser.add_argument("--width", type=int, default=16, help="fixed-point width")
    parser.add_argument("--frac", type=int, default=14, help="fixed-point fractional bits")
    parser.add_argument("--module", default="fft240_twiddle_rom", help="Verilog module name")
    parser.add_argument(
        "--output",
        type=Path,
        default=Path("FFT240Vivado/FFT240Vivado.srcs/sources_1/new/fft240_twiddle_rom.v"),
        help="output Verilog file",
    )
    args = parser.parse_args()

    if args.n <= 0:
        raise ValueError("FFT length must be positive")
    if args.width <= 1:
        raise ValueError("WIDTH must be greater than 1")
    if args.frac < 0 or args.frac >= args.width:
        raise ValueError("FRAC must satisfy 0 <= FRAC < WIDTH")

    rom = generate_rom(args.n, args.width, args.frac, args.module)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(rom, encoding="utf-8")


if __name__ == "__main__":
    main()
