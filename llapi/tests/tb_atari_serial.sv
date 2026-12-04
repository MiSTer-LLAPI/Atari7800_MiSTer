`timescale 1ns/1ps
module tb_atari_serial;
    reg src_clk=0, dst_clk=0;
    always #10 src_clk=~src_clk;
    always #35 dst_clk=~dst_clk;
    reg reset=1, osd_open=1;
    reg [63:0] status=0;
    reg [3:0] iout=4'hf;
    wire [6:0] user_out;
    wire [6:0] user_in;
    wire release_latch0, release_data0, release_latch1, release_data1;
    reg [15:0] usb0=16'h0102, usb1=16'h0024;
    reg [7:0] rows=8'hfe;
    atari_input_harness dut (
        .CLK_50M(src_clk), .clk_sys(dst_clk), .RESET(reset), .reset(reset),
        .OSD_STATUS(osd_open), .VSync(1'b0), .USER_IN(user_in), .USER_OUT(user_out),
        .status(status), .iout(iout), .usb_joy0(usb0), .usb_joy1(usb1),
        .usb_joy2(16'h0400), .usb_joy3(16'h0800),
        .usb_joya_0(16'h1234), .usb_joya_1(16'h5678),
        .usb_joya_2(16'h2468), .usb_joya_3(16'h1357), .ps2_key(11'd0), .PAout(rows)
    );
    assign user_in = {1'b1, user_out[5] & release_data1,
        user_out[4] & release_latch1, 2'b11,
        user_out[1] & release_data0, user_out[0] & release_latch0};
    llapi_test_peer peer0(src_clk, user_out[0], user_out[1], release_latch0, release_data0);
    llapi_test_peer peer1(src_clk, user_out[4], user_out[5], release_latch1, release_data1);
    integer checks=0;
    task automatic check(input logic condition, input string description);
        begin
            checks=checks+1;
            if(condition !== 1'b1) $fatal(1,"%s valid=%b joya=%h joyb=%h",description,dut.llapi_report_valid,dut.joya,dut.joyb);
        end
    endtask
    task automatic clocks(input integer count);
        repeat(count) @(negedge src_clk);
    endtask
    function automatic [103:0] report(input [7:0] kind,input [23:0] buttons,input [7:0] hat);
        reg [103:0] value;
        begin
            value={72'h0f8080808080808080,buttons,kind};
            value[103:96]=hat;
            report=value;
        end
    endfunction
    initial begin
        clocks(10);reset=0;osd_open=0;clocks(100);
        check(dut.joya===usb0 && dut.joyb===usb1,"USB before adapter reports");
        fork
            peer0.exchange(report(11,24'h000180,0)); // Jaguar A + 1 + Up
            peer1.exchange(report(43,24'h080000,15)); // Keypad #
        join
        clocks(100);
        check(dut.llapi_report_valid===2'b11,"both serial ports complete their reports");
        check(dut.joya===16'h0118 && dut.joyb===usb1,"real P2 reaches P2, P1 controls are composed with same-player USB");
        check(dut.llapi_keys0===12'h001 && dut.llapi_keys1===12'h800,"serial keypads remain independent");
        // Exercise Swap while both just-completed reports are within their
        // watchdog windows, before deliberately disrupting one physical port.
        status[7]=1;clocks(100);
        check(dut.joya===usb1 && dut.joyb===16'h0118
            && dut.llapi_keys0===12'h800 && dut.llapi_keys1===12'h001,"top-level swap follows the entire controller");
        status[7]=0;clocks(100);
        peer0.status_bytes(report(1,24'h080002,4),13);clocks(800);
        check(dut.llapi_type!==8'd1 && (dut.joya===16'h0118 || dut.joya===usb0),
            "unsolicited bytes cannot publish a new controller report");
        peer0.exchange(report(11,24'h000180,0));clocks(100);
        // While a new identity arrives, no old button/keypad payload may be
        // interpreted with that new identity. Observe only exported signals.
        fork
            peer0.exchange(report(1,24'h000402,2)); // Coleco right + 3 + Right
            begin
                clocks(7000);
                check(dut.llapi_report_valid[0] && dut.joya===16'h0118 && dut.llapi_keys0===1,
                    "last complete report stays coherent while a new identity is arriving");
                check(dut.llapi_type===8'd11,"identity is not published ahead of its full payload");
            end
        join
        clocks(100);
        check(dut.llapi_report_type[0]===8'd1 && dut.joya===16'h0121
            && dut.llapi_keys0===12'h004,"new type, buttons and keypad arrive as one coherent report");
        peer0.prepare_status();
        peer0.status_bytes(report(1,24'h080001,6),6);
        clocks(60000);
        check(dut.llapi_report_valid[0]===0 && dut.joya===usb0 && dut.llapi_keys0===0,
            "receive watchdog revokes a truncated frame and releases old buttons");
        peer0.exchange(report(43,24'h005000,15));clocks(100);
        check(dut.joya===usb0 && dut.llapi_keys0===12'h050,"keypad reconnect restores only its numeric inputs");
        peer0.exchange(report(255,24'hffffff,4));clocks(100);
        check(dut.joya===usb0 && dut.llapi_keys0===0 && !dut.llapi_osd,
            "no-controller report cannot trigger a button, keypad, or stale OSD chord");
        peer0.exchange(report(11,24'h000180,16));clocks(100);
        check(dut.joya===16'h0110,"invalid high HAT value is neutral through the real wire driver");
        osd_open=1;clocks(20);
        check(dut.llapi_report_valid===0 && dut.joya===usb0 && dut.llapi_keys0===0,
            "OSD disables and flushes both clock domains");
        check(user_out[0] && user_out[1] && user_out[4] && user_out[5],"disabled open-drain pins are released");
        osd_open=0;clocks(100);
        check(dut.llapi_report_valid===0 && dut.joya===usb0,"OSD close does not replay a held report");
        peer0.exchange(report(11,24'h000180,0));clocks(100);
        check(dut.joya===16'h0118 && dut.llapi_keys0===1,"a fresh full report reconnects after OSD");
        clocks(1000000);
        check(dut.llapi_report_valid[0]===0 && dut.joya===usb0 && dut.llapi_keys0===0,
            "unanswered polls eventually release held inputs and restore USB");
        $display("PASS Atari actual top-level serial integration: %0d assertions; %0d/%0d port reports",checks,peer0.reports,peer1.reports);
        $finish;
    end
    initial begin #500000000; $fatal(1,"Serial integration timeout"); end
endmodule
