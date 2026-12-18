# TACo algorithm specification

This page is the specification that the MATLAB, Julia, Python and C++ implementations in this
repository all follow. Given the same inputs, they produce the same choice, step count, cycle count and
termination reason. They also produce the same transfers, up to floating-point round-off.
The cross-language test suite in [`conformance/`](../conformance) checks this.

Reference: J. Im, F. Fotiadis, D. Delahaye, U. Topcu, D. Fridovich-Keil,
*Noncooperative Coordination via a Trading-based Auction*, IEEE Transactions on Automatic Control, 2026.
DOI: [10.1109/TAC.2026.3725625](https://doi.org/10.1109/TAC.2026.3725625).

## Inputs

| Symbol | Meaning | Constraint |
|---|---|---|
| `C` (n × m) | intrinsic cost: `C[i,j]` is agent *i*'s cost if choice *j* is selected | finite |
| `b` (n) | private valuation of one unit of the traded asset | `b[i] > 0` |
| `d0` | initial trading unit | `d0 > 0` |
| `γ` | trading-unit decrement factor | `0 < γ < 1` |
| `ε` | termination tolerance | `ε > 0` |
| `order` | order of play | permutation of the agents; default `1, 2, …, n` |

## State

- `O` (n × m): offer matrix, initially 0.
- `P` (n × m): pay matrix, initially 0.
- `d`: current trading unit, initially `d0`.
- `selections` (n): last choice selected by each agent.
- `recorded`: map from `(agent, O − P)` to the step at which that pair was first seen, since the last reduction of `d`.

## Step k

1. **Playing agent.** `i = order[(k − 1) mod n]`.
2. **Profit.** For every choice `j`, `J[i,j] = b[i] · (O[i,j] − P[i,j]) − C[i,j]` (Eq. 4).
3. **Best response.** `j* = argmax_j J[i,j]`. On ties, the lowest index wins.
4. **Update** (Eqs. 5–6): `P[i,j*] += n·d`, `O[:,j*] += d`, `selections[i] = j*`.
5. **Cycle detection.** Let `s = (i, O − P)`, with `O − P` taken *before* the update of item 4. This is the
   state on which agent *i* based its decision at this step, as in Definitions 2 and 3.
   - If `s` is not in `recorded`, store it with step number `k` and go to the next step.
   - Otherwise, a cycle σ has been detected. σ is made up of the steps from the first occurrence of `s` up to step `k − 1`.
     1. `d ← γ · d` (Eq. 2) and clear `recorded`.
     2. Find the **active choices** `A`: the choices selected at any step of σ (Definition 6).
     3. **ε-termination.** For every agent `i` and every profit matrix `J` seen at a step of σ,
        compute `max_{j∈A} J[i,j] − min_{j∈A} J[i,j]`. If every one of these is `< ε`, stop.
        A cycle with a single active choice always passes this test.

## Output

- `j* = mode(selections)`. On ties, the lowest index wins.
- Transfers `π[i] = P[i,j*] − O[i,j*]`. A positive value means agent *i* pays; the transfers sum to zero.
- Also returned: `O`, `P`, the final profit matrix `J = diag(b)(O − P) − C`, the step count,
  the number of detected cycles, the final `d`, and the termination reason.

## Implementation notes

**Exact cycle detection.** Comparing floating-point matrices for equality is fragile.
Between two reductions of `d`, `O − P` always equals the value it had right after the last reduction,
plus `d` times an integer matrix `K`. Each update adds 1 to column `j*` of `K` and subtracts `n` from
`K[i,j*]`. The implementations therefore use `(i, K)` as the exact cycle key. No rounding
tolerance is needed.

**Clarification of the paper.** Line 20 of Algorithm 1 can be read as checking the state *after* the update.
Read that way, Example 2 terminates at step 4, while Table I says step 5.
Following Definitions 2–3 (the state is the profit matrix the agent *applies* in that step) reproduces Table I exactly,
so that reading is used here. The outcome is the same either way; only the step count shifts by one.

**Carry-over state (line 30).** Right after clearing the record, Algorithm 1 records the state of the detecting step again.
That entry can never be matched, so the implementations start each new record empty. The behaviour is identical.

*Proof.* Let step `k` detect the cycle, with agent `i` choosing `j` under trading unit `d_old`, and let the new unit be `d_new = γ·d_old`.
The carried key can only match at a later step `t` at which agent `i` plays again. Since play is cyclic, every agent plays exactly
`L = (t − k)/n` times during steps `k … t−1`. Agent `i`'s first play is step `k`, made with `d_old`; all the other plays use `d_new`.
For the state to return to the carried one we need `d_old·E + d_new·K = 0`. Here `E` is the update of step `k`
(+1 on column `j`, `−(n−1)` at `(i, j)`) and `K` is the integer update count of steps `k+1 … t−1`.

- On every column other than `j`, `E` is zero. Since `d_new > 0`, `K` must then be zero too, so all agents select that column equally often.
- On column `j`, the equation forces each other agent to select `j` exactly `q = d_old/d_new` more times than agent `i` does during steps `k+1 … t−1`.
- Agent `i` plays exactly one time fewer than every other agent in that window, because its step-`k` play is excluded. Summing over columns gives `q = 1`.

`q = 1` would require `γ = 1`, which contradicts `γ < 1`. Line 30 is also never reached when `n = 1`: with a single agent `O − P` never changes, so TACo terminates at its first cycle.
The suite was also checked against an exact rational-arithmetic transcription of Algorithm 1 that does include line 30.

**Optional extensions** (both disabled by default):

- `stop_on_unanimity`: stop as soon as every agent's latest selection is the same choice.
- `max_steps`: a safety cap. If it is hit, the result reports `converged = false`.

## Worst-case bound (Theorem 4)

The number of steps TACo can spend within cycles before terminating is at most

```
ceil( log_γ( ε / ((m+1) d0 (n−1) b_max) ) ) · n · ((m+1)(n−1))^(n·m)
```

In practice the step count is far smaller (paper, Fig. 7).
