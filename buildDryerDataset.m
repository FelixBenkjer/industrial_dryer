
clear; clc;

folder = "dryer_runs";
files = dir(fullfile(folder, "*.xlsx"));

assert(numel(files) >= 3, ...
    "Place at least 3 run files in the dryer_runs folder.");

rng(42);
order = randperm(numel(files));

% Split by complete simulation run
nRuns = numel(files);
nTrain = max(1, floor(0.70*nRuns));
nVal = max(1, floor(0.15*nRuns));

% Keep at least one run for testing
if nTrain + nVal >= nRuns
    nTrain = nRuns - 2;
    nVal = 1;
end

trainIDs = order(1:nTrain);
valIDs = order(nTrain+1:nTrain+nVal);
testIDs = order(nTrain+nVal+1:end);

Xrun = cell(nRuns,1);
Yrun = cell(nRuns,1);

for r = 1:nRuns

    filename = fullfile(files(r).folder, files(r).name);
    opts = detectImportOptions(filename);
    opts.VariableNamingRule = "preserve";
    D = readtable(filename, opts);

    % Inputs: current state, controls, and initial conditions
    X = [D.Time_s, ...
         D.FanSpeed, ...
         D.HeaterPower, ...
         D.ChamberRH, ...
         D.HeaterTemp, ...
         D.chamber_init_temp, ...
         D.chamber_init_RH];

    % Targets are already 30 seconds ahead in Excel
    Y = [D.HeaterTemp_30s_ahead, ...
         D.RH_30s_ahead];

    % Remove rows where targets or inputs are missing
    valid = all(isfinite(X),2) & all(isfinite(Y),2);

    Xrun{r} = X(valid,:);
    Yrun{r} = Y(valid,:);

    fprintf("%s: %d valid rows\n", ...
        files(r).name, sum(valid));
end

% Combine runs after splitting
XTrain = vertcat(Xrun{trainIDs});
YTrain = vertcat(Yrun{trainIDs});

XVal = vertcat(Xrun{valIDs});
YVal = vertcat(Yrun{valIDs});

XTest = vertcat(Xrun{testIDs});
YTest = vertcat(Yrun{testIDs});

save("dryerDataset.mat", ...
    "XTrain","YTrain","XVal","YVal","XTest","YTest", ...
    "trainIDs","valIDs","testIDs","files");

fprintf("\nTraining rows:   %d\n", size(XTrain,1));
fprintf("Validation rows: %d\n", size(XVal,1));
fprintf("Testing rows:    %d\n", size(XTest,1));
