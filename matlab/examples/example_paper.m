% Paper, Example 2: two agents, two choices.
addpath(fullfile(fileparts(mfilename("fullpath")), ".."));

C = [10 4; 7 9];     % intrinsic costs (agents x choices)
b = [0.8; 1.2];      % private valuations of the traded asset

r = taco(C, b, d0=1, gamma=0.9, epsilon=0.1);

fprintf("agreed choice: %d\n", r.choice);
fprintf("steps: %d, cycles: %d, termination: %s\n", r.steps, r.numCycles, r.termination);
fprintf("transfers (positive = pays): %s\n", mat2str(r.transfers', 4));
