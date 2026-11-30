%% Settings
folder   = 'dryer_runs';
dt       = 0.1;          % time step of the common grid [s]
meanLW   = 3;            % thickness of the mean line
runLW    = 0.75;         % thickness of individual runs

signals = {'FanSpeed', 'HeaterPower', 'ChamberRH', 'ChamberTemp'};
ylabels = {'Fan speed', 'Heater power', 'Chamber RH', 'Chamber temp'};

%% Find the data files
files = dir(fullfile(folder, '*.xlsx'));
assert(~isempty(files), 'No .xlsx files found in folder "%s".', folder);
nRuns = numel(files);

%% Load all runs
runs = cell(nRuns, 1);
tMax = 0;
for k = 1:nRuns
    runs{k} = readtable(fullfile(folder, files(k).name));
    tMax = max(tMax, max(runs{k}.Time_s));
end

%% Common time grid
tGrid = (0:dt:tMax).';

%% Interpolate every run onto the common grid
% data.(signal) is a [length(tGrid) x nRuns] matrix; NaN outside a run's own time range
data = struct();
for s = 1:numel(signals)
    sig = signals{s};
    M = NaN(numel(tGrid), nRuns);
    for k = 1:nRuns
        tt = runs{k}.Time_s;
        yy = runs{k}.(sig);

        % Drop NaN samples and duplicate time stamps (interp1 needs unique, valid points)
        valid = ~isnan(tt) & ~isnan(yy);
        [tt, idx] = unique(tt(valid), 'stable');
        yy = yy(valid);
        yy = yy(idx);

        if numel(tt) >= 2
            M(:, k) = interp1(tt, yy, tGrid, 'linear', NaN);
        end
    end
    data.(sig) = M;
end

%% Plot
figure('Color', 'w', 'Name', 'Dryer runs');
tl = tiledlayout(numel(signals), 1, 'TileSpacing', 'compact');
title(tl, 'Dryer runs with mean');
xlabel(tl, 'Time [s]');

runNames = erase({files.name}, '.xlsx');

for s = 1:numel(signals)
    ax = nexttile; hold(ax, 'on'); grid(ax, 'on');
    M = data.(signals{s});

    % Individual runs (thin)
    for k = 1:nRuns
        plot(ax, tGrid, M(:, k), 'LineWidth', runLW, ...
             'DisplayName', runNames{k});
    end

    % Mean across runs (thick); ignores runs that have ended
    meanLine = mean(M, 2, 'omitnan');
    plot(ax, tGrid, meanLine, 'k', 'LineWidth', meanLW, ...
         'DisplayName', 'Mean');

    ylabel(ax, ylabels{s});
    if s == 1
        legend(ax, 'Location', 'eastoutside', 'Interpreter', 'none');
    end
end