"""Paper, Example 2: two agents, two choices."""

from taco_consensus import taco

C = [[10, 4], [7, 9]]  # intrinsic costs (agents x choices)
b = [0.8, 1.2]         # private valuations of the traded asset

r = taco(C, b, d0=1.0, gamma=0.9, epsilon=0.1)

print("agreed choice:", r.choice, "(0-based)")
print("steps:", r.steps, "cycles:", r.num_cycles, "termination:", r.termination)
print("transfers (positive = pays):", r.transfers)
