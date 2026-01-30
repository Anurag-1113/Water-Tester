function multi_spectrum_tool()
    % MULTI_SPECTRUM_TOOL - Advanced multi-spectrum analysis and comparison
   
    % Create main figure
    fig = figure('Name','Multi-Spectrum Analyzer','Position',[50 50 1400 800],...
                'NumberTitle','off');
   
    % Initialize data structure
    spectra = struct('name',{}, 'wavelengths',{}, 'intensity',{}, 'peaks',{});
   
    % UI Controls
    uicontrol('Style','pushbutton',...
              'String','Load Spectra',...
              'Position',[20 750 120 30],...
              'Callback',@load_spectra);
         
    compare_btn = uicontrol('Style','pushbutton',...
                          'String','Compare Selected',...
                          'Position',[160 750 120 30],...
                          'Enable','off',...
                          'Callback',@compare_spectra);
   
    export_btn = uicontrol('Style','pushbutton',...
                         'String','Export All Data',...
                         'Position',[300 750 120 30],...
                         'Enable','off',...
                         'Callback',@export_data);
   
    status_text = uicontrol('Style','text',...
                          'String','Load spectra to begin',...
                          'Position',[450 750 400 30],...
                          'FontSize',10,...
                          'HorizontalAlignment','left');
   
    % Plot area
    ax = axes('Position',[0.1 0.15 0.6 0.7]);
    hold(ax,'on');
    grid(ax,'on');
    xlabel(ax,'Wavelength (nm)');
    ylabel(ax,'Normalized Intensity');
    title(ax,'Multi-Spectrum Analysis');
   
    % Spectrum listbox
    listbox = uicontrol('Style','listbox',...
                       'Position',[900 150 250 600],...
                       'String','',...
                       'Max',2,'Min',0,...
                       'Callback',@update_buttons);
   
    %% Load Spectra Function
    function load_spectra(~,~)
        [files, path] = uigetfile({'*.jpg;*.png;*.tif;*.bmp','Image Files'},...
                                 'Select Spectrum Images',...
                                 'MultiSelect','on');
        if isequal(files,0)
            return;
        end
       
        if ischar(files)
            files = {files}; % Convert single file to cell array
        end
       
        % Process each file
        for i = 1:length(files)
            try
                filepath = fullfile(path,files{i});
                [~,name] = fileparts(files{i});
               
                % Process spectrum
                [wavelengths, intensity, peaks] = process_spectrum(filepath);
               
                % Store data
                spectra(end+1) = struct('name',name,...
                                      'wavelengths',wavelengths,...
                                      'intensity',intensity,...
                                      'peaks',peaks);
               
                % Plot spectrum
                colors = lines(length(files));
                plot(ax, wavelengths, intensity,...
                     'DisplayName',name,...
                     'Color',colors(i,:),...
                     'LineWidth',1.5);
               
                % Mark peaks
                plot(ax, wavelengths(peaks.loc), intensity(peaks.loc),...
                     'ro','MarkerSize',8,'LineWidth',1.5);
               
                % Update status
                status_text.String = sprintf('Processed: %s (%d/%d)',...
                                           name,i,length(files));
                drawnow;
               
            catch ME
                errordlg(sprintf('Error processing %s:\n%s',files{i},ME.message));
            end
        end
       
        % Update UI
        update_spectrum_list();
        if length(spectra) >= 2
            compare_btn.Enable = 'on';
            export_btn.Enable = 'on';
        end
        status_text.String = sprintf('Loaded %d spectra',length(spectra));
        legend(ax,'show','Location','northeast');
    end

    %% Process Individual Spectrum
    function [wavelengths, intensity, peaks] = process_spectrum(img_path)
        img = imread(img_path);
       
        % Convert to grayscale if needed
        if size(img,3) == 3
            gray_img = rgb2gray(img);
        else
            gray_img = img;
        end
       
        % Auto-detect spectrum line (darkest horizontal line)
        vertical_profile = mean(gray_img,2);
        [~, spectrum_row] = min(vertical_profile);
       
        % Extract spectrum band (±5 pixels)
        spectrum_band = gray_img(max(1,spectrum_row-5):min(size(gray_img,1),spectrum_row+5),:);
       
        % Calculate intensity profile
        intensity = mean(double(spectrum_band),1);
        intensity = (intensity - min(intensity)) / (max(intensity) - min(intensity));
       
        % Create wavelength scale (visible light default)
        wavelengths = linspace(380,750,length(intensity));
       
        % Find peaks
        [pks,locs] = findpeaks(intensity,'MinPeakHeight',0.3,...
                              'MinPeakProminence',0.1,...
                              'MinPeakDistance',20);
       
        peaks = struct('loc',locs,'wavelength',wavelengths(locs),'intensity',pks);
       
        % Save individual spectrum data
        data = [wavelengths' intensity'];
        [~,name] = fileparts(img_path);
        csvwrite(sprintf('%s_spectrum.csv',name), data);
    end

    %% Compare Selected Spectra
    function compare_spectra(~,~)
        selected = listbox.Value;
        if length(selected) ~= 2
            warndlg('Please select exactly 2 spectra to compare');
            return;
        end
       
        spec1 = spectra(selected(1));
        spec2 = spectra(selected(2));
       
        % Create common wavelength scale
        min_wl = max(min(spec1.wavelengths),min(spec2.wavelengths));
        max_wl = min(max(spec1.wavelengths),max(spec2.wavelengths));
        common_wl = linspace(min_wl,max_wl,1000);
       
        % Interpolate intensities
        int1 = interp1(spec1.wavelengths,spec1.intensity,common_wl,'pchip');
        int2 = interp1(spec2.wavelengths,spec2.intensity,common_wl,'pchip');
       
        % Calculate differences
        diff_int = int1 - int2;
        abs_diff = abs(diff_int);
        rms_diff = sqrt(mean(diff_int.^2));
       
        % Create comparison figure
        comp_fig = figure('Name','Spectrum Comparison','Position',[200 200 1000 700]);
       
        % Plot 1: Overlaid spectra
        subplot(2,2,[1 2]);
        plot(common_wl,int1,'b',common_wl,int2,'r','LineWidth',1.5);
        title(sprintf('Spectrum Comparison: %s vs %s',spec1.name,spec2.name));
        xlabel('Wavelength (nm)');
        ylabel('Normalized Intensity');
        legend(spec1.name,spec2.name,'Location','best');
        grid on;
       
        % Plot 2: Difference spectrum
        subplot(2,2,3);
        plot(common_wl,diff_int,'k','LineWidth',1.5);
        hold on;
        plot(xlim,[0 0],'--','Color',[0.5 0.5 0.5]);
        hold off;
        title('Difference Spectrum');
        xlabel('Wavelength (nm)');
        ylabel('Intensity Difference');
        grid on;
       
        % Plot 3: Peak comparison
        subplot(2,2,4);
        plot(1:length(spec1.peaks.wavelength),spec1.peaks.wavelength,'bo',...
             1:length(spec2.peaks.wavelength),spec2.peaks.wavelength,'rx',...
             'MarkerSize',8,'LineWidth',1.5);
        title('Peak Wavelength Comparison');
        xlabel('Peak Number');
        ylabel('Wavelength (nm)');
        legend(spec1.name,spec2.name,'Location','best');
        grid on;
       
        % Save comparison data
        comp_data = [common_wl' int1' int2' diff_int'];
        csvwrite(sprintf('comparison_%s_vs_%s.csv',...
                       clean_filename(spec1.name),...
                       clean_filename(spec2.name)),...
                comp_data);
       
        % Display metrics
        fprintf('\n=== Spectrum Comparison Results ===\n');
        fprintf('Comparing: %s vs %s\n',spec1.name,spec2.name);
        fprintf('Average absolute difference: %.4f\n',mean(abs_diff));
        fprintf('RMS difference: %.4f\n',rms_diff);
        fprintf('Maximum positive difference: %.4f at %.1f nm\n',...
               max(diff_int),common_wl(diff_int==max(diff_int)));
        fprintf('Maximum negative difference: %.4f at %.1f nm\n',...
               min(diff_int),common_wl(diff_int==min(diff_int)));
    end

    %% Export All Data
    function export_data(~,~)
        folder_name = uigetdir('','Select folder to save data');
        if folder_name == 0
            return;
        end
       
        % Save all spectra data
        for i = 1:length(spectra)
            data = [spectra(i).wavelengths' spectra(i).intensity'];
            csvwrite(fullfile(folder_name,...
                            sprintf('%s_spectrum.csv',spectra(i).name)),...
                   data);
        end
       
        % Save peak data
        peak_data = cell(length(spectra)+1,1);
        peak_data{1} = 'Spectrum,Peak Number,Wavelength (nm),Intensity';
        for i = 1:length(spectra)
            for j = 1:length(spectra(i).peaks.wavelength)
                peak_data{end+1} = sprintf('%s,%d,%.2f,%.4f',...
                                         spectra(i).name,j,...
                                         spectra(i).peaks.wavelength(j),...
                                         spectra(i).peaks.intensity(j));
            end
        end
        writecell(peak_data,fullfile(folder_name,'all_peaks.csv'));
       
        status_text.String = sprintf('Data saved to: %s',folder_name);
    end

    %% Helper Functions
    function update_spectrum_list()
        if ~isempty(spectra)
            listbox.String = {spectra.name};
        else
            listbox.String = '';
        end
    end

    function update_buttons(~,~)
        if length(listbox.Value) == 2
            compare_btn.Enable = 'on';
        else
            compare_btn.Enable = 'off';
        end
    end

    function clean = clean_filename(str)
        clean = regexprep(str,'[^a-zA-Z0-9_-]','_');
    end
end
multi_spectrum_tool();