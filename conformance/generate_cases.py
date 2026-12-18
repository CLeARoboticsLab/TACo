"""Generate conformance/cases.txt from the Python reference implementation.

Usage:  python conformance/generate_cases.py

File format (whitespace-separated tokens; indices are 0-based):

    <number of cases>
    then, for each case:
    n m
    d0 gamma epsilon max_steps stop_on_unanimity(0/1)
    order[0..n-1]
    C (n*m values, row-major)
    b (n values)
    choice steps num_cycles termination(0=epsilon, 1=unanimity, 2=max_steps)
    transfers (n values)
"""

import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "python", "src"))

from taco_consensus import taco  # noqa: E402

TERMINATION_CODE = {"epsilon": 0, "unanimity": 1, "max_steps": 2}


def fmt(x):
    return repr(float(x))


def main():
    rng = np.random.default_rng(20261217)
    cases = []

    # Paper, Example 2 / Table I.
    cases.append(dict(C=np.array([[10.0, 4.0], [7.0, 9.0]]), b=np.array([0.8, 1.2]),
                      d0=1.0, gamma=0.9, epsilon=0.1, order=[0, 1], max_steps=1_000_000, unan=False))

    for k in range(80):
        n = int(rng.integers(2, 7))
        m = int(rng.integers(2, 11))
        if k % 4 == 0:
            C = rng.integers(0, 4, size=(n, m)).astype(float)  # many ties
            b = rng.integers(1, 4, size=n).astype(float)
        else:
            C = rng.random((n, m)) * float(rng.choice([1.0, 10.0]))
            b = rng.random(n) * 0.9 + 0.1
        cases.append(dict(
            C=C, b=b,
            d0=float(rng.choice([1.0, 0.5, 2.0])),
            gamma=float(rng.choice([0.5, 0.9])),
            epsilon=float(rng.choice([0.1, 0.01])),
            order=[int(x) for x in (rng.permutation(n) if k % 3 == 0 else range(n))],
            max_steps=1_000_000,
            unan=(k % 10 == 5),
        ))

    # max_steps path.
    cases.append(dict(C=rng.random((4, 5)), b=rng.random(4) + 0.1, d0=1.0, gamma=0.9,
                      epsilon=0.1, order=[0, 1, 2, 3], max_steps=3, unan=False))

    lines = [str(len(cases))]
    for c in cases:
        r = taco(c["C"], c["b"], d0=c["d0"], gamma=c["gamma"], epsilon=c["epsilon"],
                 order=c["order"], max_steps=c["max_steps"], stop_on_unanimity=c["unan"])
        n, m = c["C"].shape
        lines.append(f"{n} {m}")
        lines.append(f"{fmt(c['d0'])} {fmt(c['gamma'])} {fmt(c['epsilon'])} {c['max_steps']} {int(c['unan'])}")
        lines.append(" ".join(str(x) for x in c["order"]))
        lines.append(" ".join(fmt(x) for x in c["C"].reshape(-1)))
        lines.append(" ".join(fmt(x) for x in c["b"]))
        lines.append(f"{r.choice} {r.steps} {r.num_cycles} {TERMINATION_CODE[r.termination]}")
        lines.append(" ".join(fmt(x) for x in r.transfers))

    with open(os.path.join(HERE, "cases.txt"), "w") as f:
        f.write("\n".join(lines) + "\n")
    print(f"wrote {len(cases)} cases")


if __name__ == "__main__":
    main()
