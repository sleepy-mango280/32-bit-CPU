module program_counter (
    input  logic        clk,
    input  logic        reset,
    input  logic [31:0] pc_in,
    output logic [31:0] pc_out
);
    always_ff @(posedge clk or posedge reset) begin
        if (reset)
            pc_out <= 32'h0000_0000;
        else
            pc_out <= pc_in;
    end
endmodule

module instruction_memory (
    input  logic [31:0] pc,
    output logic [31:0] instruction
);
    logic [31:0] mem [0:63];

    assign instruction = mem[pc[7:2]];
endmodule

module control_unit (
    input  logic [5:0] opcode,
    output logic       reg_dst,
    output logic       alu_src,
    output logic       mem_to_reg,
    output logic       reg_write,
    output logic       mem_read,
    output logic       mem_write,
    output logic       branch,
    output logic [1:0] alu_op
);
    always_comb begin
        reg_dst    = 1'b0;
        alu_src    = 1'b0;
        mem_to_reg = 1'b0;
        reg_write  = 1'b0;
        mem_read   = 1'b0;
        mem_write  = 1'b0;
        branch     = 1'b0;
        alu_op     = 2'b00;

        case (opcode)
            6'b000000: begin
                reg_dst   = 1'b1;
                reg_write = 1'b1;
                alu_op    = 2'b10;
            end
            6'b100011: begin
                alu_src    = 1'b1;
                mem_to_reg = 1'b1;
                reg_write  = 1'b1;
                mem_read   = 1'b1;
            end
            6'b101011: begin
                alu_src   = 1'b1;
                mem_write = 1'b1;
            end
            6'b000100: begin
                branch = 1'b1;
                alu_op = 2'b01;
            end
            default: ;
        endcase
    end
endmodule

module register_file (
    input  logic        clk,
    input  logic [4:0]  read_reg1,
    input  logic [4:0]  read_reg2,
    input  logic [4:0]  write_reg,
    input  logic [31:0] write_data,
    input  logic        reg_write,
    output logic [31:0] read_data1,
    output logic [31:0] read_data2
);
    logic [31:0] registers [0:31];

    assign read_data1 = (read_reg1 == 5'd0) ? 32'b0 : registers[read_reg1];
    assign read_data2 = (read_reg2 == 5'd0) ? 32'b0 : registers[read_reg2];

    always_ff @(posedge clk) begin
        if (reg_write && (write_reg != 5'd0)) begin
            registers[write_reg] <= write_data;
        end
    end
endmodule

module sign_extender (
    input  logic [15:0] in,
    output logic [31:0] out
);
    assign out = {{16{in[15]}}, in};
endmodule

module alu_main (
    input  logic [31:0] a,
    input  logic [31:0] b,
    input  logic [1:0]  alu_op,
    input  logic [5:0]  funct,
    output logic [31:0] result,
    output logic        zero
);
    logic [3:0] alu_ctrl;

    always_comb begin
        case (alu_op)
            2'b00: alu_ctrl = 4'b0010;
            2'b01: alu_ctrl = 4'b0110;
            2'b10: begin
                case (funct)
                    6'b100000: alu_ctrl = 4'b0010;
                    6'b100010: alu_ctrl = 4'b0110;
                    6'b100100: alu_ctrl = 4'b0000;
                    6'b100101: alu_ctrl = 4'b0001;
                    6'b101010: alu_ctrl = 4'b0111;
                    default:   alu_ctrl = 4'b0010;
                endcase
            end
            default: alu_ctrl = 4'b0010;
        endcase
    end

    always_comb begin
        case (alu_ctrl)
            4'b0000: result = a & b;
            4'b0001: result = a | b;
            4'b0010: result = a + b;
            4'b0110: result = a - b;
            4'b0111: result = (a < b) ? 32'd1 : 32'd0;
            default: result = 32'd0;
        endcase
    end

    assign zero = (result == 32'd0);
endmodule

module data_memory (
    input  logic        clk,
    input  logic [31:0] address,
    input  logic [31:0] write_data,
    input  logic        mem_write,
    input  logic        mem_read,
    output logic [31:0] read_data
);
    logic [31:0] dmem [0:63];

    assign read_data = mem_read ? dmem[address[7:2]] : 32'b0;

    always_ff @(posedge clk) begin
        if (mem_write) begin
            dmem[address[7:2]] <= write_data;
        end
    end
endmodule

module cpu_top (
    input logic clk,
    input logic reset
);
    logic [31:0] pc_curr, pc_next, pc_plus_4, branch_target;
    logic [31:0] instruction;
    logic [31:0] read_data1, read_data2, write_back_data;
    logic [31:0] sign_ext_imm, alu_operand_b, alu_result, mem_read_data;
    logic [4:0]  write_register;
    logic        zero, pc_src;

    logic reg_dst, alu_src, mem_to_reg, reg_write, mem_read, mem_write, branch;
    logic [1:0] alu_op;

    logic [5:0]  opcode = instruction[31:26];
    logic [4:0]  rs     = instruction[25:21];
    logic [4:0]  rt     = instruction[20:16];
    logic [4:0]  rd     = instruction[15:11];
    logic [15:0] imm    = instruction[15:0];
    logic [5:0]  funct  = instruction[5:0];

    assign pc_plus_4     = pc_curr + 32'd4;
    assign branch_target = pc_plus_4 + (sign_ext_imm << 2);
    assign pc_src        = branch & zero;
    assign pc_next       = pc_src ? branch_target : pc_plus_4;

    assign write_register = reg_dst ? rd : rt;
    assign alu_operand_b  = alu_src ? sign_ext_imm : read_data2;
    assign write_back_data= mem_to_reg ? mem_read_data : alu_result;

    program_counter pc_inst (
        .clk(clk), .reset(reset), .pc_in(pc_next), .pc_out(pc_curr)
    );

    instruction_memory imem_inst (
        .pc(pc_curr), .instruction(instruction)
    );

    control_unit cu_inst (
        .opcode(opcode), .reg_dst(reg_dst), .alu_src(alu_src),
        .mem_to_reg(mem_to_reg), .reg_write(reg_write),
        .mem_read(mem_read), .mem_write(mem_write),
        .branch(branch), .alu_op(alu_op)
    );

    register_file rf_inst (
        .clk(clk), .read_reg1(rs), .read_reg2(rt), .write_reg(write_register),
        .write_data(write_back_data), .reg_write(reg_write),
        .read_data1(read_data1), .read_data2(read_data2)
    );

    sign_extender se_inst (
        .in(imm), .out(sign_ext_imm)
    );

    alu_main alu_inst (
        .a(read_data1), .b(alu_operand_b), .alu_op(alu_op),
        .funct(funct), .result(alu_result), .zero(zero)
    );

    data_memory dmem_inst (
        .clk(clk), .address(alu_result), .write_data(read_data2),
        .mem_write(mem_write), .mem_read(mem_read), .read_data(mem_read_data)
    );

endmodule
