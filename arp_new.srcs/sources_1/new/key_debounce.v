`timescale 1ns / 1ps

module key_debounce #(
    parameter CNT_MAX = 20'd1_000_000 // 50MHz 时钟下 20ms 的计数值 (20ms / 20ns = 1,000,000)
)(
    input  wire sys_clk,   // 系统时钟 (50MHz)
    input  wire sys_rst_n, // 复位信号，低电平有效
    input  wire key_in,    // 外部物理按键输入 (包含毛刺)
    output reg  key_out    // 消抖后的平滑按键输出
);

    reg [19:0] cnt;
    reg key_in_d0;
    reg key_in_d1;
    
    // 边沿检测逻辑，用于判断按键状态是否发生变化
    wire key_edge = key_in_d0 ^ key_in_d1;

    // 第一级同步与打拍
    always @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            key_in_d0 <= 1'b0;
            key_in_d1 <= 1'b0;
        end else begin
            key_in_d0 <= key_in;
            key_in_d1 <= key_in_d0;
        end
    end

    // 20ms 延时计数器
    always @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            cnt <= 20'd0;
        end else if (key_edge) begin
            cnt <= 20'd0; // 如果在这 20ms 内状态发生跳变（抖动），计数器清零重新计
        end else if (cnt < CNT_MAX) begin
            cnt <= cnt + 1'b1; // 状态稳定，持续计数
        end
    end

    // 更新稳定的输出信号
    always @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            key_out <= 1'b0; 
        end else if (cnt == CNT_MAX - 1) begin
            key_out <= key_in_d1; // 只有稳定了 20ms，才将物理管脚的电平状态更新给内部逻辑
        end
    end

endmodule