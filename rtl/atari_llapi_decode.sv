// k7800 is licensed under Creative Commons Attribution-NonCommercial 4.0.
// Controller identities and raw keypad positions: see llapi/CONTROLLER_PROFILES.md.
// This module translates one complete LLAPI report; validity and USB ownership
// are handled separately so a released LLAPI key cannot retain a previous value.
module atari_llapi_decode (
    input  wire [7:0]  controller_type,
    input  wire [31:0] buttons,
    input  wire [71:0] analog,
    output reg  [15:0] joystick,
    output reg  [15:0] owned_buttons,
    output reg  [15:0] axis,
    output reg         owns_axis,
    output reg  [11:0] keypad,
    output reg         owns_keypad,
    output reg         has_second_paddle,
    output reg  [15:0] second_joystick,
    output reg  [15:0] second_axis
);
    wire [7:0] x = analog[7:0];
    wire [7:0] y = analog[15:8];
    reg [3:0] hat;
    always @* begin
        // Core bits are R,L,D,U,Fire1,Fire2,Pause,Select,Reset/Start,
        // Paddle button,Diff L,Diff R,Halt. Keep the legacy generic map.
        joystick = {6'd0, buttons[4], buttons[5], buttons[6], 1'b0,
                    buttons[1], buttons[0], buttons[27:24]};
        owned_buttons = 16'h03bf;
        axis = {y ^ 8'h80, x ^ 8'h80};
        owns_axis = 1'b1;
        keypad = 12'd0;
        owns_keypad = 1'b0;
        has_second_paddle = 1'b0;
        second_joystick = 16'd0;
        second_axis = 16'd0;
        case (analog[71:64])
            8'd0: hat = 4'b1000;
            8'd1: hat = 4'b1001;
            8'd2: hat = 4'b0001;
            8'd3: hat = 4'b0101;
            8'd4: hat = 4'b0100;
            8'd5: hat = 4'b0110;
            8'd6: hat = 4'b0010;
            8'd7: hat = 4'b1010;
            default: hat = 4'd0;
        endcase
        case (controller_type)
            8'd4: begin // Atari7800: two buttons and HAT, without a keypad.
                joystick = {10'd0, buttons[1:0], hat};
                owned_buttons = 16'h003f;
                owns_axis = 1'b0;
            end
            8'd1, 8'd34, 8'd11, 8'd47, 8'd6, 8'd14, 8'd43: begin
                owns_keypad = 1'b1;
                // Bits 0..8: 1..9; bit 9: */Clear; bit 10: 0; bit 11: #/Enter.
                keypad = buttons[19:8];
                joystick = 16'd0;
                owned_buttons = 16'h003f;
                joystick[3:0] = hat;
                joystick[4] = buttons[0];
                joystick[5] = buttons[1];
                owns_axis = 1'b0;
                case (controller_type)
                    8'd11: begin
                        joystick[4] = buttons[7]; // Jaguar A
                        joystick[5] = buttons[1]; // Jaguar B
                        joystick[6] = buttons[5]; // Pause
                        joystick[7] = buttons[4]; // Option -> Select
                        owned_buttons = 16'h00ff;
                    end
                    8'd47: begin
                        joystick[4] = buttons[0]; // NTT B
                        joystick[5] = buttons[1]; // NTT A
                        joystick[7] = buttons[4]; // Select
                        joystick[8] = buttons[5]; // Start -> console Reset/Start
                        owned_buttons = 16'h01bf;
                    end
                    8'd6, 8'd14: begin
                        joystick[3:0] = {y < 8'd50, y > 8'd200,
                                         x < 8'd50, x > 8'd200};
                        owns_axis = 1'b1;
                        if (controller_type == 8'd6) begin
                            joystick[6] = buttons[5]; // 5200 Pause
                            joystick[8] = buttons[4]; // 5200 Start
                            owned_buttons = 16'h017f;
                        end
                    end
                    8'd43: begin
                        joystick = 16'd0;
                        owned_buttons = 16'd0;
                    end
                    default: begin end
                endcase
            end
            8'd7, 8'd68, 8'd61, 8'd42: begin
                joystick = 16'd0;
                joystick[9] = buttons[0];
                owned_buttons = 16'h0200;
                axis = {8'd0, analog[63:56] - 8'd128};
            end
            8'd41: begin
                joystick = 16'd0;
                joystick[9] = buttons[0];
                owned_buttons = 16'h0200;
                // Retain the existing Atari-paddle calibration offsets.
                axis = {8'd0, analog[63:56] - 8'd127};
                has_second_paddle = 1'b1;
                second_joystick[9] = buttons[1];
                second_axis = {8'd0, analog[55:48] - 8'd127};
            end
            default: begin end
        endcase
    end
endmodule
