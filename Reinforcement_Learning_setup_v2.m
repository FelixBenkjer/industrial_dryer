%% Reinforcement Learning setup
mdl = "dryer_model";
agentBlock = mdl + "/Reinforment learning/ID";
Ts = 20;   % must match the sample time the agent was trained with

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

%% Load pre-trained agent (weights only, fresh training history)
loaded = load("Agent45.mat");   % adjust path if needed
agent  = loaded.saved_agent;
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
    "SaveAgentDirectory", "savedAgents_run", ...   % new folder so Agent176 etc. aren't overwritten
    "UseParallel", true);
trainOpts.ParallelizationOptions.Mode = "async";
trainOpts.ParallelizationOptions.DataToSendFromWorkers = "experiences";
trainOpts.ParallelizationOptions.StepsUntilDataIsSent = -1;  % send at end of episode

if isempty(gcp("nocreate"))
    parpool(4);   % pick a number below your physical core count
end

%% Train from the pre-trained weights
trainingStats = train(agent, env, trainOpts);

save("TrainedFanHeaterAgent_v2.mat", "agent", "trainingStats");