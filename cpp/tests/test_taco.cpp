// Tests for the TACo C++ implementation, including the shared conformance cases.
#include <taco/taco.hpp>

#include <cmath>
#include <fstream>
#include <iostream>
#include <string>

#ifndef TACO_CONFORMANCE_FILE
#define TACO_CONFORMANCE_FILE "../conformance/cases.txt"
#endif

static int failures = 0;

#define CHECK(cond)                                                                   \
    do {                                                                              \
        if (!(cond)) {                                                                \
            ++failures;                                                               \
            std::cerr << __FILE__ << ":" << __LINE__ << ": CHECK failed: " #cond "\n"; \
        }                                                                             \
    } while (0)

static bool close(double a, double b) { return std::fabs(a - b) <= 1e-9 + 1e-9 * std::fabs(b); }

static void test_paper_example() {
    // Paper, Example 2 / Table I.
    taco::Result r = taco::run(taco::Matrix{{10, 4}, {7, 9}}, {0.8, 1.2});
    CHECK(r.choice == 1);
    CHECK(r.steps == 5);
    CHECK(r.num_cycles == 1);
    CHECK(r.termination == taco::Termination::Epsilon);
    CHECK(r.selections[0] == 1 && r.selections[1] == 1);
    CHECK(close(r.transfers[0], 2.0) && close(r.transfers[1], -2.0));
    CHECK(close(r.offer(0, 1), 4.0) && close(r.pay(0, 1), 6.0) && close(r.pay(1, 0), 2.0));
}

static void test_validation() {
    bool threw = false;
    try {
        taco::run(taco::Matrix{{1, 2}}, {0.0});
    } catch (const std::invalid_argument&) {
        threw = true;
    }
    CHECK(threw);
    threw = false;
    try {
        taco::Options o;
        o.order = {0, 0};
        taco::run(taco::Matrix{{1, 2}, {3, 4}}, {1.0, 1.0}, o);
    } catch (const std::invalid_argument&) {
        threw = true;
    }
    CHECK(threw);
}

static void test_conformance(const std::string& path) {
    std::ifstream in(path);
    if (!in) {
        std::cerr << "cannot open " << path << "\n";
        ++failures;
        return;
    }
    std::size_t num_cases = 0;
    in >> num_cases;
    for (std::size_t c = 0; c < num_cases; ++c) {
        std::size_t n, m, max_steps;
        int unan;
        taco::Options opt;
        in >> n >> m >> opt.d0 >> opt.gamma >> opt.epsilon >> max_steps >> unan;
        opt.max_steps = max_steps;
        opt.stop_on_unanimity = unan != 0;
        opt.order.resize(n);
        for (auto& o : opt.order) in >> o;
        taco::Matrix C(n, m);
        for (auto& v : C.data) in >> v;
        std::vector<double> b(n);
        for (auto& v : b) in >> v;
        std::size_t choice, steps, cycles;
        int term;
        in >> choice >> steps >> cycles >> term;
        std::vector<double> transfers(n);
        for (auto& v : transfers) in >> v;

        taco::Result r = taco::run(C, b, opt);
        const int before = failures;
        CHECK(r.choice == choice);
        CHECK(r.steps == steps);
        CHECK(r.num_cycles == cycles);
        CHECK(static_cast<int>(r.termination) == term);
        for (std::size_t i = 0; i < n; ++i) CHECK(close(r.transfers[i], transfers[i]));
        if (failures != before) std::cerr << "  in conformance case " << c << "\n";
    }
    std::cout << "conformance cases: " << num_cases << "\n";
}

int main(int argc, char** argv) {
    test_paper_example();
    test_validation();
    test_conformance(argc > 1 ? argv[1] : TACO_CONFORMANCE_FILE);
    if (failures) {
        std::cerr << failures << " check(s) failed\n";
        return 1;
    }
    std::cout << "all tests passed\n";
    return 0;
}
