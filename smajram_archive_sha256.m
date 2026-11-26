function smajram_archive_sha256()
% SMAjram Archive SHA-256 Checksum Generator
%
% Purpose:
%   Calculate SHA-256 checksums for .7z archive files.
%
% Features:
%   - Processes archives without extracting them.
%   - Reads files in 8 MB chunks to minimize memory usage.
%   - Updates progress on the same Command Window line.
%   - Generates a SHA256SUMS text manifest.
%   - Generates a CSV report.
%   - Reports progress and processing time.
%
% Compatibility:
%   MATLAB R2022b and later (Java enabled).

clc;

fprintf('\n');
fprintf('============================================\n');
fprintf(' SMAjram V2 Archive SHA-256 Verification\n');
fprintf('============================================\n\n');

%% Select archive directory

folder = uigetdir(pwd, ...
    'Select folder containing SMAjram V2 .7z archives');

if isequal(folder, 0)
    fprintf('Operation cancelled by user.\n');
    return;
end

%% Locate archives

files = dir(fullfile(folder, '*.7z'));

if isempty(files)
    error('No .7z archives found in the selected folder.');
end

% Sort filenames alphabetically
[~, order] = sort({files.name});
files = files(order);

numFiles = numel(files);

fprintf('Selected directory:\n%s\n\n', folder);
fprintf('Archives found: %d\n', numFiles);

if numFiles ~= 13
    warning('Expected 13 archives, but found %d.', numFiles);
end

%% Processing configuration

chunkSize = 8 * 1024 * 1024;  % 8 MB

fileNames = strings(numFiles, 1);
fileSizes = zeros(numFiles, 1);
hashes = strings(numFiles, 1);
statuses = strings(numFiles, 1);
elapsedTimes = zeros(numFiles, 1);

overallTimer = tic;

%% Process archives

for k = 1:numFiles

    filePath = fullfile(folder, files(k).name);

    fileNames(k) = string(files(k).name);
    fileSizes(k) = files(k).bytes;

    fprintf('\n--------------------------------------------\n');
    fprintf('Archive %d of %d: %s\n', ...
        k, numFiles, files(k).name);

    fprintf('File size: %.3f GB\n', ...
        files(k).bytes / 1e9);

    fileTimer = tic;

    try

        % Open archive in binary read mode
        fid = fopen(filePath, 'rb');

        if fid == -1
            error('Unable to open archive.');
        end

        fileCleanup = onCleanup(@() fclose(fid));

        % Initialize SHA-256
        md = java.security.MessageDigest.getInstance('SHA-256');

        % Read and process chunks
        totalRead = 0;
        fileSize = files(k).bytes;
        lastPercentage = -1;

        while true

            data = fread(fid, chunkSize, '*uint8');

            if isempty(data)
                break;
            end

            % Convert bytes to Java signed-byte representation
            md.update(typecast(data(:), 'int8'));

            totalRead = totalRead + numel(data);

            % Update progress only when the integer percentage changes
            if fileSize > 0
                percentage = floor(100 * totalRead / fileSize);
            else
                percentage = 100;
            end

            if percentage ~= lastPercentage
                fprintf('\rProgress: %3d%%', percentage);
                lastPercentage = percentage;
            end

        end

        % Finish progress line
        fprintf('\n');

        % Finalize SHA-256 digest
        digest = typecast(md.digest(), 'uint8');

        hashValue = lower(reshape( ...
            dec2hex(digest, 2).', 1, []));

        hashes(k) = string(hashValue);
        statuses(k) = "PASSED";

        elapsedTimes(k) = toc(fileTimer);

        fprintf('SHA-256: %s\n', hashValue);
        fprintf('Elapsed time: %.2f seconds\n', ...
            elapsedTimes(k));

        clear fileCleanup;

    catch ME

        hashes(k) = "";
        statuses(k) = "FAILED";

        elapsedTimes(k) = toc(fileTimer);

        fprintf('\nERROR: %s\n', ME.message);

    end

end

%% Generate output filenames

timestamp = datestr(now, 'yyyymmdd_HHMMSS');

manifestPath = fullfile(folder, ...
    ['SMAjram_V2_SHA256SUMS_' timestamp '.txt']);

csvPath = fullfile(folder, ...
    ['SMAjram_V2_SHA256_Report_' timestamp '.csv']);

%% Write SHA-256 manifest

fid = fopen(manifestPath, 'wt');

if fid == -1
    error('Unable to create SHA-256 manifest.');
end

manifestCleanup = onCleanup(@() fclose(fid));

fprintf(fid, 'SMAjram V2 Archive SHA-256 Manifest\n');
fprintf(fid, 'Generated: %s\n\n', datestr(now));

for k = 1:numFiles

    if statuses(k) == "PASSED"

        fprintf(fid, '%s  %s\n', ...
            hashes(k), fileNames(k));

    else

        fprintf(fid, 'FAILED  %s\n', fileNames(k));

    end

end

clear manifestCleanup;

%% Generate CSV report

report = table( ...
    fileNames, ...
    fileSizes, ...
    hashes, ...
    statuses, ...
    elapsedTimes, ...
    'VariableNames', { ...
    'ArchiveName', ...
    'SizeBytes', ...
    'SHA256', ...
    'Status', ...
    'ElapsedSeconds'});

writetable(report, csvPath);

%% Final summary

totalElapsed = toc(overallTimer);

passed = sum(statuses == "PASSED");
failed = sum(statuses == "FAILED");

fprintf('\n\n');
fprintf('============================================\n');
fprintf(' SHA-256 PROCESSING COMPLETED\n');
fprintf('============================================\n');

fprintf('Archives processed : %d\n', numFiles);
fprintf('Successful         : %d\n', passed);
fprintf('Failed             : %d\n', failed);

fprintf('Total elapsed time : %.2f seconds\n', ...
    totalElapsed);

fprintf('\nManifest:\n%s\n', manifestPath);

fprintf('\nCSV report:\n%s\n', csvPath);

if failed == 0
    fprintf('\nAll archive checksums generated successfully.\n');
else
    fprintf('\nWARNING: Some archives failed processing.\n');
end

fprintf('============================================\n\n');

end
