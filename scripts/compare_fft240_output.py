"""Compare fft240_top RTL simulation output against NumPy FFT.

Run after simulating tb_fft240_top.sv. By default this script looks for:
  FFT240Vivado/sim/fft240_input.csv
  FFT240Vivado/sim/fft240_rtl_output.csv

The RTL currently applies a total scale of 1/512:
  FFT16 scale = 1/16
  FFT15 scale = 1/32

Therefore the script multiplies RTL output by 512 before comparing with
np.fft.fft().
"""

from __future__ import annotations

import argparse
import csv
from pathlib import Path

import numpy as np


N = 240
FRAC = 14
Q_SCALE = 1 << FRAC
RTL_SCALE_COMPENSATION = 512.0
PROJECT_ROOT = Path(__file__).resolve().parents[1]


def resolve_path(path: Path) -> Path:
    if path.is_absolute():
        return path
    return PROJECT_ROOT / path


def parse_q14_int(text: str) -> int:
    value = int(text)
    if value > 32767:
        value -= 65536
    return value


def read_input(path: Path) -> np.ndarray:
    if not path.exists():
        n = np.arange(N)
        return np.sin(2 * np.pi * 10 * n / N) + np.cos(2 * np.pi * 20 * n / N)

    values: list[complex] = []
    with path.open(newline="") as f:
        reader = csv.DictReader(f)
        for row in reader:
            re = parse_q14_int(row["x_q14_re"]) / Q_SCALE
            im = parse_q14_int(row["x_q14_im"]) / Q_SCALE
            values.append(re + 1j * im)

    if len(values) != N:
        raise ValueError(f"{path} contains {len(values)} samples, expected {N}")

    return np.asarray(values, dtype=np.complex128)


def read_rtl_output(path: Path) -> np.ndarray:
    values: list[complex] = []
    with path.open(newline="") as f:
        reader = csv.DictReader(f)
        for row in reader:
            re_text = row["out_q14_re"].strip().lower()
            im_text = row["out_q14_im"].strip().lower()
            if any(ch in re_text + im_text for ch in "xz"):
                raise ValueError(
                    "RTL output CSV contains unknown values "
                    f"at index {row['index']}: re={row['out_q14_re']} im={row['out_q14_im']}. "
                    "Rerun simulation after fixing RTL X propagation."
                )

            re = parse_q14_int(re_text) / Q_SCALE
            im = parse_q14_int(im_text) / Q_SCALE
            values.append((re + 1j * im) * RTL_SCALE_COMPENSATION)

    if len(values) != N:
        raise ValueError(f"{path} contains {len(values)} outputs, expected {N}")

    return np.asarray(values, dtype=np.complex128)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", type=Path, default=Path("FFT240Vivado/sim/fft240_input.csv"))
    parser.add_argument("--rtl", type=Path, default=Path("FFT240Vivado/sim/fft240_rtl_output.csv"))
    parser.add_argument("--report", type=Path, default=Path("FFT240Vivado/sim/fft240_compare.csv"))
    args = parser.parse_args()

    input_path = resolve_path(args.input)
    rtl_path = resolve_path(args.rtl)
    report_path = resolve_path(args.report)

    x = read_input(input_path)
    rtl = read_rtl_output(rtl_path)
    ref = np.fft.fft(x)

    err = rtl - ref
    abs_err = np.abs(err)
    ref_mag = np.abs(ref)

    print(f"points: {N}")
    print(f"rtl scale compensation: {RTL_SCALE_COMPENSATION:g}")
    print(f"max_abs_err:  {abs_err.max():.8g}")
    print(f"mean_abs_err: {abs_err.mean():.8g}")
    print(f"rmse:         {np.sqrt(np.mean(abs_err**2)):.8g}")
    print(f"max_ref_mag:  {ref_mag.max():.8g}")

    print("\nTop bins by NumPy magnitude:")
    for idx in np.argsort(ref_mag)[-8:][::-1]:
        print(
            f"k={idx:3d}  ref={ref[idx].real: .6f}{ref[idx].imag:+.6f}j  "
            f"rtl={rtl[idx].real: .6f}{rtl[idx].imag:+.6f}j  "
            f"abs_err={abs_err[idx]:.6g}"
        )

    report_path.parent.mkdir(parents=True, exist_ok=True)
    with report_path.open("w", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(
            [
                "k",
                "ref_re",
                "ref_im",
                "rtl_re_compensated",
                "rtl_im_compensated",
                "abs_err",
            ]
        )
        for k in range(N):
            writer.writerow([k, ref[k].real, ref[k].imag, rtl[k].real, rtl[k].imag, abs_err[k]])

    print(f"\nwrote: {report_path}")


if __name__ == "__main__":
    main()
