#!/bin/sh
# Sorts FreeBSD package versions with pkg itself (pkg version -t), to build the
# reference list that spec/software_version/freebsd_pkg_spec.rb checks FreebsdPkg against.
#
# Input: one version per line, in any order. To rebuild it from the catalogue
# of the repositories configured on the machine:
#   pkg rquery -U '%v' | grep -v "'" | sort -u > spec/fixtures/freebsd_pkg_version.txt
#
# Usage:
#   sh bin/sort_with_freebsd_pkg.sh spec/fixtures/freebsd_pkg_version.txt > spec/fixtures/freebsd_pkg_version_sort.txt
#
# Output: one line per group of versions that pkg finds equal, separated by
# tabs, each line strictly lower than the next one.

grep -v "'" "$1" | awk '
# Sign that pkg version -t prints when comparing a to b: <, = or >.
function sign(a, b, cmd, result) {
  cmd = "pkg version -t '\''" a "'\'' '\''" b "'\''"
  cmd | getline result
  close(cmd)
  calls++
  if (result != "<" && result != "=" && result != ">") {
    printf "pkg version -t %s %s failed\n", a, b > "/dev/stderr"
    exit 1
  }
  return result
}
# Stable merge sort of v[first..last].
function sort_versions(first, last, middle, i, j, k) {
  if (first >= last) return
  middle = int((first + last) / 2)
  sort_versions(first, middle)
  sort_versions(middle + 1, last)
  i = first; j = middle + 1; k = first
  while (i <= middle && j <= last) t[k++] = sign(v[i], v[j]) != ">" ? v[i++] : v[j++]
  while (i <= middle) t[k++] = v[i++]
  while (j <= last) t[k++] = v[j++]
  for (k = first; k <= last; k++) v[k] = t[k]
}
NF { v[++n] = $0 }
END {
  sort_versions(1, n)
  line = v[1]
  for (k = 2; k <= n; k++) {
    if (sign(v[k - 1], v[k]) == "=") {
      line = line "\t" v[k]
    } else {
      print line
      line = v[k]
    }
  }
  if (n) print line
  printf "%d versions, %d calls to pkg\n", n, calls > "/dev/stderr"
}'
