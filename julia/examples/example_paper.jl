# Paper, Example 2: two agents, two choices.
using TACoConsensus

C = [10.0 4.0; 7.0 9.0]   # intrinsic costs (agents × choices)
b = [0.8, 1.2]            # private valuations of the traded asset

r = taco(C, b; d0 = 1.0, γ = 0.9, ε = 0.1)

println("agreed choice: ", r.choice)
println("steps: ", r.steps, ", cycles: ", r.num_cycles, ", termination: ", r.termination)
println("transfers (positive = pays): ", r.transfers)
