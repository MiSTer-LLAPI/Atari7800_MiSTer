// k7800 is licensed under Creative Commons Attribution-NonCommercial 4.0.
// The twelve LLAPI positions connect the Atari 2600 keypad's four output rows
// to three pulled-up input columns. Multiple held keys combine active-low rows.
module atari_llapi_keypad (
    input  wire        clk,
    input  wire        reset,
    input  wire [11:0] keys,
    input  wire [3:0]  rows,
    output reg  [2:0]  columns
);
    reg [2:0] next_columns;
    integer row, column;
    always @* begin
        next_columns = 3'b111;
        for (row = 0; row < 4; row = row + 1)
            for (column = 0; column < 3; column = column + 1)
                if (keys[row*3+column])
                    next_columns[column] = next_columns[column] & rows[row];
    end
    always @(posedge clk) begin
        if (reset) columns <= 3'b111;
        else columns <= next_columns;
    end
endmodule
