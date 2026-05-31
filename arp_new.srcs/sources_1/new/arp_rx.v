module arp_rx(
    input                clk,
    input                rst_n,
    input                gmii_rx_dv,
    input        [7:0]   gmii_rxd,
    output  reg          arp_rx_done,
    output  reg          arp_rx_type,
    output  reg  [47:0]  src_mac,
    output  reg  [31:0]  src_ip
);

parameter BOARD_MAC = 48'h00_11_22_33_44_55;
parameter BOARD_IP  = {8'd192, 8'd168, 8'd1, 8'd10};

localparam st_idle     = 5'b0_0001;
localparam st_preamble = 5'b0_0010;
localparam st_eth_head = 5'b0_0100;
localparam st_arp_data = 5'b0_1000;
localparam st_rx_end   = 5'b1_0000;

reg  [4:0]  state;
reg  [4:0]  next_state;
reg  [4:0]  cnt;
reg         skip_en;
reg         error_en;

reg  [47:0] des_mac_t;
reg  [31:0] des_ip_t;
reg  [47:0] src_mac_t;
reg  [31:0] src_ip_t;
reg  [15:0] eth_type;
reg  [15:0] op_data;
reg         rx_done_t;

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
            else if (error_en)
                next_state = st_rx_end;
            else
                next_state = st_preamble;
        st_eth_head:
            if (skip_en)
                next_state = st_arp_data;
            else if (error_en)
                next_state = st_rx_end;
            else
                next_state = st_eth_head;
        st_arp_data:
            if (skip_en || error_en)
                next_state = st_rx_end;
            else
                next_state = st_arp_data;
        st_rx_end:
            if (skip_en)
                next_state = st_idle;
            else
                next_state = st_rx_end;
        default:
            next_state = st_idle;
    endcase
end

// 第三段：输出与数据解析
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        cnt         <= 5'd0;
        skip_en     <= 1'b0;
        error_en    <= 1'b0;
        arp_rx_done <= 1'b0;
        arp_rx_type <= 1'b0;
        src_mac     <= 48'd0;
        src_ip      <= 32'd0;
        src_mac_t   <= 48'd0;
        src_ip_t    <= 32'd0;
        des_mac_t   <= 48'd0;
        des_ip_t    <= 32'd0;
        eth_type    <= 16'd0;
        op_data     <= 16'd0;
        rx_done_t   <= 1'b0;
    end else begin
        arp_rx_done <= rx_done_t;
        rx_done_t   <= 1'b0;
        skip_en     <= 1'b0;
        error_en    <= 1'b0;

        case (next_state)
            st_idle: begin
                cnt <= 5'd0;
                if (gmii_rx_dv && gmii_rxd == 8'h55)
                    skip_en <= 1'b1;
            end

            // 接收前导码：7 个 8'h55 + 1 个 8'hd5（SFD）
            st_preamble: begin
                if (gmii_rx_dv) begin
                    cnt <= cnt + 5'd1;
                    if (cnt < 5'd6 && gmii_rxd != 8'h55)
                        error_en <= 1'b1;
                    else if (cnt == 5'd6) begin
                        cnt <= 5'd0;
                        if (gmii_rxd == 8'hd5)
                            skip_en <= 1'b1;
                        else
                            error_en <= 1'b1;
                    end
                end
            end

            // 接收以太网帧头：目的 MAC(6) + 源 MAC(6) + 类型(2)
            st_eth_head: begin
                if (gmii_rx_dv) begin
                    cnt <= cnt + 5'd1;
                    if (cnt < 5'd6)
                        des_mac_t <= {des_mac_t[39:0], gmii_rxd};
                    else if (cnt == 5'd12)
                        eth_type[15:8] <= gmii_rxd;
                    else if (cnt == 5'd13) begin
                        eth_type[7:0] <= gmii_rxd;
                        cnt           <= 5'd0;
                        if (eth_type[15:8] == 8'h08 && gmii_rxd == 8'h06)
                            skip_en <= 1'b1;
                        else
                            error_en <= 1'b1;
                    end
                end
            end

            // 接收 ARP 数据段
            st_arp_data: begin
                if (gmii_rx_dv) begin
                    cnt <= cnt + 5'd1;
                    if (cnt == 5'd6)
                        op_data[15:8] <= gmii_rxd;
                    else if (cnt == 5'd7)
                        op_data[7:0] <= gmii_rxd;
                    else if (cnt >= 5'd8 && cnt < 5'd14)
                        src_mac_t <= {src_mac_t[39:0], gmii_rxd};
                    else if (cnt >= 5'd14 && cnt < 5'd18)
                        src_ip_t <= {src_ip_t[23:0], gmii_rxd};
                    else if (cnt >= 5'd24 && cnt < 5'd28)
                        des_ip_t <= {des_ip_t[23:0], gmii_rxd};
                    else if (cnt == 5'd28) begin
                        cnt <= 5'd0;
                        if (des_ip_t == BOARD_IP ||
                            des_ip_t == 32'hffff_ffff) begin
                            if (op_data == 16'h0001 || op_data == 16'h0002) begin
                                skip_en     <= 1'b1;
                                rx_done_t   <= 1'b1;
                                src_mac     <= src_mac_t;
                                src_ip      <= src_ip_t;
                                arp_rx_type <= (op_data == 16'h0002);
                            end else begin
                                error_en <= 1'b1;
                            end
                        end else begin
                            error_en <= 1'b1;
                        end
                    end
                end
            end

            st_rx_end: begin
                cnt <= 5'd0;
                if (!gmii_rx_dv)
                    skip_en <= 1'b1;
            end

            default: ;
        endcase
    end
end

endmodule
