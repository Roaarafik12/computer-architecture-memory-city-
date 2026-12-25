# Memory City

A 32-block memory with a 4-slot direct-mapped cache, written in VHDL (Computer Architecture project).

## Features
- Block states: free, used, leak, corrupt
- Operations: alloc, free, write, read, memory leak, buffer overflow, cache thrashing
- Cache hit and miss counters

## Files
| File | Description |
|---|---|
| `memory_city_pkg.vhd` | Constants and types |
| `cache_unit.vhd` | 4-slot direct-mapped cache |
| `memory_city.vhd` | Main memory logic |
| `memory_city_fpga.vhd` | FPGA top entity |
| `tb_memory_city.vhd` | Testbench |
| `sim_log.txt` | Log from a GHDL test run |

## How to run (Xilinx ISE 14.7, xc6slx45-3csg324)
1. Create a new project and add the five `.vhd` files.
2. Set `memory_city_fpga` as the top module for synthesis.
3. In the Simulation view, select `tb_memory_city` and run *Simulate Behavioral Model* (ISim).
