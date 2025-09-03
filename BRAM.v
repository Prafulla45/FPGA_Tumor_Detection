module BRAM #(
    parameter ADDR_WIDTH = 32,
    parameter DATA_WIDTH = 16,
    parameter MEM_SIZE = 150528
)(
    input wire clk,
    input wire [ADDR_WIDTH-1:0] address,
    input wire [DATA_WIDTH-1:0] data_in,
    output reg [DATA_WIDTH-1:0] data_out,
    input wire we,
    input wire en
);

    reg [DATA_WIDTH-1:0] memory[0:MEM_SIZE-1];

    integer i;
    initial begin
        for (i = 0; i < MEM_SIZE; i = i + 1) begin
            memory[i] = {DATA_WIDTH{1'b0}};
        end
    end

    always @(posedge clk) begin
        if (en) begin
            if (we && address < MEM_SIZE) begin
                memory[address] <= data_in;
            end
            if (address < MEM_SIZE) begin // Moved read to be after write
                data_out <= memory[address];
            end else begin
                data_out <= {DATA_WIDTH{1'b0}};
            end
        end
    end

endmodule
