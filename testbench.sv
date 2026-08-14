module tb_cpu;

    logic clk;
    logic reset;

    cpu_top uut (
        .clk(clk),
        .reset(reset)
    );

    always #5 clk = ~clk;

    initial begin
        clk = 0;
        reset = 1;

        uut.imem_inst.mem[0] = 32'h20080005;
        uut.imem_inst.mem[1] = 32'h01084820;
        uut.imem_inst.mem[2] = 32'hAC090004;
        uut.imem_inst.mem[3] = 32'h8C0A0004;
        uut.imem_inst.mem[4] = 32'h112A0001;

        uut.rf_inst.registers[8] = 32'd5;

        #12;
        reset = 0;

        #100;

        $display("\n SIMULATION RESULTS ");
        $display("Register $t0 ($8): %d (Expected: 5)", uut.rf_inst.registers[8]);
        $display("Register $t1 ($9): %d (Expected: 10)", uut.rf_inst.registers[9]);
        $display("Register $t2 ($10): %d (Expected: 10)", uut.rf_inst.registers[10]);
        $display("Data Memory[1]:     %d (Expected: 10)", uut.dmem_inst.dmem[1]);
        $display("\n");

        $finish;
    end

endmodule
