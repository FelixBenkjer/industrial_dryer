%% Reinforcement Learning: train a NEW SAC agent from scratch
%  - random initial weights (no pre-trained agent is loaded)
%  - trains until a target average reward is reached
%  - saves and pushes every agent whose episode reward reaches saveScore
%  - at the end, saves the final agent and a PNG of the progress, and pushes them

%% ---------------- User settings ----------------
mdl            = "dryer_model";
agentBlock     = mdl + "/Reinforment learning/ID";
Ts             = 20;
targetScore    = 135;                   % average reward at which training stops
saveScore      = -2000;                   % episode reward that triggers save + upload
avgWindow      = 30;                    % episodes used for the average reward
maxEpisodes    = 100000;                % safety cap (effectively "no limit")
useParallel    = true;                  % set false to train serially
numWorkers     = 4;                     % below your physical core count
runSanityCheck = true;                  % 5-step serial test before training
doGitUpload    = true;                  % push results to git at the end
runName        = string(datetime("now","Format","yyyyMMdd_HHmmss"));
saveDir        = "savedAgents_run_" + runName;  % new folder per run, nothing gets overwritten
repoDir        = pwd;                   % must be inside your git repository

%% ---------------- Observation / action specs ----------------
% Observations: [Relative humidity; Chamber temperature]
obsInfo = rlNumericSpec([2 1]);
obsInfo.Name = "observations";
obsInfo.LowerLimit = [0; 273.15];
obsInfo.UpperLimit = [1; 700];

% Actions (normalized): [Fan; Heater setpoint], both 0..1
actInfo = rlNumericSpec([2 1]);
actInfo.Name = "fan_heater_setpoint";
actInfo.LowerLimit = [0; 0];
actInfo.UpperLimit = [1; 1];

%% ---------------- Create a new SAC agent ----------------
agent = rlSACAgent(obsInfo, actInfo);
agent.SampleTime = Ts;

%% ---------------- Environment ----------------
env = rlSimulinkEnv(mdl, agentBlock, obsInfo, actInfo);

if runSanityCheck
    % Short serial run with errors visible (catches missing Python/CoolProp etc.)
    sim(env, agent, rlSimulationOptions("MaxSteps", 5));
end

%% ---------------- Training options ----------------
trainOpts = rlTrainingOptions( ...
    "MaxEpisodes", maxEpisodes, ...
    "MaxStepsPerEpisode", ceil(960/Ts), ...
    "StopTrainingCriteria", "AverageReward", ...
    "StopTrainingValue", targetScore, ...
    "ScoreAveragingWindowLength", avgWindow, ...
    "StopOnError", "on", ...
    "SaveAgentCriteria", "Custom", ...
    "SaveAgentValue", @(stats) saveAndUpload(stats, saveScore, repoDir, saveDir, doGitUpload), ...
    "SaveAgentDirectory", saveDir, ...
    "UseParallel", useParallel);

if useParallel
    trainOpts.ParallelizationOptions.Mode = "async";
    trainOpts.ParallelizationOptions.DataToSendFromWorkers = "experiences";
    trainOpts.ParallelizationOptions.StepsUntilDataIsSent = -1;  % send at end of episode
    if isempty(gcp("nocreate"))
        parpool(numWorkers);
    end
end

%% ---------------- Train ----------------
trainingStats = [];
try
    trainingStats = train(agent, env, trainOpts);
catch ME
    warning("RLsetup:trainingStopped", "%s", "Training stopped with an error: " + ME.message);
    warning("RLsetup:gitUploadFailed", "%s", "Git upload failed: " + ME.message);
end

agentOut = "TrainedFanHeaterAgent_v2.mat";
if ~isempty(trainingStats)
    save(agentOut, "agent", "trainingStats");
    disp("Saved " + agentOut);
end

%% ---------------- Picture of the training progress ----------------
pngFile = "";
if ~isempty(trainingStats)
    pngFile = "TrainingProgress_" + runName + ".png";

    fig = figure("Visible","off","Color","w","Position",[100 100 1000 600]);
    ax = axes(fig); hold(ax,"on"); grid(ax,"on");

    plot(ax, trainingStats.EpisodeIndex, trainingStats.EpisodeReward, ...
        "Color",[0.55 0.75 0.95], "DisplayName","Episode reward");
    plot(ax, trainingStats.EpisodeIndex, trainingStats.AverageReward, ...
        "Color",[0.1 0.2 0.6], "LineWidth",1.8, "DisplayName","Average reward");
    plot(ax, trainingStats.EpisodeIndex, trainingStats.EpisodeQ0, ...
        "Color",[0.95 0.65 0.1], "DisplayName","Episode Q0");
    yline(ax, targetScore, "--r", "Target", "HandleVisibility","off");

    xlabel(ax,"Episode number");
    ylabel(ax,"Reward");
    title(ax, sprintf("Episode reward for %s (%d episodes)", ...
        mdl, numel(trainingStats.EpisodeIndex)), "Interpreter","none");
    legend(ax,"Location","best");

    exportgraphics(fig, pngFile, "Resolution",150);   % R2020a+; else use saveas(fig, pngFile)
    close(fig);
    disp("Saved " + pngFile);
end

%% ---------------- Final git upload ----------------
% Also catches the last qualifying agent and any upload that failed during training.
if doGitUpload
    candidates = [agentOut, saveDir, pngFile];
    candidates = candidates(candidates ~= "");
    filesToAdd = candidates(isfile(candidates) | isfolder(candidates));   % only existing paths
    gitUpload(repoDir, filesToAdd, "Training results " + runName);
end

%% ---------------- Local functions (must stay at the end of the script) ----------------
function flag = saveAndUpload(stats, saveScore, repoDir, saveDir, doGitUpload)
    % Called by train after each episode. flag = true makes train save the agent.
    % The file is written after this function returns, so it is uploaded on the
    % next call (one episode later).
    persistent uploaded
    flag = stats.EpisodeReward(end) >= saveScore;

    if ~doGitUpload, return; end
    files = dir(fullfile(saveDir, "*.mat"));
    if isempty(files), return; end
    paths = fullfile(saveDir, string({files.name}));
    newPaths = setdiff(paths, uploaded);
    if isempty(newPaths), return; end

    if gitUpload(repoDir, newPaths, "Agent(s) scoring >= " + saveScore + ": " + ...
            strjoin(newPaths, ", "))
        uploaded = [uploaded, newPaths];
    end
end

function ok = gitUpload(repoDir, paths, commitMsg)
    % Never throws, so a git or network problem cannot stop training.
    ok = false;
    if isempty(paths), return; end
    setenv("GIT_TERMINAL_PROMPT", "0");   % fail instead of waiting for a password
    try
        gitRun(repoDir, "add .");
        gitRun(repoDir, "commit -m """ + commitMsg + """", true);
        gitRun(repoDir, "push");
        ok = true;
        disp("Git upload finished.");
    catch ME
        warning("RLsetup:trainingStopped", "%s", "Training stopped with an error: " + ME.message);
        warning("RLsetup:gitUploadFailed", "%s", "Git upload failed: " + ME.message);
    end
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