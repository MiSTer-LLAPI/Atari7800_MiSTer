# SPDX-License-Identifier: CC-BY-NC-4.0
# The platform already declares the PLL and 50 MHz clocks exclusive. Keep those
# original constraints and impose physical net bounds on the new mailboxes.
# An 8 ns net bound is not an all-corner full-path CDC acceptance result.
namespace eval ::atari_llapi_cdc {
    set inventory [dict create]
    foreach_in_collection endpoint [get_registers {*llapi_reports*}] {
        set full_name [get_register_info $endpoint -name]
        if {[regexp {llapi_reports\[([01])\]\.mailbox\|([^|]+)$} $full_name -> port register]} {
            set key [list $port $register]
            if {[dict exists $inventory $key]} {
                error "Atari LLAPI: repeated mailbox register $key"
            }
            dict set inventory $key $full_name
        }
    }
    proc select_register {port register} {
        variable inventory
        set key [list $port $register]
        if {![dict exists $inventory $key]} {
            error "Atari LLAPI: required mailbox register is absent: $key"
        }
        set literal [dict get $inventory $key]
        # Quartus interprets bus brackets in patterns. Select with one-character
        # wildcards and independently check the complete returned name.
        set pattern [string map [list {[} ? {]} ?] $literal]
        set matches [get_registers [list $pattern]]
        set actual_names {}
        foreach_in_collection endpoint $matches {
            lappend actual_names [get_register_info $endpoint -name]
        }
        if {$actual_names ne [list $literal]} {
            error "Atari LLAPI: register selection is not exact: $literal"
        }
        return $matches
    }
    set constraints 0
    foreach port {0 1} {
        set transfers {}
        for {set bit 0} {$bit < 112} {incr bit} {
            # Driver button bits 31:28 are permanently zero; no physical FFs
            # are required for those four bits. All other report bits are kept.
            if {$bit >= 28 && $bit <= 31} {continue}
            lappend transfers [list [format {holding[%d]} $bit] [format {dst_data[%d]} $bit]]
        }
        lappend transfers [list {holding[112]} dst_valid]
        lappend transfers [list request_level arrived_meta]
        lappend transfers [list captured_level returned_meta]
        foreach transfer $transfers {
            set launch [select_register $port [lindex $transfer 0]]
            set capture [select_register $port [lindex $transfer 1]]
            set_net_delay -max 8.0 -from $launch -to $capture
            incr constraints
        }
        # Second synchronizer stages retain ordinary same-clock setup/hold.
        select_register $port arrived_sync
        select_register $port returned_sync
        # A real same-clock consumer retains otherwise-unused raw report bits
        # in TimeQuest. Its absence is a structural failure, not a CDC pass.
        select_register $port audit_parity
    }
    if {$constraints != 222} {
        error "Atari LLAPI: incomplete mailbox net constraints ($constraints/222)"
    }
}
