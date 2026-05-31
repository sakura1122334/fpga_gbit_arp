module arp_tx(
    input                clk,
    input                rst_n,
    input                arp_tx_en,
    input                arp_tx_type,
    input        [47:0]  des_mac,
    input        [31:0]  des_ip,
    input        [31:0]  crc_data,
    input        [31:0]  crc_next,
    output  reg          gmii_tx_en,
    output  reg  [7:0]   gmii_txd,
    output  reg          crc_en,
    output  reg          crc_clr,
    output  reg          tx_done
);

parameter BOARD_MAC = 48'h00_11_22_33_44_55;
parameter BOARD_IP  = {8'd192, 8'd168, 8'd1, 8'd10};
parameter DES_MAC   = 48'hff_ff_ff_ff_ff_ff;
parameter DES_IP    = {8'd192, 8'd168, 8'd1, 8'd102};

localparam MIN_DATA_NUM = 6'd46;

localparam st_idle     = 5'b0_0001;
localparam st_preamble = 5'b0_0010;
localparam st_eth_head = 5'b0_0100;
localparam st_arp_data = 5'b0_1000;
localparam st_crc      = 5'b1_0000;

reg  [4:0]  state;
reg  [4:0]  next_state;
reg  [5:0]  cnt;
reg  [5:0]  data_cnt;
reg         skip_en;
reg         tx_done_t;

reg  [7:0]  preamble [0:7];
reg  [7:0]  eth_head [0:13];
reg  [7:0]  arp_data [0:27];

// 发送前根据 ARP 类型刷新目的 MAC 与 IP 字段
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        preamble[0] <= 8'h55; preamble[1] <= 8'h55; preamble[2] <= 8'h55; preamble[3] <= 8'h55;
        preamble[4] <= 8'h55; preamble[5] <= 8'h55; preamble[6] <= 8'h55; preamble[7] <= 8'hd5;

        eth_head[0]  <= DES_MAC[47:40]; eth_head[1]  <= DES_MAC[39:32];
        eth_head[2]  <= DES_MAC[31:24]; eth_head[3]  <= DES_MAC[23:16];
        eth_head[4]  <= DES_MAC[15:8];  eth_head[5]  <= DES_MAC[7:0];
        eth_head[6]  <= BOARD_MAC[47:40]; eth_head[7]  <= BOARD_MAC[39:32];
        eth_head[8]  <= BOARD_MAC[31:24]; eth_head[9]  <= BOARD_MAC[23:16];
        eth_head[10] <= BOARD_MAC[15:8];  eth_head[11] <= BOARD_MAC[7:0];
        eth_head[12] <= 8'h08; eth_head[13] <= 8'h06;

        arp_data[0]  <= 8'h00; arp_data[1]  <= 8'h01;
        arp_data[2]  <= 8'h08; arp_data[3]  <= 8'h00;
        arp_data[4]  <= 8'h06; arp_data[5]  <= 8'h04;
        arp_data[6]  <= 8'h00; arp_data[7]  <= 8'h01;
        arp_data[8]  <= BOARD_MAC[47:40]; arp_data[9]  <= BOARD_MAC[39:32];
        arp_data[10] <= BOARD_MAC[31:24]; arp_data[11] <= BOARD_MAC[23:16];
        arp_data[12] <= BOARD_MAC[15:8];  arp_data[13] <= BOARD_MAC[7:0];
        arp_data[14] <= BOARD_IP[31:24];  arp_data[15] <= BOARD_IP[23:16];
        arp_data[16] <= BOARD_IP[15:8];   arp_data[17] <= BOARD_IP[7:0];
        arp_data[18] <= 8'h00;   arp_data[19] <= 8'h00;
        arp_data[20] <= 8'h00;   arp_data[21] <= 8'h00;
        arp_data[22] <= 8'h00;   arp_data[23] <= 8'h00;
        arp_data[24] <= DES_IP[31:24];    arp_data[25] <= DES_IP[23:16];
        arp_data[26] <= DES_IP[15:8];     arp_data[27] <= DES_IP[7:0];
    end else if (state == st_idle && arp_tx_en) begin
        if (arp_tx_type == 1'b0) begin
            // ARP 请求：广播 MAC + 本机以外目标 IP
            eth_head[0]  <= DES_MAC[47:40]; eth_head[1]  <= DES_MAC[39:32];
            eth_head[2]  <= DES_MAC[31:24]; eth_head[3]  <= DES_MAC[23:16];
            eth_head[4]  <= DES_MAC[15:8];  eth_head[5]  <= DES_MAC[7:0];
            arp_data[6]  <= 8'h00; arp_data[7]  <= 8'h01;
            arp_data[18] <= 8'h00; arp_data[19] <= 8'h00;
            arp_data[20] <= 8'h00; arp_data[21] <= 8'h00;
            arp_data[22] <= 8'h00; arp_data[23] <= 8'h00;
            arp_data[24] <= DES_IP[31:24];  arp_data[25] <= DES_IP[23:16];
            arp_data[26] <= DES_IP[15:8];   arp_data[27] <= DES_IP[7:0];
        end else begin
            // ARP 应答：单播目的 MAC/IP
            eth_head[0]  <= des_mac[47:40]; eth_head[1]  <= des_mac[39:32];
            eth_head[2]  <= des_mac[31:24]; eth_head[3]  <= des_mac[23:16];
            eth_head[4]  <= des_mac[15:8];  eth_head[5]  <= des_mac[7:0];
            arp_data[6]  <= 8'h00; arp_data[7]  <= 8'h02;
            arp_data[18] <= des_mac[47:40]; arp_data[19] <= des_mac[39:32];
            arp_data[20] <= des_mac[31:24]; arp_data[21] <= des_mac[23:16];
            arp_data[22] <= des_mac[15:8];  arp_data[23] <= des_mac[7:0];
            arp_data[24] <= des_ip[31:24];  arp_data[25] <= des_ip[23:16];
            arp_data[26] <= des_ip[15:8];   arp_data[27] <= des_ip[7:0];
        end
    end
end

// 第一段：状态寄存器
always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        state <= st_idle;
    else
        state <= next_state;
end

// 第二段：次态逻辑
always @(*) begin
    next_state = st_idle;
    case (state)
        st_idle:
            if (skip_en)
                next_state = st_preamble;
            else
                next_state = st_idle;
        st_preamble:
            if (skip_en)
                next_state = st_eth_head;
            else
                next_state = st_preamble;
        st_eth_head:
            if (skip_en)
                next_state = st_arp_data;
            else
                next_state = st_eth_head;
        st_arp_data:
            if (skip_en)
                next_state = st_crc;
            else
                next_state = st_arp_data;
        st_crc:
            if (skip_en)
                next_state = st_idle;
            else
                next_state = st_crc;
        default:
            next_state = st_idle;
    endcase
end

// 第三段：输出与发送时序（与次态对齐，消除 1 拍流水线气泡）
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        cnt        <= 6'd0;
        data_cnt   <= 6'd0;
        skip_en    <= 1'b0;
        gmii_tx_en <= 1'b0;
        gmii_txd   <= 8'd0;
        crc_en     <= 1'b0;
        crc_clr    <= 1'b0;
        tx_done_t  <= 1'b0;
        tx_done    <= 1'b0;
    end else begin
        tx_done <= tx_done_t;
        tx_done_t <= 1'b0;
        skip_en   <= 1'b0;
        crc_clr   <= 1'b0;

        case (next_state)
            st_idle: begin
                gmii_tx_en <= 1'b0;
                crc_en     <= 1'b0;
                gmii_txd   <= 8'd0;
                cnt        <= 6'd0;
                data_cnt   <= 6'd0;
                if (arp_tx_en) begin
                    skip_en <= 1'b1;
                    crc_clr <= 1'b1;
                end
            end

            st_preamble: begin
                gmii_tx_en <= 1'b1;
                gmii_txd   <= preamble[cnt];
                if (cnt == 6'd7) begin
                    skip_en <= 1'b1;
                    cnt     <= 6'd0;
                end else begin
                    cnt <= cnt + 6'd1;
                end
            end

            st_eth_head: begin
                gmii_tx_en <= 1'b1;
                crc_en     <= 1'b1;
                gmii_txd   <= eth_head[cnt];
                if (cnt == 6'd13) begin
                    skip_en <= 1'b1;
                    cnt     <= 6'd0;
                end else begin
                    cnt <= cnt + 6'd1;
                end
            end

            // ARP 28 字节 + 18 字节 Padding = 46 字节最小帧载荷
            st_arp_data: begin
                gmii_tx_en <= 1'b1;
                crc_en     <= 1'b1;
                if (data_cnt < 6'd28)
                    gmii_txd <= arp_data[data_cnt];
                else
                    gmii_txd <= 8'd0;

                if (cnt == MIN_DATA_NUM - 1) begin
                    skip_en  <= 1'b1;
                    cnt      <= 6'd0;
                    data_cnt <= 6'd0;
                end else begin
                    cnt      <= cnt + 6'd1;
                    data_cnt <= data_cnt + 6'd1;
                end
            end

            st_crc: begin
                gmii_tx_en <= 1'b1;
                crc_en     <= 1'b0;
                case (cnt)
                    // 第 46 字节刚参与组合运算，用 crc_next 抓取纯净 FCS
                    6'd0: gmii_txd <= {~crc_next[24], ~crc_next[25], ~crc_next[26], ~crc_next[27],
                                       ~crc_next[28], ~crc_next[29], ~crc_next[30], ~crc_next[31]};
                    // 后续三拍输出寄存器锁存的 crc_data 按以太网序取反
                    6'd1: gmii_txd <= {~crc_data[16], ~crc_data[17], ~crc_data[18], ~crc_data[19],
                                       ~crc_data[20], ~crc_data[21], ~crc_data[22], ~crc_data[23]};
                    6'd2: gmii_txd <= {~crc_data[8],  ~crc_data[9],  ~crc_data[10], ~crc_data[11],
                                       ~crc_data[12], ~crc_data[13], ~crc_data[14], ~crc_data[15]};
                    6'd3: begin
                        gmii_txd  <= {~crc_data[0],  ~crc_data[1],  ~crc_data[2],  ~crc_data[3],
                                      ~crc_data[4],  ~crc_data[5],  ~crc_data[6],  ~crc_data[7]};
                        tx_done_t <= 1'b1;
                        skip_en   <= 1'b1;
                    end
                    default: gmii_txd <= 8'd0;
                endcase
                if (cnt < 6'd3)
                    cnt <= cnt + 6'd1;
                else
                    cnt <= 6'd0;
            end

            default: ;
        endcase
    end
end

endmodule
