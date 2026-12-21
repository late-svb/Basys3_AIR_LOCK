`timescale 1ns / 1ps

module VGA_Decoder (
    input  logic       clk,
    input  logic       reset,
    output logic       h_sync,
    output logic       v_sync,
    output logic       de,
    output logic [9:0] x_pixel,
    output logic [9:0] y_pixel
);

    logic pclk;
    logic [9:0] h_count;  // 800 pixel
    logic [9:0] v_count;  // 525 line

    pclk_gen u_pclk_gen (
        .clk  (clk),
        .reset(reset),
        .pclk (pclk)
    );

    pixel_counter u_pixel_counter (
        .clk    (clk),
        .reset  (reset),
        .pclk   (pclk),
        .h_count(h_count),
        .v_count(v_count)
    );

    vga_sync_gen u_vga_sync_gen (
        .h_count(h_count),
        .v_count(v_count),
        .h_sync (h_sync),
        .v_sync (v_sync),
        .de     (de),
        .x_pixel(x_pixel),
        .y_pixel(y_pixel)
    );

endmodule

module pclk_gen (
    input  logic clk,
    input  logic reset,
    output logic pclk
);
    logic [1:0] p_count;

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            p_count <= 0;
            pclk <= 0;
        end else begin
            if (p_count == 2'd3) begin
                p_count <= 0;
                pclk <= 1'b1;
            end else begin
                p_count <= p_count + 1;
                pclk <= 1'b0;
            end
        end
    end
endmodule

module pixel_counter (
    input  logic       clk,
    input  logic       reset,
    input  logic       pclk,
    output logic [9:0] h_count,
    output logic [9:0] v_count
);
    localparam H_MAX = 800, V_MAX = 525;

    // horizontal pixel counter
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            h_count <= 0;
        end else begin
            if (pclk) begin
                if (h_count == H_MAX - 1) begin
                    h_count <= 0;
                end else begin
                    h_count <= h_count + 1;
                end
            end
        end
    end

    // vertical line counter
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            v_count <= 0;
        end else begin
            if (pclk) begin
                if (h_count == H_MAX - 1) begin
                    if (v_count == V_MAX - 1) begin
                        v_count <= 0;
                    end else v_count <= v_count + 1;
                end
            end
        end
    end  // h_counter랑 굳이 안 나누고 하나의 always에서 동작 시켜도 무방함
endmodule

module vga_sync_gen (
    input  logic [9:0] h_count,
    input  logic [9:0] v_count,
    output logic       h_sync,
    output logic       v_sync,
    output logic       de,
    // display enable <- 640 x 480의 display의 area에 해당하는 걸 표시하는 거임
    output logic [9:0] x_pixel,
    // h_count 걍 그대로 연결해서 출력해도 무방하긴 함
    output logic [9:0] y_pixel
);
    // horizontal timing
    localparam H_Visible_area = 640;
    localparam H_Front_porch = 16;
    localparam H_Sync_pulse = 96;
    localparam H_Back_porch = 48;
    localparam H_Whole_line = 800;

    // vertical timing
    localparam V_Visible_area = 480;
    localparam V_Front_porch = 10;
    localparam V_Sync_pulse = 2;
    localparam V_Back_porch = 33;
    localparam V_Whole_line = 525;

    assign x_pixel = h_count;
    assign y_pixel = v_count;

    assign h_sync = !((h_count >= (H_Visible_area + H_Front_porch)) 
                    && (h_count < (H_Whole_line - H_Back_porch)));
    // h_count < (H_Visible_area + H_Front_porch + H_Sync_pulse) 이렇게 해도 똑같음 <- 교수님은 이렇게 함
    assign v_sync = !((v_count >= (V_Visible_area + V_Front_porch)) 
                    && (v_count < (V_Whole_line - V_Back_porch)));

    assign de = (h_count < H_Visible_area) && (v_count < V_Visible_area);

endmodule
