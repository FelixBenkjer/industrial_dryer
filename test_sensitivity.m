% Load experimental data for relative humidity from CSV
data = readtable('experiment_logs/median_minPhase900_tempH73.csv');
time = data{:, 'Time_minutes'};  % Time in minutes
RH_exp = data{:, 'Humidity_Median'};  % Median relative humidity

% Convert time to seconds if your Simulink model uses seconds
time = time * 60;

initial_params = [0.02, 3000, 2, 0.005, 0.4];
base_params = initial_params;  % Use the initial parameters
perturbation = 1e-4;  % Small perturbation
sensitivity = zeros(size(base_params));

for i = 1:length(base_params)
    perturbed_params = base_params;
    perturbed_params(i) = base_params(i) + perturbation;  % Perturb one parameter
    obj_val = sum(objective_function(perturbed_params, time, RH_exp));  % Evaluate objective
    sensitivity(i) = obj_val;
end

disp('Parameter Sensitivity:');
disp(sensitivity);
