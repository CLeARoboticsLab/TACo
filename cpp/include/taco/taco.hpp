// Trading Auction for Consensus (TACo) -- header-only C++17 implementation.
//
// See docs/ALGORITHM.md in the repository for the specification.
// SPDX-License-Identifier: MIT
#ifndef TACO_TACO_HPP
#define TACO_TACO_HPP

#include <algorithm>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <limits>
#include <map>
#include <numeric>
#include <stdexcept>
#include <string>
#include <vector>

namespace taco {

/// Dense row-major matrix of doubles.
struct Matrix {
    std::size_t rows = 0;
    std::size_t cols = 0;
    std::vector<double> data;

    Matrix() = default;
    Matrix(std::size_t r, std::size_t c, double value = 0.0) : rows(r), cols(c), data(r * c, value) {}
    /// Build from nested rows, e.g. Matrix({{10, 4}, {7, 9}}).
    Matrix(std::initializer_list<std::initializer_list<double>> init) {
        rows = init.size();
        cols = rows ? init.begin()->size() : 0;
        data.reserve(rows * cols);
        for (const auto& row : init) {
            if (row.size() != cols) throw std::invalid_argument("taco::Matrix: ragged rows");
            data.insert(data.end(), row.begin(), row.end());
        }
    }

    double& operator()(std::size_t i, std::size_t j) { return data[i * cols + j]; }
    double operator()(std::size_t i, std::size_t j) const { return data[i * cols + j]; }
};

enum class Termination { Epsilon, Unanimity, MaxSteps };

inline const char* to_string(Termination t) {
    switch (t) {
        case Termination::Epsilon: return "epsilon";
        case Termination::Unanimity: return "unanimity";
        default: return "max_steps";
    }
}

struct Options {
    double d0 = 1.0;                ///< initial trading unit
    double gamma = 0.9;             ///< trading-unit decrement factor in (0, 1)
    double epsilon = 0.1;           ///< termination tolerance
    std::vector<std::size_t> order; ///< order of play (permutation of 0..n-1); empty = 0..n-1
    std::size_t max_steps = 1000000;///< safety cap on the number of steps
    bool stop_on_unanimity = false; ///< also stop once all latest selections agree (not in the paper)
};

/// Outcome of a TACo run. Indices are 0-based.
struct Result {
    std::size_t choice = 0;          ///< agreed choice j* (most frequent final selection; lowest on ties)
    std::vector<double> transfers;   ///< P(i, j*) - O(i, j*) (positive = pays)
    Matrix offer;                    ///< final offer matrix O
    Matrix pay;                      ///< final pay matrix P
    Matrix profit;                   ///< final profit matrix J = diag(b)(O - P) - C
    std::vector<long> selections;    ///< last choice of each agent (-1 if it never played)
    std::size_t steps = 0;           ///< number of auction steps
    std::size_t num_cycles = 0;      ///< number of detected cycles (= trading-unit reductions)
    double trading_unit = 0.0;       ///< trading unit d at termination
    bool converged = false;          ///< false only if max_steps was hit
    Termination termination = Termination::MaxSteps;
};

/// Run the Trading Auction for Consensus.
///
/// @param C  n x m intrinsic cost matrix; C(i, j) is agent i's cost if choice j is selected.
/// @param b  private valuations of the traded asset (length n, strictly positive).
inline Result run(const Matrix& C, const std::vector<double>& b, const Options& opt = Options()) {
    const std::size_t n = C.rows;
    const std::size_t m = C.cols;
    if (n == 0 || m == 0 || C.data.size() != n * m)
        throw std::invalid_argument("taco: C must be a non-empty n x m matrix");
    if (b.size() != n) throw std::invalid_argument("taco: b must have length n");
    for (double c : C.data)
        if (!std::isfinite(c)) throw std::invalid_argument("taco: C must be finite");
    for (double v : b)
        if (!std::isfinite(v) || v <= 0) throw std::invalid_argument("taco: b must be finite and > 0");
    if (!std::isfinite(opt.d0) || opt.d0 <= 0) throw std::invalid_argument("taco: d0 must be > 0");
    if (!(opt.gamma > 0 && opt.gamma < 1)) throw std::invalid_argument("taco: gamma must be in (0, 1)");
    if (!std::isfinite(opt.epsilon) || opt.epsilon <= 0)
        throw std::invalid_argument("taco: epsilon must be > 0");
    if (opt.max_steps < 1) throw std::invalid_argument("taco: max_steps must be >= 1");

    std::vector<std::size_t> order = opt.order;
    if (order.empty()) {
        order.resize(n);
        std::iota(order.begin(), order.end(), std::size_t{0});
    } else {
        std::vector<std::size_t> sorted = order;
        std::sort(sorted.begin(), sorted.end());
        bool ok = sorted.size() == n;
        for (std::size_t k = 0; ok && k < n; ++k) ok = sorted[k] == k;
        if (!ok) throw std::invalid_argument("taco: order must be a permutation of 0..n-1");
    }

    const double nd_factor = static_cast<double>(n);
    Matrix O(n, m), P(n, m);
    double d = opt.d0;
    std::vector<long> selections(n, -1);

    // Exact cycle detection: within one trading-unit epoch, O - P equals the
    // epoch's baseline plus d times an integer matrix K. Key = (agent, K).
    std::vector<std::int64_t> K(n * m, 0);
    std::map<std::vector<std::int64_t>, std::size_t> recorded;
    std::vector<std::vector<double>> epoch_states;  // O - P at the start of each step
    std::vector<std::size_t> epoch_choices;

    std::size_t steps = 0, num_cycles = 0;
    Termination termination = Termination::MaxSteps;

    while (steps < opt.max_steps) {
        ++steps;
        const std::size_t i = order[(steps - 1) % n];

        std::size_t jstar = 0;
        double best = -std::numeric_limits<double>::infinity();
        for (std::size_t j = 0; j < m; ++j) {
            const double diff = O(i, j) - P(i, j);
            const double gain = b[i] * diff;
            const double value = gain - C(i, j);
            if (value > best) {
                best = value;
                jstar = j;
            }
        }

        std::vector<std::int64_t> key;
        key.reserve(n * m + 1);
        key.push_back(static_cast<std::int64_t>(i));
        key.insert(key.end(), K.begin(), K.end());

        std::vector<double> state(n * m);
        for (std::size_t k = 0; k < n * m; ++k) state[k] = O.data[k] - P.data[k];

        P(i, jstar) += nd_factor * d;
        for (std::size_t a = 0; a < n; ++a) {
            O(a, jstar) += d;
            K[a * m + jstar] += 1;
        }
        K[i * m + jstar] -= static_cast<std::int64_t>(n);
        selections[i] = static_cast<long>(jstar);

        if (opt.stop_on_unanimity && selections[0] >= 0 &&
            std::all_of(selections.begin(), selections.end(), [&](long s) { return s == selections[0]; })) {
            termination = Termination::Unanimity;
            break;
        }

        auto found = recorded.find(key);
        if (found != recorded.end()) {
            const std::size_t first = found->second;
            ++num_cycles;
            d *= opt.gamma;

            std::vector<std::size_t> active(epoch_choices.begin() + static_cast<std::ptrdiff_t>(first),
                                            epoch_choices.end());
            std::sort(active.begin(), active.end());
            active.erase(std::unique(active.begin(), active.end()), active.end());

            std::vector<double> spread(n, 0.0);
            for (std::size_t t = first; t < epoch_states.size(); ++t) {
                const std::vector<double>& S = epoch_states[t];
                for (std::size_t a = 0; a < n; ++a) {
                    double hi = -std::numeric_limits<double>::infinity();
                    double lo = std::numeric_limits<double>::infinity();
                    for (std::size_t j : active) {
                        const double gain = b[a] * S[a * m + j];
                        const double v = gain - C(a, j);
                        hi = std::max(hi, v);
                        lo = std::min(lo, v);
                    }
                    spread[a] = std::max(spread[a], hi - lo);
                }
            }

            recorded.clear();
            epoch_states.clear();
            epoch_choices.clear();
            std::fill(K.begin(), K.end(), 0);

            if (std::all_of(spread.begin(), spread.end(), [&](double s) { return s < opt.epsilon; })) {
                termination = Termination::Epsilon;
                break;
            }
            continue;
        }

        recorded.emplace(std::move(key), epoch_states.size());
        epoch_states.push_back(std::move(state));
        epoch_choices.push_back(jstar);
    }

    std::vector<std::size_t> counts(m, 0);
    for (long s : selections)
        if (s >= 0) ++counts[static_cast<std::size_t>(s)];
    std::size_t choice = 0;
    for (std::size_t j = 1; j < m; ++j)
        if (counts[j] > counts[choice]) choice = j;

    Result r;
    r.choice = choice;
    r.transfers.resize(n);
    r.profit = Matrix(n, m);
    for (std::size_t a = 0; a < n; ++a) {
        r.transfers[a] = P(a, choice) - O(a, choice);
        for (std::size_t j = 0; j < m; ++j) {
            const double gain = b[a] * (O(a, j) - P(a, j));
            r.profit(a, j) = gain - C(a, j);
        }
    }
    r.offer = std::move(O);
    r.pay = std::move(P);
    r.selections = std::move(selections);
    r.steps = steps;
    r.num_cycles = num_cycles;
    r.trading_unit = d;
    r.converged = termination != Termination::MaxSteps;
    r.termination = termination;
    return r;
}

}  // namespace taco

#endif  // TACO_TACO_HPP
