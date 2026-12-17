clear;
close all;

%% Parameter Initialization

sigma_y_raw = 0.3170; %% Measured with f_bb =50M, 256QAM. Fluctuation is seen when measuring this power term, won't be so neccesarry. 
M=4;
fs = 16e9;
B = 50e6;
N=64;
r = 0.4;
fc_low = 0.5e9;
fc_high = 7.5e9;
fc_step = 0.0001e9;
sigma_floor = sqrt(2e-7);

PAPR = 7.8;
EVMComp = 7.2;% EVM measurement compensation

if_Enum_in_delta = 1;
if_Reorder = 1;


%% Calculating some constant parameter
OSR = fs/(N*B);
sigma_y = r*sigma_y_raw;
fc_index = 1;

%% Initialize vectors
SNROut = zeros(1,(fc_high-fc_low)./ fc_step+1);

for fc=fc_low:fc_step:fc_high
    
    ExpVec = 1/N*exp(-1i*2*pi*fc/fs*(0:1:M-1));% Initial phase is not essential for calculating $sigma_{q}^2$
    
    if if_Reorder == 1
        if fc < fs/2
            ExpVecLong = 1/N*exp(-1i*2*pi*fc/fs*(0:1:N-1));
            ExpVec_mat = [angle(ExpVecLong);0:1:N-1]';
            ExpVec_Sort = sortrows(ExpVec_mat,1,"descend");
            SortedIndex = ExpVec_Sort(:,2);
            SortedIndexFold = [SortedIndex(1:2:end);SortedIndex(2:2:end)];
            ExpVecLong = 1/N*exp(-1i*2*pi*fc/fs*SortedIndexFold(1:N)');
        else
            ExpVecLong = 1/N*exp(1i*2*pi*(fs/2-fc)/fs*(0:1:N-1));
            ExpVec_mat = [angle(ExpVecLong);0:1:N-1]';
            ExpVec_Sort = sortrows(ExpVec_mat,1,"ascend");
            SortedIndex = ExpVec_Sort(:,2);
            SortedIndexFold = [SortedIndex(1:2:end);SortedIndex(2:2:end)];
            ExpVecLong = 1/N*exp(-1i*2*pi*fc/fs*SortedIndexFold(1:N)');            
        end
    end

    %% Forming Delta_min
    if if_Enum_in_delta == 1
        if if_Reorder == 0
            AllStep = ExpVec * (2*int2bit(0:1:2^M-1,M)-1);
            AllStepAbs = abs(AllStep);
            DeltaMin=min(AllStepAbs);
            DeltaMinNone0 = min(AllStepAbs(AllStepAbs>1e-9));% Neglecting the computation error caused in floating point
        else
            for l=1:1:N/M
                AllStep = ExpVecLong((l-1)*M+1:l*M) * (2*int2bit(0:1:2^M-1,M)-1);
                AllStepAbs = abs(AllStep);
                DeltaMin(l)=min(AllStepAbs);
                DeltaMinNone0(l)=min(AllStepAbs(AllStepAbs>1e-9));
            end
        end
    else
        if M==2
            DeltaMinNone0 = 1/N*min(abs(1+exp(-1i*2*pi*fc/fs)),abs(1-exp(-1i*2*pi*fc/fs)));
            DeltaMin = DeltaMinNone0;
        else
            L = log2(M);
            prodTemp = 1;
            for prod_index = 0:1:L-1
                prodTemp = prodTemp * min(abs(cos(2^(prod_index-1)*2*pi*fc/fs)),abs(sin(2^(prod_index-1)*2*pi*fc/fs)));
            end
            DeltaMin = prodTemp*M/N; 
            if fc == 4e9
                DeltaMinNone0 =2/N;
            elseif fc == 2e9 && M==8
                DeltaMinNone0 =2*(sqrt(2)-1)/N;
            elseif fc == 6e9 && M==8
                DeltaMinNone0 = 2*(sqrt(2)-1)/N;
            else
                DeltaMinNone0 = DeltaMin;
            end
        end
    end
        
    %% Finding eta
    if if_Reorder == 0
        if DeltaMin == DeltaMinNone0
            eta = 1/3;
        else
            eta = 1/6;
        end
        sigma_q = sqrt(eta)*DeltaMinNone0;
    else
        for l=1:1:N/M
            if(DeltaMin(l)<1e9)
                eta = 1/6;
            else
                eta = 1/3;
            end
            DeltaMinScaleSquare(l) = eta .* DeltaMinNone0(l) .^ 2;
        end
        sigma_q = sqrt(mean(DeltaMinScaleSquare));
    end




    %% Calculating R_eff
    K = N*min(fc,fs/2-fc)/fs;
    R_eff = (2*K-1) / (2*K) * 2 / pi;

    %% Calculating sigma_clip
    sigma_clip = sqrt(2*sigma_y^2*exp(-R_eff^2/(2*sigma_y^2))-R_eff*sigma_y*sqrt(2*pi)*erfc(R_eff./sqrt(2*sigma_y^2)));
    
    %% Calculating signal power
    SignalPower = 2*sigma_y^2;

    %% Calculating Noise Power
    NoisePower = sigma_q^2+sigma_clip^2+sigma_floor^2;

    SNROut(fc_index) = 10*log10(SignalPower ./ NoisePower * OSR)-PAPR-EVMComp;
    fc_index = fc_index + 1;
    if mod(fc,1e9) == 0
    disp('Current fc is');
    disp(fc);
    end
end