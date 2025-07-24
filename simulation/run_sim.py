import sys
import mac_data as mac_data
import argparse
import subprocess
import re
import numpy as np


def verify_simulation_results(correct_out_file, sim_results_file):
    """
    Verify the simulation results against the ground truth.
    """
    try:
        with open(correct_out_file, 'r') as correct_file:
            correct_results = correct_file.readlines()
        with open(sim_results_file, 'r') as sim_file:
            sim_results = sim_file.readlines()
        
        # If IO registers are used, the results will have extra 2 lines at the head, we remove them
        correct_results = [line.strip() for line in correct_results]
        sim_results = [line.strip() for line in sim_results]
        print(f"Sim_results:     {sim_results}")
        print(f"len(sim_results): {len(sim_results)}")
        print(f"Correct_results: {correct_results}")
        # compare the results element-wise
        if all(cr == sr for cr, sr in zip(correct_results, sim_results)):
            print("All results match the ground truth.")
            print(f"len(sim_results): {len(sim_results)}")
            print(f"len(correct_results): {len(correct_results)}")
            return True
        else:
            print("Mismatch found between simulation results and ground truth.")
            for i, (cr, sr) in enumerate(zip(correct_results, sim_results)):
                if cr != sr:
                    print(f"Mismatch at index {i}: expected {cr}, got {sr}")
            return False
        
    except Exception as e:
        print(f"Error during verification: {e}")
        return False


if __name__ == "__main__":
    parser = argparse.ArgumentParser( description="Perform simulation with given parameters.")
    parser.add_argument( "--design", choices=['base_afw', 'base_avw', 'base_bfw', 'base_bvw', 'fased_fw', 'fased_vw'], help="Name of the design to simulate.")
    parser.add_argument( "--a_bits", type=int, help="activation width (bits).")
    parser.add_argument( "--w_bits", type=int, help="weight width (bits).")
    parser.add_argument( "--inputs_file", type=str, default="mac_inputs.txt", help="output file for binary inputs.")
    parser.add_argument( "--correct_out_file", type=str, default="mac_correct_out.txt", help="output file for ground truth results.")
    parser.add_argument( "--sim_results_file", type=str, default="modelsim_results.txt", help="output file for simulation results.")
    args = parser.parse_args()
    
    if 'fw' in args.design:
        if args.w_bits != 2:
            print("Error: For fixed width designs, w_bits must be 2.")
            sys.exit(1)
    
    # generate test data and results
    # run the mac_data module to generate files for inputs and ground truth outputs
    accum_results = mac_data.main(args.a_bits, args.w_bits, 32, args.inputs_file, args.correct_out_file)
    args.num_samp = len(accum_results)
    
    # set fixed or variable mode based on the design name
    if 'vw' in args.design:
        var_mode = 'VARIABLE'
    else:
        var_mode = 'FIXED'
    design = args.design
    
    # generate simulation script
    print("Generating simulation script...")
    f = open('sim_script.tcl', 'w')
    f.write('vlib work\n')
    # change command based on whether IO registers are used
    if "fased" in args.design:
        f.write(f'vlog -sv +define+DESIGN_TB={args.design} +define+FASED +define+{var_mode} ../verilog/{args.design}.sv ../verilog/testbench.sv\n')
    else:
        f.write(f'vlog -sv +define+DESIGN_TB={args.design} +define+{var_mode} ../verilog/{args.design}.sv ../verilog/testbench.sv\n')
    # set weight bit mode and run simulation
    if args.w_bits == 2:
        f.write(f'vsim -c -GNUM_INPS={args.num_samp} -do "run -all; quit" work.testbench\n')
    elif args.w_bits == 4:
        f.write(f'vsim -c -GNUM_INPS={args.num_samp} -do "force -freeze sim:/testbench/dut/w4_mode 1 0; run -all; quit" work.testbench\n')
    elif args.w_bits == 8:
        f.write(f'vsim -c -GNUM_INPS={args.num_samp} -do "force -freeze sim:/testbench/dut/w4_mode 1 0; force -freeze sim:/testbench/dut/w8_mode 1 0; run -all; quit" work.testbench\n')
    f.close()
    
    # run simulation using created script while capturing sdout and stderr into a log file
    print("Running simulation...")
    result = subprocess.run(['vsim', '-c', '-do', 'sim_script.tcl'], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    print(result.stdout)
    
    # verify there were no errors or warnings in the simulation output
    error_lines = [line for line in result.stdout.splitlines() if '# Errors: ' in line]
    error_lines = ' '.join(error_lines)
    numerical_values = re.findall(r'\d+', error_lines)
    numerical_values = [int(value) for value in numerical_values]
    
    # check if there are any non-0 elements in numerical_values
    if sum(numerical_values) == 0:
        print("Simulation completed successfully.")
        print("Verifying simulation results...")
        verify_simulation_results(args.correct_out_file, args.sim_results_file)
    else:
        print("Simulation failed or produced errors.")
        sys.exit(1)
    
    