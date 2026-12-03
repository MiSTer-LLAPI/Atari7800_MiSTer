`timescale 1ns/1ps
module tb_atari_profiles;
    reg clk = 0;
    always #5 clk = ~clk;
    reg reset = 1;
    reg [7:0] kind = 0;
    reg [31:0] raw_buttons = 0;
    reg [71:0] raw_analog = 72'h0f8080808080808080;
    wire [15:0] decoded, owned, decoded_axis, second, second_axis;
    wire [11:0] keys;
    wire axes_owned, keypad_owned, second_enabled;
    atari_llapi_decode decoder(kind, raw_buttons, raw_analog,
        decoded, owned, decoded_axis, axes_owned, keys, keypad_owned,
        second_enabled, second, second_axis);

    reg [1:0] valid = 0;
    reg [1:0][7:0] types = 0;
    reg [1:0][31:0] buttons = 0;
    reg [1:0][71:0] analogs = {2{72'h0f8080808080808080}};
    reg [3:0][15:0] usb = 64'h18a5125a155a1aa5;
    reg [3:0][15:0] usb_axes = 64'h765454323210fedc;
    reg swap_players = 0, secondary = 0;
    wire [3:0][15:0] joys, axes;
    wire [15:0] joy_a, joy_b;
    wire [11:0] key_a, key_b;
    wire osd;
    atari_llapi_controls controls(clk, reset, valid, types, buttons,
        analogs, usb, usb_axes, swap_players, secondary, joys, axes,
        joy_a, joy_b, key_a, key_b, osd);
    reg [3:0] rows_a = 4'hf, rows_b = 4'hf;
    wire [2:0] columns_a, columns_b;
    atari_llapi_keypad matrix_a(clk, reset, key_a, rows_a, columns_a);
    atari_llapi_keypad matrix_b(clk, reset, key_b, rows_b, columns_b);
    integer checks = 0;
    task automatic check(input logic condition, input string description);
        begin
            checks = checks + 1;
            if (condition !== 1'b1) $fatal(1, "%s kind=%0d buttons=%h", description, kind, raw_buttons);
        end
    endtask
    task automatic tick;
        begin @(posedge clk); #1; end
    endtask
    integer ids[0:6];
    integer fire1_source[0:6], fire2_source[0:6];
    integer pause_source[0:6], select_source[0:6], start_source[0:6];
    reg [3:0] hats[0:7];
    reg [15:0] expected, expected_mask;
    reg [2:0] expected_columns;
    integer profile, bitno, keyno, rowno, value, combination, portno;
    initial begin
        // Independent, physical-name mapping contract, ordered as the user's list.
        ids[0]=11; ids[1]=1; ids[2]=34; ids[3]=14; ids[4]=6; ids[5]=43; ids[6]=47;
        fire1_source[0]=7; fire1_source[1]=0; fire1_source[2]=0;
        fire1_source[3]=0; fire1_source[4]=0; fire1_source[5]=-1; fire1_source[6]=0;
        fire2_source[0]=1; fire2_source[1]=1; fire2_source[2]=1;
        fire2_source[3]=1; fire2_source[4]=1; fire2_source[5]=-1; fire2_source[6]=1;
        for (profile=0; profile<7; profile=profile+1) begin
            pause_source[profile]=-1; select_source[profile]=-1; start_source[profile]=-1;
        end
        pause_source[0]=5; select_source[0]=4;
        pause_source[4]=5; start_source[4]=4;
        select_source[6]=4; start_source[6]=5;
        hats[0]=8; hats[1]=9; hats[2]=1; hats[3]=5;
        hats[4]=4; hats[5]=6; hats[6]=2; hats[7]=10;
        repeat(3) tick(); reset=0; tick();
        check(joys===usb && axes===usb_axes, "USB routes before any complete report");
        check(key_a===0 && key_b===0 && !osd, "inactive keypads and OSD");

        kind=4;
        for (bitno=0; bitno<32; bitno=bitno+1) begin
            raw_buttons=32'b1<<bitno; #1;
            expected=0;
            expected[4]=(bitno==0); expected[5]=(bitno==1);
            check(decoded===expected && owned===16'h003f && !axes_owned
                && !keypad_owned && keys===0, "native Atari7800 owns only two fires and directions, never a keypad");
        end
        raw_buttons=0;
        for (value=0; value<256; value=value+1) begin
            raw_analog[71:64]=value; #1;
            check(decoded[3:0]===(value<8 ? hats[value] : 4'd0), "native Atari7800 HAT directions");
        end

        for (profile=0; profile<7; profile=profile+1) begin
            kind=ids[profile]; raw_analog=72'h0f8080808080808080;
            for (bitno=0; bitno<32; bitno=bitno+1) begin
                raw_buttons=32'b1<<bitno; #1;
                expected=0;
                expected[4]=(bitno==fire1_source[profile]);
                expected[5]=(bitno==fire2_source[profile]);
                expected[6]=(bitno==pause_source[profile]);
                expected[7]=(bitno==select_source[profile]);
                expected[8]=(bitno==start_source[profile]);
                check(decoded===expected, "single physical button has only its intended console action");
                check(keys===(raw_buttons>>8 & 12'hfff), "each numeric key retains its own position");
                check(keypad_owned && !second_enabled, "keypad capability never invents a second paddle");
            end
            for (combination=0; combination<4096; combination=combination+1) begin
                raw_buttons=combination<<8; #1;
                check(keys===combination[11:0] && decoded===0,
                    "all keypad chords stay numeric and never reset, pause, or select the console");
            end
            raw_buttons=0;
            for (value=0; value<256; value=value+1) begin
                raw_analog[71:64]=value; #1;
                if (kind==43 || kind==6 || kind==14)
                    check(decoded[3:0]===0, "keypad-only and axis profiles ignore the HAT");
                else check(decoded[3:0]===(value<8 ? hats[value] : 4'd0),
                    "every HAT value, including high invalid values, has a defined direction");
            end
            if (kind==6 || kind==14) begin
                raw_analog=72'h0f8080808080808080;
                for (value=0; value<256; value=value+1) begin
                    raw_analog[7:0]=value; #1;
                    check(decoded[3:0]==={2'b00, value<50, value>200}, "full X range and neutral boundary");
                    check(decoded_axis[7:0]===(value[7:0]^8'h80) && axes_owned, "X keeps all eight bits");
                end
                raw_analog[7:0]=128;
                for (value=0; value<256; value=value+1) begin
                    raw_analog[15:8]=value; #1;
                    check(decoded[3:0]==={value<50, value>200, 2'b00}, "full Y range and neutral boundary");
                    check(decoded_axis[15:8]===(value[7:0]^8'h80), "Y keeps all eight bits");
                end
            end
        end

        // Both real controller ports, every type and every key; USB complements
        // remain associated with the same physical player before the core swap.
        usb=0; valid=3;
        for (profile=0; profile<7; profile=profile+1) begin
            types[0]=ids[profile]; types[1]=43;
            buttons=0; analogs={2{72'h0f8080808080808080}};
            for (keyno=0; keyno<12; keyno=keyno+1) begin
                buttons[0]=32'b1<<(keyno+8); buttons[1]=32'b1<<((11-keyno)+8);
                for (rowno=0; rowno<16; rowno=rowno+1) begin
                    rows_a=rowno; rows_b=~rowno; tick();
                    expected_columns=3'b111; expected_columns[keyno%3]=rows_a[keyno/3];
                    check(columns_a===expected_columns, "P1 keypad electrical row/column matrix");
                    expected_columns=3'b111; expected_columns[(11-keyno)%3]=rows_b[(11-keyno)/3];
                    check(columns_b===expected_columns, "P2 keypad electrical row/column matrix");
                end
            end
        end
        buttons[0]=32'h00000100; buttons[1]=32'h00080000;
        swap_players=1; #1;
        check(key_a===12'h800 && key_b===12'h001, "keypads follow swapped physical players");
        usb[0]=16'h1111; usb[1]=16'h2222; types=16'h2b2b; #1;
        check(joy_a===usb[1] && joy_b===usb[0], "keypad-only retains the matching player's full USB controller");
        secondary=1; usb[2]=16'h3456; usb[3]=16'h4567; #1;
        check(joy_a===usb[2] && joy_b===usb[3] && key_a===0 && key_b===0,
            "Quadtari secondary players do not inherit primary keypads");
        secondary=0; swap_players=0;
        types[0]=11; types[1]=1; buttons=0; usb='1; #1;
        check(joys[0]===16'hff00 && joys[1]===16'hffc0,
            "released LLAPI-owned buttons suppress USB; missing functions remain available");
        check(axes[0]===usb_axes[0] && axes[1]===usb_axes[1], "digital controllers retain USB analog axes");
        types[0]=4; #1;
        check(joys[0]===16'hffc0 && axes[0]===usb_axes[0] && key_a===0,
            "native Atari7800 retains USB console controls and analog axes");
        types[0]=11;
        buttons[0][7]=1; buttons[1][1]=1; #1;
        check(joys[0][5:4]===2'b01 && joys[1][5:4]===2'b10, "distinct controllers remain on P1 and P2");
        valid=0; #1;
        check(joys===usb && axes===usb_axes && key_a===0 && key_b===0, "disconnect releases both profiles and restores USB");

        // Four independent paddles: A/C are primary controllers, B/D secondary.
        valid=3; types={8'd41,8'd41}; buttons=0; usb=0;
        analogs[0][63:56]=10; analogs[0][55:48]=20;
        analogs[1][63:56]=30; analogs[1][55:48]=40;
        buttons[0][0]=1; buttons[1][1]=1; #1;
        check(axes[0]==={8'd0,8'd10-8'd127} && axes[1]==={8'd0,8'd30-8'd127}
            && axes[2]==={8'd0,8'd20-8'd127} && axes[3]==={8'd0,8'd40-8'd127},
            "all four paddle axes retain their physical source and calibration");
        check({joys[3][9],joys[2][9],joys[1][9],joys[0][9]}===4'b1001,
            "four paddle buttons are not crossed with axes or the other port");
        for (value=0; value<256; value=value+1) begin
            kind=41; raw_analog[63:56]=value; raw_analog[55:48]=255-value; #1;
            check(decoded_axis[7:0]===(value[7:0]-8'd127)
                && second_axis[7:0]===((8'd255-value[7:0])-8'd127), "full dual-paddle axis range is preserved");
        end
        kind=27; raw_analog=72'h0f8080808080808080; raw_buttons=32'h0f0fff73; #1;
        check(decoded==={6'd0,raw_buttons[4],raw_buttons[5],raw_buttons[6],1'b0,
                         raw_buttons[1],raw_buttons[0],raw_buttons[27:24]}
                && !keypad_owned && keys===0, "legacy non-keypad profile is retained without numeric aliases");
        for (profile=0; profile<4; profile=profile+1) begin
            case(profile) 0:kind=7; 1:kind=68; 2:kind=61; 3:kind=42; endcase
            raw_buttons=1; raw_analog[63:56]=37; #1;
            check(decoded===16'h0200 && decoded_axis==={8'd0,8'd37-8'd128}
                && !second_enabled, "existing single-dial profiles remain intact");
        end

        // Legacy ID0 activation is connection-scoped; 255 can never reactivate it.
        valid=0; tick(); types=0; buttons=0; usb='1; valid=3; tick();
        check(joys===usb, "idle type0 does not steal USB");
        buttons[0]=1; tick(); buttons[0]=0; tick();
        check(joys[0]!==usb[0] && joys[1]===usb[1], "type0 activity is per-port and survives button release");
        types[0]=255; buttons[0]=32'hffffffff; tick();
        check(joys[0]===usb[0] && !osd, "255 is rejected even after a legacy activation");
        valid=0; tick(); types=0; buttons=0; valid=3; tick();
        check(joys===usb, "disconnection clears the ambiguous type0 activation");

        types={8'd43,8'd43}; buttons[0]=32'h000fff00; buttons[1]=0;
        rows_a=4'b1011; tick();
        check(columns_a===3'b000 && columns_b===3'b111, "multiple keypad rows combine as active-low wiring");
        reset=1; tick();
        check(key_a===0 && key_b===0 && columns_a===3'b111 && !osd, "reset returns the keypad to pulled-up state");
        $display("PASS Atari profiles/routing/keypad: %0d assertions", checks);
        $finish;
    end
endmodule
