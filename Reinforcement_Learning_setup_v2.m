%% Reinforcement Learning setup
mdl = "dryer_model";
agentBlock = mdl + "/Reinforment learning/ID";
Ts = 20;

obsInfo = rlNumericSpec([2 1]);
obsInfo.Name = "observations";
obsInfo.LowerLimit = [0; 273.15];
obsInfo.UpperLimit = [1; 700];

actInfo = rlNumericSpec([2 1]);
actInfo.Name = "fan_heater_setpoint";
actInfo.LowerLimit = [0; 0];
actInfo.UpperLimit = [1; 1];

%% Load pre-trained agent and force CPU
loaded = load("Agent45.mat");
agent  = loaded.saved_agent;
agent.SampleTime = Ts;

actor = getActor(agent);
actor.UseDevice = "cpu";
agent = setActor(agent, actor);

critics = getCritic(agent);
for k = 1:numel(critics)
    critics(k).UseDevice = "cpu";
end
agent = setCritic(agent, critics);

%% Environment
env = rlSimulinkEnv(mdl, agentBlock, obsInfo, actInfo);

%% Quick sanity check (serial, errors visible)
sim(env, agent, rlSimulationOptions("MaxSteps", 5));

%% Training options
trainOpts = rlTrainingOptions( ...
    "MaxEpisodes", 200, ...
    "MaxStepsPerEpisode", ceil(960/Ts), ...
    "StopOnError", "on", ...                 % show errors instead of hiding them
    "SaveAgentCriteria", "EpisodeReward", ...
    "SaveAgentValue", 100, ...
    "SaveAgentDirectory", "savedAgents_run", ...
    "UseParallel", false);                   % get serial working first, then switch to true

%% Train
trainingStats = train(agent, env, trainOpts);
save("TrainedFanHeaterAgent_v2.mat", "agent", "trainingStats");