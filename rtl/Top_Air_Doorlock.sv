`timescale 1ns / 1ps

// ============================================================================
// AIR LOCK 최종 TOP
//  - top_ov7670 (영상 경로: 클럭, 캡처, 프레임버퍼, VGA) 를 그대로 사용
//  - 연결 모듈: SCCB, 좌표 추출, 좌표 판단, 도어락, VGA 오버레이, UART
// ============================================================================
module Top_Air_Doorlock (
    input  logic        clk,        // 보드 100MHz
    input  logic        reset,      // BTNC, High 리셋
    input  logic        btn_u,      // BTNU, 디버그 누름
    input  logic [ 3:0] sw,         // sw[0] 머무르기, sw[1] 관리자, sw[2] 빨강 표시, sw[3] P 전송
    // Camera
    output logic        clk_25,     // 카메라 XCLK
    input  logic        cam_clk,    // 카메라 PCLK
    input  logic        cam_href,
    input  logic        cam_vsync,
    input  logic [ 7:0] cam_data,
    output logic        sccb_scl,   // SIOC
    inout  wire         sccb_sda,   // SIOD (XDC에서 PULLUP)
    // VGA
    output logic        h_sync,
    output logic        v_sync,
    output logic [11:0] rgb,
    // UART (USB-UART, A18)
    output logic        uart_txd
);

    // ------------------------------------------------------------------
    // 내부 신호
    // ------------------------------------------------------------------
    // top_ov7670 → 다른 모듈
    logic        clk_100;
    logic [ 9:0] x_pixel;     // cam_rgb와 같은 클럭에 정렬됨
    logic [ 9:0] y_pixel;
    logic        de;
    logic [15:0] cam_rgb;     // RGB565

    // 공통 신호
    logic        frame_cond, frame_cond_d, frame_tick;
    logic        sec_tick;
    logic        btn_press;

    // SCCB
    logic        init_done;
    logic        ack_error;
    logic [ 6:0] init_index;

    // 좌표 추출
    logic [ 8:0] cx;
    logic [ 7:0] cy;
    logic        cvalid;
    logic        c_update;
    logic        is_red;

    // 좌표 판단
    logic [ 3:0] hover_key;
    logic        hover_valid;
    logic [ 5:0] dwell_cnt;
    logic        key_press;
    logic [ 3:0] key_code;
    logic        press_src;

    // 도어락
    logic [ 2:0] lock_state;
    logic [ 2:0] digit_cnt;
    logic [ 1:0] fail_cnt;
    logic [ 4:0] remain_sec;
    logic        state_chg;

    // VGA 출력 정렬
    logic        ov_h_sync, ov_v_sync;   // top_ov7670 출력 (decoder + pipe 1클럭)
    logic [11:0] ov_rgb_unused;          // top_ov7670 원본 rgb (오버레이로 대체)
    logic [11:0] ovl_rgb;                // vga_overlay 출력

    // 오버레이 입력 정렬 (coord_extract 내부 1클럭 지연 → is_red와 맞춤)
    logic [ 9:0] ovl_x, ovl_y;
    logic        ovl_de;
    logic [15:0] ovl_cam_rgb;

    // ------------------------------------------------------------------
    // 영상 경로 (정명훈 top_ov7670)
    // ------------------------------------------------------------------
    top_ov7670 u_top_ov7670 (
        .clk      (clk),
        .reset    (reset),
        .clk_25   (clk_25),
        .cam_clk  (cam_clk),
        .cam_href (cam_href),
        .cam_vsync(cam_vsync),
        .cam_data (cam_data),
        .h_sync   (ov_h_sync),
        .v_sync   (ov_v_sync),
        .rgb      (ov_rgb_unused),
        .o_clk_100(clk_100),
        .o_x_pixel(x_pixel),
        .o_y_pixel(y_pixel),
        .o_de     (de),
        .o_cam_rgb(cam_rgb)
    );

    // ------------------------------------------------------------------
    // SCCB (김민선, 카메라 레지스터 77개 설정)
    // ------------------------------------------------------------------
    ov7670_sccb #(
        .CLK_FREQ_HZ    (100_000_000),
        .SCCB_FREQ_HZ   (100_000),
        .PWR_WAIT_CYCLES(1_000_000),
        .RST_WAIT_CYCLES(500_000)
    ) u_sccb (
        .clk       (clk_100),
        .reset     (reset),
        .scl       (sccb_scl),
        .sda       (sccb_sda),
        .init_done (init_done),
        .ack_error (ack_error),
        .init_index(init_index)
    );

    // ------------------------------------------------------------------
    // TOP 공통 신호
    // ------------------------------------------------------------------
    // frame_tick: (y==480, x==0) 구간은 픽셀 클럭(25MHz) 동안 4클럭 유지되므로
    //             상승 에지만 잡아 1클럭 펄스로 만든다 (60Hz)
    assign frame_cond = (y_pixel == 10'd480) && (x_pixel == 10'd0);
    always_ff @(posedge clk_100 or posedge reset) begin
        if (reset) frame_cond_d <= 1'b0;
        else       frame_cond_d <= frame_cond;
    end
    assign frame_tick = frame_cond & ~frame_cond_d;

    // sec_tick: 100MHz 100,000,000클럭마다 1클럭 펄스 (도어락 타이머)
    tick_gen #(
        .PERIOD_CYCLES(100_000_000)
    ) u_sec_tick (
        .clk  (clk_100),
        .reset(reset),
        .tick (sec_tick)
    );

    // btn_press: BTNU 2단 동기화 + 디바운스(약 10ms) + 눌린 순간 1클럭
    btn_debounce #(
        .DEBOUNCE_CYCLES(1_000_000)
    ) u_btn_u (
        .clk  (clk_100),
        .reset(reset),
        .btn  (btn_u),
        .press(btn_press)
    );

    // ------------------------------------------------------------------
    // 좌표 추출 (김해랑)
    // ------------------------------------------------------------------
    coord_extract u_coord_extract (
        .clk       (clk_100),
        .reset     (reset),
        .x_pixel   (x_pixel),
        .y_pixel   (y_pixel),
        .de        (de),
        .cam_rgb   (cam_rgb),
        .frame_tick(frame_tick),
        .cx        (cx),
        .cy        (cy),
        .cvalid    (cvalid),
        .c_update  (c_update),
        .is_red    (is_red)
    );

    // ------------------------------------------------------------------
    // 좌표 판단 (이도성)
    // ------------------------------------------------------------------
    coord_judge #(.grid_x0(10), .grid_y0(4), .cell_w(100), .cell_h(58)) u_coord_judge (
        .clk        (clk_100),
        .rst        (reset),
        .cx         (cx),
        .cy         (cy),
        .cvalid     (cvalid),
        .c_update   (c_update),
        .btn_press  (btn_press),
        .sw         (sw[0]),
        .hover_key  (hover_key),
        .hover_valid(hover_valid),
        .dwell_cnt  (dwell_cnt),
        .key_press  (key_press),
        .key_code   (key_code),
        .press_src  (press_src)
    );

    // ------------------------------------------------------------------
    // VGA 오버레이 (김도현)
    // ------------------------------------------------------------------
    // coord_extract가 입력을 1클럭 늦춘 뒤 is_red를 내므로
    // 오버레이에 들어가는 좌표·de·픽셀도 1클럭 늦춰 is_red와 같은 픽셀로 맞춤
    pixel_delay u_ovl_align (
        .clk      (clk_100),
        .reset    (reset),
        .i_x_pixel(x_pixel),
        .i_y_pixel(y_pixel),
        .i_de     (de),
        .i_cam_rgb(cam_rgb),
        .o_x_pixel(ovl_x),
        .o_y_pixel(ovl_y),
        .o_de     (ovl_de),
        .o_cam_rgb(ovl_cam_rgb)
    );

    vga_overlay #(.GRID_X0(10), .GRID_Y0(4), .CELL_W(100), .CELL_H(58)) u_vga_overlay (
        .clk      (clk_100),
        .rst      (reset),
        .x_pixel  (ovl_x),
        .y_pixel  (ovl_y),
        .de       (ovl_de),
        .cam_rgb  (ovl_cam_rgb),
        .cx       (cx),
        .cy       (cy),
        .cvalid   (cvalid),
        .is_red   (is_red),
        .red_debug(sw[2]),
        .rgb      (ovl_rgb)
    );

    // ------------------------------------------------------------------
    // VGA 최종 출력 정렬 (decoder 기준 t)
    //   ov_h/v_sync : decoder(t) + top_ov7670 pipe → t+1 → 3단 지연 → t+4
    //   ovl_rgb     : top_ov7670 정렬(t+1) + u_ovl_align(t+2)
    //                 + 오버레이 레지스터 → t+3 → 1단 지연 → t+4
    // ------------------------------------------------------------------
    vga_out_pipe #(
        .SYNC_DELAY(3),
        .RGB_DELAY (1)
    ) u_vga_out_pipe (
        .clk     (clk_100),
        .reset   (reset),
        .i_h_sync(ov_h_sync),
        .i_v_sync(ov_v_sync),
        .i_rgb   (ovl_rgb),
        .o_h_sync(h_sync),
        .o_v_sync(v_sync),
        .o_rgb   (rgb)
    );

    // ------------------------------------------------------------------
    // 도어락 (김서연, CU / DP / Timer)
    // ------------------------------------------------------------------
    door_lock u_door_lock (
        .clk       (clk_100),
        .rst       (reset),
        .sec_tick  (sec_tick),
        .sw        (sw[2:0]),     // sw[1] 관리자 모드
        .key_press (key_press),
        .key_code  (key_code),
        .lock_state(lock_state),
        .digit_cnt (digit_cnt),
        .fail_cnt  (fail_cnt),
        .remain_sec(remain_sec),
        .state_chg (state_chg)
    );

    // ------------------------------------------------------------------
    // UART 패킷 생성기 + 송신기 (김도현, uart_gui.sv)
    // ------------------------------------------------------------------
    uart_gui u_uart_gui (
        .clk        (clk_100),
        .rst        (reset),
        .frame_tick (frame_tick),
        .sw         (sw),
        .cx         (cx),
        .cy         (cy),
        .cvalid     (cvalid),
        .hover_key  (hover_key),
        .key_code   (key_code),
        .hover_valid(hover_valid),
        .key_press  (key_press),
        .press_src  (press_src),
        .dwell_cnt  (dwell_cnt),
        .lock_state (lock_state),
        .digit_cnt  (digit_cnt),
        .fail_cnt   (fail_cnt),
        .remain_sec (remain_sec),
        .state_chg  (state_chg),
        .tx         (uart_txd)
    );

endmodule


// ============================================================================
// 버튼 디바운스: 2단 동기화 → 일정 시간 안정되면 값 확정 → 0→1 순간 1클럭 펄스
// ============================================================================
module btn_debounce #(
    parameter int DEBOUNCE_CYCLES = 1_000_000   // 100MHz 기준 10ms
) (
    input  logic clk,
    input  logic reset,
    input  logic btn,
    output logic press
);
    logic                               sync1, sync2;
    logic                               stable, stable_d;
    logic [$clog2(DEBOUNCE_CYCLES)-1:0] cnt;

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            sync1    <= 1'b0;
            sync2    <= 1'b0;
            stable   <= 1'b0;
            stable_d <= 1'b0;
            cnt      <= '0;
        end else begin
            sync1    <= btn;
            sync2    <= sync1;
            stable_d <= stable;
            if (sync2 == stable) begin
                cnt <= '0;
            end else if (cnt == $bits(cnt)'(DEBOUNCE_CYCLES - 1)) begin
                stable <= sync2;
                cnt    <= '0;
            end else begin
                cnt <= cnt + 1'b1;
            end
        end
    end

    assign press = stable & ~stable_d;
endmodule


// ============================================================================
// VGA 출력 정렬 파이프라인
//  - sync와 rgb를 각각 정해진 클럭만큼 늦춰 같은 시점에 내보냄
//  - 앞단 지연이 바뀌면 SYNC_DELAY / RGB_DELAY만 조정
//  - 리셋값: sync = 1 (비활성, active low), rgb = 0 (검정)
// ============================================================================
module vga_out_pipe #(
    parameter int SYNC_DELAY = 2,
    parameter int RGB_DELAY  = 1
) (
    input  logic        clk,
    input  logic        reset,
    input  logic        i_h_sync,
    input  logic        i_v_sync,
    input  logic [11:0] i_rgb,
    output logic        o_h_sync,
    output logic        o_v_sync,
    output logic [11:0] o_rgb
);
    logic [ 1:0] sync_r[SYNC_DELAY];   // {h_sync, v_sync}
    logic [11:0] rgb_r [RGB_DELAY];

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            for (int i = 0; i < SYNC_DELAY; i++) sync_r[i] <= 2'b11;
            for (int i = 0; i < RGB_DELAY;  i++) rgb_r[i]  <= '0;
        end else begin
            sync_r[0] <= {i_h_sync, i_v_sync};
            for (int i = 1; i < SYNC_DELAY; i++) sync_r[i] <= sync_r[i-1];
            rgb_r[0] <= i_rgb;
            for (int i = 1; i < RGB_DELAY; i++) rgb_r[i] <= rgb_r[i-1];
        end
    end

    assign {o_h_sync, o_v_sync} = sync_r[SYNC_DELAY-1];
    assign o_rgb                = rgb_r[RGB_DELAY-1];
endmodule


// ============================================================================
// 주기 펄스 생성: PERIOD_CYCLES 클럭마다 1클럭 펄스
// ============================================================================
module tick_gen #(
    parameter int PERIOD_CYCLES = 100_000_000
) (
    input  logic clk,
    input  logic reset,
    output logic tick
);
    logic [$clog2(PERIOD_CYCLES)-1:0] cnt;

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            cnt  <= '0;
            tick <= 1'b0;
        end else if (cnt == $bits(cnt)'(PERIOD_CYCLES - 1)) begin
            cnt  <= '0;
            tick <= 1'b1;
        end else begin
            cnt  <= cnt + 1'b1;
            tick <= 1'b0;
        end
    end
endmodule


// ============================================================================
// 픽셀 스트림 1클럭 지연: 좌표·de·픽셀을 함께 늦춰 짝을 유지
// ============================================================================
module pixel_delay (
    input  logic        clk,
    input  logic        reset,
    input  logic [ 9:0] i_x_pixel,
    input  logic [ 9:0] i_y_pixel,
    input  logic        i_de,
    input  logic [15:0] i_cam_rgb,
    output logic [ 9:0] o_x_pixel,
    output logic [ 9:0] o_y_pixel,
    output logic        o_de,
    output logic [15:0] o_cam_rgb
);
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            o_x_pixel <= '0;
            o_y_pixel <= '0;
            o_de      <= 1'b0;
            o_cam_rgb <= '0;
        end else begin
            o_x_pixel <= i_x_pixel;
            o_y_pixel <= i_y_pixel;
            o_de      <= i_de;
            o_cam_rgb <= i_cam_rgb;
        end
    end
endmodule
