%% Settings
folder = 'dryer_runs';

% Fan model: 0.1 kg/s of air -> 5 kW of fan power
fan_ref_flow  = 0.1;      % kg/s
fan_ref_power = 5000;     % W
fan_exponent  = 1;        % 1 = linear with airflow, 3 = fan affinity law

%% Extract data from Simulink (each signal keeps its own time vector)
fan_ts    = out.FanSpeed;
heater_ts = out.HeaterPower;
rh_ts     = out.chamberRH;
temp_ts   = out.chamberTemp;

%% Build a common time base (union of all sample times)
t = unique([fan_ts.Time(:); heater_ts.Time(:); ...
            rh_ts.Time(:);  temp_ts.Time(:)]);
n = numel(t);

%% Align each signal to the common time base
% NaN is returned outside a signal's own time range (no extrapolation).
fan    = alignSignal(fan_ts,    t);
heater = alignSignal(heater_ts, t);
rh     = alignSignal(rh_ts,     t);
temp   = alignSignal(temp_ts,   t);

%% Power and energy
% Fan power [W] (FanSpeed is air mass flow in kg/s)
fanPower   = fan_ref_power * (fan ./ fan_ref_flow) .^ fan_exponent;
totalPower = heater + fanPower;

% Only integrate where all needed signals exist (alignSignal can return NaN)
valid = ~isnan(t) & ~isnan(fan) & ~isnan(heater);

% Cumulative energy [kWh] using the trapezoid rule on the real time stamps
% (the Simulink time base is non-uniform, so don't use sum(P)*dt)
cumEnergy = nan(n, 1);
cumEnergy(valid) = cumtrapz(t(valid), totalPower(valid)) / 3.6e6;

tv = t(valid);
E_heater_kWh = trapz(tv, heater(valid))   / 3.6e6;
E_fan_kWh    = trapz(tv, fanPower(valid)) / 3.6e6;
E_total_kWh  = E_heater_kWh + E_fan_kWh;
runTime_s    = tv(end) - tv(1);
avgPower_W   = E_total_kWh * 3.6e6 / runTime_s;

%% Combine all signals into a table
T = table( ...
    t, fan, heater, rh, temp, fanPower, totalPower, cumEnergy, ...
    'VariableNames', { ...
    'Time_s', ...
    'FanSpeed', ...
    'HeaterPower', ...
    'ChamberRH', ...
    'ChamberTemp', ...
    'FanPower_W', ...
    'TotalPower_W', ...
    'CumEnergy_kWh'});

%% Summary table
S = table( ...
    {'Fan reference airflow (kg/s)'; ...
     'Fan reference power (W)'; ...
     'Fan power exponent'; ...
     'Run time (s)'; ...
     'Heater energy (kWh)'; ...
     'Fan energy (kWh)'; ...
     'Total energy (kWh)'; ...
     'Total energy (kJ)'; ...
     'Average power (W)'}, ...
    [fan_ref_flow; fan_ref_power; fan_exponent; runTime_s; ...
     E_heater_kWh; E_fan_kWh; E_total_kWh; E_total_kWh*3600; avgPower_W], ...
    'VariableNames', {'Item', 'Value'});

%% Make sure the output folder exists
if ~isfolder(folder)
    mkdir(folder);
end

%% Generate filename from initial conditions
fileName = sprintf('no_control.xlsx', ...
    round(chamber_init_temp), ...
    round(chamber_init_RH * 100));
filePath = fullfile(folder, fileName);

%% Export to Excel
% Delete an old file first so stale sheets from a previous run don't linger
if isfile(filePath)
    delete(filePath);
end
writetable(T, filePath, 'Sheet', 'Sheet1');
writetable(S, filePath, 'Sheet', 'Energy Summary');

fprintf('Data successfully exported to %s\n', filePath);
fprintf('Total samples: %d\n', n);
fprintf('\n--- Energy used during run (%.1f s) ---\n', runTime_s);
fprintf('Heater : %8.4f kWh\n', E_heater_kWh);
fprintf('Fan    : %8.4f kWh\n', E_fan_kWh);
fprintf('Total  : %8.4f kWh (%.1f kJ)\n', E_total_kWh, E_total_kWh*3600);
fprintf('Average power: %.1f W\n', avgPower_W);

%% Local function (must be at the end of the script)
function y = alignSignal(ts, tCommon)
    tt = ts.Time(:);
    d  = ts.Data(:);
    % Remove duplicate time stamps (Simulink can log these at discontinuities)
    [tt, idx] = unique(tt, 'stable');
    d = d(idx);
    y = interp1(tt, d, tCommon, 'linear', NaN);
end