classdef TacoTest < matlab.unittest.TestCase
    % Run with:  results = runtests("tests");   (from the matlab/ folder)

    methods (TestClassSetup)
        function addSource(testCase)
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(fileparts(mfilename("fullpath")), "..")));
        end
    end

    methods (Test)
        function paperExample2(testCase)
            % Paper, Example 2 / Table I.
            r = taco([10 4; 7 9], [0.8; 1.2], d0=1, gamma=0.9, epsilon=0.1);
            testCase.verifyEqual(r.choice, 2);
            testCase.verifyEqual(r.steps, 5);
            testCase.verifyEqual(r.numCycles, 1);
            testCase.verifyEqual(r.termination, "epsilon");
            testCase.verifyEqual(r.selections, [2; 2]);
            testCase.verifyEqual(r.offer, [1 4; 1 4], AbsTol=1e-12);
            testCase.verifyEqual(r.pay, [0 6; 2 2], AbsTol=1e-12);
            testCase.verifyEqual(r.transfers, [2; -2], AbsTol=1e-12);
        end

        function inputValidation(testCase)
            testCase.verifyError(@() taco([1 2], 0), ?MException);
            testCase.verifyError(@() taco([1 2], 1, gamma=1), ?MException);
            testCase.verifyError(@() taco([1 2; 3 4], [1; 1], order=[1 1]), "taco:InvalidInput");
        end

        function conformance(testCase)
            file = fullfile(fileparts(mfilename("fullpath")), "..", "..", "conformance", "cases.txt");
            tok = str2double(strsplit(strtrim(fileread(file))));
            pos = 1;
            numCases = tok(pos); pos = pos + 1;
            termNames = ["epsilon", "unanimity", "maxSteps"];
            for c = 1:numCases
                n = tok(pos); m = tok(pos + 1); pos = pos + 2;
                d0 = tok(pos); gamma = tok(pos + 1); epsilon = tok(pos + 2);
                maxSteps = tok(pos + 3); unan = tok(pos + 4) == 1; pos = pos + 5;
                order = tok(pos:pos + n - 1) + 1; pos = pos + n;
                C = reshape(tok(pos:pos + n * m - 1), m, n)'; pos = pos + n * m;
                b = tok(pos:pos + n - 1)'; pos = pos + n;
                expected = tok(pos:pos + 3); pos = pos + 4;
                transfers = tok(pos:pos + n - 1)'; pos = pos + n;

                r = taco(C, b, d0=d0, gamma=gamma, epsilon=epsilon, order=order, ...
                    maxSteps=maxSteps, stopOnUnanimity=unan);
                msg = sprintf("conformance case %d", c - 1);
                testCase.verifyEqual(r.choice, expected(1) + 1, msg);
                testCase.verifyEqual(r.steps, expected(2), msg);
                testCase.verifyEqual(r.numCycles, expected(3), msg);
                testCase.verifyEqual(r.termination, termNames(expected(4) + 1), msg);
                testCase.verifyEqual(r.transfers, transfers, "AbsTol", 1e-9, "RelTol", 1e-9, msg);
            end
        end
    end
end
