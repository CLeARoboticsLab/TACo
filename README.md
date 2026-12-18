# TACo: Trading Auction for Consensus

TACo is a decentralized algorithm through which **noncooperative agents agree on one of several choices**.
It needs no central coordinator and no one-to-one communication, and agents never reveal their private costs.
Agents take turns picking their preferred choice. Each pick comes with an offer of a small amount of a
tradable asset to everyone else. When the auction cycles, the trade size shrinks. The auction stops once every agent is
(within a tolerance ε) indifferent among the choices still in play. **Termination is guaranteed** within an a priori
bounded number of steps.

This repository provides the algorithm in **MATLAB, Julia, Python and C++**. All four follow one
[specification](docs/ALGORITHM.md). A shared set of [conformance cases](conformance/) checks that, given the same
inputs, they give the same choice, step count, cycle count and termination reason, and the same transfers up to
floating-point round-off.

> J. Im, F. Fotiadis, D. Delahaye, U. Topcu, D. Fridovich-Keil,
> **Noncooperative Coordination via a Trading-based Auction**,
> *IEEE Transactions on Automatic Control*, 2026. DOI: [10.1109/TAC.2026.3725625](https://doi.org/10.1109/TAC.2026.3725625)

## Problem

There are `n` agents and `m` choices.

- `C` is an `n × m` cost matrix: `C[i, j]` is agent *i*'s private cost if choice *j* is selected.
- `b` is a vector of `n` positive private valuations: `b[i]` is what one unit of the traded asset is worth to agent *i*.

TACo returns one agreed choice `j*` and a one-time net transfer `π[i]` for each agent. A positive `π[i]` means agent
*i* pays. The transfers sum to zero.

The parameters `d0` (initial trading unit, default 1), `γ` (decrement factor in (0, 1), default 0.9) and `ε`
(termination tolerance, default 0.1) are public and shared by all agents. Choose `d0` and `ε` on the same scale as
the costs in `C`. Otherwise the trades, rather than the costs, will drive the outcome.

## Quick start

Every example below runs Example 2 from the paper. The outcome is choice 2 of 2, reached at step 5. Python and C++
report this as index `1`, because they count from 0.

### Python

```bash
pip install "git+https://github.com/CLeARoboticsLab/TACo#subdirectory=python"
```

```python
from taco_consensus import taco

r = taco([[10, 4], [7, 9]], [0.8, 1.2], d0=1.0, gamma=0.9, epsilon=0.1)
r.choice      # 1  (0-based)
r.transfers   # array([ 2., -2.])
```

### Julia

```julia
using Pkg
Pkg.add("TACoConsensus")  # before it is registered: Pkg.add(url = "https://github.com/CLeARoboticsLab/TACo", subdir = "julia")

using TACoConsensus
r = taco([10.0 4.0; 7.0 9.0], [0.8, 1.2]; d0 = 1.0, γ = 0.9, ε = 0.1)  # or gamma=, epsilon=
r.choice      # 2
r.transfers   # [2.0, -2.0]
```

### MATLAB (R2021a or later)

```matlab
addpath("path/to/TACo/matlab")
r = taco([10 4; 7 9], [0.8; 1.2], d0=1, gamma=0.9, epsilon=0.1);
r.choice      % 2
r.transfers   % [2; -2]
```

### C++ (header-only, C++17, no dependencies)

Copy `cpp/include/taco/taco.hpp` into your project, or fetch it with CMake:

```cmake
include(FetchContent)
FetchContent_Declare(taco
    GIT_REPOSITORY https://github.com/CLeARoboticsLab/TACo.git
    GIT_TAG        master
    SOURCE_SUBDIR  cpp)
FetchContent_MakeAvailable(taco)
target_link_libraries(my_app PRIVATE taco::taco)
```

```cpp
#include <taco/taco.hpp>

taco::Result r = taco::run(taco::Matrix{{10, 4}, {7, 9}}, {0.8, 1.2});
r.choice;      // 1  (0-based)
r.transfers;   // {2, -2}
```

## Options and outputs

| | Python | Julia | MATLAB | C++ (`taco::Options`) |
|---|---|---|---|---|
| initial trading unit | `d0` | `d0` | `d0` | `d0` |
| decrement factor | `gamma` | `γ` / `gamma` | `gamma` | `gamma` |
| tolerance | `epsilon` | `ε` / `epsilon` | `epsilon` | `epsilon` |
| order of play | `order` | `order` | `order` | `order` |
| step cap | `max_steps` | `max_steps` | `maxSteps` | `max_steps` |
| stop when all agree (not in the paper) | `stop_on_unanimity` | `stop_on_unanimity` | `stopOnUnanimity` | `stop_on_unanimity` |

Every implementation returns:

- the agreed `choice`;
- the `transfers`;
- the final `offer` (O), `pay` (P) and `profit` (J) matrices;
- each agent's last `selections`;
- the number of `steps` and of detected cycles;
- the final trading unit;
- `converged`, which is false only if the step cap was hit;
- the `termination` reason.

Indices are 0-based in Python and C++, and 1-based in Julia and MATLAB.

## Repository layout

```
docs/ALGORITHM.md     the specification every implementation follows
conformance/          shared test cases (cases.txt) and the script that generates them
python/               taco-consensus package (NumPy)
julia/                TACoConsensus.jl package
matlab/               taco.m
cpp/                  header-only taco.hpp + CMake
```

## Running the tests

```bash
cd python && pip install -e ".[test]" && pytest
julia --project=julia -e 'using Pkg; Pkg.test()'
cmake -S cpp -B build && cmake --build build && ctest --test-dir build
matlab -batch "cd matlab; assertSuccess(runtests('tests'))"
```

If you change the algorithm, update `docs/ALGORITHM.md` and the Python reference, then run
`python conformance/generate_cases.py` and make the other three implementations pass again.

## Citation

If you use TACo in your research, please cite the paper. A machine-readable form is in [`CITATION.cff`](CITATION.cff).

```bibtex
@article{im2026taco,
  author  = {Im, Jaehan and Fotiadis, Filippos and Delahaye, Daniel and Topcu, Ufuk and Fridovich-Keil, David},
  title   = {Noncooperative Coordination via a Trading-based Auction},
  journal = {IEEE Transactions on Automatic Control},
  year    = {2026},
  doi     = {10.1109/TAC.2026.3725625}
}
```

## Acknowledgement

This package was developed at The University of Texas at Austin, in the [Autonomous Systems Group](https://autonomy.oden.utexas.edu/Groups/autonomous-systems-group) and the [CLeAR Lab](https://clearoboticslab.github.io/), as part of the research in the paper cited above.

## Maintainer

Jaehan Im ([@iamjaehan](https://github.com/iamjaehan)), jaehan.im@utexas.edu.

## License

[MIT](LICENSE)
