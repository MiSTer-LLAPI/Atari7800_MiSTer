# Selection/coverage test only. This does not model Quartus placement or timing.
set target [file normalize [file join [file dirname [info script]] ../../rtl/atari_llapi_cdc.sdc]]
set registers {}
foreach port {0 1} {
    set prefix [format {emu|llapi_snapshot_cdc:llapi_reports[%d].mailbox|} $port]
    for {set bit 0} {$bit < 112} {incr bit} {
        if {$bit >= 28 && $bit <= 31} {continue}
        lappend registers ${prefix}[format {holding[%d]} $bit]
        lappend registers ${prefix}[format {dst_data[%d]} $bit]
    }
    foreach name {{holding[112]} dst_valid request_level arrived_meta captured_level returned_meta arrived_sync returned_sync audit_parity} {
        lappend registers ${prefix}$name
    }
}
proc get_registers {patterns} {
    global registers
    set result {}
    foreach name $registers {
        foreach pattern $patterns {
            if {[string match $pattern $name]} {lappend result $name;break}
        }
    }
    return $result
}
proc foreach_in_collection {variable collection body} {
    uplevel 1 [list foreach $variable $collection $body]
}
proc get_register_info {register option} {
    if {$option ne "-name"} {error "Unexpected mock query"}
    return $register
}
set bounded {}
proc set_net_delay {args} {
    global bounded
    if {[llength $args] != 6 || [lindex $args 0] ne "-max" || [lindex $args 1] != 8.0
        || [lindex $args 2] ne "-from" || [lindex $args 4] ne "-to"} {
        error "Unexpected net constraint arguments"
    }
    foreach index {3 5} {
        if {[llength [lindex $args $index]] != 1} {error "Nonunique net endpoint"}
    }
    lappend bounded [list [lindex $args 3] [lindex $args 5]]
}
source $target
if {[llength $bounded] != 222 || [llength [lsort -unique $bounded]] != 222} {
    error "Missing or duplicate net constraints"
}
namespace delete ::atari_llapi_cdc
set complete $registers
set registers [lreplace $registers 0 0]
if {![catch {source $target} message] || ![string match {*required mailbox register is absent*} $message]} {
    error "Missing physical register was not rejected: $message"
}
namespace delete ::atari_llapi_cdc
set registers [lsearch -all -inline -not -glob $complete {*audit_parity}]
if {![catch {source $target} message] || ![string match {*required mailbox register is absent:*audit_parity*} $message]} {
    error "Missing physical observer was not rejected: $message"
}
namespace delete ::atari_llapi_cdc
set registers [concat $complete [list [lindex $complete 0]]]
if {![catch {source $target} message] || ![string match {*repeated mailbox register*} $message]} {
    error "Duplicate physical register was not rejected: $message"
}
puts "PASS constraint selection: 222 unique bounds; absent/duplicate endpoints and missing observer rejected"
