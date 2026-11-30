
%% Extract data from Simulink

% Time vector
t      = out.FanSpeed.Time(:);

% Main dryer signals
fan    = out.FanSpeed.Data(:);
heater = out.HeaterPower.Data(:);
rh     = out.chamberRH.Data(:);
temp   = out.chamberTemp.Data(:);

% Evaporation model signals
drdt   = out.drdt.Data(:);
Twb    = out.Twb.Data(:);
mTotal = out.mtotal.Data(:);

%% Check signal lengths

n = numel(t);

assert(all([numel(fan), numel(heater), numel(rh), ...
            numel(temp), numel(drdt), numel(Twb), ...
            numel(mTotal)] == n), ...
       'One or more logged signals have different lengths.');

%% Create 30-second-ahead prediction targets

Ts = 0.1;
predictionTime = 30;

shift = round(predictionTime / Ts);  % 300 samples

rh_pred   = [rh(shift+1:end); NaN(shift,1)];
temp_pred = [temp(shift+1:end); NaN(shift,1)];

%% Initial conditions

init_temp = repmat(chamber_init_temp, n, 1);
init_RH   = repmat(chamber_init_RH, n, 1);

%% Combine all signals into a table

T = table( ...
    t, fan, heater, rh, temp, ...
    rh_pred, temp_pred, ...
    init_temp, init_RH, ...
    drdt, Twb, mTotal, ...
    'VariableNames', { ...
    'Time_s', ...
    'FanSpeed', ...
    'HeaterPower', ...
    'ChamberRH', ...
    'ChamberTemp', ...
    'RH_30s_ahead', ...
    'HeaterTemp_30s_ahead', ...
    'chamber_init_temp', ...
    'chamber_init_RH', ...
    'drdt', ...
    'Twb', ...
    'Mtotal'});

%% Optional: remove rows without future prediction targets
% Uncomment if you want to save only valid input-target pairs.
% T = T(1:end-shift,:);

%% Generate filename from initial conditions

fileName = sprintf('T%dRH%d_ex.xlsx', ...
    round(chamber_init_temp), ...
    round(chamber_init_RH * 100));

%% Export to Excel

writetable(T, fileName);

fprintf('Data successfully exported to %s\n', fileName);
fprintf('Total samples: %d\n', n);
fprintf('Prediction shift: %d samples (%.1f seconds)\n', ...
    shift, shift*Ts);
