%% Reinforcement Learning setup
mdl = "dryer_model";
agentBlock = mdl + "/Reinforment learning/ID";
Ts = 20;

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
    "MaxEpisodes", 100000, ...                  % effectively "no limit"
    "MaxStepsPerEpisode", ceil(960/Ts), ...
    "StopTrainingCriteria", "AverageReward", ...
    "StopTrainingValue", 135, ...
    "ScoreAveragingWindowLength", 30, ...       % average over the last 20 episodes
    "StopOnError", "on", ...
    "SaveAgentDirectory", "savedAgents_run", ...
    "UseParallel", useParallel);

trainOpts.ParallelizationOptions.Mode = "async";
trainOpts.ParallelizationOptions.DataToSendFromWorkers = "experiences";
trainOpts.ParallelizationOptions.StepsUntilDataIsSent = -1;

parpool(4);


%% Train agent
trainingStats = train(agent, env, trainOpts);
save("TrainedFanHeaterAgent_v2.mat", "agent", "trainingStats");

%% Git upload
repoDir    = pwd;                                   % folder that is a git repo; change if needed
filesToAdd = ["TrainedFanHeaterAgent_v2.mat", "savedAgents_run"];
commitMsg  = "Trained agent " + string(datetime("now","Format","yyyy-MM-dd HH:mm"));

try
    gitRun(repoDir, "add " + strjoin("""" + filesToAdd + """", " "));
    [~, out] = gitRun(repoDir, "commit -m """ + commitMsg + """", true);  % allow "nothing to commit"
    gitRun(repoDir, "push");
    disp("Git upload finished.");
catch ME
    warning("Git upload failed: %s\nYour agent is still saved locally.", ME.message);
end

function [status, out] = gitRun(repoDir, args, allowFail)
    if nargin < 3, allowFail = false; end
    cmd = sprintf('git -C "%s" %s', repoDir, args);
    [status, out] = system(cmd);
    disp(out);
    if status ~= 0 && ~allowFail
        error("Command failed: %s", cmd);
    end
end