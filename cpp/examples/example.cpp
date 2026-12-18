// Paper, Example 2: two agents, two choices.
#include <taco/taco.hpp>

#include <iostream>

int main() {
    taco::Matrix C{{10, 4}, {7, 9}};       // intrinsic costs (agents x choices)
    std::vector<double> b{0.8, 1.2};       // private valuations of the traded asset

    taco::Options opt;
    opt.d0 = 1.0;
    opt.gamma = 0.9;
    opt.epsilon = 0.1;

    taco::Result r = taco::run(C, b, opt);

    std::cout << "agreed choice: " << r.choice << " (0-based)\n"
              << "steps: " << r.steps << ", cycles: " << r.num_cycles
              << ", termination: " << taco::to_string(r.termination) << "\n";
    for (std::size_t i = 0; i < r.transfers.size(); ++i)
        std::cout << "agent " << i << " transfer: " << r.transfers[i] << "\n";
}
