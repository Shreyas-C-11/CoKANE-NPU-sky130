source $::env(SCRIPTS_DIR)/openroad/common/io.tcl
read_current_odb
set_propagated_clock [all_clocks]
set before [dict create]
foreach inst [$::block getInsts] {
 dict set before [$inst getName] [list [$inst getLocation] [$inst getOrient] [[$inst getMaster] getName]]
}
set affected [dict create]
proc mark_inst_nets {inst} {
 global affected
 foreach pin [$inst getITerms] {
  set net [$pin getNet]
  if {$net!="NULL" && [$net getSigType]!="POWER" && [$net getSigType]!="GROUND"} {dict set affected [$net getName] 1}
 }
}
# The two passes operate on successive routed checkpoints.
set anchor [$::block findInst hold4855]
if {$anchor=="NULL"} {error "Missing RV32I timing-repair instance hold4855"}
set master [[$anchor getMaster] getName]
if {$master=="sky130_fd_sc_hd__dlygate4sd3_1"} {
 # Drive-strength and delay-cell substitutions from the extracted ttsky26e reports.
 set modified 0
 foreach {old new instances} {
  nor2_4 nor2_8 {_14488_}
  o211a_1 o211a_4 {_15236_}
  mux2_1 mux2_4 {_10489_}
  o211a_1 o211a_4 {_13986_}
  mux2_1 mux2_4 {_14109_}
  dlygate4sd3_1 clkdlybuf4s50_2 {hold4855 hold4883 hold4900 hold4912 hold4918 hold4927 hold4947 hold4951
   hold4953 hold4962 hold4983 hold4987 hold4995 hold5004 hold5014 hold5020
   hold5022 hold5032 hold5056 hold5071 hold5077 hold5085 hold5103 hold5152
   hold5167 hold5246 hold5293 hold5311 hold5320 hold5423 hold5465}
 } {
  foreach name $instances {
   set inst [$::block findInst $name]
   if {$inst=="NULL" || [[$inst getMaster] getName]!="sky130_fd_sc_hd__${old}"} {
    error "Unexpected cell at $name"
   }
   mark_inst_nets $inst
   replace_cell $name sky130_fd_sc_hd__${new}
   incr modified
  }
 }

 # Branches include the antenna diodes protecting their load pins.
 foreach {net loads location diodes} {
  net1480 {_09919_/A2 _09921_/A2 _09575_/B _10919_/A0 _09920_/A2} {62.284 311.712} {}
  net1543 {_11001_/A0 _11261_/A0 _11180_/A0 _11345_/A0} {653.890 198.560} {}
  net908 {_09709_/C _09828_/A2_N _09815_/A2_N _09716_/B1 _09723_/B1} {268.456 296.480} {ANTENNA_92 ANTENNA_91}
  net922 {_15325_/S _15327_/S _15329_/S _15334_/A2 _15331_/S _15333_/A} {423.277 303.733} {ANTENNA_170}
 } {
  foreach path $loads {
   lassign [split $path /] name port
   set pin [[$::block findInst $name] findITerm $port]
   if {[[$pin getNet] getName]!=$net} {error "Unexpected connection on $path"}
  }
  insert_buffer -buffer_cell sky130_fd_sc_hd__buf_4 -load_pins [get_pins $loads] \
   -location $location -buffer_name rv32i_buf_$net -net_name rv32i_branch_$net
  set branch [$pin getNet]
  if {[$branch getName]==$net} {error "Failed to split $net"}
  foreach name $diodes {
   set term [[$::block findInst $name] findITerm DIODE]
   if {[[$term getNet] getName]!=$net} {error "Unexpected diode connection $name"}
   $term disconnect
   $term connect $branch
  }
  dict set affected $net 1
  dict set affected [$branch getName] 1
  incr modified
 }
} elseif {$master=="sky130_fd_sc_hd__clkdlybuf4s50_2"} {
 # Retain delay on the launch side while a stronger cell drives the long route.
 set inst [$::block findInst hold4855]
 mark_inst_nets $inst
 insert_buffer -buffer_cell sky130_fd_sc_hd__clkdlybuf4s50_2 -load_pins [get_pins hold4855/A] -location {635.26 378.08} -buffer_name rv32i_hold4855_delay -net_name rv32i_hold4855_in
 foreach {name old new} {
  hold4855 clkdlybuf4s50_2 buf_8
  hold5141 dlygate4sd3_1 clkdlybuf4s50_2
  fanout840 buf_2 buf_8
 } {
  set inst [$::block findInst $name]
  if {[[$inst getMaster] getName]!="sky130_fd_sc_hd__${old}"} {error "Unexpected cell at $name"}
  mark_inst_nets $inst
  replace_cell $name sky130_fd_sc_hd__${new}
 }
 set modified 4
} else {
 error "Unexpected RV32I closure checkpoint: hold4855 is $master"
}

source $::env(SCRIPTS_DIR)/openroad/common/dpl.tcl
foreach inst [$::block getInsts] {
 set name [$inst getName]
 set after [list [$inst getLocation] [$inst getOrient] [[$inst getMaster] getName]]
 if {![dict exists $before $name] || [dict get $before $name]!=$after} {mark_inst_nets $inst}
}
dict for {name flag} $affected {
 set net [$::block findNet $name]
 set wire [$net getWire]
 if {$wire!="NULL"} {odb::dbWire_destroy $wire}
}
puts "Affected signal nets rerouted: [dict size $affected]"
source $::env(SCRIPTS_DIR)/openroad/common/set_rc.tcl
source $::env(SCRIPTS_DIR)/openroad/common/grt.tcl
estimate_parasitics -global_routing
write_metric_int "design__signoff_postroute_repairs" $modified
write_views
