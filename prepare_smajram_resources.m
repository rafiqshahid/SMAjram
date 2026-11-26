%% prepare_smajram_resources.m
% PREPARE_SMAJRAM_RESOURCES
% Creates the character and font resource files required by the SMAjram
% synthetic Shahmukhi character-image generation software.
%
% Required input:
%   Shah_AjramnFont_Updated_clean.xlsx
%
% Required Excel sheets:
%   ShahAjram
%   Ajram_Fonts
%
% Generated files:
%   shah_ajram240.mat
%   font_list50.mat
%   shah_ajram_Tab.xlsx
%
% Expected resources:
%   240 character entries
%   50 font entries
%
% Compatibility:
%   Preserves the resource variable names and data structures used by
%   existing SMAjram generation functions.
%
% -------------------------------------------------------------------------

clc;

fprintf('============================================================\n');
fprintf('        SMAjram Resource Preparation Utility\n');
fprintf('============================================================\n\n');

%% Configuration

inputFile = 'Shah_AjramnFont_Updated_clean.xlsx';

characterSheet = 'ShahAjram';
fontSheet = 'Ajram_Fonts';

expectedCharacters = 240;
expectedFonts = 50;

%% Check input file

fprintf('Checking input resource file...\n');

if ~isfile(inputFile)
    error('Required input file not found: %s', inputFile);
end

fprintf('Input file found: %s\n\n', inputFile);

%% Read character specification

fprintf('Reading character specification...\n');

try
    char_Array = readcell(inputFile, 'Sheet', characterSheet);
catch ME
    error('Unable to read sheet "%s":\n%s', ...
        characterSheet, ME.message);
end

if size(char_Array, 1) < 2
    error('Character sheet does not contain data rows.');
end

% Remove column headers
char_Array = char_Array(2:end, :);

% Validate required columns
if size(char_Array, 2) < 3
    error('Character sheet must contain at least three columns.');
end

% Extract resource fields
shah_Chars = char_Array(:, 1);
labels = string(char_Array(:, 2));
eLabels = string(char_Array(:, 3));

% Validate character count
if numel(shah_Chars) ~= expectedCharacters
    error('Expected %d characters, but found %d.', ...
        expectedCharacters, numel(shah_Chars));
end

% Validate empty entries
if any(ismissing(labels) | strlength(strtrim(labels)) == 0)
    error('Empty or missing character labels detected.');
end

if any(ismissing(eLabels) | strlength(strtrim(eLabels)) == 0)
    error('Empty or missing English labels detected.');
end

if any(cellfun(@isempty, shah_Chars))
    error('Empty character entries detected.');
end

%% Convert character codes

fprintf('Preparing character codes...\n');

try
    alpha_codes = double(char(shah_Chars));
    shah_ajram = char(alpha_codes);
catch ME
    error('Unable to convert character entries to character codes:\n%s', ...
        ME.message);
end

% Construct consolidated character reference
char_code_labels = [shah_ajram labels eLabels alpha_codes];

%% Create character table

ajram240 = table( ...
    shah_ajram, ...
    labels, ...
    eLabels, ...
    alpha_codes);

%% Export human-readable character reference

fprintf('Writing character reference table...\n');

try
    writetable(ajram240, 'shah_ajram_Tab.xlsx');
catch ME
    error('Unable to write character reference Excel file:\n%s', ...
        ME.message);
end

%% Save character resources

fprintf('Saving character resources...\n');

try
    save('shah_ajram240.mat', ...
        'ajram240', ...
        'shah_Chars', ...
        'shah_ajram', ...
        'alpha_codes', ...
        'labels', ...
        'eLabels', ...
        'char_code_labels', ...
        '-v7.3');
catch ME
    error('Unable to save shah_ajram240.mat:\n%s', ME.message);
end

%% Read font specification

fprintf('\nReading font specification...\n');

try
    font_Array = readcell(inputFile, 'Sheet', fontSheet);
catch ME
    error('Unable to read sheet "%s":\n%s', ...
        fontSheet, ME.message);
end

if size(font_Array, 1) < expectedFonts + 1
    error('Font sheet contains fewer than %d font entries.', ...
        expectedFonts);
end

% Select first column and remove header
font_list = font_Array(2:expectedFonts + 1, 1);

%% Validate font list

if numel(font_list) ~= expectedFonts
    error('Expected %d fonts, but found %d.', ...
        expectedFonts, numel(font_list));
end

if any(cellfun(@isempty, font_list))
    error('Empty font entries detected.');
end

fprintf('Font entries validated: %d\n', numel(font_list));

%% Save font resources

fprintf('Saving font resources...\n');

try
    save('font_list50.mat', 'font_list', '-v7.3');
catch ME
    error('Unable to save font_list50.mat:\n%s', ME.message);
end

%% Completion report

fprintf('\n============================================================\n');
fprintf('Resource preparation completed successfully.\n');
fprintf('============================================================\n');

fprintf('Character resources : %d\n', numel(shah_Chars));
fprintf('Font resources     : %d\n', numel(font_list));

fprintf('\nGenerated files:\n');
fprintf('  1. shah_ajram240.mat\n');
fprintf('  2. font_list50.mat\n');
fprintf('  3. shah_ajram_Tab.xlsx\n');

fprintf('\nOutput directory:\n%s\n', pwd);

fprintf('\nAll resources are ready for SMAjram generation.\n');
fprintf('============================================================\n');