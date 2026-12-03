// k7800 is licensed under Creative Commons Attribution-NonCommercial 4.0.
// Per-port composition occurs in clk_sys, after a complete report crosses the
// bundled-data mailbox. See llapi/CONTROLLER_PROFILES.md for routing and limits.
module atari_llapi_controls (
    input  wire                clk_sys,
    input  wire                reset,
    input  wire [1:0]          report_valid,
    input  wire [1:0][7:0]     controller_type,
    input  wire [1:0][31:0]    buttons,
    input  wire [1:0][71:0]    analog,
    input  wire [3:0][15:0]    usb_joystick,
    input  wire [3:0][15:0]    usb_axis,
    input  wire                swap_players,
    input  wire                quadtari_secondary,
    output wire [3:0][15:0]    joystick,
    output wire [3:0][15:0]    axis,
    output wire [15:0]         joystick_a,
    output wire [15:0]         joystick_b,
    output wire [11:0]         keypad_a,
    output wire [11:0]         keypad_b,
    output wire                osd_request
);
    wire [1:0][15:0] mapped_joystick, owned_buttons, mapped_axis;
    wire [1:0][15:0] second_joystick, second_axis;
    wire [1:0][11:0] mapped_keypad, active_keypad;
    wire [1:0] owns_axis, owns_keypad, has_second, active;
    reg [1:0] zero_type_seen;
    reg [1:0][7:0] previous_type;
    genvar p;
    generate for (p = 0; p < 2; p = p + 1) begin: ports
        atari_llapi_decode decode (
            .controller_type(controller_type[p]), .buttons(buttons[p]),
            .analog(analog[p]), .joystick(mapped_joystick[p]),
            .owned_buttons(owned_buttons[p]), .axis(mapped_axis[p]),
            .owns_axis(owns_axis[p]), .keypad(mapped_keypad[p]),
            .owns_keypad(owns_keypad[p]), .has_second_paddle(has_second[p]),
            .second_joystick(second_joystick[p]), .second_axis(second_axis[p])
        );
        always @(posedge clk_sys or posedge reset) begin
            if (reset) begin
                zero_type_seen[p] <= 1'b0;
                previous_type[p] <= 8'hff;
            end else begin
                previous_type[p] <= controller_type[p];
                if (!report_valid[p] || controller_type[p] != 8'd0)
                    zero_type_seen[p] <= 1'b0;
                else if (|buttons[p]) zero_type_seen[p] <= 1'b1;
            end
        end
        // Type 0 is ambiguous in the legacy Atari protocol. Its activity latch
        // lasts only for this valid connection; type 255 is always rejected.
        assign active[p] = !reset && report_valid[p]
            && controller_type[p] != 8'hff
            && (controller_type[p] != 8'd0 || |buttons[p]
                || (previous_type[p] == 8'd0 && zero_type_seen[p]));
        assign joystick[p] = active[p]
            ? (mapped_joystick[p] & owned_buttons[p])
                | (usb_joystick[p] & ~owned_buttons[p])
            : usb_joystick[p];
        assign axis[p] = active[p] && owns_axis[p] ? mapped_axis[p] : usb_axis[p];
        // Physical port 1 supplies primary channel 0 and optional paddle 2;
        // physical port 2 supplies primary channel 1 and optional paddle 3.
        // Thus normal P2 never receives the empty secondary-paddle channel.
        assign joystick[p+2] = active[p] && has_second[p]
            ? (second_joystick[p] & 16'h0200) | (usb_joystick[p+2] & 16'hfdff)
            : usb_joystick[p+2];
        assign axis[p+2] = active[p] && has_second[p] ? second_axis[p] : usb_axis[p+2];
        assign active_keypad[p] = active[p] && owns_keypad[p] ? mapped_keypad[p] : 12'd0;
    end endgenerate
    assign joystick_a = quadtari_secondary ? joystick[2]
                        : (swap_players ? joystick[1] : joystick[0]);
    assign joystick_b = quadtari_secondary ? joystick[3]
                        : (swap_players ? joystick[0] : joystick[1]);
    // The two physical LLAPI keypads belong to the primary pair of players.
    assign keypad_a = quadtari_secondary ? 12'd0
                      : (swap_players ? active_keypad[1] : active_keypad[0]);
    assign keypad_b = quadtari_secondary ? 12'd0
                      : (swap_players ? active_keypad[0] : active_keypad[1]);
    // Preserve the existing raw Down + Start + button-0 shortcut, now valid-gated.
    assign osd_request = (active[0] && buttons[0][26] && buttons[0][5] && buttons[0][0])
                       || (active[1] && buttons[1][26] && buttons[1][5] && buttons[1][0]);
endmodule
