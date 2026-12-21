`timescale 1ns / 1ps

module ov7670_controller (
    input  logic        pclk,
    input  logic        reset,
    input  logic        cam_href,
    input  logic        cam_vsync,
    input  logic [ 7:0] cam_data,
    output logic        we,
    output logic [16:0] waddr,
    output logic [15:0] wdata
);

    logic [15:0] pixelData;
    logic pixelEvenOdd;

    assign wdata = pixelData;

    always_ff @(posedge pclk, posedge reset) begin
        if (reset) begin
            pixelEvenOdd <= 1'b0;
            pixelData    <= 0;
            we           <= 1'b0;
            waddr        <= 0;
        end else begin
            if (cam_vsync) begin
                pixelEvenOdd <= 1'b0;
                pixelData    <= 0;
                we           <= 1'b0;
                waddr        <= 0;
            end else begin
                if (cam_href) begin
                    if (pixelEvenOdd == 1'b0) begin
                        pixelEvenOdd    <= ~pixelEvenOdd;
                        pixelData[15:8] <= cam_data;
                        we <= 1'b0;
                    end else begin
                        pixelEvenOdd   <= ~pixelEvenOdd;
                        pixelData[7:0] <= cam_data;
                        we             <= 1'b1;
                        waddr          <= waddr + 1;
                    end
                end
            end
        end
    end



endmodule
