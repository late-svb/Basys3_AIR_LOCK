`timescale 1ns / 1ps

// ============================================================================
// tb_overlay_align : VGA 오버레이 / 영상 정렬 확인 (Vivado Waveform용)
//
//  설정
//   - 프레임버퍼 (100~103, 10) 픽셀에 빨강(F800)을 미리 넣음
//   - sw[2] = 1 (빨강 디버그) → 빨강 픽셀이 오버레이에서 노랑(FF0)으로 표시
//   - y = 10 줄에서 decoder 기준 시점(t)과 각 단계 출력 시점을 비교
//
//  확인 지점 (Tcl Console에 시간 출력 → Waveform에서 그 시간으로 이동)
//   ① 격자선  : decoder x == 10   → 최종 rgb == 0F0
//   ② 빨강    : decoder x == 100  → 최종 rgb == FF0
//   ③ h_sync  : decoder h_sync 하강 → 최종 h_sync 하강
//
//  Waveform 신호 (tb_overlay_align 아래, 이름 앞 숫자 = decoder 기준 지연)
//   t0_*        : VGA_Decoder           (t)
//   t1_*        : top_ov7670 출력        (t+1, BRAM 읽기)
//   t2_*        : pixel_delay · is_red   (t+2)
//   t3_*        : vga_overlay 출력       (t+3)
//   t4_*        : vga_out_pipe 최종 출력  (t+4)
//   before_*    : 정렬 전 (ov_h_sync t+1 + ovl_rgb t+3 → 2클럭 어긋남)
//   after_*     : 정렬 후 (h_sync · rgb 모두 t+4)
// ============================================================================
module tb_overlay_align;

    localparam int TEST_Y = 10;    // 확인할 줄
    localparam int GRID_X = 10;    // 격자 세로선 (GRID_X0)
    localparam int RED_X  = 100;   // 빨강 시작 x
    localparam int RED_W  = 4;     // 빨강 폭 (픽셀)
    localparam int EXP_DELAY = 4;  // 기대 지연 (클럭)

    // ------------------------------------------------------------------
    // DUT
    // ------------------------------------------------------------------
    logic        clk   = 1'b0;
    logic        reset = 1'b1;
    logic        h_sync, v_sync, uart_txd, clk_25, sccb_scl;
    logic [11:0] rgb;
    wire         sccb_sda;

    always #5 clk = ~clk;   // 보드 100MHz
    pullup (sccb_sda);

    Top_Air_Doorlock dut (
        .clk      (clk),
        .reset    (reset),
        .btn_u    (1'b0),
        .sw       (4'b0100),   // sw[2] = 1 빨강 디버그
        .clk_25   (clk_25),
        .cam_clk  (1'b0),
        .cam_href (1'b0),
        .cam_vsync(1'b0),
        .cam_data (8'd0),
        .sccb_scl (sccb_scl),
        .sccb_sda (sccb_sda),
        .h_sync   (h_sync),
        .v_sync   (v_sync),
        .rgb      (rgb),
        .uart_txd (uart_txd)
    );

    // ------------------------------------------------------------------
    // Waveform 확인용 신호 (단계별)
    // ------------------------------------------------------------------
    wire        clk_100      = dut.clk_100;

    wire [ 9:0] t0_x         = dut.u_top_ov7670.u_vga_decoder.x_pixel;
    wire [ 9:0] t0_y         = dut.u_top_ov7670.u_vga_decoder.y_pixel;
    wire        t0_de        = dut.u_top_ov7670.u_vga_decoder.de;
    wire        t0_h_sync    = dut.u_top_ov7670.u_vga_decoder.h_sync;

    wire [ 9:0] t1_x         = dut.x_pixel;
    wire [15:0] t1_cam_rgb   = dut.cam_rgb;
    wire        t1_h_sync    = dut.ov_h_sync;

    wire [ 9:0] t2_x         = dut.ovl_x;
    wire        t2_is_red    = dut.is_red;

    wire [11:0] t3_ovl_rgb   = dut.ovl_rgb;

    wire [11:0] t4_rgb       = rgb;
    wire        t4_h_sync    = h_sync;

    // 정렬 전 / 정렬 후 비교
    wire        before_h_sync = dut.ov_h_sync;   // t+1
    wire [11:0] before_rgb    = dut.ovl_rgb;     // t+3
    wire        after_h_sync  = h_sync;          // t+4
    wire [11:0] after_rgb     = rgb;             // t+4

    // 확인 줄 표시 (Waveform에서 찾기 쉽게)
    wire        test_line     = (t0_y == TEST_Y);

    // ------------------------------------------------------------------
    // 프레임버퍼 초기화 : 검정 + 빨강 픽셀
    // ------------------------------------------------------------------
    initial begin
        for (int i = 0; i < 320 * 240; i++)
            dut.u_top_ov7670.u_framebuffer.mem[i] = 16'h0000;
        for (int x = RED_X; x < RED_X + RED_W; x++)
            dut.u_top_ov7670.u_framebuffer.mem[TEST_Y * 320 + x] = 16'hF800;
    end

    // ------------------------------------------------------------------
    // 시점 측정 (clk_100 클럭 수 + 시뮬레이션 시간)
    // ------------------------------------------------------------------
    longint cyc = 0;
    longint c_grid_in = -1, c_grid_t3 = -1, c_grid_out = -1;
    longint c_red_in  = -1, c_red_out  = -1, c_red_end = -1;
    longint c_hs_in   = -1, c_hs_t1    = -1, c_hs_out  = -1;
    realtime tm_grid_in, tm_grid_out, tm_red_in, tm_red_out, tm_hs_in, tm_hs_out;
    logic   hs0_q = 1'b1, hs1_q = 1'b1, hs4_q = 1'b1;

    always @(posedge clk_100) begin
        cyc <= cyc + 1;

        // 입력 시점 (decoder, t)
        if (test_line) begin
            if (c_grid_in < 0 && t0_x == GRID_X) begin c_grid_in <= cyc; tm_grid_in <= $realtime; end
            if (c_red_in  < 0 && t0_x == RED_X)  begin c_red_in  <= cyc; tm_red_in  <= $realtime; end
            if (c_hs_in   < 0 && hs0_q && !t0_h_sync) begin c_hs_in <= cyc; tm_hs_in <= $realtime; end
        end

        // 출력 시점
        if (c_grid_in >= 0 && c_grid_t3  < 0 && t3_ovl_rgb == 12'h0F0)  c_grid_t3 <= cyc;
        if (c_grid_in >= 0 && c_grid_out < 0 && t4_rgb == 12'h0F0) begin c_grid_out <= cyc; tm_grid_out <= $realtime; end
        if (c_red_in  >= 0 && c_red_out  < 0 && t4_rgb == 12'hFF0) begin c_red_out  <= cyc; tm_red_out  <= $realtime; end
        if (c_red_out >= 0 && c_red_end  < 0 && t4_rgb != 12'hFF0)       c_red_end  <= cyc;
        if (c_hs_in   >= 0 && c_hs_t1    < 0 && hs1_q && !t1_h_sync)     c_hs_t1    <= cyc;
        if (c_hs_in   >= 0 && c_hs_out   < 0 && hs4_q && !t4_h_sync) begin c_hs_out <= cyc; tm_hs_out <= $realtime; end

        hs0_q <= t0_h_sync;
        hs1_q <= t1_h_sync;
        hs4_q <= t4_h_sync;
    end

    // ------------------------------------------------------------------
    // 전체 구간 sync 검사 : 최종 h/v_sync == decoder sync를 4클럭 늦춘 값
    // ------------------------------------------------------------------
    logic [1:0] sync_d [EXP_DELAY];
    int         sync_err = 0;
    int         sync_chk = 0;

    always @(posedge clk_100) begin
        sync_d[0] <= {t0_h_sync, dut.u_top_ov7670.u_vga_decoder.v_sync};
        for (int i = 1; i < EXP_DELAY; i++) sync_d[i] <= sync_d[i-1];
        if (cyc > 100) begin
            sync_chk <= sync_chk + 1;
            if ({h_sync, v_sync} !== sync_d[EXP_DELAY-1]) sync_err <= sync_err + 1;
        end
    end

    // ------------------------------------------------------------------
    // 결과 출력
    // ------------------------------------------------------------------
    initial begin
        #100 reset = 1'b0;

        wait (c_grid_out >= 0 && c_red_end >= 0 && c_hs_out >= 0);
        repeat (20) @(posedge clk_100);

        $display("============================================================");
        $display(" tb_overlay_align  (line y = %0d, expected delay = %0d clk)", TEST_Y, EXP_DELAY);
        $display("------------------------------------------------------------");
        $display(" [1] grid   x=%0d  : %0.1f ns -> %0.1f ns   delay %0d clk",
                 GRID_X, tm_grid_in, tm_grid_out, c_grid_out - c_grid_in);
        $display(" [2] red    x=%0d : %0.1f ns -> %0.1f ns   delay %0d clk, width %0d clk (%0d pixel)",
                 RED_X, tm_red_in, tm_red_out, c_red_out - c_red_in,
                 c_red_end - c_red_out, (c_red_end - c_red_out) / 4);
        $display(" [3] h_sync fall : %0.1f ns -> %0.1f ns   delay %0d clk",
                 tm_hs_in, tm_hs_out, c_hs_out - c_hs_in);
        $display("     (before align: ov_h_sync delay %0d clk, ovl_rgb delay %0d clk)",
                 c_hs_t1 - c_hs_in, c_grid_t3 - c_grid_in);
        $display(" [4] sync check : %0d clk checked, %0d mismatch", sync_chk, sync_err);
        $display("------------------------------------------------------------");
        if ((c_grid_out - c_grid_in) == EXP_DELAY &&
            (c_red_out  - c_red_in)  == EXP_DELAY &&
            (c_hs_out   - c_hs_in)   == EXP_DELAY &&
            (c_red_end  - c_red_out) == RED_W * 4 &&
            sync_err == 0)
            $display(" RESULT : PASS  (rgb and sync both delayed %0d clk from decoder)", EXP_DELAY);
        else
            $display(" RESULT : FAIL");
        $display("============================================================");
        $finish;
    end

    // 안전장치 : 2ms 안에 끝나지 않으면 종료
    initial begin
        #2_000_000;
        $display(" RESULT : TIMEOUT");
        $finish;
    end

endmodule