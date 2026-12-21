`timescale 1ns / 1ps

module vga_overlay (
    input logic clk, rst,
    input logic [9:0] x_pixel, y_pixel,
    input logic de,
    input logic [15:0] cam_rgb,
    input logic [8:0] cx,
    input logic [7:0] cy,
    input logic cvalid, is_red, red_debug,
    output logic [11:0] rgb
);
    parameter GRID_X0=64, GRID_Y0=20, CELL_W=64, CELL_H=50;
    localparam X1=GRID_X0+3*CELL_W, Y1=GRID_Y0+4*CELL_H;
    logic grid, cursor;
    logic [9:0] dx, dy;
    always_comb begin
        dx = (x_pixel >= cx) ? x_pixel-cx : cx-x_pixel;
        dy = (y_pixel >= cy) ? y_pixel-cy : cy-y_pixel;
        grid = 0;
        for (int i=0; i<=3; i++)
            if (x_pixel==GRID_X0+i*CELL_W && y_pixel>=GRID_Y0 && y_pixel<=Y1) grid=1;
        for (int i=0; i<=4; i++)
            if (y_pixel==GRID_Y0+i*CELL_H && x_pixel>=GRID_X0 && x_pixel<=X1) grid=1;
        cursor = cvalid && ((dx<=6 && dy==0)||(dy<=6 && dx==0));
    end
    always_ff @(posedge clk or posedge rst) begin
        if (rst) rgb <= 0;
        else if (!de || x_pixel>=320 || y_pixel>=240) rgb <= 0;
        else if (cursor) rgb <= 12'hF00;
        else if (grid) rgb <= 12'h0F0;
        else if (red_debug && is_red) rgb <= 12'hFF0;
        else rgb <= {cam_rgb[15:12],cam_rgb[10:7],cam_rgb[4:1]};
    end
endmodule
