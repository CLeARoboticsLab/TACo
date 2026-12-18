import os

import numpy as np
import pytest

from taco_consensus import taco

CASES = os.path.join(os.path.dirname(__file__), "..", "..", "conformance", "cases.txt")
TERMINATION = {0: "epsilon", 1: "unanimity", 2: "max_steps"}


def load_cases(path):
    tokens = open(path).read().split()
    pos = 0

    def take(k):
        nonlocal pos
        out = tokens[pos:pos + k]
        pos += k
        return out

    cases = []
    for _ in range(int(take(1)[0])):
        n, m = map(int, take(2))
        d0, gamma, eps = map(float, take(3))
        max_steps, unan = map(int, take(2))
        order = list(map(int, take(n)))
        C = np.array(list(map(float, take(n * m)))).reshape(n, m)
        b = np.array(list(map(float, take(n))))
        choice, steps, cycles, term = map(int, take(4))
        transfers = np.array(list(map(float, take(n))))
        cases.append(dict(C=C, b=b, d0=d0, gamma=gamma, epsilon=eps, max_steps=max_steps,
                          unan=bool(unan), order=order, choice=choice, steps=steps,
                          cycles=cycles, termination=TERMINATION[term], transfers=transfers))
    return cases


def test_paper_example_2():
    # Table I: terminates at step 5 with both agents on option 2 (index 1).
    r = taco([[10, 4], [7, 9]], [0.8, 1.2], d0=1, gamma=0.9, epsilon=0.1)
    assert r.choice == 1
    assert r.steps == 5
    assert r.num_cycles == 1
    assert r.termination == "epsilon"
    assert list(r.selections) == [1, 1]
    np.testing.assert_allclose(r.offer, [[1, 4], [1, 4]])
    np.testing.assert_allclose(r.pay, [[0, 6], [2, 2]])
    np.testing.assert_allclose(r.transfers, [2, -2])


def test_transfers_balance_and_bound():
    rng = np.random.default_rng(1)
    for _ in range(30):
        n, m = rng.integers(2, 6), rng.integers(2, 8)
        C, b = rng.random((n, m)), rng.random(n) + 0.1
        r = taco(C, b)
        assert r.converged
        assert abs(r.transfers.sum()) < 1e-9
        # Theorem 4 worst-case bound on steps spent in cycles (loose sanity check).
        assert r.num_cycles <= np.ceil(np.log(0.1 / ((m + 1) * (n - 1) * b.max())) / np.log(0.9)) + 1


def test_input_validation():
    with pytest.raises(ValueError):
        taco([[1, 2]], [0.0])
    with pytest.raises(ValueError):
        taco([[1, 2]], [1.0], gamma=1.0)
    with pytest.raises(ValueError):
        taco([[1, 2], [3, 4]], [1.0, 1.0], order=[0, 0])


@pytest.mark.parametrize("case", load_cases(CASES), ids=lambda c: f"n{c['C'].shape[0]}m{c['C'].shape[1]}")
def test_conformance(case):
    r = taco(case["C"], case["b"], d0=case["d0"], gamma=case["gamma"], epsilon=case["epsilon"],
             order=case["order"], max_steps=case["max_steps"], stop_on_unanimity=case["unan"])
    assert r.choice == case["choice"]
    assert r.steps == case["steps"]
    assert r.num_cycles == case["cycles"]
    assert r.termination == case["termination"]
    np.testing.assert_allclose(r.transfers, case["transfers"], rtol=1e-9, atol=1e-9)
