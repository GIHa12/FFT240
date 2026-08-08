`timescale 1ns / 1ps

// 240 点 FFT 的 twiddle factor ROM。
// W_240^k = exp(-j*2*pi*k/240) = cos(2*pi*k/240) - j*sin(2*pi*k/240)。
// 常量格式为 Q2.14，真实值 = signed_integer / 2^14。
// 本文件由 scripts/generate_twiddle_rom.py 自动生成。
module fft240_twiddle_rom #(
    parameter WIDTH = 16,
    parameter FRAC  = 14
) (
    input  [7:0] index,
    output reg signed [WIDTH-1:0] w_re,
    output reg signed [WIDTH-1:0] w_im
);

    always @(*) begin
        case (index)
            8'd0: begin
                w_re = 16'sd16384;
                w_im = 16'sd0;
            end
            8'd1: begin
                w_re = 16'sd16378;
                w_im = -16'sd429;
            end
            8'd2: begin
                w_re = 16'sd16362;
                w_im = -16'sd857;
            end
            8'd3: begin
                w_re = 16'sd16333;
                w_im = -16'sd1285;
            end
            8'd4: begin
                w_re = 16'sd16294;
                w_im = -16'sd1713;
            end
            8'd5: begin
                w_re = 16'sd16244;
                w_im = -16'sd2139;
            end
            8'd6: begin
                w_re = 16'sd16182;
                w_im = -16'sd2563;
            end
            8'd7: begin
                w_re = 16'sd16110;
                w_im = -16'sd2986;
            end
            8'd8: begin
                w_re = 16'sd16026;
                w_im = -16'sd3406;
            end
            8'd9: begin
                w_re = 16'sd15931;
                w_im = -16'sd3825;
            end
            8'd10: begin
                w_re = 16'sd15826;
                w_im = -16'sd4240;
            end
            8'd11: begin
                w_re = 16'sd15709;
                w_im = -16'sd4653;
            end
            8'd12: begin
                w_re = 16'sd15582;
                w_im = -16'sd5063;
            end
            8'd13: begin
                w_re = 16'sd15444;
                w_im = -16'sd5469;
            end
            8'd14: begin
                w_re = 16'sd15296;
                w_im = -16'sd5872;
            end
            8'd15: begin
                w_re = 16'sd15137;
                w_im = -16'sd6270;
            end
            8'd16: begin
                w_re = 16'sd14968;
                w_im = -16'sd6664;
            end
            8'd17: begin
                w_re = 16'sd14788;
                w_im = -16'sd7053;
            end
            8'd18: begin
                w_re = 16'sd14598;
                w_im = -16'sd7438;
            end
            8'd19: begin
                w_re = 16'sd14399;
                w_im = -16'sd7818;
            end
            8'd20: begin
                w_re = 16'sd14189;
                w_im = -16'sd8192;
            end
            8'd21: begin
                w_re = 16'sd13970;
                w_im = -16'sd8561;
            end
            8'd22: begin
                w_re = 16'sd13741;
                w_im = -16'sd8923;
            end
            8'd23: begin
                w_re = 16'sd13502;
                w_im = -16'sd9280;
            end
            8'd24: begin
                w_re = 16'sd13255;
                w_im = -16'sd9630;
            end
            8'd25: begin
                w_re = 16'sd12998;
                w_im = -16'sd9974;
            end
            8'd26: begin
                w_re = 16'sd12733;
                w_im = -16'sd10311;
            end
            8'd27: begin
                w_re = 16'sd12458;
                w_im = -16'sd10641;
            end
            8'd28: begin
                w_re = 16'sd12176;
                w_im = -16'sd10963;
            end
            8'd29: begin
                w_re = 16'sd11885;
                w_im = -16'sd11278;
            end
            8'd30: begin
                w_re = 16'sd11585;
                w_im = -16'sd11585;
            end
            8'd31: begin
                w_re = 16'sd11278;
                w_im = -16'sd11885;
            end
            8'd32: begin
                w_re = 16'sd10963;
                w_im = -16'sd12176;
            end
            8'd33: begin
                w_re = 16'sd10641;
                w_im = -16'sd12458;
            end
            8'd34: begin
                w_re = 16'sd10311;
                w_im = -16'sd12733;
            end
            8'd35: begin
                w_re = 16'sd9974;
                w_im = -16'sd12998;
            end
            8'd36: begin
                w_re = 16'sd9630;
                w_im = -16'sd13255;
            end
            8'd37: begin
                w_re = 16'sd9280;
                w_im = -16'sd13502;
            end
            8'd38: begin
                w_re = 16'sd8923;
                w_im = -16'sd13741;
            end
            8'd39: begin
                w_re = 16'sd8561;
                w_im = -16'sd13970;
            end
            8'd40: begin
                w_re = 16'sd8192;
                w_im = -16'sd14189;
            end
            8'd41: begin
                w_re = 16'sd7818;
                w_im = -16'sd14399;
            end
            8'd42: begin
                w_re = 16'sd7438;
                w_im = -16'sd14598;
            end
            8'd43: begin
                w_re = 16'sd7053;
                w_im = -16'sd14788;
            end
            8'd44: begin
                w_re = 16'sd6664;
                w_im = -16'sd14968;
            end
            8'd45: begin
                w_re = 16'sd6270;
                w_im = -16'sd15137;
            end
            8'd46: begin
                w_re = 16'sd5872;
                w_im = -16'sd15296;
            end
            8'd47: begin
                w_re = 16'sd5469;
                w_im = -16'sd15444;
            end
            8'd48: begin
                w_re = 16'sd5063;
                w_im = -16'sd15582;
            end
            8'd49: begin
                w_re = 16'sd4653;
                w_im = -16'sd15709;
            end
            8'd50: begin
                w_re = 16'sd4240;
                w_im = -16'sd15826;
            end
            8'd51: begin
                w_re = 16'sd3825;
                w_im = -16'sd15931;
            end
            8'd52: begin
                w_re = 16'sd3406;
                w_im = -16'sd16026;
            end
            8'd53: begin
                w_re = 16'sd2986;
                w_im = -16'sd16110;
            end
            8'd54: begin
                w_re = 16'sd2563;
                w_im = -16'sd16182;
            end
            8'd55: begin
                w_re = 16'sd2139;
                w_im = -16'sd16244;
            end
            8'd56: begin
                w_re = 16'sd1713;
                w_im = -16'sd16294;
            end
            8'd57: begin
                w_re = 16'sd1285;
                w_im = -16'sd16333;
            end
            8'd58: begin
                w_re = 16'sd857;
                w_im = -16'sd16362;
            end
            8'd59: begin
                w_re = 16'sd429;
                w_im = -16'sd16378;
            end
            8'd60: begin
                w_re = 16'sd0;
                w_im = -16'sd16384;
            end
            8'd61: begin
                w_re = -16'sd429;
                w_im = -16'sd16378;
            end
            8'd62: begin
                w_re = -16'sd857;
                w_im = -16'sd16362;
            end
            8'd63: begin
                w_re = -16'sd1285;
                w_im = -16'sd16333;
            end
            8'd64: begin
                w_re = -16'sd1713;
                w_im = -16'sd16294;
            end
            8'd65: begin
                w_re = -16'sd2139;
                w_im = -16'sd16244;
            end
            8'd66: begin
                w_re = -16'sd2563;
                w_im = -16'sd16182;
            end
            8'd67: begin
                w_re = -16'sd2986;
                w_im = -16'sd16110;
            end
            8'd68: begin
                w_re = -16'sd3406;
                w_im = -16'sd16026;
            end
            8'd69: begin
                w_re = -16'sd3825;
                w_im = -16'sd15931;
            end
            8'd70: begin
                w_re = -16'sd4240;
                w_im = -16'sd15826;
            end
            8'd71: begin
                w_re = -16'sd4653;
                w_im = -16'sd15709;
            end
            8'd72: begin
                w_re = -16'sd5063;
                w_im = -16'sd15582;
            end
            8'd73: begin
                w_re = -16'sd5469;
                w_im = -16'sd15444;
            end
            8'd74: begin
                w_re = -16'sd5872;
                w_im = -16'sd15296;
            end
            8'd75: begin
                w_re = -16'sd6270;
                w_im = -16'sd15137;
            end
            8'd76: begin
                w_re = -16'sd6664;
                w_im = -16'sd14968;
            end
            8'd77: begin
                w_re = -16'sd7053;
                w_im = -16'sd14788;
            end
            8'd78: begin
                w_re = -16'sd7438;
                w_im = -16'sd14598;
            end
            8'd79: begin
                w_re = -16'sd7818;
                w_im = -16'sd14399;
            end
            8'd80: begin
                w_re = -16'sd8192;
                w_im = -16'sd14189;
            end
            8'd81: begin
                w_re = -16'sd8561;
                w_im = -16'sd13970;
            end
            8'd82: begin
                w_re = -16'sd8923;
                w_im = -16'sd13741;
            end
            8'd83: begin
                w_re = -16'sd9280;
                w_im = -16'sd13502;
            end
            8'd84: begin
                w_re = -16'sd9630;
                w_im = -16'sd13255;
            end
            8'd85: begin
                w_re = -16'sd9974;
                w_im = -16'sd12998;
            end
            8'd86: begin
                w_re = -16'sd10311;
                w_im = -16'sd12733;
            end
            8'd87: begin
                w_re = -16'sd10641;
                w_im = -16'sd12458;
            end
            8'd88: begin
                w_re = -16'sd10963;
                w_im = -16'sd12176;
            end
            8'd89: begin
                w_re = -16'sd11278;
                w_im = -16'sd11885;
            end
            8'd90: begin
                w_re = -16'sd11585;
                w_im = -16'sd11585;
            end
            8'd91: begin
                w_re = -16'sd11885;
                w_im = -16'sd11278;
            end
            8'd92: begin
                w_re = -16'sd12176;
                w_im = -16'sd10963;
            end
            8'd93: begin
                w_re = -16'sd12458;
                w_im = -16'sd10641;
            end
            8'd94: begin
                w_re = -16'sd12733;
                w_im = -16'sd10311;
            end
            8'd95: begin
                w_re = -16'sd12998;
                w_im = -16'sd9974;
            end
            8'd96: begin
                w_re = -16'sd13255;
                w_im = -16'sd9630;
            end
            8'd97: begin
                w_re = -16'sd13502;
                w_im = -16'sd9280;
            end
            8'd98: begin
                w_re = -16'sd13741;
                w_im = -16'sd8923;
            end
            8'd99: begin
                w_re = -16'sd13970;
                w_im = -16'sd8561;
            end
            8'd100: begin
                w_re = -16'sd14189;
                w_im = -16'sd8192;
            end
            8'd101: begin
                w_re = -16'sd14399;
                w_im = -16'sd7818;
            end
            8'd102: begin
                w_re = -16'sd14598;
                w_im = -16'sd7438;
            end
            8'd103: begin
                w_re = -16'sd14788;
                w_im = -16'sd7053;
            end
            8'd104: begin
                w_re = -16'sd14968;
                w_im = -16'sd6664;
            end
            8'd105: begin
                w_re = -16'sd15137;
                w_im = -16'sd6270;
            end
            8'd106: begin
                w_re = -16'sd15296;
                w_im = -16'sd5872;
            end
            8'd107: begin
                w_re = -16'sd15444;
                w_im = -16'sd5469;
            end
            8'd108: begin
                w_re = -16'sd15582;
                w_im = -16'sd5063;
            end
            8'd109: begin
                w_re = -16'sd15709;
                w_im = -16'sd4653;
            end
            8'd110: begin
                w_re = -16'sd15826;
                w_im = -16'sd4240;
            end
            8'd111: begin
                w_re = -16'sd15931;
                w_im = -16'sd3825;
            end
            8'd112: begin
                w_re = -16'sd16026;
                w_im = -16'sd3406;
            end
            8'd113: begin
                w_re = -16'sd16110;
                w_im = -16'sd2986;
            end
            8'd114: begin
                w_re = -16'sd16182;
                w_im = -16'sd2563;
            end
            8'd115: begin
                w_re = -16'sd16244;
                w_im = -16'sd2139;
            end
            8'd116: begin
                w_re = -16'sd16294;
                w_im = -16'sd1713;
            end
            8'd117: begin
                w_re = -16'sd16333;
                w_im = -16'sd1285;
            end
            8'd118: begin
                w_re = -16'sd16362;
                w_im = -16'sd857;
            end
            8'd119: begin
                w_re = -16'sd16378;
                w_im = -16'sd429;
            end
            8'd120: begin
                w_re = -16'sd16384;
                w_im = 16'sd0;
            end
            8'd121: begin
                w_re = -16'sd16378;
                w_im = 16'sd429;
            end
            8'd122: begin
                w_re = -16'sd16362;
                w_im = 16'sd857;
            end
            8'd123: begin
                w_re = -16'sd16333;
                w_im = 16'sd1285;
            end
            8'd124: begin
                w_re = -16'sd16294;
                w_im = 16'sd1713;
            end
            8'd125: begin
                w_re = -16'sd16244;
                w_im = 16'sd2139;
            end
            8'd126: begin
                w_re = -16'sd16182;
                w_im = 16'sd2563;
            end
            8'd127: begin
                w_re = -16'sd16110;
                w_im = 16'sd2986;
            end
            8'd128: begin
                w_re = -16'sd16026;
                w_im = 16'sd3406;
            end
            8'd129: begin
                w_re = -16'sd15931;
                w_im = 16'sd3825;
            end
            8'd130: begin
                w_re = -16'sd15826;
                w_im = 16'sd4240;
            end
            8'd131: begin
                w_re = -16'sd15709;
                w_im = 16'sd4653;
            end
            8'd132: begin
                w_re = -16'sd15582;
                w_im = 16'sd5063;
            end
            8'd133: begin
                w_re = -16'sd15444;
                w_im = 16'sd5469;
            end
            8'd134: begin
                w_re = -16'sd15296;
                w_im = 16'sd5872;
            end
            8'd135: begin
                w_re = -16'sd15137;
                w_im = 16'sd6270;
            end
            8'd136: begin
                w_re = -16'sd14968;
                w_im = 16'sd6664;
            end
            8'd137: begin
                w_re = -16'sd14788;
                w_im = 16'sd7053;
            end
            8'd138: begin
                w_re = -16'sd14598;
                w_im = 16'sd7438;
            end
            8'd139: begin
                w_re = -16'sd14399;
                w_im = 16'sd7818;
            end
            8'd140: begin
                w_re = -16'sd14189;
                w_im = 16'sd8192;
            end
            8'd141: begin
                w_re = -16'sd13970;
                w_im = 16'sd8561;
            end
            8'd142: begin
                w_re = -16'sd13741;
                w_im = 16'sd8923;
            end
            8'd143: begin
                w_re = -16'sd13502;
                w_im = 16'sd9280;
            end
            8'd144: begin
                w_re = -16'sd13255;
                w_im = 16'sd9630;
            end
            8'd145: begin
                w_re = -16'sd12998;
                w_im = 16'sd9974;
            end
            8'd146: begin
                w_re = -16'sd12733;
                w_im = 16'sd10311;
            end
            8'd147: begin
                w_re = -16'sd12458;
                w_im = 16'sd10641;
            end
            8'd148: begin
                w_re = -16'sd12176;
                w_im = 16'sd10963;
            end
            8'd149: begin
                w_re = -16'sd11885;
                w_im = 16'sd11278;
            end
            8'd150: begin
                w_re = -16'sd11585;
                w_im = 16'sd11585;
            end
            8'd151: begin
                w_re = -16'sd11278;
                w_im = 16'sd11885;
            end
            8'd152: begin
                w_re = -16'sd10963;
                w_im = 16'sd12176;
            end
            8'd153: begin
                w_re = -16'sd10641;
                w_im = 16'sd12458;
            end
            8'd154: begin
                w_re = -16'sd10311;
                w_im = 16'sd12733;
            end
            8'd155: begin
                w_re = -16'sd9974;
                w_im = 16'sd12998;
            end
            8'd156: begin
                w_re = -16'sd9630;
                w_im = 16'sd13255;
            end
            8'd157: begin
                w_re = -16'sd9280;
                w_im = 16'sd13502;
            end
            8'd158: begin
                w_re = -16'sd8923;
                w_im = 16'sd13741;
            end
            8'd159: begin
                w_re = -16'sd8561;
                w_im = 16'sd13970;
            end
            8'd160: begin
                w_re = -16'sd8192;
                w_im = 16'sd14189;
            end
            8'd161: begin
                w_re = -16'sd7818;
                w_im = 16'sd14399;
            end
            8'd162: begin
                w_re = -16'sd7438;
                w_im = 16'sd14598;
            end
            8'd163: begin
                w_re = -16'sd7053;
                w_im = 16'sd14788;
            end
            8'd164: begin
                w_re = -16'sd6664;
                w_im = 16'sd14968;
            end
            8'd165: begin
                w_re = -16'sd6270;
                w_im = 16'sd15137;
            end
            8'd166: begin
                w_re = -16'sd5872;
                w_im = 16'sd15296;
            end
            8'd167: begin
                w_re = -16'sd5469;
                w_im = 16'sd15444;
            end
            8'd168: begin
                w_re = -16'sd5063;
                w_im = 16'sd15582;
            end
            8'd169: begin
                w_re = -16'sd4653;
                w_im = 16'sd15709;
            end
            8'd170: begin
                w_re = -16'sd4240;
                w_im = 16'sd15826;
            end
            8'd171: begin
                w_re = -16'sd3825;
                w_im = 16'sd15931;
            end
            8'd172: begin
                w_re = -16'sd3406;
                w_im = 16'sd16026;
            end
            8'd173: begin
                w_re = -16'sd2986;
                w_im = 16'sd16110;
            end
            8'd174: begin
                w_re = -16'sd2563;
                w_im = 16'sd16182;
            end
            8'd175: begin
                w_re = -16'sd2139;
                w_im = 16'sd16244;
            end
            8'd176: begin
                w_re = -16'sd1713;
                w_im = 16'sd16294;
            end
            8'd177: begin
                w_re = -16'sd1285;
                w_im = 16'sd16333;
            end
            8'd178: begin
                w_re = -16'sd857;
                w_im = 16'sd16362;
            end
            8'd179: begin
                w_re = -16'sd429;
                w_im = 16'sd16378;
            end
            8'd180: begin
                w_re = 16'sd0;
                w_im = 16'sd16384;
            end
            8'd181: begin
                w_re = 16'sd429;
                w_im = 16'sd16378;
            end
            8'd182: begin
                w_re = 16'sd857;
                w_im = 16'sd16362;
            end
            8'd183: begin
                w_re = 16'sd1285;
                w_im = 16'sd16333;
            end
            8'd184: begin
                w_re = 16'sd1713;
                w_im = 16'sd16294;
            end
            8'd185: begin
                w_re = 16'sd2139;
                w_im = 16'sd16244;
            end
            8'd186: begin
                w_re = 16'sd2563;
                w_im = 16'sd16182;
            end
            8'd187: begin
                w_re = 16'sd2986;
                w_im = 16'sd16110;
            end
            8'd188: begin
                w_re = 16'sd3406;
                w_im = 16'sd16026;
            end
            8'd189: begin
                w_re = 16'sd3825;
                w_im = 16'sd15931;
            end
            8'd190: begin
                w_re = 16'sd4240;
                w_im = 16'sd15826;
            end
            8'd191: begin
                w_re = 16'sd4653;
                w_im = 16'sd15709;
            end
            8'd192: begin
                w_re = 16'sd5063;
                w_im = 16'sd15582;
            end
            8'd193: begin
                w_re = 16'sd5469;
                w_im = 16'sd15444;
            end
            8'd194: begin
                w_re = 16'sd5872;
                w_im = 16'sd15296;
            end
            8'd195: begin
                w_re = 16'sd6270;
                w_im = 16'sd15137;
            end
            8'd196: begin
                w_re = 16'sd6664;
                w_im = 16'sd14968;
            end
            8'd197: begin
                w_re = 16'sd7053;
                w_im = 16'sd14788;
            end
            8'd198: begin
                w_re = 16'sd7438;
                w_im = 16'sd14598;
            end
            8'd199: begin
                w_re = 16'sd7818;
                w_im = 16'sd14399;
            end
            8'd200: begin
                w_re = 16'sd8192;
                w_im = 16'sd14189;
            end
            8'd201: begin
                w_re = 16'sd8561;
                w_im = 16'sd13970;
            end
            8'd202: begin
                w_re = 16'sd8923;
                w_im = 16'sd13741;
            end
            8'd203: begin
                w_re = 16'sd9280;
                w_im = 16'sd13502;
            end
            8'd204: begin
                w_re = 16'sd9630;
                w_im = 16'sd13255;
            end
            8'd205: begin
                w_re = 16'sd9974;
                w_im = 16'sd12998;
            end
            8'd206: begin
                w_re = 16'sd10311;
                w_im = 16'sd12733;
            end
            8'd207: begin
                w_re = 16'sd10641;
                w_im = 16'sd12458;
            end
            8'd208: begin
                w_re = 16'sd10963;
                w_im = 16'sd12176;
            end
            8'd209: begin
                w_re = 16'sd11278;
                w_im = 16'sd11885;
            end
            8'd210: begin
                w_re = 16'sd11585;
                w_im = 16'sd11585;
            end
            8'd211: begin
                w_re = 16'sd11885;
                w_im = 16'sd11278;
            end
            8'd212: begin
                w_re = 16'sd12176;
                w_im = 16'sd10963;
            end
            8'd213: begin
                w_re = 16'sd12458;
                w_im = 16'sd10641;
            end
            8'd214: begin
                w_re = 16'sd12733;
                w_im = 16'sd10311;
            end
            8'd215: begin
                w_re = 16'sd12998;
                w_im = 16'sd9974;
            end
            8'd216: begin
                w_re = 16'sd13255;
                w_im = 16'sd9630;
            end
            8'd217: begin
                w_re = 16'sd13502;
                w_im = 16'sd9280;
            end
            8'd218: begin
                w_re = 16'sd13741;
                w_im = 16'sd8923;
            end
            8'd219: begin
                w_re = 16'sd13970;
                w_im = 16'sd8561;
            end
            8'd220: begin
                w_re = 16'sd14189;
                w_im = 16'sd8192;
            end
            8'd221: begin
                w_re = 16'sd14399;
                w_im = 16'sd7818;
            end
            8'd222: begin
                w_re = 16'sd14598;
                w_im = 16'sd7438;
            end
            8'd223: begin
                w_re = 16'sd14788;
                w_im = 16'sd7053;
            end
            8'd224: begin
                w_re = 16'sd14968;
                w_im = 16'sd6664;
            end
            8'd225: begin
                w_re = 16'sd15137;
                w_im = 16'sd6270;
            end
            8'd226: begin
                w_re = 16'sd15296;
                w_im = 16'sd5872;
            end
            8'd227: begin
                w_re = 16'sd15444;
                w_im = 16'sd5469;
            end
            8'd228: begin
                w_re = 16'sd15582;
                w_im = 16'sd5063;
            end
            8'd229: begin
                w_re = 16'sd15709;
                w_im = 16'sd4653;
            end
            8'd230: begin
                w_re = 16'sd15826;
                w_im = 16'sd4240;
            end
            8'd231: begin
                w_re = 16'sd15931;
                w_im = 16'sd3825;
            end
            8'd232: begin
                w_re = 16'sd16026;
                w_im = 16'sd3406;
            end
            8'd233: begin
                w_re = 16'sd16110;
                w_im = 16'sd2986;
            end
            8'd234: begin
                w_re = 16'sd16182;
                w_im = 16'sd2563;
            end
            8'd235: begin
                w_re = 16'sd16244;
                w_im = 16'sd2139;
            end
            8'd236: begin
                w_re = 16'sd16294;
                w_im = 16'sd1713;
            end
            8'd237: begin
                w_re = 16'sd16333;
                w_im = 16'sd1285;
            end
            8'd238: begin
                w_re = 16'sd16362;
                w_im = 16'sd857;
            end
            8'd239: begin
                w_re = 16'sd16378;
                w_im = 16'sd429;
            end
            default: begin
                w_re = 16'sd0;
                w_im = 16'sd0;
            end
        endcase
    end

endmodule
