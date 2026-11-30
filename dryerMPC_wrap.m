function u = dryerMPC_wrap(in)
    t = get_param('dryer_model', 'SimulationTime');
    state = [t; in(1:4)];
    u = dryerMPC_solve(state, in(5:6));
end