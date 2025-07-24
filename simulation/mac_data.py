import math
import random
import sys
import argparse
import numpy as np


def int_2s_comp(num, bits, breaks=False):
    mask = (1 << bits) - 1
    res = "{:0{}b}".format(num & mask, bits)
    # place a space every 4 bits for readability
    if breaks:
        res = ' '.join(res[i:i+8] for i in range(0, len(res), 8))
    return res


def binarize_input_sample(sample, a_width, w_width):
    # we generate num_inputs pairs of 8-bit signed integers and 2-bit signed integers
    sample_str = ""
    for pair in sample:
        w_inp = int_2s_comp(pair[0], w_width)
        act_inp = int_2s_comp(pair[1], a_width)
        addition = ""
        if w_width == 2:
            addition += w_inp + act_inp
        elif w_width == 4:
            addition += w_inp[0:2] + act_inp + w_inp[2:4] + act_inp
        elif w_width == 8:
            addition = ""
            addition = w_inp[0:2] + act_inp + w_inp[2:4] + act_inp + w_inp[4:6] + act_inp + w_inp[6:8] + act_inp
        sample_str += addition
    return sample_str


def binarize_data(data, a_width=8, w_width=2):
    data_str = ""
    for sample in data:
        bin_sample = binarize_input_sample(sample, a_width, w_width)
        data_str += bin_sample + "\n"
    return data_str


def compute_results(data, a_width, w_width):
    """Compute results for the given data."""
    results = []
    accum_val = 0
    accum_results = []
    for ind, sample in enumerate(data):
        result = 0
        for pair in sample:
            result += pair[0] * pair[1]
        results.append(result)
        accum_val += result
        accum_results.append(accum_val)
    return results, accum_results


def main(a_bits, w_bits, num_inputs, inputs_file, results_file):
    assert (num_inputs & (num_inputs-1) == 0) and num_inputs != 0, "number of inputs must be a power of 2."
    dec_data, bin_data = [], []
    # generate all combinations of inputs, given w_bits and a_bits
    w_low_limit = -2**(w_bits-1)
    w_high_limit = 2**(w_bits-1) - 1
    a_low_limit = -2**(a_bits-1)
    a_high_limit = 2**(a_bits-1) - 1
    dec_data = []
    for w in range(w_low_limit, w_high_limit + 1):
        for a in range(a_low_limit, a_high_limit + 1):
            dec_data.append((w, a))
    # separate pairs into 32 input chunks
    dec_data = np.array(dec_data)
    
    dec_data = dec_data.reshape(-1, num_inputs//(w_bits//2), 2)
    bin_data = binarize_data(dec_data.tolist(), a_bits, w_bits)
    
    with open(inputs_file, "w") as file:
        file.write(f"{bin_data}")
    
    # compute results for the generated data
    results, accum_results = compute_results(dec_data, a_bits, w_bits)
    print(f"Ground truth accum_results: {accum_results}")
    print(f"Number of results: {len(results)}")
    
    results_data = accum_results
        
    # write results to a file line by line
    with open(results_file, "w") as f:
        for res in results_data:
            f.write(f"{res}\n")
    
    return accum_results
    
