
clear; clc;
load("dryerDataset.mat");

% Temperature predictor
netT = fitrnet(XTrain, YTrain(:,1), ...
    "Standardize", true, ...
    "ValidationData", {XVal, YVal(:,1)});

% Relative humidity predictor
netRH = fitrnet(XTrain, YTrain(:,2), ...
    "Standardize", true, ...
    "ValidationData", {XVal, YVal(:,2)});

% Test on runs never used for training
Tpred = predict(netT, XTest);
RHpred = predict(netRH, XTest);

rmseT = sqrt(mean((Tpred-YTest(:,1)).^2));
rmseRH = sqrt(mean((RHpred-YTest(:,2)).^2));

fprintf("Temperature RMSE: %.4f K\n", rmseT);
fprintf("RH RMSE: %.5f (fraction)\n", rmseRH);
fprintf("RH RMSE: %.3f percentage points\n", 100*rmseRH);

figure;
subplot(2,1,1);
plot(YTest(:,1), "b"); hold on;
plot(Tpred, "r--");
legend("Actual","Predicted");
ylabel("Temperature (K)");
title("30-second temperature prediction");

subplot(2,1,2);
plot(100*YTest(:,2), "b"); hold on;
plot(100*RHpred, "r--");
legend("Actual","Predicted");
ylabel("RH (%)");
title("30-second humidity prediction");

save("dryerBaseline.mat", ...
    "netT","netRH","rmseT","rmseRH");
