`timescale 1ns / 1ps

module top_ov7670 (
    input  logic        clk,
    input  logic        reset,
    // Cam Side
    output logic        clk_25,
    input  logic        cam_clk,
    input  logic        cam_href,
    input  logic        cam_vsync,
    input  logic [ 7:0] cam_data,
    output logic        h_sync,
    output logic        v_sync,
    output logic [11:0] rgb,
    // 다른 모듈(좌표 추출, 오버레이 등)에 넘기는 신호
    output logic        o_clk_100,  // 시스템 클럭 100MHz
    output logic [ 9:0] o_x_pixel,  // o_cam_rgb와 같은 클럭에 정렬된 x
    output logic [ 9:0] o_y_pixel,  // o_cam_rgb와 같은 클럭에 정렬된 y
    output logic        o_de,       // o_cam_rgb와 같은 클럭에 정렬된 de
    output logic [15:0] o_cam_rgb   // 프레임버퍼에서 읽은 픽셀 RGB565
);

    logic        clk_100;
    logic        de;
    logic [ 9:0] x_pixel;
    logic [ 9:0] y_pixel;
    logic        w_h_sync;
    logic        w_v_sync;
    logic [11:0] w_rgb;
    logic [16:0] raddr;
    logic [15:0] rdata;
    logic        cam_we;
    logic [16:0] cam_waddr;
    logic [15:0] cam_wdata;

    clk_wiz_0 u_ov7670_clk_gen (
        // Clock out ports
        .clk_out_100(clk_100),  // output clk_out1_100
        .clk_out_25 (clk_25),   // output clk_out2_25
        // Status and control signals
        .reset       (reset),    // input reset
        // Clock in ports
        .clk_in1     (clk)
    );  // input clk_in1

    VGA_Decoder u_vga_decoder (
        .clk    (clk_100),
        .reset  (reset),
        .h_sync (w_h_sync),
        .v_sync (w_v_sync),
        .de     (de),
        .x_pixel(x_pixel),
        .y_pixel(y_pixel)
    );

    framebuffer_reader u_framebuffer_reader (
        .clk      (clk_100),
        .reset    (reset),
        .de       (de),
        .x_pixel  (x_pixel),
        .y_pixel  (y_pixel),
        .addr     (raddr),
        .data     (rdata),
        .o_rgb    (w_rgb)
    );

    framebuffer u_framebuffer (
        .wclk (cam_clk),
        .we   (cam_we),
        .waddr(cam_waddr),
        .wdata(cam_wdata),
        .rclk (clk_100),
        .oe   (1'b1),       // output enable
        .raddr(raddr),
        .rdata(rdata)
    );

    ov7670_controller u_ov7670_controller (
        .pclk     (cam_clk),
        .reset    (reset),
        .cam_href (cam_href),
        .cam_vsync(cam_vsync),
        .cam_data (cam_data),
        .we       (cam_we),
        .waddr    (cam_waddr),
        .wdata    (cam_wdata)
    );

    // 프레임버퍼 rdata는 주소를 낸 다음 클럭에 나오므로 좌표·de를 1클럭 늦춰 정렬
    always_ff @(posedge clk_100, posedge reset) begin
        if (reset) begin
            o_x_pixel <= 0;
            o_y_pixel <= 0;
            o_de      <= 1'b0;
        end else begin
            o_x_pixel <= x_pixel;
            o_y_pixel <= y_pixel;
            o_de      <= de;
        end
    end

    assign o_clk_100 = clk_100;
    assign o_cam_rgb = rdata;

    pipe u_pipeline_0 (
        .clk     (clk_100),
        .reset   (reset),
        .i_h_sync(w_h_sync),
        .i_v_sync(w_v_sync),
        .i_rgb   (w_rgb),
        .o_h_sync(h_sync),
        .o_v_sync(v_sync),
        .o_rgb   (rgb)
    );

endmodule
