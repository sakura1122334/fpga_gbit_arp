module crc32_d8(
    input                clk,
    input                rst_n,
    input                crc_clr,
    input                crc_en,
    input        [7:0]   data,
    output  reg  [31:0]  crc_data,
    output       [31:0]  crc_next
);

wire [7:0]  d;
wire [31:0] c;
wire [31:0] new_crc;

// �������� bit ����ӳ�䣨��̫�� LSB �ȷ��ͣ�
assign d = {data[0], data[1], data[2], data[3], data[4], data[5], data[6], data[7]};
assign c = crc_data;

// ��׼��̫�� CRC32 ����ʽ 0x04C11DB7 �� 8 λ�����Ƶ�
assign new_crc[0]  = d[7] ^ d[1] ^ c[24] ^ c[30];
assign new_crc[1]  = d[6] ^ d[0] ^ c[25] ^ c[31];
assign new_crc[2]  = d[5] ^ d[7] ^ d[1] ^ c[24] ^ c[26] ^ c[30];
assign new_crc[3]  = d[4] ^ d[6] ^ d[0] ^ c[25] ^ c[27] ^ c[31];
assign new_crc[4]  = d[3] ^ d[7] ^ d[5] ^ d[1] ^ c[24] ^ c[26] ^ c[28] ^ c[30];
assign new_crc[5]  = d[2] ^ d[6] ^ d[4] ^ d[0] ^ c[25] ^ c[27] ^ c[29] ^ c[31];
assign new_crc[6]  = d[1] ^ d[5] ^ d[3] ^ c[26] ^ c[28] ^ c[30];
assign new_crc[7]  = d[0] ^ d[4] ^ d[2] ^ d[7] ^ d[1] ^ c[24] ^ c[27] ^ c[29] ^ c[31] ^ c[30];
assign new_crc[8]  = d[3] ^ d[1] ^ d[7] ^ d[0] ^ c[24] ^ c[25] ^ c[28] ^ c[30] ^ c[31];
assign new_crc[9]  = d[2] ^ d[0] ^ d[6] ^ c[25] ^ c[29] ^ c[31];
assign new_crc[10] = d[1] ^ d[5] ^ d[7] ^ c[24] ^ c[26] ^ c[30];
assign new_crc[11] = d[0] ^ d[4] ^ d[6] ^ c[25] ^ c[27] ^ c[31];
assign new_crc[12] = d[3] ^ d[5] ^ d[7] ^ d[1] ^ c[24] ^ c[26] ^ c[28] ^ c[30];
assign new_crc[13] = d[2] ^ d[4] ^ d[6] ^ d[0] ^ c[25] ^ c[27] ^ c[29] ^ c[31];
assign new_crc[14] = d[1] ^ d[3] ^ d[5] ^ c[26] ^ c[28] ^ c[30];
assign new_crc[15] = d[0] ^ d[2] ^ d[4] ^ c[27] ^ c[29] ^ c[31];
assign new_crc[16] = d[1] ^ d[3] ^ d[7] ^ c[24] ^ c[28] ^ c[30];
assign new_crc[17] = d[0] ^ d[2] ^ d[6] ^ c[25] ^ c[29] ^ c[31];
assign new_crc[18] = d[1] ^ d[5] ^ c[26] ^ c[30];
assign new_crc[19] = d[0] ^ d[4] ^ c[27] ^ c[31];
assign new_crc[20] = d[3] ^ c[28];
assign new_crc[21] = d[2] ^ c[29];
assign new_crc[22] = d[7] ^ d[1] ^ c[24] ^ c[30];
assign new_crc[23] = d[6] ^ d[0] ^ d[7] ^ d[1] ^ c[24] ^ c[25] ^ c[30] ^ c[31];
assign new_crc[24] = d[5] ^ d[6] ^ d[0] ^ c[25] ^ c[26] ^ c[31];
assign new_crc[25] = d[4] ^ d[5] ^ c[26] ^ c[27];
assign new_crc[26] = d[3] ^ d[4] ^ d[7] ^ d[1] ^ c[24] ^ c[27] ^ c[28] ^ c[30];
assign new_crc[27] = d[2] ^ d[3] ^ d[6] ^ d[0] ^ c[25] ^ c[28] ^ c[29] ^ c[31];
assign new_crc[28] = d[1] ^ d[2] ^ d[5] ^ c[26] ^ c[29] ^ c[30];
assign new_crc[29] = d[0] ^ d[1] ^ d[4] ^ c[27] ^ c[30] ^ c[31];
assign new_crc[30] = d[0] ^ d[3] ^ c[28] ^ c[31];
assign new_crc[31] = d[2] ^ c[29];

assign crc_next = new_crc;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        crc_data <= 32'hffff_ffff;
    else if (crc_clr)
        crc_data <= 32'hffff_ffff;
    else if (crc_en)
        crc_data <= new_crc;
end

endmodule
