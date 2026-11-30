% Main script to optimize parameters for Simulink dryer model

% Load experimental data for relative humidity from CSV
data = readtable('experiment_logs/median_minPhase900_tempH73.csv');
time = data{:, 'Time_minutes'};  % Time in minutes
RH_exp = data{:, 'Humidity_Median'};  % Median relative humidity

% Convert time to seconds if your Simulink model uses seconds
time = time * 60;

% Define initial guesses and bounds for key parameters
%m_air_rate, heater_power, items_M_water, droplet_r, chamber_V
initial_params = [0.02, 3000, 2, 0.005, 0.4];  % initial guesses for parameters
lb = [0.005, 100, 0.1, 0.001, 0.1];                 % lower bounds
ub = [0.1, 6000, 15, 0.02, 2];                 % upper bounds

% 0.0000E3    5.2211E3    0.0011E3    0.0000E3    0.0005E3
%set_param('dryer_model', 'FastRestart', 'on');
% Run optimization
%lsqonlin performs poorly

options = optimoptions('particleswarm', 'Display', 'iter', 'SwarmSize', 5, 'MaxIterations', 5);
optimal_params = particleswarm(@(params) sum(objective_function(params, time, RH_exp)), ...
                               length(initial_params), lb, ub, options);

% Display the optimized parameters
disp('Optimal Parameters:');
disp(optimal_params);

