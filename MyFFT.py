import numpy as np


def is_power_of_base(n, base):
    """Return True when n is an integer power of base."""
    if n < 1:
        return False

    while n % base == 0:
        n //= base

    return n == 1


def validate_radix_length(n, radix):
    """Validate that radix FFT can recursively divide the input length."""
    if not is_power_of_base(n, radix):
        raise ValueError(
            f"radix-{radix} FFT requires input length to be a power of {radix}, "
            f"got length {n}"
        )


def _combine_radix(parts, N, radix):
    """Combine radix sub-FFTs into a full N-point FFT result."""
    M = N // radix
    k = np.arange(M)
    omega = np.exp(-2j * np.pi / radix) #W_radix便于适配各种基FFT变换

    twisted_parts = []
    for s, part in enumerate(parts):
        twiddle = np.exp(-2j * np.pi * s * k / N) #W_N^(km)
        twisted_parts.append(twiddle * part)

    X = np.empty(N, dtype=complex)
    for q in range(radix):
        X[k + q * M] = sum(
            omega ** (q * s) * twisted_parts[s] for s in range(radix)
        )

    return X


def fft_radix2(x):
    """Compute FFT using radix-2 decimation-in-time Cooley-Tukey."""
    x = np.asarray(x, dtype=complex)
    N = x.size
    validate_radix_length(N, 2)

    if N == 1:
        return x.copy()

    parts = [fft_radix2(x[s::2]) for s in range(2)]
    return _combine_radix(parts, N, 2)


def fft_radix3(x):
    """Compute FFT using radix-3 decimation-in-time Cooley-Tukey."""
    x = np.asarray(x, dtype=complex)
    N = x.size
    validate_radix_length(N, 3)

    if N == 1:
        return x.copy()

    parts = [fft_radix3(x[s::3]) for s in range(3)]
    return _combine_radix(parts, N, 3)


def fft_radix5(x):
    """Compute FFT using radix-5 decimation-in-time Cooley-Tukey."""
    x = np.asarray(x, dtype=complex)
    N = x.size
    validate_radix_length(N, 5)

    if N == 1:
        return x.copy()

    parts = [fft_radix5(x[s::5]) for s in range(5)]
    return _combine_radix(parts, N, 5)


def fft_mixed_radix_235(x):
    """Compute FFT for lengths whose factors only contain 2, 3, and 5."""
    x = np.asarray(x, dtype=complex)
    N = x.size

    if N < 1:
        raise ValueError("FFT input must contain at least one sample")

    if N == 1:
        return x.copy()

    for radix in (2, 3, 5):
        if N % radix == 0:
            parts = [fft_mixed_radix_235(x[s::radix]) for s in range(radix)]
            return _combine_radix(parts, N, radix)

    raise ValueError(
        "mixed radix FFT supports only lengths whose prime factors are 2, 3, "
        f"and 5; got length {N}"
    )


if __name__ == "__main__":
    try:
        import matplotlib.pyplot as plt
    except ModuleNotFoundError:
        plt = None

    # test_cases = [
    #     ("radix-2", 256, fft_radix2),
    #     ("radix-3", 243, fft_radix3),
    #     ("radix-5", 125, fft_radix5),
    #     ("mixed-radix-235", 240, fft_mixed_radix_235),
    # ]
    #
    # for name, N, fft_func in test_cases:
    #     n = np.arange(N)
    #     x = np.sin(2 * np.pi * 10 * n / N) + np.cos(2 * np.pi * 20 * n / N)
    #     X_numpy = np.fft.fft(x)
    #     X_custom = fft_func(x)
    #     print(f"{name} same as np.fft.fft:", np.allclose(X_numpy, X_custom))
    #     print(f"{name} max absolute error:", np.max(np.abs(X_numpy - X_custom)))

    N = 240
    n = np.arange(N)
    x = np.sin(2 * np.pi * 10 * n / N) + np.cos(2 * np.pi * 20 * n / N)
    X_numpy = np.fft.fft(x)
    X_custom = fft_mixed_radix_235(x)
    # N = 16
    # n = np.arange(N)
    # x = x = np.sin(2 * np.pi * 10 * n / N) + np.cos(2 * np.pi * 20 * n / N)
    # X_custom = fft_radix2(x)
    # X_numpy = np.fft.fft(x)
    print(np.allclose(X_custom, X_numpy))

    if plt is None:
        print("matplotlib is not installed; skip plotting.")
    else:
        plt.figure(figsize=(10, 5))
        plt.plot(np.abs(X_numpy), label="np.fft.fft", color="blue", linestyle="-")
        plt.plot(
            np.abs(X_custom),
            label="mixed radix 2/3/5 FFT",
            color="green",
            linestyle="--",
        )
        plt.xlabel("Frequency bin")
        plt.ylabel("Magnitude")
        plt.title("240-point FFT comparison")
        plt.legend()
        plt.tight_layout()
        plt.show()
