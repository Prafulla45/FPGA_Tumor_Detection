`timescale 1ns / 1ps
module NeuralNetwork_tb;
    parameter CHUNK_SIZE = 1024;
    parameter OUTPUT_SIZE = 4;
    parameter MEM_SIZE = 150528;
    
    // Test signals
    reg clk;
    reg reset;
    wire [1:0] predicted_class;
    wire [63:0] probabilities;
    
    // BRAM interface signals
    wire [31:0] bram_addr;
    wire [15:0] bram_data;
    wire bram_en;
    wire bram_we;
    wire [15:0] bram_din;
    
    // Test data storage
    reg [15:0] test_weights[(CHUNK_SIZE * OUTPUT_SIZE + OUTPUT_SIZE)-1:0];
    reg [15:0] test_inputs[MEM_SIZE-1:0];
    
    // Instantiate Neural Network
    NeuralNetwork nn (
        .clk(clk),
        .reset(reset),
        .bram_addr(bram_addr),
        .bram_data(bram_data),
        .bram_en(bram_en),
        .bram_we(bram_we),
        .bram_din(bram_din),
        .predicted_class(predicted_class),
        .probabilities(probabilities)
    );
    
    // Instantiate BRAM
    BRAM bram (
        .clk(clk),
        .address(bram_addr),
        .data_in(bram_din),
        .data_out(bram_data),
        .we(bram_we),
        .en(bram_en)
    );
    
    // Clock generation
    always #5 clk = ~clk;
    
    // Test procedure
    initial begin
        // Initialize signals
        clk = 0;
        reset = 1;
        
        // Load test data
        $readmemh("weights_for_verilog.txt", test_weights);
        $readmemh("input_image.txt", test_inputs);
        
        // Initialize BRAM with test data
        for (integer i = 0; i < (CHUNK_SIZE * OUTPUT_SIZE + OUTPUT_SIZE); i = i + 1) begin
            bram.memory[i] = test_weights[i];
        end
        for (integer i = 0; i < MEM_SIZE; i = i + 1) begin
            bram.memory[i + (CHUNK_SIZE * OUTPUT_SIZE + OUTPUT_SIZE)] = test_inputs[i];
        end
        
        // Release reset and wait for processing
        #100 reset = 0;
        
        // Wait for processing to complete
        wait(nn.state == nn.DONE);
        #100;
        
        // Display results
        $display("Simulation Results:");
        $display("Predicted Class: %d", predicted_class);
        for (integer i = 0; i < OUTPUT_SIZE; i = i + 1) begin
            $display("Probability for class %0d: %h (%.2f%%)", 
                    i, 
                    probabilities[i*16 +: 16],
                    $itor(probabilities[i*16 +: 16]) * 100.0 / 65536.0);
        end
        
        // End simulation
        #100 $finish;
    end
    
    // Optional: Monitor important signals
    initial begin
        $monitor("Time=%0t state=%0d class=%0d", 
                 $time, nn.state, predicted_class);
    end
    
    // Dump waveforms
    initial begin
        $dumpfile("neural_network_tb.vcd");
        $dumpvars(0, NeuralNetwork_tb);
    end
endmodule
