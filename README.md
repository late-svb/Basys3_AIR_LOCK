# AIR LOCK — 비접촉 종이 키패드 도어락 (Basys3 + OV7670)

빨간 스티커를 붙인 막대로 종이 키패드의 숫자를 가리키면, 카메라(OV7670)가 스티커 위치를 찾아 키 입력으로 바꾸고 4자리 비밀번호 도어락을 여닫는 7인 팀 미니 프로젝트입니다. 영상 입력, 빨간색 검출, 중심 좌표 계산, 키 판단, 도어락 FSM, VGA 화면 표시, UART 기록 전송까지 모든 기능을 CPU 없이 SystemVerilog RTL로 구현했습니다. 통합 결과 100 MHz 타이밍을 만족했고(WNS +0.497 ns, 실패 경로 0), TOP UVM 검증에서 스코어보드 비교 209건 FAIL 0, 기능 커버리지 7개 항목 100%를 확인했습니다.

- **담당 (이도성):** 좌표 판단(`coord_judge.sv`) — 스티커 중심 좌표를 키패드 칸 번호로 바꾸고, 머무르기(약 0.7초)와 버튼 입력으로 키 누름을 판단하는 FSM 설계
- **팀원:** 정명훈(팀장, 모듈 통합·발표), 김민선(SCCB 카메라 설정), 김해랑(좌표 추출), 김서연(도어락 FSM·PC GUI), 김도현(UART·VGA 오버레이), 김태수(발표 자료·시연 촬영)

> 📑 발표 자료: [AIR_LOCK.pdf](docs/presentation/AIR_LOCK.pdf) · 시연 영상: [demo.mp4](docs/presentation/demo.mp4)

[![시연 장면](docs/images/demo_scenes.jpg)](docs/presentation/demo.mp4)

[![시연 환경](docs/images/setup.png)](docs/images/setup.png)

## System Overview

[![통합 블록도](docs/images/block_diagram.png)](docs/images/block_diagram.png)

### System Flow

1. **OV7670 + SCCB 설정** → FPGA가 SCCB(100 kHz)로 카메라 레지스터 77개를 설정하고, 카메라는 QVGA(320×240) RGB565 영상을 PCLK에 맞춰 출력
2. **캡처 컨트롤러 + 프레임버퍼** → 픽셀을 듀얼포트 BRAM에 저장 (쓰기 PCLK, 읽기 100 MHz → 두 클럭 영역 사이 전달 담당)
3. **프레임버퍼 리더 + VGA 디코더** → 640×480 VGA 타이밍으로 읽어 화면 왼쪽 위 320×240 영역에 카메라 영상 표시 (RGB565 → RGB444)
4. **좌표 추출** → 빨간 픽셀(R이 G·B의 1.5배 초과)의 좌표 합을 개수로 나눠 프레임마다 중심 좌표(`cx`, `cy`) 계산, 20픽셀 이상일 때만 유효
5. **좌표 판단 (담당)** → 중심 좌표를 키패드 칸으로 바꾸고, 같은 칸에 42프레임(약 0.7초) 머물면 키 입력 1회 확정
6. **도어락 FSM** → 4자리 입력 후 `#`으로 비밀번호 확인, 3회 연속 실패 시 30초 입력 잠김
7. **VGA 오버레이 / UART** → 화면에 격자·커서·상태 표시, 입력 기록을 115200 bps로 PC GUI(Python)에 전송

## 동작 방식

[![VGA 화면](docs/images/screen.png)](docs/images/screen.png)

| 구분 | 동작 |
| --- | --- |
| 카메라 입력 | 같은 칸에 약 0.7초 유지하면 입력, 칸을 벗어나야 다음 입력 |
| 버튼 입력 (BTNU) | 커서가 있는 칸을 바로 입력 (디버그용) |
| 비밀번호 | 4자리 입력, `#` 확인, `*` 지우기, 기본값 1234 |
| 해제 / 오답 | 맞으면 5초 후 자동 잠금, 틀리면 2초 후 재입력 |
| 입력 잠김 | 3회 연속 실패 시 30초 동안 입력 무시 |

| 입력 | 기능 | 동작 |
| --- | --- | --- |
| SW0 | 머무르기 입력 | 같은 칸에 약 0.7초 머물면 키 입력 |
| SW1 | 관리자 모드 | 새 비밀번호 4자리 등록 |
| SW2 | 빨강 검출 표시 | 빨강으로 판정된 픽셀을 VGA에 표시 (디버그) |
| SW3 | 좌표 전송 | 스티커 좌표를 UART로 PC에 전송 (`$P`) |
| BTNU | 버튼 입력 | 커서가 있는 칸을 바로 입력 |
| BTNC | 리셋 | 전체 회로 초기화 |

## 클럭 구조

[![클럭 구분](docs/images/clock_domain.png)](docs/images/clock_domain.png)

클럭 영역은 카메라 PCLK와 100 MHz 두 개뿐이고, 두 영역 사이 전달은 듀얼포트 BRAM이 맡습니다. 나머지 속도(VGA 픽셀 4클럭마다, 프레임 60 Hz, SCCB, UART 비트)는 100 MHz 안에서 enable 펄스로 만들었습니다.

## 모듈 구성

| 모듈 | 파일 | 담당 | 역할 |
| --- | --- | --- | --- |
| TOP 통합 | `Top_Air_Doorlock.sv` | 정명훈 | 모듈 연결, 버튼 디바운스, frame_tick, 출력 파이프라인 정렬 |
| SCCB 설정 | `ov7670_init.sv`, `ov7670_reg_table.sv`, `ov7670_sccb.sv`, `sccb_master.sv` | 김민선 | 레지스터 77개 순서대로 전송 (장치 주소 0x42) |
| 영상 경로 | `top_ov7670.sv`, `ov7670_controller.sv`, `framebuffer*.sv`, `vga_decoder.sv`, `pipe.sv` | 팀 공통 | 캡처, BRAM 저장, VGA 출력 |
| 좌표 추출 | `coord_extract.sv` | 김해랑 | 빨강 판정, 중심 좌표 계산 (순차 나눗셈기) |
| **좌표 판단** | **`coord_judge.sv`** | **이도성** | **좌표 → 키 번호, 머무르기·버튼 누름 판단 FSM** |
| 도어락 | `door_lock.sv`, `door_lock_cu.sv`, `door_lock_dp.sv`, `door_lock_timer.sv` | 김서연 | 제어·데이터·타이머 분리, 비밀번호 확인, 입력 잠김 |
| UART · 화면 | `uart_gui.sv`, `vga_overlay.sv` | 김도현 | `$K`·`$S`·`$G`·`$P` 패킷 전송, 격자·커서 오버레이 |

## 담당 파트: 좌표 판단 (coord_judge)

좌표 추출 모듈이 프레임마다 보내 주는 스티커 중심 좌표(`cx`, `cy`, `cvalid`, `c_update`)를 받아, 지금 가리키는 칸(`hover_key`)과 키 입력 펄스(`key_press`, `key_code`)를 만드는 모듈입니다. "0.7초 동안 가리키면 눌린 것으로 본다"는 사람에게는 당연한 동작을, 프레임 수 기준과 재입력 방지 조건까지 상태로 나눠 회로로 옮기는 것이 핵심이었습니다.

[![좌표 판단](docs/images/coord_judge.png)](docs/images/coord_judge.png)

### 입출력

| 포트 | 방향 | 설명 |
| --- | --- | --- |
| `cx[8:0]`, `cy[7:0]`, `cvalid` | 입력 | 스티커 중심 좌표(QVGA), 유효 여부 |
| `c_update` | 입력 | 프레임마다 1클럭 좌표 갱신 펄스 (60 Hz) |
| `btn_press` | 입력 | BTNU 디바운스 후 눌린 순간 1클럭 |
| `sw` | 입력 | SW0, 머무르기 입력 켜기 |
| `hover_key[3:0]`, `hover_valid` | 출력 | 현재 가리키는 키 (오버레이 커서, UART `$G`) |
| `dwell_cnt[5:0]` | 출력 | 머무른 프레임 수 (GUI 진행 막대) |
| `key_press`, `key_code[3:0]` | 출력 | 키 입력 1클럭 펄스와 키 값 (`#` = 10, `*` = 11) |
| `press_src` | 출력 | 입력 방식 (0 = 머무르기, 1 = 버튼) |

### ① 좌표 → 칸 번호 변환

격자의 시작점(`grid_x0`, `grid_y0`)과 칸 크기(`cell_w`, `cell_h`)를 파라미터로 두고, 비교기로 열(0~2)과 행(0~3)을 구한 뒤 `칸 번호 = 행 × 3 + 열`로 키를 정합니다. 경계는 "시작 이상, 끝 미만"으로 통일해 두 칸에 동시에 걸리는 좌표가 없게 했고, 격자 밖이거나 스티커가 없으면 `key_none`(15)입니다. 나눗셈 없이 비교만으로 칸을 찾아 한 클럭 안에 끝납니다.

| 칸 번호 | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 키 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | # | 0 | * |

모듈 기본값(위 슬라이드 표, 칸 64×50)으로 단독 검증한 뒤, 통합할 때는 실제 종이 키패드가 카메라 화면을 꽉 채우도록 TOP에서 파라미터만 바꿔 넣었습니다. VGA 오버레이도 같은 값을 받아 화면 격자와 판단 격자가 일치합니다.

```systemverilog
coord_judge #(.grid_x0(10), .grid_y0(4), .cell_w(100), .cell_h(58)) u_coord_judge ( ... );
vga_overlay #(.GRID_X0(10), .GRID_Y0(4), .CELL_W(100), .CELL_H(58)) u_vga_overlay ( ... );
```

| 구분 | 열 0 / 1 / 2 (x) | 행 0 / 1 / 2 / 3 (y) |
| --- | --- | --- |
| 모듈 기본값 | 64~127 / 128~191 / 192~255 | 20~69 / 70~119 / 120~169 / 170~219 |
| 통합 (TOP) | 10~109 / 110~209 / 210~309 | 4~61 / 62~119 / 120~177 / 178~235 |

### ② 누름 판단 FSM

| 상태 | 동작 | 전이 조건 |
| --- | --- | --- |
| IDLE | `dwell_cnt` = 0, 대기 | 격자 안 → DWELL |
| DWELL | 프레임마다 이전 키와 비교, 같으면 +1 / 다르면 0 | 42번째 프레임 → 키 입력, WAIT_LEAVE / 격자 밖 → IDLE |
| WAIT_LEAVE | 입력 직후 재입력 방지 | 다른 키 또는 격자 밖 → IDLE |

- **프레임 기준 카운트:** 클럭이 아니라 `c_update`(60 Hz)마다 한 번 세기 때문에, 42프레임 ≈ 0.7초가 클럭 주파수와 관계없이 유지됩니다.
- **재입력 방지:** 입력이 확정되면 WAIT_LEAVE로 가서, 막대를 같은 칸에 계속 두어도 같은 키가 반복 입력되지 않습니다. 칸을 벗어나야 다음 입력이 가능합니다.
- **떨림 처리:** DWELL에서 키가 바뀌면 카운트만 0으로 돌리고 상태는 유지해, 경계에서 커서가 흔들려도 새 칸 기준으로 다시 셉니다.

```systemverilog
dwell: begin
    if (!hover_valid) state <= idle;
    else if (c_update) begin
        if (hover_key == next_key) begin
            dwell_cnt <= dwell_cnt + 1;
            if (!sw) dwell_cnt <= 0;                         // SW0 꺼짐 → 머무르기 입력 안 함
            else if (dwell_cnt == dwell_frames - 1) begin    // 42번째 프레임
                state <= wait_leave;
                key_press <= 1'b1; key_code <= hover_key; press_src <= 1'b0;
            end
        end else dwell_cnt <= 0;                             // 다른 칸 → 다시 셈
    end
end
```

### ③ 버튼 입력

`btn_press`가 들어오고 커서가 격자 안에 있으면 FSM 상태와 관계없이 그 칸을 즉시 입력합니다(`press_src = 1`). 카메라 인식이 불안정할 때도 도어락 동작을 시험할 수 있는 디버그 경로이고, 입력 후에는 WAIT_LEAVE로 보내 머무르기 입력과 겹치지 않게 했습니다.

### ④ 출력 연결

`hover_key`는 VGA 오버레이의 커서 위치와 UART `$G` 패킷에, `dwell_cnt`는 PC GUI의 진행 막대(DWELL TIME %)에, `key_press`·`key_code`는 도어락 FSM과 UART `$K` 패킷(입력 방식 포함)에 연결됩니다.

### ⑤ 검증

발표 시 12개 키, 버튼, 연속 입력, 경계값을 포함한 20개 항목을 시뮬레이션으로 확인했습니다(PASS). 포트폴리오 정리 과정에서 같은 항목을 [`tb/tb_coord_judge.sv`](tb/tb_coord_judge.sv)로 다시 작성해 Icarus Verilog로 재확인했습니다.

```
12개 키 각각 1회 입력·키 값 일치, 경계값 8개, 150프레임 유지 시 1회만 입력,
버튼 즉시 입력(press_src=1), SW0 꺼짐 시 입력 없음
→ key_press count = 14, FAIL = 0
```

## 팀 기능별 구현

### ① SCCB 카메라 설정 (김민선)

동작이 확인된 STM32 설정값 77개를 FPGA 레지스터 테이블로 옮기고, 100 kHz SCCB FSM으로 전송했습니다. 로직 애널라이저로 STM32와 FPGA의 SCL·SDA 파형이 같은 것을 확인했습니다.

[![SCCB](docs/images/sccb.png)](docs/images/sccb.png)

### ② 좌표 추출 (김해랑)

단순 임계·차이 기반을 거쳐, 밝기 변화에 강한 비율 기반(R > 1.5 × G, R > 1.5 × B) 빨강 판정을 선택했습니다. 20×10 빨간 사각형 입력 시 `cx = 109`, `cy = 54`로 시뮬레이션에서 확인했습니다.

[![좌표 추출](docs/images/coord_extract.png)](docs/images/coord_extract.png)

### ③ 도어락 FSM (김서연)

제어(CU)·데이터(DP)·타이머 3개 모듈로 나눴고, ADMIN / INPUT / OPEN / WRONG / LOCKOUT 5개 상태로 동작합니다.

[![도어락 FSM](docs/images/door_lock_fsm.png)](docs/images/door_lock_fsm.png)

[![도어락 시뮬레이션](docs/images/door_lock_sim.png)](docs/images/door_lock_sim.png)

### ④ UART와 PC GUI (김도현, 김서연)

| 패킷 | 내용 | 보내는 때 |
| --- | --- | --- |
| `$K` | 입력된 키, 입력 방식 (머무르기·버튼) | 키 입력 시 |
| `$S` | 도어락 상태, 실패 횟수 | 상태가 바뀔 때 |
| `$G` | 상태, 자릿수, 남은 시간, 커서, 좌표 | 주기적으로 |
| `$P` | 스티커 좌표, 유효 여부 | SW3를 켰을 때 |

[![UART GUI](docs/images/uart_gui.png)](docs/images/uart_gui.png)

## 트러블슈팅

### ① 나눗셈기 타이밍 위반 — 좌표 추출 (김해랑)

[![나눗셈기 타이밍](docs/images/trouble_divider.png)](docs/images/trouble_divider.png)

- **현상:** 중심 좌표 계산용 나눗셈기 단독 구현에서 WNS −54.96 ns
- **원인:** 뺄셈 27단을 한 클럭에 처리해 약 65 ns가 필요한데, 클럭 주기는 10 ns
- **해결:** 클럭마다 뺄셈 1단씩 처리하는 순차 구조로 바꿔 27클럭 뒤 결과 확정 (좌표는 프레임마다 한 번만 필요해 지연 문제 없음)

| | Before | After |
| --- | --- | --- |
| 구조 | 뺄셈 27단 조합 회로 | 클럭당 뺄셈 1단, 27클럭 |
| WNS (나눗셈기 단독) | −54.96 ns | +3.749 ns |

### ② 짧은 start 펄스 누락 — SCCB (김민선)

[![SCCB start](docs/images/trouble_sccb_start.png)](docs/images/trouble_sccb_start.png)

- **현상:** 레지스터 전송이 시작되지 않고 `busy = 0`, IDLE 유지
- **원인:** SCCB master는 tick마다 상태를 바꾸는데, start가 tick 직후 1클럭만 들어와 놓침
- **해결:** `busy`가 올라올 때까지 start를 유지하는 핸드셰이크로 변경

### ③ 출력 파이프라인 정렬 — VGA (정명훈)

[![VGA 파이프라인](docs/images/trouble_vga_pipeline.png)](docs/images/trouble_vga_pipeline.png)

- **현상:** 화면 픽셀 중간에서 값이 섞여 보임
- **원인:** 오버레이를 거친 rgb가 sync보다 2클럭 늦게 출력됨
- **해결:** sync와 rgb 지연을 모두 4클럭으로 맞추는 출력 파이프라인(`vga_out_pipe`) 추가

| | Before | After |
| --- | --- | --- |
| h_sync / rgb 지연 | t+1 / t+3 (2클럭 어긋남) | t+4 / t+4 |

[![정렬 확인 시뮬레이션](docs/images/sim_overlay_align_1.png)](docs/images/sim_overlay_align_1.png)

```
[1] grid   x=10  : 320765.0 ns -> 320805.0 ns   delay 4 clk
[2] red    x=100 : 324365.0 ns -> 324405.0 ns   delay 4 clk, width 16 clk (4 pixel)
[3] h_sync fall  : 346605.0 ns -> 346645.0 ns   delay 4 clk
```

## 결과

### 통합 구현

| 항목 | 결과 |
| --- | --- |
| 타이밍 (100 MHz) | WNS +0.497 ns, 실패 경로 0 |
| 전력 | 총 0.241 W |
| 자원 사용률 | BRAM 90 %, LUT 4 %, FF 2 % |

[![구현 결과](docs/images/implementation_summary.png)](docs/images/implementation_summary.png)

### TOP 통합 검증 (UVM)

키 12개 × 입력 방식 2종, 도어락 상태 전이 8종, 실패 횟수 0~3회를 한 시나리오로 입력해 스코어보드 비교 209건 FAIL 0, 기능 커버리지 7개 항목 100 %, UVM_ERROR·FATAL 0을 확인했습니다. (UVM 환경 소스는 받은 자료에 포함되어 있지 않아 결과만 싣습니다.)

[![UVM 검증](docs/images/uvm_verification.png)](docs/images/uvm_verification.png)

## 하드웨어

### BOM

| 부품 | 모델/사양 | 수량 | 용도/인터페이스 |
| --- | --- | --- | --- |
| FPGA 보드 | Digilent Basys3 (Artix-7 XC7A35T) | 1 | 전체 로직 |
| 카메라 | OV7670 (QVGA 320×240, RGB565) | 1 | 영상 입력 / Pmod JB·JC, SCCB |
| 모니터 | VGA 640×480 | 1 | 영상·격자·상태 표시 |
| PC | Python GUI | 1 | 입력 기록 표시 / USB-UART 115200 bps |
| 입력 도구 | 빨간 스티커를 붙인 막대 + 종이 키패드(3×4) | 1 | 비접촉 키 입력 |

### Pin Map

| 기능 | 핀 | 설정 |
| --- | --- | --- |
| clk / reset | W5 / U18 (BTNC) | 100 MHz / LVCMOS33 |
| btn_u | T18 (BTNU) | 버튼 입력 |
| sw[3:0] | W17, W16, V16, V17 | SW3~SW0 |
| sccb_scl / sccb_sda | A14 (JB1) / A15 (JB7) | SCCB |
| cam_vsync / cam_href | A16 (JB2) / A17 (JB8) | 카메라 동기 신호 |
| clk_25 (XCLK) / cam_clk (PCLK) | C15 (JB9) / C16 (JB10) | 카메라 클럭 |
| cam_data[7:0] | Pmod JC (K17, L17, M18, M19, N17, P17, P18, R18) | 픽셀 데이터 |
| rgb[11:0], h_sync, v_sync | VGA 포트 (P19, R19) | 640×480 |
| uart_txd | A18 | USB-UART 115200 bps |

## 디렉터리 구조

```
Basys3_AIR_LOCK/
├── rtl/
│   ├── Top_Air_Doorlock.sv       # TOP 통합 (btn_debounce, tick_gen, pixel_delay, vga_out_pipe 포함)
│   ├── coord_judge.sv            # 좌표 판단 (담당)
│   ├── coord_extract.sv          # 좌표 추출
│   ├── top_ov7670.sv  ov7670_controller.sv  framebuffer.sv  framebuffer_reader.sv
│   ├── vga_decoder.sv  pipe.sv  vga_overlay.sv
│   ├── ov7670_init.sv  ov7670_reg_table.sv  ov7670_sccb.sv  sccb_master.sv
│   ├── door_lock.sv  door_lock_cu.sv  door_lock_dp.sv  door_lock_timer.sv
│   └── uart_gui.sv
├── tb/
│   ├── tb_coord_judge.sv         # 좌표 판단 단독 검사 (포트폴리오 정리 시 재작성)
│   └── tb_top_air_doorlock.sv    # VGA 오버레이 출력 정렬 확인
├── constrs/
│   └── Basys-3-Master.xdc
└── docs/
    ├── images/
    └── presentation/             # 발표 PDF, 시연 영상
```

## 결론 및 고찰

- 영상 입력부터 색 검출, 좌표 판단, 도어락, VGA 출력, UART 기록까지 CPU 없이 RTL만으로 동작하는 것을 보드에서 확인했습니다.
- 트러블슈팅 3건이 모두 신호 타이밍 문제였습니다. 기능이 맞는지뿐 아니라, 신호가 몇 번째 클럭에 도착하는지를 설계 단계부터 맞춰야 한다는 것을 팀 전체가 확인했습니다.
- 좌표 판단을 맡으며, "0.7초 유지하면 입력"이라는 단순한 동작도 하드웨어로 만들려면 프레임 수를 세는 기준과 입력 후 다시 입력되지 않게 막는 조건까지 상태로 나눠 정의해야 한다는 것을 배웠습니다. 사람에게 당연한 동작을 회로로 옮기는 것이 생각보다 세밀한 작업이었습니다.
- 개선 계획
  - BRAM 사용률이 90 %라, 해상도를 높이거나 기능을 늘리려면 프레임버퍼 구조 개선이 필요

## 빌드 및 실행

1. Vivado에서 Basys3(`xc7a35tcpg236-1`) 프로젝트를 만들고 `rtl/`, `constrs/` 파일을 추가합니다.
2. Clocking Wizard IP를 `clk_wiz_0` 이름으로 만들고 출력 2개(`clk_out_100` 100 MHz, `clk_out_25` 25 MHz)를 설정합니다.
3. Top 모듈을 `Top_Air_Doorlock`으로 지정하고 Bitstream을 생성해 보드에 프로그래밍합니다.
4. OV7670을 Pmod JB·JC에, 모니터를 VGA 포트에 연결하고, PC GUI는 보드 COM 포트에 115200 bps로 접속합니다.
5. 좌표 판단 단독 시뮬레이션: `iverilog -g2012 -o sim tb/tb_coord_judge.sv rtl/coord_judge.sv && vvp sim`

## 개발 환경

Basys3 (Artix-7 XC7A35T) · OV7670 · SystemVerilog · Vivado · Python (PC GUI)
