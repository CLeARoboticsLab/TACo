"""Reference implementation of the Trading Auction for Consensus (TACo).

See ``docs/ALGORITHM.md`` in the repository for the exact specification that
every language implementation follows.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Optional, Sequence

import numpy as np

__all__ = ["TACoResult", "taco"]


@dataclass
class TACoResult:
    """Outcome of a TACo run. Indices are 0-based."""

    choice: int
    """Agreed choice j* (most frequent final selection; smallest index on ties)."""
    transfers: np.ndarray
    """Net one-time transfer of each agent, pi_i = P[i, j*] - O[i, j*] (positive = pays)."""
    offer: np.ndarray
    """Final offer matrix O (n x m)."""
    pay: np.ndarray
    """Final pay matrix P (n x m)."""
    profit: np.ndarray
    """Final profit matrix J = diag(b) (O - P) - C (n x m)."""
    selections: np.ndarray
    """Last choice selected by each agent (-1 if the agent never played)."""
    steps: int
    """Number of auction steps taken."""
    num_cycles: int
    """Number of detected cycles (= number of trading-unit reductions)."""
    trading_unit: float
    """Trading unit d at termination."""
    converged: bool
    """True if the run stopped through a termination rule rather than max_steps."""
    termination: str
    """'epsilon', 'unanimity' or 'max_steps'."""


def _validate(C, b, d0, gamma, epsilon, order, max_steps):
    C = np.array(C, dtype=float)
    if C.ndim != 2 or C.shape[0] < 1 or C.shape[1] < 1:
        raise ValueError("C must be a non-empty n x m matrix")
    n, m = C.shape
    b = np.array(b, dtype=float).reshape(-1)
    if b.shape[0] != n:
        raise ValueError(f"b must have length n = {n}")
    if not np.all(np.isfinite(C)):
        raise ValueError("C must be finite")
    if not np.all(np.isfinite(b)) or np.any(b <= 0):
        raise ValueError("b must be finite and strictly positive")
    if not (np.isfinite(d0) and d0 > 0):
        raise ValueError("d0 must be > 0")
    if not (0 < gamma < 1):
        raise ValueError("gamma must be in (0, 1)")
    if not (np.isfinite(epsilon) and epsilon > 0):
        raise ValueError("epsilon must be > 0")
    if max_steps < 1:
        raise ValueError("max_steps must be >= 1")
    if order is None:
        order = list(range(n))
    else:
        order = [int(i) for i in order]
        if sorted(order) != list(range(n)):
            raise ValueError("order must be a permutation of 0..n-1")
    return C, b, n, m, order


def taco(
    C,
    b,
    d0: float = 1.0,
    gamma: float = 0.9,
    epsilon: float = 0.1,
    order: Optional[Sequence[int]] = None,
    max_steps: int = 1_000_000,
    stop_on_unanimity: bool = False,
) -> TACoResult:
    """Run the Trading Auction for Consensus.

    Parameters
    ----------
    C : array_like, shape (n, m)
        Intrinsic cost matrix; ``C[i, j]`` is agent i's cost if choice j is selected.
    b : array_like, shape (n,)
        Private valuations of the traded asset (strictly positive).
    d0 : float
        Initial trading unit.
    gamma : float
        Trading-unit decrement factor in (0, 1), applied at every detected cycle.
    epsilon : float
        Termination tolerance.
    order : sequence of int, optional
        Order of play (a permutation of ``0..n-1``). Defaults to ``0, 1, ..., n-1``.
    max_steps : int
        Safety cap on the number of steps.
    stop_on_unanimity : bool
        If True, also stop as soon as every agent's latest selection is the same
        choice. This is not part of the published algorithm and is off by default.
    """
    C, b, n, m, order = _validate(C, b, d0, gamma, epsilon, order, max_steps)

    O = np.zeros((n, m))
    P = np.zeros((n, m))
    d = float(d0)
    selections = np.full(n, -1, dtype=np.int64)

    # Exact cycle detection: within one trading-unit epoch, O - P equals the
    # epoch's baseline plus d times an integer matrix K.
    K = np.zeros((n, m), dtype=np.int64)
    recorded: dict = {}
    epoch_states: list = []  # O - P at the start of each step of this epoch
    epoch_choices: list = []  # choice made at each step of this epoch

    steps = 0
    num_cycles = 0
    termination = "max_steps"

    while steps < max_steps:
        steps += 1
        i = order[(steps - 1) % n]

        # Profit for the playing agent under the current offers and payments.
        J_i = b[i] * (O[i, :] - P[i, :]) - C[i, :]
        j = int(np.argmax(J_i))

        key = (i, K.tobytes())
        state = O - P

        # Matrix update (Eqs. (5)-(6)).
        P[i, j] += n * d
        O[:, j] += d
        selections[i] = j
        K[:, j] += 1
        K[i, j] -= n

        if stop_on_unanimity and selections[0] >= 0 and np.all(selections == selections[0]):
            termination = "unanimity"
            break

        first = recorded.get(key)
        if first is not None:
            # Cycle: steps first .. current-1 of this epoch.
            num_cycles += 1
            d *= gamma
            active = sorted(set(epoch_choices[first:]))
            profits = np.stack(
                [b[:, None] * S[:, active] - C[:, active] for S in epoch_states[first:]]
            )  # (cycle length, n, |active|)
            # Largest profit gap between active choices, per agent, over the cycle.
            spread = (profits.max(axis=2) - profits.min(axis=2)).max(axis=0)

            recorded = {}
            epoch_states = []
            epoch_choices = []
            K[:, :] = 0

            if np.all(spread < epsilon):
                termination = "epsilon"
                break
            continue

        recorded[key] = len(epoch_states)
        epoch_states.append(state)
        epoch_choices.append(j)

    played = selections[selections >= 0]
    counts = np.bincount(played, minlength=m)
    choice = int(np.argmax(counts))

    profit = b[:, None] * (O - P) - C
    transfers = P[:, choice] - O[:, choice]

    return TACoResult(
        choice=choice,
        transfers=transfers,
        offer=O,
        pay=P,
        profit=profit,
        selections=selections,
        steps=steps,
        num_cycles=num_cycles,
        trading_unit=d,
        converged=termination != "max_steps",
        termination=termination,
    )
