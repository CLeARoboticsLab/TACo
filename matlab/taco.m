function result = taco(C, b, options)
%TACO Trading Auction for Consensus.
%   RESULT = TACO(C, b) runs TACo on the n-by-m intrinsic cost matrix C
%   (C(i,j) is agent i's cost if choice j is selected) with the vector of
%   strictly positive private valuations b (length n).
%
%   RESULT = TACO(C, b, Name=Value) sets options:
%     d0              initial trading unit                  (default 1)
%     gamma           trading-unit decrement factor in (0,1) (default 0.9)
%     epsilon         termination tolerance                 (default 0.1)
%     order           order of play, a permutation of 1:n   (default 1:n)
%     maxSteps        safety cap on the number of steps     (default 1e6)
%     stopOnUnanimity also stop once all agents' latest selections agree;
%                     not part of the published algorithm   (default false)
%
%   RESULT is a struct with fields (indices are 1-based):
%     choice       agreed choice j* (most frequent final selection; smallest index on ties)
%     transfers    n-by-1 net transfers P(i,j*) - O(i,j*) (positive = pays)
%     offer, pay   final offer matrix O and pay matrix P
%     profit       final profit matrix J = diag(b)*(O - P) - C
%     selections   n-by-1 last choice of each agent (0 if it never played)
%     steps        number of auction steps
%     numCycles    number of detected cycles (= trading-unit reductions)
%     tradingUnit  trading unit d at termination
%     converged    true unless the run hit maxSteps
%     termination  "epsilon", "unanimity" or "maxSteps"
%
%   Example (paper, Example 2):
%     r = taco([10 4; 7 9], [0.8; 1.2]);
%     r.choice   % 2
%     r.steps    % 5
%
%   See docs/ALGORITHM.md in the repository for the full specification.

arguments
    C (:,:) double {mustBeFinite, mustBeNonempty}
    b (:,1) double {mustBeFinite, mustBePositive}
    options.d0 (1,1) double {mustBeFinite, mustBePositive} = 1
    options.gamma (1,1) double {mustBeGreaterThan(options.gamma, 0), mustBeLessThan(options.gamma, 1)} = 0.9
    options.epsilon (1,1) double {mustBeFinite, mustBePositive} = 0.1
    options.order (1,:) double = []
    options.maxSteps (1,1) double {mustBeInteger, mustBePositive} = 1e6
    options.stopOnUnanimity (1,1) logical = false
end

[n, m] = size(C);
if numel(b) ~= n
    error('taco:InvalidInput', 'b must have length n = %d.', n);
end
order = options.order;
if isempty(order)
    order = 1:n;
end
if ~isequal(sort(order), 1:n)
    error('taco:InvalidInput', 'order must be a permutation of 1:n.');
end
gamma = options.gamma;
epsilon = options.epsilon;
maxSteps = options.maxSteps;

O = zeros(n, m);
P = zeros(n, m);
d = options.d0;
selections = zeros(n, 1);

% Exact cycle detection: within one trading-unit epoch, O - P equals the
% epoch's baseline plus d times an integer matrix K.
K = zeros(n, m, 'int64');
recorded = containers.Map('KeyType', 'char', 'ValueType', 'double');
epochStates = cell(1, 64);
epochChoices = zeros(1, 64);
epochLen = 0;

steps = 0;
numCycles = 0;
termination = "maxSteps";

while steps < maxSteps
    steps = steps + 1;
    i = order(mod(steps - 1, n) + 1);

    Ji = b(i) * (O(i, :) - P(i, :)) - C(i, :);
    [~, j] = max(Ji);

    key = sprintf('%d,', i, K);
    state = O - P;

    P(i, j) = P(i, j) + n * d;
    O(:, j) = O(:, j) + d;
    selections(i) = j;
    K(:, j) = K(:, j) + 1;
    K(i, j) = K(i, j) - n;

    if options.stopOnUnanimity && selections(1) ~= 0 && all(selections == selections(1))
        termination = "unanimity";
        break;
    end

    if isKey(recorded, key)
        first = recorded(key);
        numCycles = numCycles + 1;
        d = gamma * d;

        active = unique(epochChoices(first:epochLen));
        spread = zeros(n, 1);
        for t = first:epochLen
            Jt = b .* epochStates{t}(:, active) - C(:, active);
            spread = max(spread, max(Jt, [], 2) - min(Jt, [], 2));
        end

        recorded = containers.Map('KeyType', 'char', 'ValueType', 'double');
        epochLen = 0;
        K(:) = 0;

        if all(spread < epsilon)
            termination = "epsilon";
            break;
        end
        continue;
    end

    epochLen = epochLen + 1;
    if epochLen > numel(epochChoices)
        epochStates{2 * epochLen} = [];
        epochChoices(2 * epochLen) = 0;
    end
    epochStates{epochLen} = state;
    epochChoices(epochLen) = j;
    recorded(key) = epochLen;
end

counts = accumarray(selections(selections > 0), 1, [m, 1]);
[~, choice] = max(counts);

result = struct();
result.choice = choice;
result.transfers = P(:, choice) - O(:, choice);
result.offer = O;
result.pay = P;
result.profit = b .* (O - P) - C;
result.selections = selections;
result.steps = steps;
result.numCycles = numCycles;
result.tradingUnit = d;
result.converged = termination ~= "maxSteps";
result.termination = termination;
end
