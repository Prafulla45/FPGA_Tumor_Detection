`timescale 1ns / 1ps
module NeuralNetwork(
    input clk,                          
    input reset,                        
    // Memory interface
    output reg [31:0] bram_addr,
    input [15:0] bram_data,
    output reg bram_en,
    output reg bram_we,
    output reg [15:0] bram_din,
    // Output interface
    output reg [1:0] predicted_class,   
    output reg [63:0] probabilities     
);

    // Parameters
    parameter INPUT_SIZE = 150528;      // 224x224x3
    parameter CHUNK_SIZE = 1024;        
    parameter OUTPUT_SIZE = 4;          
    
    // State machine
    localparam IDLE = 3'd0;
    localparam LOAD_WEIGHTS = 3'd1;
    localparam LOAD_INPUT = 3'd2;
    localparam COMPUTE = 3'd3;
    localparam SOFTMAX = 3'd4;
    localparam DONE = 3'd5;
    
    reg [2:0] state, next_state;
    
    // Memory and processing registers
    reg [15:0] input_buffer[0:CHUNK_SIZE-1];
    reg [15:0] weights[0:CHUNK_SIZE-1][0:OUTPUT_SIZE-1];
    reg [15:0] biases[0:OUTPUT_SIZE-1];
    reg [31:0] output_neurons[0:OUTPUT_SIZE-1];
    reg [15:0] prob_array[0:OUTPUT_SIZE-1];
    reg [31:0] sum_exp;
    
    // Counters and control
    reg [31:0] load_counter;
    reg [31:0] compute_counter;
    reg weights_loaded;
    reg inputs_loaded;
    
    integer i, j, bit_index;
    
    reg [15:0] max_prob;

    // State machine logic
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            state <= IDLE;
        end else begin
            state <= next_state;
        end
    end

    // Next state logic
    always @(*) begin
        next_state = state;
        case (state)
            IDLE: begin
                if (!weights_loaded)
                    next_state = LOAD_WEIGHTS;
                else if (!inputs_loaded)
                    next_state = LOAD_INPUT;
            end
            
            LOAD_WEIGHTS: begin
                if (load_counter >= (CHUNK_SIZE * OUTPUT_SIZE + OUTPUT_SIZE))
                    next_state = IDLE;
            end
            
            LOAD_INPUT: begin
                if (load_counter >= CHUNK_SIZE)
                    next_state = COMPUTE;
            end
            
            COMPUTE: begin
                if (compute_counter >= CHUNK_SIZE)
                    next_state = SOFTMAX;
            end
            
            SOFTMAX: next_state = DONE;
            
            DONE: next_state = IDLE;
        endcase
    end

    // Main processing logic
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            // Reset all registers
            bram_addr <= 0;
            bram_en <= 0;
            bram_we <= 0;
            load_counter <= 0;
            compute_counter <= 0;
            weights_loaded <= 0;
            inputs_loaded <= 0;
            sum_exp <= 0;
            predicted_class <= 0;
            probabilities <= 0;
            
            for (i = 0; i < OUTPUT_SIZE; i = i + 1) begin
                output_neurons[i] <= 0;
                prob_array[i] <= 0;
            end
        end else begin
            case (state)
                IDLE: begin
                    bram_en <= 1;
                    load_counter <= 0;
                end
                
                LOAD_WEIGHTS: begin
                    bram_en <= 1;
                    if (load_counter < CHUNK_SIZE * OUTPUT_SIZE) begin
                        weights[load_counter % CHUNK_SIZE][load_counter / CHUNK_SIZE] <= bram_data;
                        bram_addr <= bram_addr + 1;
                        load_counter <= load_counter + 1;
                    end else if (load_counter < (CHUNK_SIZE * OUTPUT_SIZE + OUTPUT_SIZE)) begin
                        biases[load_counter - (CHUNK_SIZE * OUTPUT_SIZE)] <= bram_data;
                        bram_addr <= bram_addr + 1;
                        load_counter <= load_counter + 1;
                    end else begin
                        weights_loaded <= 1;
                    end
                end
                
                LOAD_INPUT: begin
                    bram_en <= 1;
                    if (load_counter < CHUNK_SIZE) begin
                        input_buffer[load_counter] <= bram_data;
                        bram_addr <= bram_addr + 1;
                        load_counter <= load_counter + 1;
                    end else begin
                        inputs_loaded <= 1;
                    end
                end
                
                COMPUTE: begin
                    if (compute_counter == 0) begin
                        for (i = 0; i < OUTPUT_SIZE; i = i + 1)
                            output_neurons[i] <= biases[i];
                    end
                    
                    if (compute_counter < CHUNK_SIZE) begin
                        for (i = 0; i < OUTPUT_SIZE; i = i + 1) begin
                            output_neurons[i] <= output_neurons[i] + 
                                              (input_buffer[compute_counter] * 
                                               weights[compute_counter][i]);
                        end
                        compute_counter <= compute_counter + 1;
                    end
                end
                
                SOFTMAX: begin
                    // First pass: calculate sum of exponentials
                    sum_exp <= 0;
                    for (i = 0; i < OUTPUT_SIZE; i = i + 1) begin
                        prob_array[i] <= output_neurons[i][31:16]; // Scale down
                        sum_exp <= sum_exp + output_neurons[i][31:16];
                    end
                    
                    // Second pass: normalize probabilities
                    if (sum_exp != 0) begin
                        for (i = 0; i < OUTPUT_SIZE; i = i + 1) begin


    bit_index = i * 16; // Calculate the starting bit index for each probability
    probabilities[bit_index + 15 -: 16] <= (prob_array[i] * 16'hFFFF) / sum_exp;

                        end
                        
                        // Find maximum probability
                        predicted_class <= 0;
                        for (i = 0; i < OUTPUT_SIZE; i = i + 1) begin
                            if (prob_array[i] > max_prob) begin
                                max_prob = prob_array[i];
                        predicted_class <= i % 4; // Use modulo to extract the lower 2 bits
                            end
                        end
                    end
                end
            endcase
        end
    end

endmodule