#!/usr/bin/env python3
"""Sorts RPM versions with rpm itself (rpm.ver), to build the reference list
that spec/software_version/rpm_spec.rb checks Rpm against.

Needs the Python bindings of rpm (python3-rpm).

Input: one version per line, in any order.

Usage:
  python3 bin/sort_with_rpm.py spec/fixtures/rpm_version.txt > spec/fixtures/rpm_vercmp_sort.txt

Output: one line per group of versions that rpm finds equal, separated by
tabs, each line strictly lower than the next one.
"""
import functools
import sys

import rpm


def compare(left, right):
    return (left[0] > right[0]) - (left[0] < right[0])


with open(sys.argv[1], encoding='utf-8') as file:
    versions = [line for line in dict.fromkeys(file.read().split('\n')) if line]

groups = []
for item in sorted(((rpm.ver(v), v) for v in versions), key=functools.cmp_to_key(compare)):
    if groups and compare(groups[-1][-1], item) == 0:
        groups[-1].append(item)
    else:
        groups.append([item])

for group in groups:
    print('\t'.join(version for _, version in group))
