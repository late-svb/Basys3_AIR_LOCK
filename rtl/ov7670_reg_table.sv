`timescale 1ns / 1ps

module ov7670_reg_table (
    input  logic [6:0] index,
    output logic [7:0] reg_addr,
    output logic [7:0] reg_data
);

    always_comb begin
        case (index)
            // Values measured from the working STM32 + OV7670 system.
            7'd0:    {reg_addr, reg_data} = 16'h12_80;
            7'd1:    {reg_addr, reg_data} = 16'h3A_04;
            7'd2:    {reg_addr, reg_data} = 16'h12_00;
            7'd3:    {reg_addr, reg_data} = 16'h13_E7;
            7'd4:    {reg_addr, reg_data} = 16'h6F_9F;
            7'd5:    {reg_addr, reg_data} = 16'hB0_84;
            7'd6:    {reg_addr, reg_data} = 16'h70_3A;
            7'd7:    {reg_addr, reg_data} = 16'h71_35;
            7'd8:    {reg_addr, reg_data} = 16'h72_11;
            7'd9:    {reg_addr, reg_data} = 16'h73_F0;
            7'd10:   {reg_addr, reg_data} = 16'h7A_20;
            7'd11:   {reg_addr, reg_data} = 16'h7B_10;
            7'd12:   {reg_addr, reg_data} = 16'h7C_1E;
            7'd13:   {reg_addr, reg_data} = 16'h7D_35;
            7'd14:   {reg_addr, reg_data} = 16'h7E_5A;
            7'd15:   {reg_addr, reg_data} = 16'h7F_69;
            7'd16:   {reg_addr, reg_data} = 16'h80_76;
            7'd17:   {reg_addr, reg_data} = 16'h81_80;
            7'd18:   {reg_addr, reg_data} = 16'h82_88;
            7'd19:   {reg_addr, reg_data} = 16'h83_8F;
            7'd20:   {reg_addr, reg_data} = 16'h84_96;
            7'd21:   {reg_addr, reg_data} = 16'h85_A3;
            7'd22:   {reg_addr, reg_data} = 16'h86_AF;
            7'd23:   {reg_addr, reg_data} = 16'h87_C4;
            7'd24:   {reg_addr, reg_data} = 16'h88_D7;
            7'd25:   {reg_addr, reg_data} = 16'h89_E8;
            7'd26:   {reg_addr, reg_data} = 16'h00_00;
            7'd27:   {reg_addr, reg_data} = 16'h10_00;
            7'd28:   {reg_addr, reg_data} = 16'h0D_40;
            7'd29:   {reg_addr, reg_data} = 16'h14_18;
            7'd30:   {reg_addr, reg_data} = 16'hA5_05;
            7'd31:   {reg_addr, reg_data} = 16'hAB_07;
            7'd32:   {reg_addr, reg_data} = 16'h24_95;
            7'd33:   {reg_addr, reg_data} = 16'h25_33;
            7'd34:   {reg_addr, reg_data} = 16'h26_E3;
            7'd35:   {reg_addr, reg_data} = 16'h9F_78;
            7'd36:   {reg_addr, reg_data} = 16'hA0_68;
            7'd37:   {reg_addr, reg_data} = 16'hA1_03;
            7'd38:   {reg_addr, reg_data} = 16'hA6_D8;
            7'd39:   {reg_addr, reg_data} = 16'hA7_D8;
            7'd40:   {reg_addr, reg_data} = 16'hA8_F0;
            7'd41:   {reg_addr, reg_data} = 16'hA9_90;
            7'd42:   {reg_addr, reg_data} = 16'hAA_94;
            7'd43:   {reg_addr, reg_data} = 16'h12_11;
            7'd44:   {reg_addr, reg_data} = 16'h0C_04;
            7'd45:   {reg_addr, reg_data} = 16'h3E_19;
            7'd46:   {reg_addr, reg_data} = 16'h70_3A;
            7'd47:   {reg_addr, reg_data} = 16'h71_35;
            7'd48:   {reg_addr, reg_data} = 16'h72_11;
            7'd49:   {reg_addr, reg_data} = 16'h73_F1;
            7'd50:   {reg_addr, reg_data} = 16'hA2_02;
            7'd51:   {reg_addr, reg_data} = 16'h17_15;
            7'd52:   {reg_addr, reg_data} = 16'h18_03;
            7'd53:   {reg_addr, reg_data} = 16'h32_00;
            7'd54:   {reg_addr, reg_data} = 16'h1A_7B;
            7'd55:   {reg_addr, reg_data} = 16'h03_00;
            7'd56:   {reg_addr, reg_data} = 16'h12_14;
            7'd57:   {reg_addr, reg_data} = 16'h40_10;
            7'd58:   {reg_addr, reg_data} = 16'h12_11;
            7'd59:   {reg_addr, reg_data} = 16'h0C_04;
            7'd60:   {reg_addr, reg_data} = 16'h3E_19;
            7'd61:   {reg_addr, reg_data} = 16'h70_3A;
            7'd62:   {reg_addr, reg_data} = 16'h71_35;
            7'd63:   {reg_addr, reg_data} = 16'h72_11;
            7'd64:   {reg_addr, reg_data} = 16'h73_F1;
            7'd65:   {reg_addr, reg_data} = 16'hA2_02;
            7'd66:   {reg_addr, reg_data} = 16'h17_15;
            7'd67:   {reg_addr, reg_data} = 16'h18_03;
            7'd68:   {reg_addr, reg_data} = 16'h32_00;
            7'd69:   {reg_addr, reg_data} = 16'h19_03;
            7'd70:   {reg_addr, reg_data} = 16'h1A_7B;
            7'd71:   {reg_addr, reg_data} = 16'h03_00;
            7'd72:   {reg_addr, reg_data} = 16'h12_14;
            7'd73:   {reg_addr, reg_data} = 16'h40_10;
            7'd74:   {reg_addr, reg_data} = 16'h13_E7;
            7'd75:   {reg_addr, reg_data} = 16'h55_87;
            7'd76:   {reg_addr, reg_data} = 16'h13_E7;
            default: {reg_addr, reg_data} = 16'h00_00;
        endcase
    end

endmodule
