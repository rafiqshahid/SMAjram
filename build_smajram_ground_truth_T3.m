% build_smajram_ground_truth_v3.m  (T3)
%% 1 SMAjram Ground-Truth Collector + Technical validity check
fprintf('Program start time: %s\n', datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss'));

%% 2 User configuration
rootdir = 'D:\MATALBWork\DEREWork'; % F:\DE Data\SMAjram-Zenodo\AjramE'
folder = 'CombE_V210';% 'Ajram-Out30'; %; 'Comb780ETh4'

gt_excel_name = 'AjramGT-CombEV2.xlsx';% 'Comb780Th4.xlsx';%''; 
gt_sheetname = 'CombEV210';%

tech_excel_name = 'SMAjramE_TechSpecs_CombV2.xlsx'; % 'SMAjramE_TechSpecsE4.xlsx'; 
tech_sheetname = 'CombE210'; 

bad_files_excel = 'CombV2Badfiles.xlsxb'; %'SMAjram_BadFiles-Out.xlsx'; 

%% 3 Prepare source path
source_path = fullfile(rootdir, folder);
if ~isfolder(source_path)
    error('Source folder does not exist: %s', source_path);
end

%% 4 Collect image files
imds = imageDatastore(source_path, 'IncludeSubfolders', true);
all_files = imds.Files;
if isempty(all_files)
    error('No supported image files found in: %s', source_path);
end

num_files = numel(all_files);
fprintf('Source folder: %s\n', source_path);
fprintf('Image files found: %d\n\n', num_files);

%% 5 Check image integrity & technical validity
tic
fprintf('Performing optimized image validation checks...\n');

% Preallocate tracking metrics to prevent memory growth
widths = zeros(num_files, 1);
heights = zeros(num_files, 1);
channels = zeros(num_files, 1);
bit_depths = zeros(num_files, 1);

% Track errors cleanly without dynamic array growing
bad_files_cell = cell(num_files, 1);
bad_reasons_cell = cell(num_files, 1);
bad_count = 0;

for i = 1:num_files
    current_file = all_files{i};
    [~, ~, ext] = fileparts(current_file);
    
    try
        if ~isfile(current_file)
            error('File does not exist.');
        end

        % Read image directly (Extracts format/readability natively)
        img = imread(current_file);
        
        % Get structural metadata directly from array matrix (Eliminates imfinfo)
        [h, w, c] = size(img);
        
        if w <= 0 || h <= 0
            error('Invalid Dimensions: Image has zero or negative resolution (%dx%d).', w, h);
        end
        
        if min(img(:)) == max(img(:))
            error('Technical Anomaly: Image is completely blank/flat (Zero Variance).');
        end
        
        % Save verified metrics directly
        widths(i) = w;
        heights(i) = h;
        channels(i) = c;
        
        % Infer bit depth from data type class safely
        if isa(img, 'uint8')
            bit_depths(i) = 8 * c;
        elseif isa(img, 'uint16')
            bit_depths(i) = 16 * c;
        else
            bit_depths(i) = 8 * c; 
        end

    catch ME
        bad_count = bad_count + 1;
        bad_files_cell{bad_count} = current_file;
        bad_reasons_cell{bad_count} = ME.message;
    end

    if mod(i, 100000) == 0 || i == num_files
        fprintf('Checked %d / %d files\n', i, num_files);
    end
end

% Check for bad files out of the pre-allocated tracker
if bad_count > 0
    bad_files = string(bad_files_cell(1:bad_count));
    bad_reasons = string(bad_reasons_cell(1:bad_count));
    
    fprintf('\nWARNING: %d file(s) failed the technical validation check.\n', bad_count);
    bad_files_table = table(bad_files, bad_reasons, 'VariableNames', {'FilePath', 'FailureReason'});
    writetable(bad_files_table, bad_files_excel);

    error(['Technical check failed. Detailed problem reasons were saved to ' ...
        '%s. Ground truth was not generated.'], bad_files_excel);
end

fprintf('Integrity and technical checks passed: all files are clean.\n\n');
toc

%% 6 Extract filenames
[~, file_names, file_exts] = fileparts(all_files);
file_names = string(file_names) + string(file_exts);

%% 7 Extract English class labels
pattern = '_(?<label>[^_\.]+)\.[^.]+$';
raw_matches = regexpi(cellstr(file_names), pattern, 'names');
valid_idx = ~cellfun(@isempty, raw_matches);

if any(~valid_idx)
    unmatched_files = file_names(~valid_idx);
    fprintf('\nWARNING: %d filename(s) have no extractable label.\n', numel(unmatched_files));
    disp(unmatched_files(1:min(10,numel(unmatched_files))));
    error('Ground truth was not generated. Check the unmatched filenames.');
end

%% 8 Construct Separate Output Tables
metadata_struct = [raw_matches{:}];
labels = string({metadata_struct.label})';

groundTruthTable = table(file_names, labels, 'VariableNames', {'file name', 'label'});
techSpecsTable = table(file_names, widths, heights, channels, bit_depths, ...
    'VariableNames', {'file name', 'width', 'height', 'channels', 'bit_depth'});

%% 9 Export to Respective Excel Files
writetable(groundTruthTable, gt_excel_name, 'Sheet', gt_sheetname, 'AutoFitWidth', false);
writetable(techSpecsTable, tech_excel_name, 'Sheet', tech_sheetname, 'AutoFitWidth', false);

%% 10 Report completion
fprintf('\n==================================================\n');
fprintf('Ground-Truth & Technical Validation Completed Successfully\n');
fprintf('==================================================\n');
fprintf('Total Dataset Records     : %d\n\n', height(groundTruthTable));

%% Play success alert
[x, Fs] = audioread('sound-gitar.mp3');
sound(2*x, Fs);
%
fprintf('Program stop time: %s\n', datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss'));

%%  CT2 and CT3
% fprintf('Program start time: %s\n', datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss'));
% 
% analyze_smajram_combination('D:\MATALBWork\DEREWork\Comb240kV2'); 
% 
% % Play success alert
% [x, Fs] = audioread('sound-gitar.mp3');
% sound(2*x, Fs);
% 
% fprintf('Program stop time: %s\n', datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss'));
