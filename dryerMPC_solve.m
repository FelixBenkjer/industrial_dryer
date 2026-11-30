function u = dryerMPC_solve(state, uPrev)
    persistent netT netRH
    if isempty(netT)
        S     = load("dryerBaseline.mat", "netT", "netRH");
        netT  = S.netT;
        netRH = S.netRH;
    end

    state = state(:);
    uPrev = uPrev(:);

    N  = 5;
    dt = 30;
    fanMin = 0.005;   fanMax = 0.02;
    heaterMin = 0; heaterMax = 4000;
    Tref  = 273.15 + 80;
    RHref = 0.05;

    lb = repmat([fanMin; heaterMin], N, 1);
    ub = repmat([fanMax; heaterMax], N, 1);
    z0 = repmat(uPrev, N, 1);

    options = optimoptions("fmincon", "Algorithm", "sqp", "Display", "none", ...
                           "MaxIterations", 50, "MaxFunctionEvaluations", 500);

    [z, ~, exitflag] = fmincon(@(z) costFunction(z, state, uPrev, N, dt, Tref, RHref, netT, netRH), ...
                               z0, [], [], [], [], lb, ub, [], options);

    if exitflag > 0
        u = z(1:2);
    else
        u = uPrev;
    end
end

function J = costFunction(z, state, uPrev, N, dt, Tref, RHref, netT, netRH)
    time = state(1); RH = state(2); T = state(3);
    initialT = state(4); initialRH = state(5);

    J = 0;
    for k = 1:N
        fan    = z(2*k-1);
        heater = z(2*k);

        X = [time, fan, heater, RH, T, initialT, initialRH];

        Tnext  = predict(netT,  X);  Tnext  = Tnext(1);
        RHnext = predict(netRH, X);  RHnext = RHnext(1);

        J = J + 10*(Tnext - Tref)^2 ...
              + 5*(100*RHnext - RHref)^2 ...
              + 0.01*heater + 0.1*fan ...
              + 0.02*(fan - uPrev(1))^2 ...
              + 0.000001*(heater - uPrev(2))^2;

        T = Tnext;  RH = RHnext;  time = time + dt;
    end
end