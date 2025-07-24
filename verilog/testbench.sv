

module testbench ();
    logic clk;
    logic rst_n;
    logic [7:0] a [31:0];
    logic [1:0] w [31:0];
    logic signed [31:0] accum_in;
`ifdef VARIABLE
    logic w4_mode;
    logic w8_mode;
`endif
    logic signed [31:0] accum_out;
    parameter NUM_INPS;
    string filename = "./mac_inputs.txt";
    `DESIGN_TB dut (
        .accum_in(accum_in),
        .a(a),
        .w(w),
    `ifdef VARIABLE
        .w4_mode(w4_mode),
        .w8_mode(w8_mode),
    `endif
        .accum_out(accum_out)
    );
    logic [319:0] fifo [0:NUM_INPS-1];
    integer fifo_head, fifo_tail;
    integer accum_val;
    integer fifo_count;
    integer i, file, file_out, status, pairs;
    initial begin
        clk = 1;
        forever #1 clk = ~clk;
    end
    logic [319:0] inp;
    initial begin
        fifo_count <= 0;
        fifo_head <= 0;
        fifo_tail <= 0;
        accum_val <= 0;
    `ifdef VARIABLE
        w4_mode <= 0;
        w8_mode <= 0;
    `endif
        rst_n <= 0;
        #2;
        rst_n <= 1;
        $display("Starting test");
        // Open file for reading
        file_out = $fopen("modelsim_results.txt", "w");
        file = $fopen(filename, "r");
        if (!file) begin
            $display("Error: Could not open input file.");
            $finish;
        end
        $display("Opened file");
        for (i = 0; i < NUM_INPS; i = i + 1) begin
            status = $fscanf(file, "%b\n", fifo[fifo_tail]); // Read one line
            if (status != 1) begin
                $display("Error: Could not read from file.");
                $finish;
            end
            fifo_tail = (fifo_tail + 1) % NUM_INPS; // Increment FIFO tail
            fifo_count = fifo_count + 1; // Increase FIFO count
        end
        $fclose(file); // Close the file after reading
        // read from FIFO and assign to inp_regs
        while (fifo_count > 0) begin
            inp = fifo[fifo_head];  // we first write to inp from the FIFO, then distribute to DUT inps array
            accum_in = accum_val;
            for (integer j = 0; j < 32; j = j + 1) begin
                // inps[j] = inp[j*10 +: 10]; // Assign each 10-bit input to the inps array
                a[j] = inp[j*10 +: 8]; // Assign each 8-bit input to the a array
                w[j] = inp[j*10 + 8 +: 2]; // Assign each 2-bit input to the w array
            end
            fifo_head = (fifo_head + 1) % NUM_INPS; // Increment FIFO head
            fifo_count = fifo_count - 1; // Decrease FIFO count
            #2;
            accum_val = accum_out;
            // $display("Accum in: %d", accum_in);
            $display("Accum out: %d", accum_out);
            // $display("Accum val: %d", accum_val);
            $fwrite(file_out, "%d\n", accum_out);
            @(posedge clk);
        end
        $finish;
    end
endmodule
