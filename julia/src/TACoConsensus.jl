"""
    TACoConsensus

Trading Auction for Consensus: a decentralized auction through which noncooperative agents
agree on one of `m` choices. See `taco` and `docs/ALGORITHM.md` in the repository.
"""
module TACoConsensus

export taco, TACoResult

"""
    TACoResult

Outcome of a TACo run. Indices are 1-based.

- `choice`: agreed choice `j*` (most frequent final selection; smallest index on ties).
- `transfers`: net one-time transfer of each agent, `P[i,j*] - O[i,j*]` (positive = pays).
- `offer`, `pay`: final offer matrix `O` and pay matrix `P` (n × m).
- `profit`: final profit matrix `J = diag(b) (O - P) - C`.
- `selections`: last choice of each agent (0 if the agent never played).
- `steps`: number of auction steps.
- `num_cycles`: number of detected cycles (= trading-unit reductions).
- `trading_unit`: trading unit `d` at termination.
- `converged`: `true` unless the run hit `max_steps`.
- `termination`: `:epsilon`, `:unanimity` or `:max_steps`.
"""
struct TACoResult
    choice::Int
    transfers::Vector{Float64}
    offer::Matrix{Float64}
    pay::Matrix{Float64}
    profit::Matrix{Float64}
    selections::Vector{Int}
    steps::Int
    num_cycles::Int
    trading_unit::Float64
    converged::Bool
    termination::Symbol
end

"""
    taco(C, b; d0=1.0, γ=0.9, ε=0.1, order=1:n, max_steps=1_000_000, stop_on_unanimity=false)

Run the Trading Auction for Consensus.

- `C`: `n × m` intrinsic cost matrix; `C[i,j]` is agent `i`'s cost if choice `j` is selected.
- `b`: length-`n` vector of private valuations of the traded asset (strictly positive).
- `d0`: initial trading unit.
- `γ`: trading-unit decrement factor in `(0, 1)`, applied at every detected cycle.
- `ε`: termination tolerance.
- `order`: order of play (a permutation of `1:n`).
- `max_steps`: safety cap on the number of steps.
- `stop_on_unanimity`: also stop once every agent's latest selection agrees
  (not part of the published algorithm; off by default).

ASCII keyword aliases `gamma` and `epsilon` are also accepted.
"""
function taco(C::AbstractMatrix{<:Real}, b::AbstractVector{<:Real};
              d0::Real=1.0, γ::Real=0.9, ε::Real=0.1,
              gamma::Union{Nothing,Real}=nothing, epsilon::Union{Nothing,Real}=nothing,
              order=nothing, max_steps::Integer=1_000_000,
              stop_on_unanimity::Bool=false)
    γ = gamma === nothing ? Float64(γ) : Float64(gamma)
    ε = epsilon === nothing ? Float64(ε) : Float64(epsilon)
    C = Matrix{Float64}(C)
    b = Vector{Float64}(b)
    n, m = size(C)
    order = order === nothing ? collect(1:n) : collect(Int, order)

    n >= 1 && m >= 1 || throw(ArgumentError("C must be a non-empty n × m matrix"))
    length(b) == n || throw(ArgumentError("b must have length n = $n"))
    all(isfinite, C) || throw(ArgumentError("C must be finite"))
    all(x -> isfinite(x) && x > 0, b) || throw(ArgumentError("b must be finite and strictly positive"))
    isfinite(d0) && d0 > 0 || throw(ArgumentError("d0 must be > 0"))
    0 < γ < 1 || throw(ArgumentError("γ must be in (0, 1)"))
    isfinite(ε) && ε > 0 || throw(ArgumentError("ε must be > 0"))
    max_steps >= 1 || throw(ArgumentError("max_steps must be >= 1"))
    sort(order) == collect(1:n) || throw(ArgumentError("order must be a permutation of 1:n"))

    O = zeros(n, m)
    P = zeros(n, m)
    d = Float64(d0)
    selections = zeros(Int, n)

    # Exact cycle detection: within one trading-unit epoch, O - P equals the
    # epoch's baseline plus d times an integer matrix K.
    K = zeros(Int, n, m)
    recorded = Dict{Tuple{Int,Matrix{Int}},Int}()
    epoch_states = Matrix{Float64}[]
    epoch_choices = Int[]

    steps = 0
    num_cycles = 0
    termination = :max_steps
    J_i = zeros(m)

    while steps < max_steps
        steps += 1
        i = order[mod(steps - 1, n) + 1]

        for j in 1:m
            J_i[j] = b[i] * (O[i, j] - P[i, j]) - C[i, j]
        end
        jstar = argmax(J_i)

        key = (i, copy(K))
        state = O - P

        P[i, jstar] += n * d
        O[:, jstar] .+= d
        selections[i] = jstar
        K[:, jstar] .+= 1
        K[i, jstar] -= n

        if stop_on_unanimity && selections[1] != 0 && all(==(selections[1]), selections)
            termination = :unanimity
            break
        end

        first = get(recorded, key, 0)
        if first != 0
            num_cycles += 1
            d *= γ
            active = sort!(unique(epoch_choices[first:end]))
            spread = zeros(n)
            for S in epoch_states[first:end], a in 1:n
                hi = -Inf
                lo = Inf
                for j in active
                    v = b[a] * S[a, j] - C[a, j]
                    hi = max(hi, v)
                    lo = min(lo, v)
                end
                spread[a] = max(spread[a], hi - lo)
            end

            empty!(recorded)
            empty!(epoch_states)
            empty!(epoch_choices)
            fill!(K, 0)

            if all(<(ε), spread)
                termination = :epsilon
                break
            end
            continue
        end

        push!(epoch_states, state)
        push!(epoch_choices, jstar)
        recorded[key] = length(epoch_states)
    end

    counts = zeros(Int, m)
    for s in selections
        s > 0 && (counts[s] += 1)
    end
    choice = argmax(counts)

    profit = b .* (O .- P) .- C
    transfers = P[:, choice] .- O[:, choice]

    return TACoResult(choice, transfers, O, P, profit, selections, steps, num_cycles, d,
                      termination != :max_steps, termination)
end

end # module
