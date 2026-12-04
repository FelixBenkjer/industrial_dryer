%% Reinforcement Learning: train a NEW SAC agent from scratch
%  - random initial weights (no pre-trained agent is loaded)
%  - trains until a target average reward is reached
%  - saves the agent, a PNG of the training progress, and pushes to git

%% ---------------- User settings ----------------
mdl            = "dryer_model";
agentBlock     = mdl + "/Reinforment learning/ID";
Ts             = 20;
targetScore    = 135;                   % average reward at which training stops
avgWindow      = 30;                    % episodes used for the average reward
maxEpisodes    = 100000;                % safety cap (effectively "no limit")
useParallel    = true;                  % set false to train serially
numWorkers     = 4;                     % below your physical core count
runSanityCheck = true;                  % 5-step serial test before training
doGitUpload    = true;                  % push results to git at the end
saveDir        = "savedAgents_run";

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
runName = string(datetime("now","Format","yyyyMMdd_HHmm"));
trainingStats = [];
try
    trainingStats = train(agent, env, trainOpts);
catch ME
    warning("Training stopped with an error: %s", ME.message);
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

%% ---------------- Git upload ----------------
if doGitUpload
    repoDir = pwd;                                    % must be inside a git repo with a remote
    candidates = [agentOut, saveDir, pngFile];
    candidates = candidates(strlength(candidates) > 0);
    filesToAdd = candidates(isfile(candidates) | isfolder(candidates));

    if isempty(filesToAdd)
        warning("Nothing to upload.");
    else
        commitMsg = "Trained agent " + string(datetime("now","Format","yyyy-MM-dd HH:mm"));
        try
            gitRun(repoDir, "add " + strjoin("""" + filesToAdd + """", " "));
            gitRun(repoDir, "commit -m """ + commitMsg + """", true);  % allow "nothing to commit"
            gitRun(repoDir, "push");
            disp("Git upload finished.");
        catch ME
            warning("Git upload failed: %s\nYour files are still saved locally.", ME.message);
        end
    end
end

%% ---------------- Local functions (must stay at the end of the script) ----------------
function [status, out] = gitRun(repoDir, args, allowFail)
    if nargin < 3, allowFail = false; end
    cmd = sprintf('git -C "%s" %s', repoDir, args);
    [status, out] = system(cmd);
    disp(out);
    if status ~= 0 && ~allowFail
        error("Command failed: %s", cmd);
    end
end