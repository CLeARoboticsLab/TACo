# taco-consensus

Python implementation of the **Trading Auction for Consensus (TACo)**. TACo is a decentralized auction through which
noncooperative agents agree on one of several choices without revealing their private costs.

```python
from taco_consensus import taco

r = taco([[10, 4], [7, 9]], [0.8, 1.2], d0=1.0, gamma=0.9, epsilon=0.1)
print(r.choice, r.transfers)   # 1 [ 2. -2.]   (indices are 0-based)
```

See the [repository README](https://github.com/CLeARoboticsLab/TACo) for the MATLAB, Julia and C++ versions, the
algorithm specification and the citation.

Reference: J. Im, F. Fotiadis, D. Delahaye, U. Topcu, D. Fridovich-Keil, *Noncooperative Coordination via a
Trading-based Auction*, IEEE Transactions on Automatic Control, 2026. DOI: 10.1109/TAC.2026.3725625.
