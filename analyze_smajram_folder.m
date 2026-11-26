function [resultsTable, duplicateTable, summaryTable] = analyze_smajram_folder(folderPath, outputFile)
% ANALYZE_SMAJRAM_FOLDER
% Folder-level checks CT2 (pixel saturation) and CT3 (exact
% pixel duplication), while retaining the original grayscale-level report.
%
% USAGE:
%   analyze_smajram_folder  % Select a folder interactively
%   analyze_smajram_folder('D:\YourDataset\AjramMain')  % select a folder, leave the output file name to default
%   analyze_smajram_folder('D:\YourDataset\AjramMain', ...  
%                               'AjramMain_Analysis.xlsx')   % select an input folder and define an output file name of choice
%
% OUTPUT WORKBOOK SHEETS:
%   ImageAnalysis   One row per image: gray levels, CT2 statistics, SHA-256
%   DuplicateGroups Exact duplicate groups (verified using ISEQUAL)
%   Summary         Folder-level totals and CT2/CT3 findings
%
% NOTES:
%   - CT2 examines original image samples, not rgb2gray output.
%   - Zero/255 values are reported, not automatically classified as errors.
%   - CT3 hashes the complete image array (including dimensions and class),
%     then verifies hash matches by direct pixel-array comparison.
%   - Intended for the dataset's uint8 PNG images. Other numeric image
%     classes are still hashed, but CT2 endpoint counts remain literal 0/255.

    if nargin < 1 || isempty(folderPath)
        folderPath = uigetdir(pwd, 'Select SMAjram folder to analyze');
        if isequal(folderPath, 0)
            fprintf('Folder selection cancelled. Analysis not started.\n');
            resultsTable = table();
            duplicateTable = table();
            summaryTable = table();
            return;
        end
    end
    if nargin < 2 || isempty(outputFile)
        [~, folderName] = fileparts(folderPath);
        outputFile = fullfile(folderPath, [folderName, '_CT_Analysis.xlsx']);
    end

    if ~isfolder(folderPath)
        error('Folder does not exist: %s', folderPath);
    end

    imds = imageDatastore(folderPath, 'IncludeSubfolders', true);
    numImages = numel(imds.Files);
    if numImages == 0
        error('No supported image files found in: %s', folderPath);
    end

    fprintf('\nSMAjram folder analysis\n');
    fprintf('Folder: %s\n', folderPath);
    fprintf('Images found: %d\n\n', numImages);

    % Per-image results
    fileNames = strings(numImages, 1);
    fullPaths = strings(numImages, 1);
    numGrayLevels = zeros(numImages, 1);
    grayLevelsList = strings(numImages, 1);
    zeroChannelCount = zeros(numImages, 1, 'uint64');
    zeroChannelPercent = zeros(numImages, 1);
    maxChannelCount = zeros(numImages, 1, 'uint64');
    maxChannelPercent = zeros(numImages, 1);
    saturatedPixelCount = zeros(numImages, 1, 'uint64');
    saturatedPixelPercent = zeros(numImages, 1);
    totalChannelSamples = zeros(numImages, 1, 'uint64');
    totalPixels = zeros(numImages, 1, 'uint64');
    imageHash = strings(numImages, 1);
    imageHeight = zeros(numImages, 1);
    imageWidth = zeros(numImages, 1);
    imageChannels = zeros(numImages, 1);
    imageClass = strings(numImages, 1);

    for idx = 1:numImages
        imagePath = imds.Files{idx};
        [~, name, ext] = fileparts(imagePath);
        fileNames(idx) = string([name, ext]);
        fullPaths(idx) = string(imagePath);

        img = imread(imagePath);
        if ~isnumeric(img) && ~islogical(img)
            error('Unsupported image data type in file: %s', imagePath);
        end

        imgHeight = size(img, 1);
        imgWidth = size(img, 2);
        imgChannelCount = size(img, 3);
        imageHeight(idx) = imgHeight;
        imageWidth(idx) = imgWidth;
        imageChannels(idx) = imgChannelCount;
        imageClass(idx) = string(class(img));

        % Original grayscale-level analysis (retained from findGrayLevels.m)
        if ndims(img) == 3 && imgChannelCount >= 3
            imgGray = rgb2gray(img(:, :, 1:3));
        elseif ndims(img) == 3
            imgGray = img(:, :, 1);
        else
            imgGray = img;
        end
        uniqueLevels = unique(imgGray(:))';
        numGrayLevels(idx) = numel(uniqueLevels);
        grayLevelsList(idx) = "[" + strtrim(string(num2str(uniqueLevels))) + "]";

        % CT2: count literal 0 and 255 channel samples in the original array
        zeroMask = (img == 0);
        maxMask = (img == 255);
        nZero = nnz(zeroMask);
        nMax = nnz(maxMask);
        nSamples = numel(img);

        zeroChannelCount(idx) = uint64(nZero);
        maxChannelCount(idx) = uint64(nMax);
        totalChannelSamples(idx) = uint64(nSamples);
        if nSamples > 0
            zeroChannelPercent(idx) = 100 * nZero / nSamples;
            maxChannelPercent(idx) = 100 * nMax / nSamples;
        end

        % Pixel-level endpoint count: a pixel is counted once if ANY channel
        % is 0 or 255. For a grayscale image, this is equivalent to samples.
        pixelMatrix = reshape(img, [], imgChannelCount);
        saturatedPixelMask = any(pixelMatrix == 0 | pixelMatrix == 255, 2);
        nSaturatedPixels = nnz(saturatedPixelMask);
        nPixels = size(pixelMatrix, 1);
        saturatedPixelCount(idx) = uint64(nSaturatedPixels);
        totalPixels(idx) = uint64(nPixels);
        if nPixels > 0
            saturatedPixelPercent(idx) = 100 * nSaturatedPixels / nPixels;
        end

        % CT3: hash complete array bytes plus class and dimensions.
        imageHash(idx) = string(localImageSHA256(img));

        if mod(idx, 50000) == 0 || idx == numImages
            fprintf('Analyzed %d / %d images\n', idx, numImages);
        end
    end

    % Build the per-image table
    resultsTable = table(fileNames, fullPaths, imageHeight, imageWidth, ...
        imageChannels, imageClass, numGrayLevels, grayLevelsList, ...
        zeroChannelCount, zeroChannelPercent, maxChannelCount, ...
        maxChannelPercent, saturatedPixelCount, saturatedPixelPercent, ...
        totalChannelSamples, totalPixels, imageHash, ...
        'VariableNames', {'FileName','FullPath','Height','Width','Channels', ...
        'ImageClass','NumGrayLevels','GrayLevels','ZeroChannelCount', ...
        'ZeroChannelPercent','255ChannelCount','255ChannelPercent', ...
        'SaturatedPixelCount','SaturatedPixelPercent', ...
        'TotalChannelSamples','TotalPixels','SHA256'});

    % CT3: group by hash, then verify exact equality with ISEQUAL.
    [uniqueHashes, ~, hashGroupIndex] = unique(imageHash);
    duplicateGroupNames = strings(numImages, 1);
    duplicateRows = {};
    duplicateGroupNumber = 0;

    for h = 1:numel(uniqueHashes)
        members = find(hashGroupIndex == h);
        if numel(members) < 2
            continue;
        end

        % Split a hash bucket into exact-equality groups (collision-safe).
        exactGroups = {};
        for m = 1:numel(members)
            currentIndex = members(m);
            currentImage = imread(char(fullPaths(currentIndex)));
            placed = false;
            for g = 1:numel(exactGroups)
                representativeIndex = exactGroups{g}(1);
                representativeImage = imread(char(fullPaths(representativeIndex)));
                if isequal(currentImage, representativeImage)
                    exactGroups{g}(end + 1) = currentIndex; %#ok<AGROW>
                    placed = true;
                    break;
                end
            end
            if ~placed
                exactGroups{end + 1} = currentIndex; %#ok<AGROW>
            end
        end

        for g = 1:numel(exactGroups)
            groupMembers = exactGroups{g};
            if numel(groupMembers) > 1
                duplicateGroupNumber = duplicateGroupNumber + 1;
                groupLabel = "DUP" + compose('%05d', duplicateGroupNumber);
                duplicateGroupNames(groupMembers) = groupLabel;
                for k = 1:numel(groupMembers)
                    rowIndex = groupMembers(k);
                    duplicateRows(end + 1, :) = {groupLabel, ...
                        char(fileNames(rowIndex)), char(fullPaths(rowIndex)), ...
                        char(imageHash(rowIndex))}; %#ok<AGROW>
                end
            end
        end
    end

    if isempty(duplicateRows)
        duplicateTable = table(strings(0,1), strings(0,1), strings(0,1), ...
            strings(0,1), 'VariableNames', ...
            {'DuplicateGroup','FileName','FullPath','SHA256'});
    else
        duplicateTable = cell2table(duplicateRows, 'VariableNames', ...
            {'DuplicateGroup','FileName','FullPath','SHA256'});
        duplicateTable.DuplicateGroup = string(duplicateTable.DuplicateGroup);
        duplicateTable.FileName = string(duplicateTable.FileName);
        duplicateTable.FullPath = string(duplicateTable.FullPath);
        duplicateTable.SHA256 = string(duplicateTable.SHA256);
    end

    % Add duplicate-group assignment to the image-level table.
    resultsTable.DuplicateGroup = duplicateGroupNames;

    % Folder-level summary
    duplicateFileCount = height(duplicateTable);
    % Each duplicate group contributes one unique representative.
    excessDuplicateCount = duplicateFileCount - duplicateGroupNumber;
    uniqueImageCount = numImages - excessDuplicateCount;
    totalZero = sum(zeroChannelCount);
    total255 = sum(maxChannelCount);
    totalSamples = sum(totalChannelSamples);
    totalSaturatedPixels = sum(saturatedPixelCount);
    totalPixelCount = sum(totalPixels);

    if totalSamples > 0
        overallZeroPercent = 100 * double(totalZero) / double(totalSamples);
        overall255Percent = 100 * double(total255) / double(totalSamples);
    else
        overallZeroPercent = 0;
        overall255Percent = 0;
    end
    if totalPixelCount > 0
        overallSaturatedPixelPercent = 100 * double(totalSaturatedPixels) / double(totalPixelCount);
    else
        overallSaturatedPixelPercent = 0;
    end

    flatImageCount = nnz(numGrayLevels <= 1);
    summaryMetric = ["FolderPath"; "TotalImages"; "ImagesWithOneOrFewerGrayLevels"; ...
        "UniquePixelArrays"; "DuplicateGroups"; "FilesInDuplicateGroups"; ...
        "ExcessDuplicateFiles"; ...
        "TotalZeroChannelSamples"; "OverallZeroChannelPercent"; ...
        "Total255ChannelSamples"; "Overall255ChannelPercent"; ...
        "TotalPixelsWithAnyChannelAt0Or255"; "OverallSaturatedPixelPercent"];
    summaryValue = [string(folderPath); string(numImages); string(flatImageCount); ...
        string(uniqueImageCount); string(duplicateGroupNumber); ...
        string(duplicateFileCount); string(excessDuplicateCount); string(totalZero); ...
        string(overallZeroPercent); string(total255); string(overall255Percent); ...
        string(totalSaturatedPixels); string(overallSaturatedPixelPercent)];
    summaryTable = table(summaryMetric, summaryValue, ...
        'VariableNames', {'Metric','Value'});

    % Write workbook
    if isfile(outputFile)
        delete(outputFile);
    end
    writetable(resultsTable, outputFile, 'Sheet', 'ImageAnalysis');
    writetable(duplicateTable, outputFile, 'Sheet', 'DuplicateGroups');
    writetable(summaryTable, outputFile, 'Sheet', 'Summary');

    fprintf('\n==================================================\n');
    fprintf('Folder analysis completed\n');
    fprintf('Images analyzed                 : %d\n', numImages);
    fprintf('Images with <= 1 gray level     : %d\n', flatImageCount);
    fprintf('Unique pixel arrays             : %d\n', uniqueImageCount);
    fprintf('Exact duplicate groups          : %d\n', duplicateGroupNumber);
    fprintf('Files in duplicate groups       : %d\n', duplicateFileCount);
    fprintf('Excess duplicate files          : %d\n', excessDuplicateCount);
    fprintf('Overall zero channel percentage : %.6f%%\n', overallZeroPercent);
    fprintf('Overall 255 channel percentage  : %.6f%%\n', overall255Percent);
    fprintf('Saturated pixel percentage      : %.6f%%\n', overallSaturatedPixelPercent);
    fprintf('Report saved                    : %s\n', outputFile);
    fprintf('==================================================\n\n');
end

function hashText = localImageSHA256(img)
% SHA-256 of image class, dimensions and raw pixel bytes.
    metadata = [class(img), '|', sprintf('%d,', size(img)), '|'];
    metadataBytes = uint8(metadata);
    pixelBytes = typecast(img(:), 'uint8');
    allBytes = [metadataBytes(:); pixelBytes(:)];

    md = java.security.MessageDigest.getInstance('SHA-256');
    md.update(typecast(allBytes, 'int8'));
    digestBytes = typecast(md.digest(), 'uint8');
    hashText = lower(reshape(dec2hex(digestBytes, 2).', 1, []));
end

