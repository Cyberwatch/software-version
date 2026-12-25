# Software Version

[![Run RSpec tests](https://github.com/Cyberwatch/software-version/actions/workflows/rspec.yml/badge.svg)](https://github.com/Cyberwatch/software-version/actions/workflows/rspec.yml)

## Description

Compare two software versions with the full pattern for Linux Packages (Centos, Redhat, Arch, Debian Ubuntu) and Windows Applications

## Install

```
gem 'software_version', git: 'https://github.com/Cyberwatch/software-version.git'
```

## Usage

```
SoftwareVersion::Version.new('6:1.5.0-ubuntu1.2~release1804') < SoftwareVersion::Version.new('6:1.5.0-ubuntu1.4~release1804')  
```

`FreebsdPkg` compares FreeBSD package versions like `pkg version -t`:
```
SoftwareVersion::FreebsdPkg.new('1.2p1') > SoftwareVersion::FreebsdPkg.new('1.2.5')
```

`Rpm` compares RPM package versions, `[epoch:]version[-release]`, like `rpm` and `dnf`:
```
SoftwareVersion::Rpm.new('1.0.1-10.module+el8+2468') > SoftwareVersion::Rpm.new('1.0.1-10.module+el8.1.0+3366')
```

Unlike `Version`, `Rpm` counts every segment, so `1.0.0` > `1.0`, and gives no meaning
to words such as `rc` or `p`: `1.0rc1` > `1.0`, and the `patch` of `5.3p1` is 0.

As in `Version`, a final `^` stands for the highest version that starts with what
precedes it: `>= 1.0, <= 1.0^` matches `1.0.5`.

A comparison between a subclass such as `FreebsdPkg` or `Rpm` and a `Version` follows the
rules of the subclass, whatever the order of the operands. Between two different
subclasses, it follows the rules of the left operand. Sorting a collection
that mixes several classes, or looking for its maximum, is not supported, since
the order may then depend on the order of the input: convert the whole
collection to a single class first.
Likewise, keep the version object on the left of an ordering comparison with a String,
which otherwise compares two strings.

## Requirements

- Ruby >= 3.2

## Test

Run :

```
rspec spec/
```

### Pacman sort commande line

```sh
cat spec/fixtures/pacman_version.txt | sort | sort --version-sort > spec/fixtures/pacman_version_sort.txt
```

### FreeBSD pkg fixtures

Current fixtures: FreeBSD 14.5-STABLE amd64, pkg 2.9.4

To build on a FreeBSD machine from the catalogue of its repositories:

```sh
pkg rquery -U '%v' | grep -v "'" | sort -u > spec/fixtures/freebsd_pkg_version.txt
sh bin/sort_with_freebsd_pkg.sh spec/fixtures/freebsd_pkg_version.txt > spec/fixtures/freebsd_pkg_version_sort.txt
```

### RPM fixtures

Current `rpm_vercmp_sort.txt`: sorted with rpm 6.1.0

To build with the Python bindings of rpm (`python3-rpm`):

```sh
python3 bin/sort_with_rpm.py spec/fixtures/rpm_version.txt > spec/fixtures/rpm_vercmp_sort.txt
```

## Note on Patches & Pull Requests

Pull Request are very welcome. Please fork the project, make your feature addition or bug fix
and send a pull request.

## Copyright

Copyright (c) 2018-2023 Florian Wininger. See LICENSE for details.
Copyright (c) 2023 Frédéric Mangano. See LICENSE for details.
Copyright (c) 2019-2023 Cyberwatch. See LICENSE for details.
