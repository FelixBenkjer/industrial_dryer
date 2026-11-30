%% Reinforcement Learning setup
mdl = "dryer_model";
agentBlock = mdl + "/Reinforment learning/ID";
Ts = 20;   % agent sample time (you used 5 earlier; set what you actually want)

            % heater power limit [W]

%% Observation specifications
% [Relative humidity; Chamber temperature]
obsInfo = rlNumericSpec([2 1]);
obsInfo.Name = "observations";
obsInfo.LowerLimit = [0; 273.15];
obsInfo.UpperLimit = [1; 700];

%% Action specifications (normalized)
% [Fan; Heater setpoint], both 0..1
actInfo = rlNumericSpec([2 1]);
actInfo.Name = "fan_heater_setpoint";
actInfo.LowerLimit = [0; 0];
actInfo.UpperLimit = [1; 1];

%% Create SAC agent
agent = rlSACAgent(obsInfo, actInfo);
agent.SampleTime = Ts;

%% Create Simulink environment
env = rlSimulinkEnv(mdl, agentBlock, obsInfo, actInfo);

%% Training options
trainOpts = rlTrainingOptions( ...
    "MaxEpisodes", 200, ...
    "MaxStepsPerEpisode", ceil(960/Ts), ...
    "StopOnError", "off", ...
    "SaveAgentCriteria", "EpisodeReward", ...
    "SaveAgentValue", 100, ...
    "SaveAgentDirectory", "savedAgents", ...
    "UseParallel", true);

trainOpts.ParallelizationOptions.Mode = "async";
trainOpts.ParallelizationOptions.DataToSendFromWorkers = "experiences";
trainOpts.ParallelizationOptions.StepsUntilDataIsSent = -1;  % send at end of episode

parpool(6);   % pick a number below your physical core count
trainingStats = train(agent, env, trainOpts);
save("TrainedFanHeaterAgent.mat", "agent");