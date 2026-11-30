function error = objective_function(params, time, RH_exp)

    % Set parameters in Simulink model
    set_param('dryer_model/mDot_air', 'Value', num2str(params(1)));
    set_param('dryer_model/heater/heater_power', 'Value', num2str(params(2)));
    set_param('dryer_model/Wet_items/items_M_water', 'Value', num2str(params(3)));
    set_param('dryer_model/Wet_items/droplet_r', 'Value', num2str(params(4)));
    set_param('dryer_model/filter', 'mdot_nominal', num2str(params(1)));
    set_param('dryer_model/Constant Volume Chamber (MA)', 'volume', num2str(params(5)));

    simOut = sim('dryer_model');

    sim_time = simOut.chamberRH.Time;        % Extract time values
    RH_sim = simOut.chamberRH.Data*100;  % Extract the humidity values

    % Interpolate to match experimental data points if needed
    RH_sim_interp = interp1(sim_time, RH_sim, time, 'linear', 'extrap');

    % Calculate the squared error
    %norm_factor = max(RH_exp) - min(RH_exp);  % Normalize by range
    %err = (RH_sim_interp - RH_exp).^2 / norm_factor^2;

    % Replace squared error with normalized error
    err = abs(RH_sim_interp - RH_exp) / max(RH_exp);

    disp("iter completed");
    error=err;
end
