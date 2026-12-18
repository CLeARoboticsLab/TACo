using TACoConsensus
using Test

const CASES = joinpath(@__DIR__, "..", "..", "conformance", "cases.txt")
const TERMINATION = Dict(0 => :epsilon, 1 => :unanimity, 2 => :max_steps)

function load_cases(path)
    tokens = split(read(path, String))
    pos = Ref(1)
    take(k) = (out = tokens[pos[]:pos[]+k-1]; pos[] += k; out)
    cases = []
    for _ in 1:parse(Int, take(1)[1])
        n, m = parse.(Int, take(2))
        d0, γ, ε = parse.(Float64, take(3))
        max_steps, unan = parse.(Int, take(2))
        order = parse.(Int, take(n)) .+ 1
        C = permutedims(reshape(parse.(Float64, take(n * m)), m, n))
        b = parse.(Float64, take(n))
        choice, steps, cycles, term = parse.(Int, take(4))
        transfers = parse.(Float64, take(n))
        push!(cases, (; C, b, d0, γ, ε, max_steps, unan = unan == 1, order,
                      choice = choice + 1, steps, cycles, termination = TERMINATION[term], transfers))
    end
    return cases
end

@testset "TACoConsensus" begin
    @testset "Paper Example 2 (Table I)" begin
        r = taco([10.0 4.0; 7.0 9.0], [0.8, 1.2]; d0 = 1, γ = 0.9, ε = 0.1)
        @test r.choice == 2
        @test r.steps == 5
        @test r.num_cycles == 1
        @test r.termination == :epsilon
        @test r.selections == [2, 2]
        @test r.offer ≈ [1 4; 1 4]
        @test r.pay ≈ [0 6; 2 2]
        @test r.transfers ≈ [2, -2]
    end

    @testset "ASCII keyword aliases" begin
        r1 = taco([10.0 4.0; 7.0 9.0], [0.8, 1.2]; γ = 0.5, ε = 0.01)
        r2 = taco([10.0 4.0; 7.0 9.0], [0.8, 1.2]; gamma = 0.5, epsilon = 0.01)
        @test r1.steps == r2.steps && r1.choice == r2.choice
    end

    @testset "Input validation" begin
        @test_throws ArgumentError taco([1.0 2.0], [0.0])
        @test_throws ArgumentError taco([1.0 2.0], [1.0]; γ = 1.0)
        @test_throws ArgumentError taco([1.0 2.0; 3.0 4.0], [1.0, 1.0]; order = [1, 1])
    end

    # The shared cases live at the repository root; they are absent when the package is
    # installed from the registry, which ships only this directory.
    isfile(CASES) || @info "Conformance cases not found; skipping" CASES
    isfile(CASES) && @testset "Conformance" begin
        for c in load_cases(CASES)
            r = taco(c.C, c.b; d0 = c.d0, γ = c.γ, ε = c.ε, order = c.order,
                     max_steps = c.max_steps, stop_on_unanimity = c.unan)
            @test r.choice == c.choice
            @test r.steps == c.steps
            @test r.num_cycles == c.cycles
            @test r.termination == c.termination
            @test isapprox(r.transfers, c.transfers; rtol = 1e-9, atol = 1e-9)
            @test abs(sum(r.transfers)) < 1e-9
        end
    end
end
